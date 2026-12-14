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
        if (resultCode != Activity.RESULT_OK || data == null) {
            res.success(ArrayList<Map<String, Any>>())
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

        val out = ArrayList<Map<String, Any>>()
        val cacheDir = File(activity.cacheDir, "vault2_import")
        cacheDir.mkdirs()
        for (uri in uris) {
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
                    res.error("too_large", ThalabLocale.pick(activity, "الملف أكبر من الحد المسموح", "File is larger than the allowed limit"), null)
                    return true
                }
                val safeName = name.replace('/', '_').replace('\\', '_')
                dest = File(cacheDir, UUID.randomUUID().toString() + "_" + safeName)
                val input = activity.contentResolver.openInputStream(uri)
                if (input == null) continue
                var copied = 0L
                var tooLarge = false
                input.use { inp ->
                    dest.outputStream().use { outp ->
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val read = inp.read(buffer)
                            if (read < 0) break
                            copied += read
                            if (maxBytes > 0 && copied > maxBytes) {
                                tooLarge = true
                                break
                            }
                            outp.write(buffer, 0, read)
                        }
                    }
                }
                if (tooLarge) {
                    try { dest.delete() } catch (_: Exception) {}
                    res.error("too_large", ThalabLocale.pick(activity, "الملف أكبر من الحد المسموح", "File is larger than the allowed limit"), null)
                    return true
                }
                val mime = activity.contentResolver.getType(uri) ?: ""
                val entry = HashMap<String, Any>()
                entry["path"] = dest!!.absolutePath
                entry["name"] = name
                entry["size"] = dest!!.length()
                entry["mime"] = mime
                out.add(entry)
            } catch (e: Exception) {
                // ملف تعذّرت قراءته: نتخطاه، ونحذف النسخة الجزئية
                // الصريحة بدل تركها في الكاش.
                try { dest?.delete() } catch (_: Exception) {}
            }
        }
        res.success(out)
        return true
    }
}
