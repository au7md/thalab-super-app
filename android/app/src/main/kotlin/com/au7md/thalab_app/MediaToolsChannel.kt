package com.au7md.thalab_app

import android.app.Activity
import android.content.ClipData
import android.content.ContentUris
import android.content.Intent
import android.net.Uri
import android.provider.MediaStore
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * أدوات الوسائط التي تحتاج النظام:
 *  - useAs: "استخدام كـ" (خلفية الشاشة / صورة جهة اتصال ...) عبر نافذة النظام، بدون أي صلاحيات إضافية.
 *  - openWith: فتح الصورة أو الفيديو بتطبيق آخر.
 * المعاملات: id (معرّف MediaStore كما يعطيه photo_manager)، video (bool).
 */
object MediaToolsChannel {
    private const val CHANNEL = "com.au7md.thalab_app/media_tools"

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            val idStr = call.argument<String>("id")
            val isVideo = call.argument<Boolean>("video") ?: false
            val id = idStr?.toLongOrNull()
            if (id == null) {
                result.error("bad_args", ThalabLocale.pick(activity, "معرّف الملف غير صالح", "Invalid file id"), null)
                return@setMethodCallHandler
            }
            val base = if (isVideo) MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
            val uri: Uri = ContentUris.withAppendedId(base, id)
            val mime = if (isVideo) "video/*" else "image/*"

            try {
                when (call.method) {
                    "useAs" -> {
                        val intent = Intent(Intent.ACTION_ATTACH_DATA).apply {
                            setDataAndType(uri, mime)
                            putExtra("mimeType", mime)
                            clipData = ClipData.newRawUri("", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        activity.startActivity(Intent.createChooser(intent, ThalabLocale.pick(activity, "استخدام كـ", "Use as")))
                        result.success(true)
                    }
                    "openWith" -> {
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, mime)
                            clipData = ClipData.newRawUri("", uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        activity.startActivity(Intent.createChooser(intent, ThalabLocale.pick(activity, "فتح بواسطة", "Open with")))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("launch_failed", e.message ?: ThalabLocale.pick(activity, "تعذّر فتح التطبيق", "Could not open the app"), null)
            }
        }
    }
}
