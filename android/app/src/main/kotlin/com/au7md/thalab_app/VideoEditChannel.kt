package com.au7md.thalab_app

import android.content.Context
import android.net.Uri
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaItem.ClippingConfiguration
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * قص الفيديو واستخراج الصوت على الجهاز بمكتبة Media3 Transformer الرسمية.
 * القناة: com.au7md.thalab_app/video_edit ، الطريقة: trim
 * المعاملات: input, output, startMs, endMs, audioOnly
 */
object VideoEditChannel {
    private const val CHANNEL = "com.au7md.thalab_app/video_edit"

    // Transformer لازم يفضل مرجعاً حتى ينتهي التصدير.
    private var active: Transformer? = null

    fun register(engine: FlutterEngine, context: Context) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method != "trim") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val input = call.argument<String>("input")
            val output = call.argument<String>("output")
            val startMs = (call.argument<Number>("startMs") ?: 0).toLong()
            val endMs = (call.argument<Number>("endMs") ?: 0).toLong()
            val audioOnly = call.argument<Boolean>("audioOnly") ?: false

            if (input == null || output == null || endMs <= startMs) {
                result.error("bad_args", "معاملات القص غير صحيحة", null)
                return@setMethodCallHandler
            }
            if (!File(input).exists()) {
                result.error("no_input", "ملف الفيديو غير موجود", null)
                return@setMethodCallHandler
            }

            // لو فيه تصدير شغال، نوقفه قبل البدء في الجديد.
            active?.cancel()

            val clip = ClippingConfiguration.Builder()
                .setStartPositionMs(startMs)
                .setEndPositionMs(endMs)
                .build()
            val mediaItem = MediaItem.Builder()
                .setUri(Uri.fromFile(File(input)))
                .setClippingConfiguration(clip)
                .build()
            val edited = EditedMediaItem.Builder(mediaItem)
                .setRemoveVideo(audioOnly)
                .build()

            val transformer = Transformer.Builder(context)
                .addListener(object : Transformer.Listener {
                    override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                        active = null
                        result.success(output)
                    }

                    override fun onError(
                        composition: Composition,
                        exportResult: ExportResult,
                        exportException: ExportException
                    ) {
                        active = null
                        result.error("export_failed", exportException.message ?: "فشل القص", null)
                    }
                })
                .build()

            active = transformer
            // Transformer بيشتغل على Looper الرئيسي، وده بيحصل تلقائياً لأن الـ MethodChannel على الـ main thread.
            transformer.start(edited, output)
        }
    }
}
