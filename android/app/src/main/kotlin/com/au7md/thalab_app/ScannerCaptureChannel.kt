package com.au7md.thalab_app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/**
 * تصوير صفحة مستند (Mo2) بكاميرا نظام أندرويد عبر
 * ACTION_IMAGE_CAPTURE: التطبيق لا يطلب إذن كاميرا ولا يحمل
 * حزمة كاميرا — المستخدم يصوّر في تطبيق الكاميرا الذي يختاره
 * النظام، والصورة تُكتب في كاش التطبيق عبر FileProvider ثم
 * يعالجها Dart (قص/منظور/تحسين) ويحذف النسخة المؤقتة.
 * لا كشف حواف ولا OCR هنا ولا في Dart — حدود معلنة في الشاشة.
 */
object ScannerCaptureChannel {
    private const val CHANNEL = "com.au7md.thalab_app/scanner_capture"
    private const val REQ_CAPTURE = 613

    private var pending: MethodChannel.Result? = null
    private var pendingFile: File? = null

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "capture" -> {
                        if (pending != null) {
                            result.error(
                                "busy",
                                ThalabLocale.pick(activity, "الكاميرا مفتوحة بالفعل", "Camera is already open"),
                                null
                            )
                            return@setMethodCallHandler
                        }
                        try {
                            val dir = File(activity.cacheDir, "scanner_capture")
                            dir.mkdirs()
                            val file = File(dir, UUID.randomUUID().toString() + ".jpg")
                            val uri = FileProvider.getUriForFile(
                                activity,
                                activity.packageName + ".fileprovider",
                                file
                            )
                            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                                addFlags(
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                        Intent.FLAG_GRANT_READ_URI_PERMISSION
                                )
                            }
                            pending = result
                            pendingFile = file
                            activity.startActivityForResult(intent, REQ_CAPTURE)
                        } catch (e: ActivityNotFoundException) {
                            pending = null
                            pendingFile = null
                            result.error(
                                "no_camera",
                                ThalabLocale.pick(activity, "لا تطبيق كاميرا متاح على هذا الجهاز", "No camera app available on this device"),
                                null
                            )
                        } catch (e: Exception) {
                            pending = null
                            pendingFile = null
                            result.error(
                                "launch_failed",
                                e.message ?: ThalabLocale.pick(activity, "تعذّر فتح الكاميرا", "Could not open the camera"),
                                null
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** يُستدعى من onActivityResult في MainActivity. */
    fun handleResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQ_CAPTURE) return false
        val res = pending ?: return true
        val file = pendingFile
        pending = null
        pendingFile = null
        if (resultCode == Activity.RESULT_OK && file != null &&
            file.exists() && file.length() > 0
        ) {
            res.success(file.absolutePath)
        } else {
            // إلغاء أو صورة فارغة: لا ملف يتيم في الكاش، وDart
            // يفرّق الإلغاء (null) عن الخطأ.
            try { file?.delete() } catch (_: Exception) {}
            res.success(null)
        }
        return true
    }
}
