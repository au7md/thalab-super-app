package com.au7md.thalab_app

import android.app.Activity
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import java.io.File
import java.io.FileInputStream

/**
 * صانع النغمات (Mu3): حفظ مقطع مقصوص في مجلد النوع العام
 * (Ringtones/Alarms/Notifications) بعلم MediaStore الصحيح،
 * وتعيينه افتراضيًا عبر RingtoneManager إن منح المستخدم إذن
 * تعديل إعدادات النظام (WRITE_SETTINGS).
 *
 * الصدق بالبناء: النتيجة "set" لا تُقال إلا بعد تعيين فعلي
 * والتحقق أن الافتراضي الحالي هو نفس الـUri؛ أي رفض نظام أو
 * غياب إذن يرجع "saved" (الملف موجود في مجلده ويختاره
 * المستخدم بنفسه)، وفشل الحفظ نفسه يرجع "failed" بلا ملف
 * مُختلق. سلوك الشركات يختلف — تجربة جهاز إلزامية.
 */
object RingtoneTools {

    private val KINDS = setOf("ringtone", "alarm", "notification")

    fun canWriteSettings(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            Settings.System.canWrite(context)

    /** شاشة نظام منح «تعديل إعدادات النظام» لهذا التطبيق. */
    fun openWriteSettings(activity: Activity): Boolean = try {
        val intent = Intent(
            Settings.ACTION_MANAGE_WRITE_SETTINGS,
            Uri.parse("package:${activity.packageName}")
        )
        activity.startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }

    private fun directoryFor(kind: String): String = when (kind) {
        "alarm" -> Environment.DIRECTORY_ALARMS
        "notification" -> Environment.DIRECTORY_NOTIFICATIONS
        else -> Environment.DIRECTORY_RINGTONES
    }

    private fun ringtoneTypeFor(kind: String): Int = when (kind) {
        "alarm" -> RingtoneManager.TYPE_ALARM
        "notification" -> RingtoneManager.TYPE_NOTIFICATION
        else -> RingtoneManager.TYPE_RINGTONE
    }

    /**
     * يحفظ [srcPath] كنغمة من نوع [kind] بعنوان [title]، ويعيّنها
     * افتراضية إن [setDefault] والإذن ممنوح. يرجع خريطة:
     * status = set|saved|failed، وpath = المسار العام الفعلي
     * (فارغ عند الفشل).
     */
    fun saveTone(
        context: Context,
        srcPath: String,
        title: String,
        kind: String,
        setDefault: Boolean
    ): Map<String, String> {
        val failed = mapOf("status" to "failed", "path" to "")
        if (kind !in KINDS) return failed
        val srcFile = File(srcPath)
        if (!srcFile.exists() || srcFile.length() == 0L) return failed

        // الامتداد يطابق المحتوى فعلًا (نفس عقد saveAudioToPublicMusic):
        // قصّة محررة M4A، وأصل محفوظ كما هو يحتفظ بامتداده الحقيقي.
        val knownExts = setOf("m4a", "aac", "mp3", "wav", "ogg", "oga", "opus", "flac", "amr", "3gp")
        val rawName = title.replace('/', ' ').replace('\\', ' ').trim()
            .ifEmpty { "Thalab Tone" }
        val ext = rawName.substringAfterLast('.', "").lowercase()
        val cleanName = if (ext in knownExts) rawName else "$rawName.m4a"
        val mime = when (cleanName.substringAfterLast('.').lowercase()) {
            "mp3" -> "audio/mpeg"
            "wav" -> "audio/x-wav"
            "ogg", "oga", "opus" -> "audio/ogg"
            "flac" -> "audio/flac"
            "amr" -> "audio/amr"
            "3gp" -> "audio/3gpp"
            "aac" -> "audio/aac"
            else -> "audio/mp4"
        }
        val dirName = directoryFor(kind)

        val uri: Uri
        val publicPath: String
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.DISPLAY_NAME, cleanName)
                    put(MediaStore.Audio.Media.TITLE, cleanName.substringBeforeLast('.'))
                    put(MediaStore.Audio.Media.MIME_TYPE, mime)
                    put(MediaStore.Audio.Media.RELATIVE_PATH, dirName)
                    put(MediaStore.Audio.Media.IS_MUSIC, 0)
                    when (kind) {
                        "alarm" -> put(MediaStore.Audio.Media.IS_ALARM, 1)
                        "notification" -> put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
                        else -> put(MediaStore.Audio.Media.IS_RINGTONE, 1)
                    }
                    put(MediaStore.Audio.Media.IS_PENDING, 1)
                }
                uri = context.contentResolver.insert(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values
                ) ?: return failed
                try {
                    val out = context.contentResolver.openOutputStream(uri)
                        ?: throw IllegalStateException("no output stream")
                    out.use { o -> FileInputStream(srcFile).use { it.copyTo(o) } }
                    val done = ContentValues().apply {
                        put(MediaStore.Audio.Media.IS_PENDING, 0)
                    }
                    context.contentResolver.update(uri, done, null, null)
                } catch (e: Exception) {
                    try { context.contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                    throw e
                }
                // الاسم الفعلي قد يختلف عند التصادم (النظام يضيف (1)).
                var actualName = cleanName
                context.contentResolver.query(
                    uri, arrayOf(MediaStore.Audio.Media.DISPLAY_NAME), null, null, null
                )?.use { c ->
                    if (c.moveToFirst()) {
                        c.getString(0)?.takeIf { it.isNotEmpty() }?.let { actualName = it }
                    }
                }
                publicPath = "${Environment.getExternalStoragePublicDirectory(dirName)}/$actualName"
            } else {
                @Suppress("DEPRECATION")
                val dir = Environment.getExternalStoragePublicDirectory(dirName)
                if (!dir.exists()) dir.mkdirs()
                var dst = File(dir, cleanName)
                var n = 1
                while (dst.exists()) {
                    dst = File(
                        dir,
                        "${cleanName.substringBeforeLast('.')} ($n).${cleanName.substringAfterLast('.')}"
                    )
                    n++
                }
                srcFile.copyTo(dst, overwrite = false)
                val values = ContentValues().apply {
                    @Suppress("DEPRECATION")
                    put(MediaStore.Audio.Media.DATA, dst.absolutePath)
                    put(MediaStore.Audio.Media.TITLE, dst.nameWithoutExtension)
                    put(MediaStore.Audio.Media.MIME_TYPE, mime)
                    put(MediaStore.Audio.Media.IS_MUSIC, 0)
                    when (kind) {
                        "alarm" -> put(MediaStore.Audio.Media.IS_ALARM, 1)
                        "notification" -> put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
                        else -> put(MediaStore.Audio.Media.IS_RINGTONE, 1)
                    }
                }
                uri = context.contentResolver.insert(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values
                ) ?: return mapOf("status" to "saved", "path" to dst.absolutePath)
                publicPath = dst.absolutePath
            }
        } catch (_: Exception) {
            return failed
        }

        if (!setDefault || !canWriteSettings(context)) {
            return mapOf("status" to "saved", "path" to publicPath)
        }
        return try {
            val type = ringtoneTypeFor(kind)
            RingtoneManager.setActualDefaultRingtoneUri(context, type, uri)
            // تحقق فعلي: الافتراضي الحالي لازم يكون نفس الـUri،
            // وإلا فالتعيين لم يحدث مهما قال الاستدعاء.
            val current = RingtoneManager.getActualDefaultRingtoneUri(context, type)
            if (current != null && current.toString() == uri.toString()) {
                mapOf("status" to "set", "path" to publicPath)
            } else {
                mapOf("status" to "saved", "path" to publicPath)
            }
        } catch (_: Exception) {
            // رفض نظام/شركة: الملف محفوظ في مجلده، ويُقال ذلك صراحة.
            mapOf("status" to "saved", "path" to publicPath)
        }
    }
}
