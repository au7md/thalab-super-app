package com.au7md.thalab_app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/**
 * اختيار صور/ملفات من الجهاز لخزنة الثعلب الجديدة عبر نافذة النظام (SAF).
 *
 * لا يطلب أي صلاحية تخزين: ACTION_OPEN_DOCUMENT يمنح وصولاً مؤقتاً للملف
 * المختار فقط. يُنسخ الملف إلى كاش التطبيق، ثم يشفّره Dart ويحذف النسخة
 * المؤقتة، فلا يبقى أي أثر غير مشفّر.
 */
object Vault2Picker {
    private const val CHANNEL = "com.au7md.thalab_app/vault2_picker"
    private const val REQ_PICK = 612

    private var pending: MethodChannel.Result? = null
    private var pendingMaxBytes: Long = 0L
    private var pendingMaxTotalBytes: Long = 0L
    private var pendingMultiple: Boolean = true

    // سقف مطلق لميزانية نسخ اختيار واحد في الكاش مهما طلب
    // Dart: حد الملف الواحد وحده لا يمنع 100 ملف × 40MB.
    private const val MAX_TOTAL_COPY_BYTES: Long = 200L * 1024 * 1024

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pick" -> {
                        if (pending != null) {
                            result.error("busy", ThalabLocale.pick(activity, "نافذة الاختيار مفتوحة بالفعل", "Picker is already open"), null)
                            return@setMethodCallHandler
                        }
                        val mime = call.argument<String>("mime") ?: "*/*"
                        val multiple = call.argument<Boolean>("multiple") ?: true
                        // سقف حجم اختياري (استيراد صوت أذان): يُفرض
                        // قبل النسخ وأثناءه حتى لا يملأ ملف ضخم الكاش.
                        pendingMaxBytes =
                            (call.argument<Number>("maxBytes"))?.toLong() ?: 0L
                        pendingMaxTotalBytes =
                            (call.argument<Number>("maxTotalBytes"))?.toLong() ?: 0L
                        pendingMultiple = multiple
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = mime
                                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
                            }
                            pending = result
                            activity.startActivityForResult(intent, REQ_PICK)
                        } catch (e: Exception) {
                            pending = null
                            pendingMaxBytes = 0L
                            pendingMaxTotalBytes = 0L
                            result.error(
                                "launch_failed",
                                e.message ?: ThalabLocale.pick(activity, "تعذّر فتح مستكشف الملفات", "Could not open the file explorer"),
                                null
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** يُستدعى من onActivityResult في MainActivity. يُرجع true لو النتيجة له. */
    fun handleResult(
        activity: Activity,
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ): Boolean {
        if (requestCode != REQ_PICK) return false
        val res = pending ?: return true
        pending = null
        val maxBytes = pendingMaxBytes
        pendingMaxBytes = 0L
        val requestedTotal = pendingMaxTotalBytes
        pendingMaxTotalBytes = 0L
        val multiple = pendingMultiple
        // ميزانية النسخ الإجمالية: المطلوب من Dart بسقف
        // مطلق، وبلا طلب فالسقف المطلق نفسه.
        val maxTotalBytes = if (requestedTotal > 0) {
            minOf(requestedTotal, MAX_TOTAL_COPY_BYTES)
        } else {
            MAX_TOTAL_COPY_BYTES
        }
        if (resultCode != Activity.RESULT_OK || data == null) {
            res.success(mapOf("files" to ArrayList<Map<String, Any>>(), "skipped" to 0))
            return true
        }
        val uris = ArrayList<Uri>()
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                val uri = clip.getItemAt(i)?.uri
                if (uri != null) uris.add(uri)
            }
        } else {
            val single = data.data
            if (single != null) uris.add(single)
        }
        // سقف عدد سخي: اختيار آلاف الملفات دفعة يملأ الكاش ويعلّق
        // الاستيراد؛ ما فوقه يُتخطى ويُعدّ ليُقال للمستخدم،
        // لا يُقصّ صامتًا.
        val picked = uris.take(100)
        var skipped = uris.size - picked.size

        // النسخ قد يبلغ عشرات الميجا؛ على الخيط الرئيسي كان يجمّد
        // الواجهة (وخطر ANR). ننسخ في الخلفية ونسلّم النتيجة على
        // خيط الواجهة كما تشترط MethodChannel.
        Thread {
            val out = ArrayList<Map<String, Any>>()
            var tooLarge = false
            var totalCopied = 0L
            try {
                val cacheDir = File(activity.cacheDir, "vault2_import")
                cacheDir.mkdirs()
                for (uri in picked) {
                    var dest: File? = null
                    try {
                        var declaredSize = -1L
                        var name = ThalabLocale.pick(activity, "ملف", "File")
                        activity.contentResolver.query(uri, null, null, null, null)?.use { c ->
                            if (c.moveToFirst()) {
                                val nameIdx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                                if (nameIdx >= 0 && !c.isNull(nameIdx)) {
                                    val v = c.getString(nameIdx)
                                    if (v != null && v.isNotEmpty()) name = v
                                }
                                val sizeIdx = c.getColumnIndex(OpenableColumns.SIZE)
                                if (sizeIdx >= 0 && !c.isNull(sizeIdx)) {
                                    declaredSize = c.getLong(sizeIdx)
                                }
                            }
                        }
                        if (maxBytes > 0 && declaredSize > maxBytes) {
                            // ملف واحد فوق الحد لا يُفشل الكل في
                            // الاختيار المتعدد: يُتخطى ويُعدّ.
                            // المفرد يبقى خطأ too_large الصريح.
                            if (multiple) {
                                skipped++
                                continue
                            }
                            tooLarge = true
                            break
                        }
                        if (declaredSize > 0 &&
                            totalCopied + declaredSize > maxTotalBytes
                        ) {
                            if (multiple) {
                                skipped++
                                continue
                            }
                            tooLarge = true
                            break
                        }
                        // اسم وجهة محدود: اسم عرض طويل كان يتجاوز حد
                        // 255 بايت فيفشل إنشاء الملف ويُتخطى صامتًا.
                        val safeName = name.replace('/', '_').replace('\\', '_')
                        val dot = safeName.lastIndexOf('.')
                        val ext = if (dot > 0 && safeName.length - dot <= 10) {
                            safeName.substring(dot)
                        } else {
                            ""
                        }
                        val stem = safeName.removeSuffix(ext).take(80)
                        dest = File(
                            cacheDir,
                            UUID.randomUUID().toString() + "_" + stem + ext
                        )
                        val input = activity.contentResolver.openInputStream(uri)
                        if (input == null) {
                            skipped++
                            continue
                        }
                        var copied = 0L
                        var overLimit = false
                        input.use { inp ->
                            dest.outputStream().use { outp ->
                                val buffer = ByteArray(64 * 1024)
                                while (true) {
                                    val read = inp.read(buffer)
                                    if (read < 0) break
                                    copied += read
                                    if ((maxBytes > 0 && copied > maxBytes) ||
                                        totalCopied + copied > maxTotalBytes
                                    ) {
                                        overLimit = true
                                        break
                                    }
                                    outp.write(buffer, 0, read)
                                }
                            }
                        }
                        if (overLimit) {
                            try { dest.delete() } catch (_: Exception) {}
                            if (multiple) {
                                skipped++
                                continue
                            }
                            tooLarge = true
                            break
                        }
                        totalCopied += copied
                        val mime = activity.contentResolver.getType(uri) ?: ""
                        val entry = HashMap<String, Any>()
                        entry["path"] = dest!!.absolutePath
                        entry["name"] = name
                        entry["size"] = dest!!.length()
                        entry["mime"] = mime
                        out.add(entry)
                    } catch (e: Exception) {
                        // ملف تعذّرت قراءته: نتخطاه ونعدّه، ونحذف
                        // النسخة الجزئية الصريحة بدل تركها في الكاش.
                        skipped++
                        try { dest?.delete() } catch (_: Exception) {}
                    }
                }
            } catch (e: Exception) {
                android.util.Log.w("Thalab", "Vault2Picker: swallowed failure", e)
                // أي فشل عام يعيد ما نُسخ بدل تعليق Dart بلا رد.
            }
            if (tooLarge) {
                // لا نترك منسوخات اختيار فاشل في الكاش.
                for (entry in out) {
                    try {
                        File(entry["path"] as String).delete()
                    } catch (_: Exception) {}
                }
                activity.runOnUiThread {
                    res.error("too_large", ThalabLocale.pick(activity, "الملف أكبر من الحد المسموح", "File is larger than the allowed limit"), null)
                }
            } else {
                activity.runOnUiThread {
                    res.success(mapOf("files" to out, "skipped" to skipped))
                }
            }
        }.start()
        return true
    }
}
