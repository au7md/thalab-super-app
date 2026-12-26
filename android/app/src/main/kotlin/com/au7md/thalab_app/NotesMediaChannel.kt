package com.au7md.thalab_app

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.provider.MediaStore
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

/**
 * وسائط «دفتر الثعلب»: التقاط صورة بكاميرا النظام وإملاء صوتي،
 * بلا أي صلاحية جديدة.
 *
 * الكاميرا: ACTION_IMAGE_CAPTURE يكتب الصورة كاملة في ملف داخل
 * `cacheDir/notes_camera` عبر FileProvider بسلطة
 * `${applicationId}.notes_fileprovider` (تُبنى من packageName)،
 * فيعيد مسار الملف، أو null عند إلغاء المستخدم، أو خطأ عند الفشل.
 * لا صلاحية CAMERA: الكاميرا تطبيق نظام منفصل يكتب بإذن مؤقت على
 * الرابط وحده.
 *
 * الإملاء: SpeechRecognizer بلغة يمرّرها Dart (`locale` مثل
 * ar-EG / en-US)، فيعيد النص النهائي، أو null عند عدم سماع كلام/
 * عدم مطابقة، أو خطأ واضح عند عدم التوفر. صلاحية RECORD_AUDIO
 * موجودة أصلًا في المانيفست ويُفترض أن Dart طلبها قبل النداء عبر
 * `ensureRecordPermission` في قناة audio_studio؛ هنا تحقق فقط بلا طلب.
 */
object NotesMediaChannel {
    private const val CHANNEL = "com.au7md.thalab_app/notes_media"

    // أرقام الطلب المستعملة في التطبيق: 501–503 في MainActivity
    // و612 في Vault2Picker؛ 613 حرّ ولا يتعارض معها.
    private const val REQ_CAMERA = 613

    private var pendingCameraResult: MethodChannel.Result? = null
    private var pendingCameraFile: File? = null

    private var pendingSpeechResult: MethodChannel.Result? = null
    private var speechRecognizer: SpeechRecognizer? = null

    // رمز جلسة الإملاء الجارية: ردود مستمع جلسة منتهية (بعد destroy
    // مثلًا) تُتجاهل ولا تلمس نتيجة جلسة أحدث بدأت بعدها.
    private var activeSpeechSession: Any? = null

    fun register(engine: FlutterEngine, activity: Activity) {
        MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "camera" -> capturePhoto(activity, result)
                    "speech" -> startSpeech(activity, call, result)
                    else -> result.notImplemented()
                }
            }
    }

    // ------------------------------------------------------------------
    // الكاميرا
    // ------------------------------------------------------------------

    private fun capturePhoto(activity: Activity, result: MethodChannel.Result) {
        if (pendingCameraResult != null) {
            result.error(
                "busy",
                ThalabLocale.pick(activity, "الكاميرا مفتوحة بالفعل", "Camera is already open"),
                null
            )
            return
        }
        var file: File? = null
        try {
            val dir = File(activity.cacheDir, "notes_camera")
            if (!dir.exists() && !dir.mkdirs()) {
                throw IllegalStateException("notes_camera dir unavailable")
            }
            val photoFile = File(
                dir,
                "note_" + System.currentTimeMillis() + "_" +
                    UUID.randomUUID().toString() + ".jpg"
            )
            file = photoFile
            // ملف فارغ جاهز: بعض كاميرات النظام تكتب فوق الموجود فقط،
            // وحجمه بعد العودة هو دليل نجاح الالتقاط.
            if (!photoFile.createNewFile()) {
                throw IllegalStateException("notes_camera file unavailable")
            }
            val uri = FileProvider.getUriForFile(
                activity,
                activity.packageName + ".notes_fileprovider",
                photoFile
            )
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                addFlags(
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
                // ClipData يمرّر إذن الرابط لتطبيق الكاميرا على
                // أجهزة لا تكتفي بعلم المنح وحده.
                clipData = ClipData.newUri(activity.contentResolver, "notes_photo", uri)
            }
            pendingCameraResult = result
            pendingCameraFile = photoFile
            // بلا فحص resolveActivity: رؤية الحزم في أندرويد 11+
            // قد تخفي كاميرا موجودة فعلًا، والبدء نفسه ينجح؛
            // الغياب الحقيقي يظهر ActivityNotFoundException.
            activity.startActivityForResult(intent, REQ_CAMERA)
        } catch (e: ActivityNotFoundException) {
            pendingCameraResult = null
            pendingCameraFile = null
            try { file?.delete() } catch (_: Exception) {}
            result.error(
                "camera_unavailable",
                ThalabLocale.pick(activity, "لا تطبيق كاميرا على الجهاز", "No camera app on this device"),
                null
            )
        } catch (e: Exception) {
            pendingCameraResult = null
            pendingCameraFile = null
            try { file?.delete() } catch (_: Exception) {}
            result.error(
                "camera_failed",
                e.message ?: ThalabLocale.pick(activity, "تعذّر فتح الكاميرا", "Could not open the camera"),
                null
            )
        }
    }

    /** يُستدعى من onActivityResult في MainActivity. يُرجع true لو النتيجة له. */
    fun handleResult(
        activity: Activity,
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ): Boolean {
        if (requestCode != REQ_CAMERA) return false
        val res = pendingCameraResult ?: return true
        val file = pendingCameraFile
        pendingCameraResult = null
        pendingCameraFile = null
        if (resultCode != Activity.RESULT_OK) {
            // إلغاء المستخدم: لا صورة، والملف الفارغ لا يبقى في الكاش.
            try { file?.delete() } catch (_: Exception) {}
            res.success(null)
            return true
        }
        if (file == null || !file.exists() || file.length() == 0L) {
            // الكاميرا أعلنت نجاحًا بلا صورة مكتوبة: خطأ صريح
            // بدل مسار ملف فارغ يفشل لاحقًا في Dart بصمت.
            try { file?.delete() } catch (_: Exception) {}
            res.error(
                "camera_failed",
                ThalabLocale.pick(activity, "لم تصل صورة من الكاميرا", "The camera returned no photo"),
                null
            )
            return true
        }
        res.success(file.absolutePath)
        return true
    }

    // ------------------------------------------------------------------
    // الإملاء الصوتي
    // ------------------------------------------------------------------

    private fun startSpeech(
        activity: Activity,
        call: MethodCall,
        result: MethodChannel.Result
    ) {
        if (pendingSpeechResult != null) {
            result.error(
                "busy",
                ThalabLocale.pick(activity, "الإملاء يعمل بالفعل", "Dictation is already running"),
                null
            )
            return
        }
        val locale = speechLocale(call)
        if (!locale.matches(Regex("[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8})*"))) {
            result.error(
                "invalid_locale",
                ThalabLocale.pick(activity, "لغة إملاء غير صالحة", "Invalid dictation language"),
                locale
            )
            return
        }
        // تحقق فقط: الطلب نفسه مسؤولية Dart عبر ensureRecordPermission.
        if (ContextCompat.checkSelfPermission(
                activity, Manifest.permission.RECORD_AUDIO
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            result.error(
                "speech_permission_denied",
                ThalabLocale.pick(activity, "إذن الميكروفون غير ممنوح", "Microphone permission is not granted"),
                null
            )
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            result.error(
                "speech_unavailable",
                ThalabLocale.pick(activity, "التعرّف على الصوت غير متاح على الجهاز", "Speech recognition is not available on this device"),
                null
            )
            return
        }

        val session = Any()
        var recognizer: SpeechRecognizer? = null
        try {
            // SpeechRecognizer يُنشأ ويُستعمل على الخيط الرئيسي،
            // ومعالج MethodChannel يعمل عليه أصلًا.
            val created = SpeechRecognizer.createSpeechRecognizer(activity)
            recognizer = created
            created.setRecognitionListener(speechListener(activity, session))
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, locale)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
                putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, activity.packageName)
            }
            pendingSpeechResult = result
            speechRecognizer = created
            activeSpeechSession = session
            created.startListening(intent)
        } catch (e: Exception) {
            // فشل الإنشاء/البدء لا يترك مستمعًا ولا نتيجة معلّقة.
            if (activeSpeechSession === session) {
                activeSpeechSession = null
                pendingSpeechResult = null
                speechRecognizer = null
            }
            try { recognizer?.setRecognitionListener(null) } catch (_: Exception) {}
            try { recognizer?.destroy() } catch (_: Exception) {}
            result.error(
                "speech_failed",
                e.message ?: ThalabLocale.pick(activity, "تعذّر بدء الإملاء", "Could not start dictation"),
                null
            )
        }
    }

    /** `locale` من خريطة الوسائط (أو نص مباشر)، والافتراضي عربي مصر. */
    private fun speechLocale(call: MethodCall): String {
        val raw = when (val args = call.arguments) {
            is Map<*, *> -> args["locale"] as? String
            is String -> args
            else -> null
        }
        val cleaned = raw?.trim()?.replace('_', '-') ?: ""
        return cleaned.ifEmpty { "ar-EG" }
    }

    private fun speechListener(activity: Activity, session: Any): RecognitionListener =
        object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            // لا إنهاء هنا: النتيجة أو الخطأ يأتيان بعدها، والإنهاء
            // المبكر كان يقطع إملاءً لم تصل نتيجته بعد.
            override fun onEndOfSpeech() {}
            override fun onPartialResults(partialResults: Bundle?) {}
            override fun onEvent(eventType: Int, params: Bundle?) {}

            override fun onResults(results: Bundle?) {
                val text = results
                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?.firstOrNull { it.isNotBlank() }
                    ?.trim()
                // بلا نص معترف به: null كالإلغاء، لا خطأ.
                finishSpeech(session) { it.success(text) }
            }

            override fun onError(error: Int) {
                when (error) {
                    // صمت/لا مطابقة/إلغاء من جهة العميل: null لا خطأ،
                    // حتى لا تعرض الواجهة فشلًا لتصرّف عادي من المستخدم.
                    SpeechRecognizer.ERROR_NO_MATCH,
                    SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
                    SpeechRecognizer.ERROR_CLIENT ->
                        finishSpeech(session) { it.success(null) }
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
                        finishSpeech(session) {
                            it.error(
                                "speech_permission_denied",
                                ThalabLocale.pick(activity, "إذن الميكروفون غير ممنوح", "Microphone permission is not granted"),
                                error
                            )
                        }
                    SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED,
                    SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE ->
                        finishSpeech(session) {
                            it.error(
                                "speech_language_unavailable",
                                ThalabLocale.pick(activity, "لغة الإملاء غير متاحة على الجهاز", "The dictation language is not available on this device"),
                                error
                            )
                        }
                    SpeechRecognizer.ERROR_RECOGNIZER_BUSY,
                    SpeechRecognizer.ERROR_TOO_MANY_REQUESTS ->
                        finishSpeech(session) {
                            it.error(
                                "speech_busy",
                                ThalabLocale.pick(activity, "خدمة الإملاء مشغولة، حاول بعد لحظات", "The dictation service is busy, try again shortly"),
                                error
                            )
                        }
                    SpeechRecognizer.ERROR_NETWORK,
                    SpeechRecognizer.ERROR_NETWORK_TIMEOUT,
                    SpeechRecognizer.ERROR_SERVER,
                    SpeechRecognizer.ERROR_SERVER_DISCONNECTED ->
                        finishSpeech(session) {
                            it.error(
                                "speech_network",
                                ThalabLocale.pick(activity, "خدمة الإملاء تحتاج اتصالًا", "The dictation service needs a connection"),
                                error
                            )
                        }
                    SpeechRecognizer.ERROR_AUDIO ->
                        finishSpeech(session) {
                            it.error(
                                "speech_audio",
                                ThalabLocale.pick(activity, "تعذّر التقاط الصوت للإملاء", "Could not capture audio for dictation"),
                                error
                            )
                        }
                    else ->
                        finishSpeech(session) {
                            it.error(
                                "speech_failed",
                                ThalabLocale.pick(activity, "فشل الإملاء الصوتي", "Dictation failed"),
                                error
                            )
                        }
                }
            }
        }

    /**
     * إنهاء جلسة إملاء مرة واحدة: تصفير الحالة وفكّ المستمع وتدمير
     * المعرّف قبل تسليم النتيجة، حتى يقدر Dart بدء جلسة جديدة فورًا
     * وردود المستمع القديم لا تلمسها.
     */
    private fun finishSpeech(session: Any, deliver: (MethodChannel.Result) -> Unit) {
        if (activeSpeechSession !== session) return
        val res = pendingSpeechResult
        val recognizer = speechRecognizer
        activeSpeechSession = null
        pendingSpeechResult = null
        speechRecognizer = null
        try { recognizer?.setRecognitionListener(null) } catch (_: Exception) {}
        try { recognizer?.destroy() } catch (_: Exception) {}
        if (res != null) deliver(res)
    }

    /**
     * يُستدعى من onDestroy في MainActivity: لا مستمع يعيش بعد النشاط،
     * والنتائج المعلّقة تُحسم بـnull (كالإلغاء) بدل تعليق Dart.
     */
    fun dispose() {
        val session = activeSpeechSession
        if (session != null) {
            finishSpeech(session) { res ->
                try { res.success(null) } catch (_: Exception) {}
            }
        }
        val camRes = pendingCameraResult
        val camFile = pendingCameraFile
        pendingCameraResult = null
        pendingCameraFile = null
        if (camFile != null && camFile.length() == 0L) {
            try { camFile.delete() } catch (_: Exception) {}
        }
        try { camRes?.success(null) } catch (_: Exception) {}
    }
}
