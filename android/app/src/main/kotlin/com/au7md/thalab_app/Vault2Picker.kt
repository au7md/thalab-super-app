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

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pick" -> {
                        if (pending != null) {
                            result.error("busy", "نافذة الاختيار مفتوحة بالفعل", null)
                            return@setMethodCallHandler
                        }
                        val mime = call.argument<String>("mime") ?: "*/*"
                        val multiple = call.argument<Boolean>("multiple") ?: true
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
                            result.error(
                                "launch_failed",
                                e.message ?: "تعذّر فتح مستكشف الملفات",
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
                var name = "ملف"
                activity.contentResolver.query(uri, null, null, null, null)?.use { c ->
                    if (c.moveToFirst()) {
                        val nameIdx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (nameIdx >= 0 && !c.isNull(nameIdx)) {
                            val v = c.getString(nameIdx)
                            if (v != null && v.isNotEmpty()) name = v
                        }
                    }
                }
                val safeName = name.replace('/', '_').replace('\\', '_')
                dest = File(cacheDir, UUID.randomUUID().toString() + "_" + safeName)
                val input = activity.contentResolver.openInputStream(uri)
                if (input == null) continue
                input.use { inp ->
                    dest.outputStream().use { outp -> inp.copyTo(outp) }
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
