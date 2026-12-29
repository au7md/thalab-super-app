package com.au7md.thalab_app

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaItem.ClippingConfiguration
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import java.io.File
import java.nio.ByteOrder
import kotlin.math.abs

/** أدوات الاستوديو الصوتي: الموجة الحقيقية + التحويل إلى AAC لأي صيغة. */
object AudioStudioTools {

    /** يفتح مصدرًا بمساره إن كان مقروءًا، وإلا برابط محتواه. */
    fun setExtractorSource(
        context: Context,
        extractor: MediaExtractor,
        path: String,
        uri: String
    ) {
        val file = File(path)
        if (path.isNotEmpty() && file.canRead()) {
            extractor.setDataSource(path)
        } else if (uri.isNotEmpty()) {
            extractor.setDataSource(context, Uri.parse(uri), null)
        } else {
            extractor.setDataSource(path)
        }
    }

    /** مدة ملف صوتي بالمللي ثانية من النظام، أو 0 إن تعذرت معرفتها. */
    fun durationMs(context: Context, path: String, uri: String): Long {
        val retriever = android.media.MediaMetadataRetriever()
        return try {
            val file = File(path)
            if (path.isNotEmpty() && file.canRead()) {
                retriever.setDataSource(path)
            } else if (uri.isNotEmpty()) {
                retriever.setDataSource(context, Uri.parse(uri))
            } else {
                return 0L
            }
            retriever.extractMetadata(
                android.media.MediaMetadataRetriever.METADATA_KEY_DURATION
            )?.toLongOrNull() ?: 0L
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "AudioStudioTools: duration failed", e)
            0L
        } finally {
            try { retriever.release() } catch (_: Exception) {}
        }
    }

    /** هل أول مسار صوتي في الملف AAC (يمكن قصه بدون إعادة ترميز)؟ */
    fun isAacSource(context: Context, path: String, uri: String = ""): Boolean {
        val extractor = MediaExtractor()
        return try {
            setExtractorSource(context, extractor, path, uri)
            var aac = false
            for (i in 0 until extractor.trackCount) {
                val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    aac = mime == "audio/mp4a-latm"
                    break
                }
            }
            aac
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "AudioStudioTools: swallowed failure", e)
            false
        } finally {
            try { extractor.release() } catch (_: Exception) {}
        }
    }

    /**
     * يرسم موجة حقيقية: يقفز لعدد bars من المواضع داخل الملف ويفك ترميز مقطع صغير عند كل موضع
     * ويأخذ أعلى سعة، فيكون سريعاً حتى مع الملفات الطويلة.
     * القيم المرجعة سعة خام بين 0 و 1 من السعة الكاملة (dBFS) بلا
     * تطبيع لذروة الملف: التطبيع كان يرفع ملفًا خافتًا لكامل الارتفاع
     * فيخفي خفوته (AUD-27)، والتحويل لارتفاع بمقياس ديسيبل ثابت عند
     * المستهلك. null فشل صريح (لا مسار/لا مدة/تعذّر فك) لا يلتبس
     * بصمت أو خفوت حقيقيين أصفارهما صادقة.
     */
    fun computeWaveform(context: Context, path: String, uri: String, bars: Int): DoubleArray? {
        val out = DoubleArray(bars)
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        var decodedAny = false
        try {
            setExtractorSource(context, extractor, path, uri)
            var trackIdx = -1
            var fmt: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val f = extractor.getTrackFormat(i)
                val mime = f.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    trackIdx = i
                    fmt = f
                    break
                }
            }
            if (trackIdx < 0 || fmt == null) return null
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: return null
            val durUs = if (fmt.containsKey(MediaFormat.KEY_DURATION)) fmt.getLong(MediaFormat.KEY_DURATION) else 0L
            if (durUs <= 0L) return null

            extractor.selectTrack(trackIdx)
            val c = MediaCodec.createDecoderByType(mime)
            codec = c
            c.configure(fmt, null, null, 0)
            c.start()
            val info = MediaCodec.BufferInfo()

            for (b in 0 until bars) {
                val posUs = (durUs.toDouble() * b.toDouble() / bars.toDouble()).toLong()
                extractor.seekTo(posUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                c.flush()

                var peak = 0
                var outputsSeen = 0
                var inputDone = false
                var guard = 0
                // إطارا فكّ ترميز لكل عمود يكفيان لذروة صادقة؛
                // الثالث كان يطيل فتح المحرر بلا فرق بصري يذكر.
                while (outputsSeen < 2 && guard < 48) {
                    guard++
                    if (!inputDone) {
                        val inIdx = c.dequeueInputBuffer(2500)
                        if (inIdx >= 0) {
                            val buf = c.getInputBuffer(inIdx)
                            val size = if (buf != null) extractor.readSampleData(buf, 0) else -1
                            if (size < 0) {
                                c.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                inputDone = true
                            } else {
                                c.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                                extractor.advance()
                            }
                        }
                    }
                    val outIdx = c.dequeueOutputBuffer(info, 2500)
                    if (outIdx >= 0) {
                        val ob = c.getOutputBuffer(outIdx)
                        if (ob != null && info.size > 0) {
                            ob.position(info.offset)
                            ob.limit(info.offset + info.size)
                            val sb = ob.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                            while (sb.hasRemaining()) {
                                val v = abs(sb.get().toInt())
                                if (v > peak) peak = v
                            }
                            outputsSeen++
                        }
                        c.releaseOutputBuffer(outIdx, false)
                        if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break
                    }
                }
                out[b] = peak / 32768.0
                if (outputsSeen > 0) decodedAny = true
            }
        } catch (_: Exception) {
            // فشل قبل أي فكّ ترميز فشل صريح؛ وبعده نرجع ما تم حسابه.
            if (!decodedAny) return null
        } finally {
            try { codec?.stop() } catch (_: Exception) {}
            try { codec?.release() } catch (_: Exception) {}
            try { extractor.release() } catch (_: Exception) {}
        }

        // بلا أي عمود مفكوك لا موجة صادقة عندنا، ولو لم يرمِ استثناء.
        return if (decodedAny) out else null
    }

    private var active: Transformer? = null
    private var activeDone: ((Boolean, String?) -> Unit)? = null

    /**
     * رابط مصدر Media3 بنفس قاعدة setExtractorSource: المسار إن كان
     * مقروءًا، وإلا رابط المحتوى نفسه (يفتحه ContentResolver داخل
     * Media3)، وnull إن لم يوجد مصدر صالح أصلًا.
     */
    fun mediaItemUri(inputPath: String, inputUri: String): Uri? {
        val file = File(inputPath)
        return when {
            inputPath.isNotEmpty() && file.canRead() -> Uri.fromFile(file)
            inputUri.isNotEmpty() -> Uri.parse(inputUri)
            else -> null
        }
    }

    /**
     * يحوّل/يقص أي ملف صوتي (MP3, WAV, OGG, FLAC, ...) إلى M4A (AAC) بمكتبة Media3 الرسمية.
     * المصدر بمساره إن كان مقروءًا وإلا برابط محتواه (AUD-18: تجاهل الرابط
     * كان يفشل أي ملف محجوب المسار بالتخزين المقيّد). نطاق غير صالح
     * (endMs <= startMs) يفشل صراحة. يجب استدعاؤها من الـ main thread.
     */
    fun transcodeToM4a(
        context: Context,
        inputPath: String,
        inputUri: String,
        output: String,
        startMs: Long,
        endMs: Long,
        onDone: (Boolean, String?) -> Unit
    ) {
        // نطاق فاسد خطأ صريح، لا تحويل للملف كله بصمت.
        if (startMs < 0L || endMs <= startMs) {
            onDone(false, ThalabLocale.pick(context, "نطاق التحديد غير صالح", "Invalid selection range"))
            return
        }
        val sourceUri = mediaItemUri(inputPath, inputUri)
        if (sourceUri == null) {
            onDone(false, ThalabLocale.pick(context, "الملف غير موجود", "File not found"))
            return
        }
        try {
            active?.cancel()
        } catch (_: Exception) {
        }
        // إلغاء تصدير سابق لازم يرد على منتظره، لا يعلّقه للأبد.
        activeDone?.invoke(false, ThalabLocale.pick(context, "أُلغي بتصدير جديد", "Cancelled by a new export"))
        activeDone = null
        try {
            val itemBuilder = MediaItem.Builder().setUri(sourceUri)
            if (endMs > startMs) {
                val clip = ClippingConfiguration.Builder()
                    .setStartPositionMs(startMs)
                    .setEndPositionMs(endMs)
                    .build()
                itemBuilder.setClippingConfiguration(clip)
            }
            val edited = EditedMediaItem.Builder(itemBuilder.build())
                .setRemoveVideo(true)
                .build()
            val transformer = Transformer.Builder(context)
                .addListener(object : Transformer.Listener {
                    override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                        active = null
                        activeDone = null
                        onDone(true, null)
                    }

                    override fun onError(
                        composition: Composition,
                        exportResult: ExportResult,
                        exportException: ExportException
                    ) {
                        active = null
                        activeDone = null
                        onDone(false, exportException.message ?: ThalabLocale.pick(context, "فشل التحويل", "Conversion failed"))
                    }
                })
                .build()
            active = transformer
            activeDone = onDone
            transformer.start(edited, output)
        } catch (e: Exception) {
            active = null
            activeDone = null
            onDone(false, e.message ?: ThalabLocale.pick(context, "فشل التحويل", "Conversion failed"))
        }
    }
}
