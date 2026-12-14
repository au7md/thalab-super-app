package com.au7md.thalab_app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/**
 * استقبال «صندوق الوارد» (Mo3): مشاركة نص/رابط/صورة من أي تطبيق
 * عبر نية SEND/SEND_MULTIPLE المعلنة في المانيفست.
 *
 * لا جلب محتوى روابط ولا معاينات شبكية: يُمرَّر لDart ما شاركه
 * المستخدم حرفيًا (نص/عنوان/صور منسوخة لمجلد التطبيق الداخلي)
 * وDart يصنّفه بأمان قارئ QR القائم ويحفظه. نسخ الصور بسقف حجم
 * وعدد، وفي خيط خلفي حتى لا يتجمد بدء التشغيل، وملف تعذّرت
 * قراءته يُتخطى وتُحذف نسخته الجزئية بدل تركها.
 */
object ShareInboxChannel {
    private const val CHANNEL = "com.au7md.thalab_app/share_inbox"
    private const val MAX_IMAGE_BYTES = 25L * 1024 * 1024
    private const val MAX_IMAGES = 10

    private var channel: MethodChannel? = null

    /** مشاركة وصلت قبل جاهزية Dart (بدء بارد): تُسلَّم مرة واحدة. */
    private var pending: Map<String, Any?>? = null

    fun register(engine: FlutterEngine, activity: Activity) {
        val ch = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialShare" -> {
                    val share = pending
                    pending = null
                    result.success(share)
                }
                else -> result.notImplemented()
            }
        }
        // نية البدء البارد إن كانت مشاركة.
        handleIntent(activity, activity.intent)
    }

    /** يُستدعى من onNewIntent في MainActivity (singleTop). */
    fun handleIntent(activity: Activity, intent: Intent?) {
        if (intent == null) return
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return
        val type = intent.type ?: return
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        val subject = intent.getCharSequenceExtra(Intent.EXTRA_SUBJECT)?.toString()
        val streams = ArrayList<Uri>()
        if (type.startsWith("image/")) {
            if (action == Intent.ACTION_SEND) {
                streamExtra(intent)?.let { streams.add(it) }
            } else {
                streams.addAll(streamListExtra(intent))
            }
        }
        if (text.isNullOrBlank() && streams.isEmpty()) return
        // منع إعادة معالجة نفس النية عند إعادة إنشاء النشاط.
        intent.action = Intent.ACTION_MAIN
        intent.removeExtra(Intent.EXTRA_TEXT)
        intent.removeExtra(Intent.EXTRA_STREAM)

        Thread {
            val images = ArrayList<Map<String, Any>>()
            val dir = File(activity.filesDir, "inbox_images")
            if (streams.isNotEmpty()) dir.mkdirs()
            for (uri in streams.take(MAX_IMAGES)) {
                copyImage(activity, uri, dir)?.let { images.add(it) }
            }
            val payload = HashMap<String, Any?>()
            payload["text"] = text
            payload["subject"] = subject
            payload["images"] = images
            activity.runOnUiThread {
                val ch = channel
                if (ch != null) {
                    ch.invokeMethod("onShare", payload)
                } else {
                    pending = payload
                }
            }
        }.start()
    }

    @Suppress("DEPRECATION")
    private fun streamExtra(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }

    @Suppress("DEPRECATION")
    private fun streamListExtra(intent: Intent): List<Uri> {
        val list: ArrayList<Uri>? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("UNCHECKED_CAST")
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
            }
        return list ?: emptyList()
    }

    private fun copyImage(activity: Activity, uri: Uri, dir: File): Map<String, Any>? {
        var dest: File? = null
        return try {
            var name = "image.jpg"
            var declaredSize = -1L
            activity.contentResolver.query(uri, null, null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val nameIdx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIdx >= 0 && !c.isNull(nameIdx)) {
                        val v = c.getString(nameIdx)
                        if (!v.isNullOrEmpty()) name = v
                    }
                    val sizeIdx = c.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeIdx >= 0 && !c.isNull(sizeIdx)) {
                        declaredSize = c.getLong(sizeIdx)
                    }
                }
            }
            if (declaredSize > MAX_IMAGE_BYTES) return null
            val mime = activity.contentResolver.getType(uri) ?: ""
            if (mime.isNotEmpty() && !mime.startsWith("image/")) return null
            val ext = when {
                name.contains('.') -> name.substringAfterLast('.')
                    .lowercase().filter { it.isLetterOrDigit() }.take(5)
                mime == "image/png" -> "png"
                mime == "image/webp" -> "webp"
                else -> "jpg"
            }.ifEmpty { "jpg" }
            val fileName = UUID.randomUUID().toString() + "." + ext
            dest = File(dir, fileName)
            val input = activity.contentResolver.openInputStream(uri) ?: return null
            var copied = 0L
            var tooLarge = false
            input.use { inp ->
                dest.outputStream().use { outp ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = inp.read(buffer)
                        if (read < 0) break
                        copied += read
                        if (copied > MAX_IMAGE_BYTES) {
                            tooLarge = true
                            break
                        }
                        outp.write(buffer, 0, read)
                    }
                }
            }
            if (tooLarge || copied == 0L) {
                try { dest.delete() } catch (_: Exception) {}
                return null
            }
            val entry = HashMap<String, Any>()
            entry["path"] = dest.absolutePath
            entry["name"] = fileName
            entry["originalName"] = name
            entry["size"] = copied
            entry
        } catch (e: Exception) {
            try { dest?.delete() } catch (_: Exception) {}
            null
        }
    }
}
