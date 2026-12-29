package com.au7md.thalab_app

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaItem.ClippingConfiguration
import androidx.media3.effect.Crop
import androidx.media3.effect.ScaleAndRotateTransformation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * تحرير الفيديو على الجهاز بمكتبة Media3 Transformer:
 * قص المدة + قص الأطراف (Crop) + تدوير 90° + قلب أفقي + استخراج الصوت.
 *
 * القناة: com.au7md.thalab_app/video_edit
 *  - trim: input, output, startMs, endMs, audioOnly, quarter (0..3 باتجاه عقارب الساعة),
 *          flip (bool), crop (قائمة [left, top, right, bottom] مقيسة 0..1 على الإطار بعد التدوير),
 *          requiredBytes (تقدير حجم الناتج بهامشه؛ يُفحص ضد المساحة الحرة قبل البدء)
 *  - cancel
 *  - (من Kotlin إلى Dart) progress: نسبة 0..100
 *
 * ترتيب التأثيرات: قلب ← تدوير ← قص (نفس ترتيب المعاينة في Flutter).
 */
object VideoEditChannel {
    private const val CHANNEL = "com.au7md.thalab_app/video_edit"

    private var channel: MethodChannel? = null
    private var active: Transformer? = null
    private var activeOutput: String? = null
    private var pending: MethodChannel.Result? = null
    private val handler = Handler(Looper.getMainLooper())

    fun register(engine: FlutterEngine, context: Context) {
        val ch = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "trim" -> handleTrim(context, call, result)
                "cancel" -> {
                    cancelActive(ThalabLocale.pick(context, "تم إلغاء التصدير", "Export cancelled"))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun cancelActive(message: String) {
        val transformer = active
        val output = activeOutput
        val result = pending
        // نفصل الهوية والحالة قبل cancel(): حدث الملغي المتأخر (onError أو
        // onCompleted) يجد active ليست هو فيُتجاهل، فلا يصفّر حالة تصدير
        // جديد بدأ بعده ولا يحذف ناتجه ولا يُنهي نتيجته المنتظرة.
        active = null
        activeOutput = null
        pending = null
        transformer?.cancel()
        // ملف جزئي من تصدير ملغي لا يبقى على القرص كأنه ناتج صالح.
        if (transformer != null) output?.let { runCatching { File(it).delete() } }
        result?.error("cancelled", message, null)
    }

    private fun handleTrim(context: Context, call: MethodCall, result: MethodChannel.Result) {
        val input = call.argument<String>("input")
        val output = call.argument<String>("output")
        val startMs = (call.argument<Number>("startMs") ?: 0).toLong()
        val endMs = (call.argument<Number>("endMs") ?: 0).toLong()
        val audioOnly = call.argument<Boolean>("audioOnly") ?: false
        val quarter = (((call.argument<Number>("quarter") ?: 0).toInt() % 4) + 4) % 4
        val flip = call.argument<Boolean>("flip") ?: false
        val crop = call.argument<List<Number>>("crop")

        if (input == null || output == null || startMs < 0 || endMs <= startMs) {
            result.error("bad_args", ThalabLocale.pick(context, "معاملات القص غير صحيحة", "Invalid trim parameters"), null)
            return
        }
        if (!File(input).exists()) {
            result.error("no_input", ThalabLocale.pick(context, "ملف الفيديو غير موجود", "Video file not found"), null)
            return
        }

        // GAL-14: فحص مساحة قبل أي إلغاء أو بدء: قرص ممتلئ يُرفض
        // فورًا برسالة صريحة بدل معالجة طويلة تموت متأخرًا أو تترك
        // ملفًا جزئيًا، وتصدير شغال لا يُقتل لصالح واحد لن يبدأ.
        // فشل قراءة المساحة لا يمنع: ليس دليل امتلاء.
        val requiredBytes = (call.argument<Number>("requiredBytes") ?: 0).toLong()
        if (requiredBytes > 0) {
            val parentDir = File(output).parentFile
            val availableBytes = try {
                if (parentDir != null) {
                    StatFs(parentDir.absolutePath).availableBytes
                } else Long.MAX_VALUE
            } catch (e: Exception) {
                android.util.Log.w("Thalab", "video export space check failed", e)
                Long.MAX_VALUE
            }
            if (availableBytes < requiredBytes) {
                result.error(
                    "no_space",
                    ThalabLocale.pick(
                        context,
                        "لا توجد مساحة كافية لتصدير الفيديو، حرّر بعض المساحة وحاول مجددًا",
                        "Not enough storage to export the video. Free up some space and try again"
                    ),
                    null
                )
                return
            }
        }

        // لو فيه تصدير شغال، نوقفه قبل البدء في الجديد.
        cancelActive(ThalabLocale.pick(context, "تم استبدال التصدير بتصدير جديد", "Export replaced by a new export"))

        val clip = ClippingConfiguration.Builder()
            .setStartPositionMs(startMs)
            .setEndPositionMs(endMs)
            .build()
        val mediaItem = MediaItem.Builder()
            .setUri(Uri.fromFile(File(input)))
            .setClippingConfiguration(clip)
            .build()

        val videoEffects = mutableListOf<Effect>()
        if (!audioOnly) {
            if (flip) {
                videoEffects.add(ScaleAndRotateTransformation.Builder().setScale(-1f, 1f).build())
            }
            if (quarter != 0) {
                // Media3 يدوّر عكس عقارب الساعة، والواجهة تحسب مع عقارب الساعة.
                val ccw = ((4 - quarter) % 4) * 90f
                videoEffects.add(ScaleAndRotateTransformation.Builder().setRotationDegrees(ccw).build())
            }
            if (crop != null && crop.size == 4) {
                val l = crop[0].toFloat().coerceIn(0f, 1f)
                val t = crop[1].toFloat().coerceIn(0f, 1f)
                val r = crop[2].toFloat().coerceIn(0f, 1f)
                val b = crop[3].toFloat().coerceIn(0f, 1f)
                if (r - l > 0.01f && b - t > 0.01f && (l > 0.001f || t > 0.001f || r < 0.999f || b < 0.999f)) {
                    // إحداثيات NDC: x من -1 لـ 1، و y لأعلى
                    videoEffects.add(Crop(-1f + 2f * l, -1f + 2f * r, 1f - 2f * b, 1f - 2f * t))
                }
            }
        }

        val editedBuilder = EditedMediaItem.Builder(mediaItem).setRemoveVideo(audioOnly)
        if (videoEffects.isNotEmpty()) {
            editedBuilder.setEffects(Effects(emptyList(), videoEffects))
        }
        val edited = editedBuilder.build()

        // المستمع يحتاج هوية Transformer نفسه ليحرس حدثه: حدث تصدير أُلغي
        // أو استُبدل قد يصل بعد بدء الجديد، فلا يلمس حالته ولا ناتجه.
        lateinit var transformer: Transformer
        transformer = Transformer.Builder(context)
            .addListener(object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    if (active !== transformer) return
                    active = null
                    activeOutput = null
                    val p = pending
                    pending = null
                    p?.success(output)
                }

                override fun onError(
                    composition: Composition,
                    exportResult: ExportResult,
                    exportException: ExportException
                ) {
                    if (active !== transformer) return
                    active = null
                    activeOutput = null
                    val p = pending
                    pending = null
                    runCatching { File(output).delete() }
                    p?.error("export_failed", exportException.message ?: ThalabLocale.pick(context, "فشل التصدير", "Export failed"), null)
                }
            })
            .build()

        active = transformer
        activeOutput = output
        pending = result
        // Transformer لازم يبدأ على Looper الرئيسي، وده متحقق لأن الـ MethodChannel على الـ main thread.
        try {
            transformer.start(edited, output)
        } catch (e: Exception) {
            if (active === transformer) {
                active = null
                activeOutput = null
                pending = null
            }
            runCatching { File(output).delete() }
            result.error("export_failed", e.message ?: ThalabLocale.pick(context, "فشل التصدير", "Export failed"), null)
            return
        }
        startProgress(transformer)
    }

    private fun startProgress(t: Transformer) {
        val holder = ProgressHolder()
        val tick = object : Runnable {
            override fun run() {
                if (active !== t) return
                // UNAVAILABLE تعني لا نسبة موثوقة بعد؛ لا نرسل رقمًا وهميًا.
                if (t.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) {
                    channel?.invokeMethod("progress", holder.progress)
                }
                handler.postDelayed(this, 300)
            }
        }
        handler.post(tick)
    }
}
