package com.au7md.thalab_app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.GeomagneticField
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.AudioRecordingConfiguration
import android.media.SoundPool
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadata
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.PersistableBundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.MediaStore
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.util.ArrayList
import java.util.HashMap

class MainActivity : FlutterFragmentActivity() {
    private var mediaRecorder: MediaRecorder? = null
    private var currentRecordPath: String? = null
    private var currentRecordTitle: String? = null
    private var isRecPaused: Boolean = false
    // زمن التسجيل الفعلي لعدّاد الإشعار: متراكم قبل الإيقاف المؤقت
    // وبداية المقطع الجاري، حتى لا يحسب الإشعار زمن الإيقاف.
    private var recAccumulatedMs: Long = 0L
    private var recSegmentStartElapsed: Long = 0L

    // AUD-05: مكالمة/تطبيق آخر يكتم الميكروفون أثناء التسجيل:
    // النظام يعلمنا بتغيّر إعدادات التسجيل (بلا إذن جديد)،
    // فنوقف مؤقتًا بدل تسجيل صمت حتى النهاية، والاستئناف يدوي
    // من الإشعار/الشاشة بعد انتهاء المكالمة.
    private var recCallbackRegistered = false
    private val recConfigCallback = object : AudioManager.AudioRecordingCallback() {
        override fun onRecordingConfigChanged(
            configs: MutableList<AudioRecordingConfiguration>?
        ) {
            if (mediaRecorder == null || isRecPaused) return
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val inCall = audio.mode == AudioManager.MODE_IN_CALL ||
                audio.mode == AudioManager.MODE_IN_COMMUNICATION
            val silenced = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                configs?.any { it.isClientSilenced } == true
            if (!inCall && !silenced) return
            runOnUiThread {
                if (mediaRecorder != null && !isRecPaused &&
                    pauseRecordingInternal()
                ) {
                    studioChannel?.invokeMethod(
                        "onRecNotificationAction", "paused"
                    )
                }
            }
        }
    }

    private fun registerRecConfigCallback() {
        if (recCallbackRegistered ||
            Build.VERSION.SDK_INT < Build.VERSION_CODES.N
        ) return
        try {
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            audio.registerAudioRecordingCallback(
                recConfigCallback, Handler(Looper.getMainLooper())
            )
            recCallbackRegistered = true
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "rec callback register failed", e)
        }
    }

    private fun unregisterRecConfigCallback() {
        if (!recCallbackRegistered) return
        recCallbackRegistered = false
        try {
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            audio.unregisterAudioRecordingCallback(recConfigCallback)
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "rec callback unregister failed", e)
        }
    }

    /**
     * AUD-05: خطأ مسجل أو بلوغ سقف الحجم (مساحة توشك على
     * النفاد): ننهي التسجيل الآن ونصدّر الجزئي المحفوظ ونعلم
     * Dart بنفس حدث «stopped:<path>» الذي تعرفه الشاشة، بدل
     * الاستمرار الأعمى حتى يضيع الكل. حارس الهوية يمنع مستمع
     * مسجل قديم من إنهاء تسجيل أحدث.
     */
    private fun finalizeRecordingAfterFailure(source: MediaRecorder) {
        runOnUiThread {
            if (mediaRecorder !== source) return@runOnUiThread
            val saved = stopAndExportRecordingInternal()
            studioChannel?.invokeMethod(
                "onRecNotificationAction", "stopped:$saved"
            )
        }
    }
    private var studioChannel: MethodChannel? = null

    // حمولة فتح من إشعار الأذان الأصلي/ودجت المواقيت («prayer»):
    // الباردة تُسلَّم مرة واحدة عند طلب Dart، والحية تُدفع فورًا.
    private var openPayloadChannel: MethodChannel? = null
    private var pendingOpenPayload: String? = null

    // يصبح true عندما يطلب Dart الحمولة الابتدائية (بعد تسجيل
    // معالجه مباشرة): قبلها تُحفظ الحمولة ولا تُدفع لقناة بلا مستمع.
    private var openPayloadDartReady = false
    // سبحة: SoundPool لنقرة مولّدة داخل المشروع، يُحمَّل مرة واحدة.
    private var tasbihSoundPool: SoundPool? = null
    private var tasbihClickId: Int = 0
    private var tasbihClickReady: Boolean = false
    private var mediaSession: MediaSession? = null
    private var mediaArtPath: String? = null
    private var mediaArtBitmap: Bitmap? = null
    private var mediaArtLoadingKey: String? = null
    private var assetArtPath: String? = null
    private var assetArtBitmap: Bitmap? = null
    // أحدث وسائط معروضة: إعادة عرض الإشعار بعد فك الغلاف في
    // الخلفية تتم بها لا بالملتقطة وقت بدء الفك.
    private var lastMediaArgs: Array<Any>? = null

    // نتائج الأذونات المعلّقة: الـ Dart ينتظر ردّ المستخدم على نافذة الإذن
    private var pendingRecPermResult: MethodChannel.Result? = null
    private var pendingAudioPermResult: MethodChannel.Result? = null
    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingDeletedIds: ArrayList<String> = ArrayList()
    // (المعرّف، Uri، المسار) — المسار يرافق صاحبه لتنظيف ما بعد
    // الموافقة فقط، لا لحذف خام قبلها.
    private var pendingDeleteQueue: ArrayList<Triple<String, Uri, String>> =
        ArrayList()
    private var pendingDeleteBatch: ArrayList<Pair<String, String>> =
        ArrayList()

    companion object {
        private const val REQ_REC_PERMS = 501
        private const val REQ_AUDIO_PERMS = 502
        private const val REQ_DELETE_AUDIOS = 503
    }

    private fun hasMicPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun audioReadPermission(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) Manifest.permission.READ_MEDIA_AUDIO
        else Manifest.permission.READ_EXTERNAL_STORAGE

    private fun hasAudioReadPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, audioReadPermission()) == PackageManager.PERMISSION_GRANTED

    private val actionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            runOnUiThread {
                when (intent?.action) {
                    "THALAB_REC_PAUSE_RESUME" -> {
                        // AUD-23: بلا مسجل (أو فشل pause/resume) ترجع
                        // الداخلية false فلا حدث نجاح شبحي يُبث؛ كان
                        // يُبث resumed بلا مسجل فيستأنف عدّاد Dart وحده.
                        val ok = if (isRecPaused) resumeRecordingInternal()
                            else pauseRecordingInternal()
                        if (ok) {
                            studioChannel?.invokeMethod(
                                "onRecNotificationAction",
                                if (isRecPaused) "paused" else "resumed"
                            )
                        }
                    }
                    "THALAB_REC_STOP_SAVE" -> {
                        val saved = stopAndExportRecordingInternal()
                        studioChannel?.invokeMethod("onRecNotificationAction", "stopped:$saved")
                    }
                    "THALAB_REC_CANCEL" -> {
                        cancelRecordingInternal()
                        studioChannel?.invokeMethod("onRecNotificationAction", "cancelled")
                    }
                    "THALAB_MEDIA_PREV" -> studioChannel?.invokeMethod("onMediaAction", "prev")
                    "THALAB_MEDIA_PLAY_PAUSE" -> studioChannel?.invokeMethod("onMediaAction", "play_pause")
                    "THALAB_MEDIA_NEXT" -> studioChannel?.invokeMethod("onMediaAction", "next")
                    "THALAB_MEDIA_REWIND" -> studioChannel?.invokeMethod("onMediaAction", "rewind")
                    "THALAB_MEDIA_FAST_FORWARD" -> studioChannel?.invokeMethod("onMediaAction", "fastForward")
                    // مسح المستخدم إشعار الوسائط (deleteIntent): فعل
                    // stop الموجود يصل مالك الجلسة وحده فينهيها
                    // ويحرر الملكية بدل جلسة نشطة بلا إشعار (AUD-09).
                    "THALAB_MEDIA_DISMISSED" -> studioChannel?.invokeMethod("onMediaAction", "stop")
                }
            }
        }
    }

    /// نقرة السبحة: SoundPool يُبنى ويُحمَّل عند أول طلب، وأول
    /// نقرة تُعزف عند اكتمال التحميل فلا تضيع، ثم كل نقرة فورية
    /// وقابلة لإعادة الإطلاق السريع.
    private fun playTasbihClick() {
        var pool = tasbihSoundPool
        if (pool == null) {
            pool = SoundPool.Builder()
                .setMaxStreams(4)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                .build()
            tasbihSoundPool = pool
            pool.setOnLoadCompleteListener { sp, sampleId, status ->
                if (status == 0 && sampleId == tasbihClickId) {
                    tasbihClickReady = true
                    sp.play(sampleId, 1f, 1f, 1, 0, 1f)
                }
            }
            assets.openFd("flutter_assets/assets/audio/tasbih_click.wav").use { afd ->
                tasbihClickId = pool.load(afd, 1)
            }
            return
        }
        if (tasbihClickReady && tasbihClickId != 0) {
            pool.play(tasbihClickId, 1f, 1f, 1, 0, 1f)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // أزرار صوت الجهاز تتحكم في وسائط التطبيق حتى والفيديو موقوف.
        volumeControlStream = AudioManager.STREAM_MUSIC
        createNotificationChannels()
        initMediaSession()
        AdhanChannel.register(flutterEngine, this)
        AlarmChannel.register(flutterEngine, this)
        VideoEditChannel.register(flutterEngine, this)
        MediaToolsChannel.register(flutterEngine, this)
        Vault2Picker.register(flutterEngine, this)
        VaultKeystoreChannel.register(flutterEngine, this)
        ThalabWidgetChannel.register(flutterEngine, applicationContext)
        val openPayload = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.au7md.thalab_app/open_payload"
        )
        openPayloadChannel = openPayload
        openPayload.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialPayload" -> {
                    openPayloadDartReady = true
                    val payload = pendingOpenPayload
                    pendingOpenPayload = null
                    result.success(payload)
                }
                // Dart أغلق شاشة الأذان: إطفاء وضع فوق القفل حتى
                // لا يبقى التطبيق كله ظاهرًا فوق القفل بعدها.
                // يصل أيضًا عند مغادرة الشاشة لوجهة داخل التطبيق
                // (أذكار بعد الصلاة): دخول مقصود، فلا يبقى علم
                // «الأذان قدّم المهمة» ليُرجع إغلاقًا لاحقًا.
                "clearAdhanLock" -> {
                    AdhanScreenVisibility.adhanBroughtTaskForward = false
                    AdhanScreenVisibility.adhanColdStart = false
                    runOnUiThread { setAdhanLockScreen(false) }
                    result.success(true)
                }
                // إغلاق X/رجوع من شاشة الأذان: إطفاء فوق القفل
                // أولًا، وإن كان الأذان هو من قدّم المهمة (رئيسية/
                // تطبيق آخر/قفل) ترجع المهمة لما قبلها بلا كشف
                // واجهة التطبيق: البارد ينهي نشاطه الذي أُنشئ
                // للأذان وحده، والدافئ يُنقل للخلفية حفاظًا على
                // حالة التطبيق. داخل الثعلب أصلًا: لا نقل، وDart
                // يرجع لشاشته. الصوت والإشعار لا يُمسان هنا؛
                // إيقافهما زر الإيقاف/الإشعار كما كان.
                // يعيد true إن رجعت المهمة للخلفية/انتهت.
                "closeAdhanScreen" -> {
                    val broughtForward =
                        AdhanScreenVisibility.adhanBroughtTaskForward
                    val coldStart = AdhanScreenVisibility.adhanColdStart
                    AdhanScreenVisibility.adhanBroughtTaskForward = false
                    AdhanScreenVisibility.adhanColdStart = false
                    runOnUiThread { setAdhanLockScreen(false) }
                    val returned = when {
                        !broughtForward -> false
                        coldStart -> {
                            finish()
                            true
                        }
                        else -> moveTaskToBack(true)
                    }
                    result.success(returned)
                }
                else -> result.notImplemented()
            }
        }
        // نية البدء البارد إن حملت حمولة فتح (أذان/ودجت).
        captureOpenPayload(intent, coldStart = true)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/screen_secure")
            .setMethodCallHandler { call, result ->
                if (call.method == "set") {
                    val on = call.arguments as? Boolean ?: false
                    runOnUiThread {
                        if (on) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        // المساحة الحرة على تخزين التطبيق (R-05): بوابة ما
        // قبل تنزيل المصحف، من مجلد التطبيق نفسه بلا إذن.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "freeBytes") {
                    try {
                        result.success(StatFs(filesDir.path).availableBytes)
                    } catch (e: Exception) {
                        result.error("statfs_failed", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        // نسخ سر للحافظة بعلم EXTRA_IS_SENSITIVE (أندرويد
        // 13+): معاينة حافظة النظام لا تعرض السر. قبل 13
        // نسخ عادي، والمسح المؤقّت في Dart حمايته.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/sensitive_clipboard")
            .setMethodCallHandler { call, result ->
                if (call.method == "copy") {
                    try {
                        val text = call.argument<String>("text") ?: ""
                        val clip = ClipData.newPlainText("", text)
                        if (Build.VERSION.SDK_INT >= 33) {
                            clip.description.extras = PersistableBundle().apply {
                                putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
                            }
                        }
                        val clipboard =
                            getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        clipboard.setPrimaryClip(clip)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("clipboard_failed", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        // إبقاء الشاشة مستيقظة لشاشة القبلة فقط (FLAG_KEEP_SCREEN_ON):
        // علم نافذة بلا إذن WAKE_LOCK، ويُطفأ من Dart عند مغادرة
        // الشاشة/الخلفية، وهنا أيضًا عند تدمير النشاط احتياطًا.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/screen_awake")
            .setMethodCallHandler { call, result ->
                if (call.method == "set") {
                    val on = call.arguments as? Boolean ?: false
                    runOnUiThread {
                        if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        // الانحراف المغناطيسي لشاشة القبلة (R-12): البوصلة تقرأ
        // الشمال المغناطيسي والقبلة محسوبة من الحقيقي، والفرق في
        // مصر نحو ٤٫٥° شرقًا. GeomagneticField نموذج نظام من
        // الإحداثيات والوقت فقط: بلا حساس وبلا إذن وبلا مكتبة.
        // الارتفاع صفر: أثره على الانحراف مهمل عند ارتفاعات السكن.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/geomagnetic")
            .setMethodCallHandler { call, result ->
                if (call.method == "declination") {
                    val lat = call.argument<Double>("lat")
                    val lng = call.argument<Double>("lng")
                    if (lat == null || lng == null ||
                        lat.isNaN() || lng.isNaN() ||
                        lat < -90.0 || lat > 90.0 ||
                        lng < -180.0 || lng > 180.0
                    ) {
                        result.error(
                            "bad_coordinates",
                            "lat/lng out of range",
                            null
                        )
                    } else {
                        val field = GeomagneticField(
                            lat.toFloat(),
                            lng.toFloat(),
                            0f,
                            System.currentTimeMillis()
                        )
                        result.success(field.declination.toDouble())
                    }
                } else {
                    result.notImplemented()
                }
            }

        val filter = IntentFilter().apply {
            addAction("THALAB_REC_PAUSE_RESUME")
            addAction("THALAB_REC_STOP_SAVE")
            addAction("THALAB_REC_CANCEL")
            addAction("THALAB_MEDIA_PREV")
            addAction("THALAB_MEDIA_PLAY_PAUSE")
            addAction("THALAB_MEDIA_NEXT")
            addAction("THALAB_MEDIA_REWIND")
            addAction("THALAB_MEDIA_FAST_FORWARD")
            addAction("THALAB_MEDIA_DISMISSED")
        }
        // NOT_EXPORTED على كل الإصدارات (ContextCompat يغطي ما قبل API 33):
        // بدونها أي تطبيق يقدر يبعت THALAB_REC_CANCEL ويلغي التسجيل.
        ContextCompat.registerReceiver(
            this, actionReceiver, filter, ContextCompat.RECEIVER_NOT_EXPORTED
        )

        // صوت وسائط الجهاز الفعلي بفهرسه: getState/setIndex يُرجعان
        // الفهرس/الأقصى الحقيقيين بعد التطبيق، flags=0 بلا مؤشر نظام
        // (المؤشر داخل العارض)، وتقريب لا اقتطاع في المسار النسبي.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/system_volume")
            .setMethodCallHandler { call, result ->
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                fun state(): Map<String, Int> = mapOf(
                    "index" to audioManager.getStreamVolume(AudioManager.STREAM_MUSIC),
                    "maxIndex" to maxVol
                )
                try {
                    when (call.method) {
                        "getState" -> result.success(state())
                        "setIndex" -> {
                            val target = (call.argument<Int>("index") ?: 0)
                                .coerceIn(0, maxVol)
                            audioManager.setStreamVolume(
                                AudioManager.STREAM_MUSIC, target, 0
                            )
                            result.success(state())
                        }
                        "getVolume" -> {
                            val cur = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                            result.success(
                                if (maxVol > 0) cur.toDouble() / maxVol.toDouble() else 0.5
                            )
                        }
                        "setVolume" -> {
                            val vol = (call.argument<Double>("volume") ?: 0.5)
                                .coerceIn(0.0, 1.0)
                            val target = kotlin.math.round(vol * maxVol).toInt()
                                .coerceIn(0, maxVol)
                            audioManager.setStreamVolume(
                                AudioManager.STREAM_MUSIC, target, 0
                            )
                            result.success(state())
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: SecurityException) {
                    result.error("volume_denied", e.message, null)
                }
            }

        // سبحة حقيقية: اهتزاز Vibrator بمدة (VIBRATE في المانيفست)
        // ونقرة SoundPool من أصل مولّد داخل المشروع على مجرى
        // الوسائط، فلا يكتمهما إعداد أصوات/اهتزاز اللمس في النظام.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/tasbih_feedback")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "vibrate" -> {
                            val ms = (call.argument<Int>("ms") ?: 45)
                                .coerceIn(10, 400).toLong()
                            val vibrator: Vibrator? =
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                    (getSystemService(Context.VIBRATOR_MANAGER_SERVICE)
                                        as? VibratorManager)?.defaultVibrator
                                } else {
                                    @Suppress("DEPRECATION")
                                    getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                                }
                            if (vibrator?.hasVibrator() == true) {
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    vibrator.vibrate(
                                        VibrationEffect.createOneShot(
                                            ms, VibrationEffect.DEFAULT_AMPLITUDE
                                        )
                                    )
                                } else {
                                    @Suppress("DEPRECATION")
                                    vibrator.vibrate(ms)
                                }
                            }
                            result.success(null)
                        }
                        "click" -> {
                            playTasbihClick()
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("tasbih_feedback_failed", e.message, null)
                }
            }

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/audio_studio")
        studioChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateMediaNotification" -> {
                    val title = call.argument<String>("title") ?: ThalabLocale.pick(this, "ملف صوتي", "Audio file")
                    val subtitle = call.argument<String>("subtitle") ?: ThalabLocale.pick(this, "الثعلب", "Thalab")
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val durationMs = (call.argument<Int>("durationMs") ?: 0).toLong()
                    val positionMs = (call.argument<Int>("positionMs") ?: 0).toLong()
                    val artist = call.argument<String>("artist") ?: subtitle
                    val album = call.argument<String>("album") ?: ""
                    val path = call.argument<String>("path") ?: ""
                    val uri = call.argument<String>("uri") ?: ""
                    val speed = (call.argument<Double>("speed") ?: 1.0).toFloat()
                    // صورة مدمجة في الأصول (صورة القارئ في التلاوات):
                    // بديل الغلاف المضمّن حين لا ملف صوت محلي.
                    val artAsset = call.argument<String>("artAsset") ?: ""
                    showMediaNotification(title, subtitle, artist, album, path, uri, isPlaying, durationMs, positionMs, speed, artAsset)
                    result.success(true)
                }
                "hideMediaNotification" -> {
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(9092)
                    mediaSession?.isActive = false
                    AudioForegroundService.stop(this, AudioForegroundService.MODE_PLAY)
                    result.success(true)
                }
                "openExternalUrl" -> {
                    // قائمة سماح مغلقة على الناحية الأصلية كمان (دفاع
                    // ثانٍ بعد بوابة Dart): أي رابط غير الأربعة المعلنة
                    // حرفيًا بيترفض هنا ومش بيوصل لـACTION_VIEW أبدًا.
                    val url = call.argument<String>("url")
                        ?.takeIf { ExternalLinkPolicy.isAllowed(it) }
                    if (url == null) {
                        result.success(false)
                    } else try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                        result.success(false)
                    }
                }
                "openUserConfirmedUrl" -> {
                    // رابط أكّده المستخدم صراحةً بعد تصنيف Dart:
                    // مخططات آمنة فقط على الناحية الأصلية كمان.
                    val url = call.argument<String>("url")
                        ?.takeIf { ExternalLinkPolicy.isUserConfirmedAllowed(it) }
                    if (url == null) {
                        result.success(false)
                    } else try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                        result.success(false)
                    }
                }
                "ensureRecordPermission" -> {
                    if (hasMicPermission()) {
                        result.success(true)
                    } else {
                        pendingRecPermResult?.success(false)
                        pendingRecPermResult = result
                        val perms = mutableListOf(Manifest.permission.RECORD_AUDIO)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            perms.add(Manifest.permission.POST_NOTIFICATIONS)
                        }
                        ActivityCompat.requestPermissions(this, perms.toTypedArray(), REQ_REC_PERMS)
                    }
                }
                "hasAudioPermission" -> result.success(hasAudioReadPermission())
                "requestAudioPermission" -> {
                    if (hasAudioReadPermission()) {
                        result.success(true)
                    } else {
                        pendingAudioPermResult?.success(false)
                        pendingAudioPermResult = result
                        ActivityCompat.requestPermissions(this, arrayOf(audioReadPermission()), REQ_AUDIO_PERMS)
                    }
                }
                "getDeviceAudios" -> {
                    val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        Manifest.permission.READ_MEDIA_AUDIO
                    } else {
                        Manifest.permission.READ_EXTERNAL_STORAGE
                    }
                    if (ContextCompat.checkSelfPermission(this, perm) != PackageManager.PERMISSION_GRANTED) {
                        result.success(ArrayList<Any>())
                        return@setMethodCallHandler
                    }
                    // مسح MediaStore خارج الخيط الرئيسي: كان يجمّد
                    // الواجهة ويؤخر ردود المشغّل عند أول دخول.
                    Thread {
                    // أي استثناء هنا كان يترك Dart بلا رد للأبد.
                    try {
                    val list = ArrayList<HashMap<String, Any>>()
                    val projection = mutableListOf(
                        MediaStore.Audio.Media._ID,
                        MediaStore.Audio.Media.TITLE,
                        MediaStore.Audio.Media.ARTIST,
                        MediaStore.Audio.Media.ALBUM,
                        MediaStore.Audio.Media.DATA,
                        MediaStore.Audio.Media.DISPLAY_NAME,
                        MediaStore.Audio.Media.DURATION,
                        MediaStore.Audio.Media.DATE_ADDED,
                        MediaStore.Audio.Media.SIZE
                    )
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        projection.add(MediaStore.Audio.Media.RELATIVE_PATH)
                    }
                    val cursor = contentResolver.query(
                        MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                        projection.toTypedArray(),
                        "${MediaStore.Audio.Media.IS_MUSIC} != 0 OR ${MediaStore.Audio.Media.DURATION} > 1000",
                        null,
                        "${MediaStore.Audio.Media.DATE_ADDED} DESC"
                    )
                    cursor?.use { c ->
                        val idCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                        val titleCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                        val artistCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                        val albumCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                        val sizeCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                        val dataCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
                        val nameCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                        val relCol = c.getColumnIndex(MediaStore.Audio.Media.RELATIVE_PATH)
                        val durCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                        val dateCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
                        while (c.moveToNext()) {
                            // لا نرشّح بـFile.exists على المسار الخام:
                            // في التخزين المقيّد قد يكون المسار غير
                            // قابل للفتح/الفحص مباشرة بينما رابط
                            // المحتوى يعمل بإذن القراءة، فكان المقطع
                            // يختفي أو يظهر ويفشل تشغيله بالمسار.
                            val path = c.getString(dataCol) ?: ""
                            val fileObj = if (path.isEmpty()) null else File(path)
                            val displayName = c.getString(nameCol) ?: ""
                            val title = c.getString(titleCol)
                                ?: displayName.substringBeforeLast('.').ifEmpty {
                                    fileObj?.nameWithoutExtension ?: ""
                                }
                            if (title.isEmpty()) continue
                            val artist = c.getString(artistCol) ?: ""
                            val album = c.getString(albumCol) ?: ""
                            val durMs = c.getLong(durCol)
                            val relFolder = if (relCol >= 0) {
                                c.getString(relCol)?.trim('/')?.substringAfterLast('/')
                            } else null
                            val folderName = relFolder?.ifEmpty { null }
                                ?: fileObj?.parentFile?.name
                                ?: ThalabLocale.pick(this, "ملفات صوتية", "Audio files")
                            val item = HashMap<String, Any>()
                            val mediaId = c.getLong(idCol)
                            item["id"] = mediaId.toString()
                            item["uri"] = Uri.withAppendedPath(
                                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                                mediaId.toString()
                            ).toString()
                            item["title"] = title
                            // "<unknown>" تعني بلا وسم: نرسلها فارغة بصدق، والواجهة تقرر البديل.
                            item["artist"] = if (artist == "<unknown>") "" else artist
                            item["album"] = if (album == "<unknown>") "" else album
                            item["size"] = c.getLong(sizeCol)
                            item["folder"] = folderName
                            item["path"] = path
                            item["durationSec"] = (durMs / 1000L).toInt()
                            item["dateAdded"] = c.getLong(dateCol)
                            list.add(item)
                        }
                    }
                    runOnUiThread { result.success(list) }
                    } catch (e: Exception) {
                        android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                        runOnUiThread { result.success(ArrayList<Any>()) }
                    }
                    }.start()
                }
                "startRecord" -> {
                    val path = call.argument<String>("path") ?: ""
                    val title = call.argument<String>("title") ?: ThalabLocale.pick(this, "تسجيل الثعلب", "Thalab recording")
                    if (mediaRecorder != null || path.isEmpty()) {
                        result.success(false)
                    } else {
                        var recorder: MediaRecorder? = null
                        try {
                        // AUD-05: مساحة القرص قبل البدء: بلا مساحة
                        // كافية نرفض برسالة صريحة بدل بدء يموت
                        // صامتًا، وسقف حجم الملف يترك هامشًا حتى
                        // يصلنا إشعار الامتلاء قبل نفاد القرص
                        // فعلًا فنحفظ الجزئي.
                        val parentDir = File(path).parentFile
                        val availableBytes = try {
                            if (parentDir != null) {
                                StatFs(parentDir.absolutePath).availableBytes
                            } else Long.MAX_VALUE
                        } catch (e: Exception) {
                            android.util.Log.w(
                                "Thalab", "rec space check failed", e
                            )
                            Long.MAX_VALUE
                        }
                        val reserveBytes = 1024L * 1024L
                        if (availableBytes < reserveBytes + 512L * 1024L) {
                            result.error(
                                "REC_NO_SPACE",
                                ThalabLocale.pick(
                                    this,
                                    "لا توجد مساحة كافية للتسجيل",
                                    "Not enough storage to record"
                                ),
                                null
                            )
                            return@setMethodCallHandler
                        }
                        recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            MediaRecorder(this)
                        } else {
                            @Suppress("DEPRECATION")
                            MediaRecorder()
                        }
                        recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
                        recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                        recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                        recorder.setAudioEncodingBitRate(
                            (call.argument<Int>("bitrate") ?: 128000)
                                .coerceIn(16000, 320000)
                        )
                        recorder.setAudioSamplingRate(
                            (call.argument<Int>("sampleRate") ?: 44100)
                                .coerceIn(8000, 48000)
                        )
                        recorder.setOutputFile(path)
                        // AUD-05: سقف حجم بهامش أمان ومستمعا خطأ/
                        // معلومات: بلوغ السقف أو خطأ المسجل ينهي
                        // ويحفظ الجزئي بدل فقدان الكل صامتًا.
                        try {
                            recorder.setMaxFileSize(
                                (availableBytes - reserveBytes)
                                    .coerceAtMost(2_147_483_647L)
                            )
                        } catch (e: Exception) {
                            android.util.Log.w(
                                "Thalab", "rec max file size failed", e
                            )
                        }
                        recorder.setOnErrorListener { mr, _, _ ->
                            finalizeRecordingAfterFailure(mr)
                        }
                        recorder.setOnInfoListener { mr, what, _ ->
                            if (what ==
                                MediaRecorder
                                    .MEDIA_RECORDER_INFO_MAX_FILESIZE_REACHED
                            ) {
                                finalizeRecordingAfterFailure(mr)
                            }
                        }
                        recorder.prepare()
                        recorder.start()
                        mediaRecorder = recorder
                        currentRecordPath = path
                        currentRecordTitle = title
                        isRecPaused = false
                        recAccumulatedMs = 0L
                        recSegmentStartElapsed = SystemClock.elapsedRealtime()
                        showRecordingNotification(title, false)
                        registerRecConfigCallback()
                        // خدمة أمامية بنوع الميكروفون: التسجيل يكمل وإحنا في الخلفية أو الشاشة مقفولة
                        AudioForegroundService.start(this, AudioForegroundService.MODE_REC)
                        result.success(true)
                        } catch (e: Exception) {
                            // فشل prepare/start لا يترك مسجلًا حيًا.
                            try { recorder?.release() } catch (_: Exception) {}
                            result.error("REC_ERR", e.message, null)
                        }
                    }
                }
                "getRecordState" -> {
                    // AUD-06: الحقيقة الأصلية لحالة المسجل حتى
                    // تزامن Dart عند فتح الشاشة/عودة التطبيق بدل
                    // حالة محبوسة في شاشة قديمة.
                    val elapsedMs = if (mediaRecorder == null) 0L
                        else recAccumulatedMs + if (isRecPaused) 0L
                        else (SystemClock.elapsedRealtime() -
                            recSegmentStartElapsed).coerceAtLeast(0L)
                    result.success(
                        hashMapOf<String, Any>(
                            "recording" to (mediaRecorder != null),
                            "paused" to isRecPaused,
                            "elapsedMs" to elapsedMs,
                            "title" to (currentRecordTitle ?: "")
                        )
                    )
                }
                "getAmplitude" -> {
                    // سعة خام 0..32767 (ذروة ما منذ آخر قراءة):
                    // التحويل لمستوى موجة بالديسيبل في Dart حيث
                    // يُختبَر. القسمة الخطية القديمة أظهرت الكلام
                    // العادي نقاطًا جامدة عند الأرضية.
                    try {
                        val amp = if (isRecPaused) 0
                            else mediaRecorder?.maxAmplitude ?: 0
                        result.success(amp.coerceIn(0, 32767))
                    } catch (e: Exception) {
                        android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                        result.success(0)
                    }
                }
                "getAudioDurationMs" -> {
                    val path = call.argument<String>("path") ?: ""
                    val uri = call.argument<String>("uri") ?: ""
                    Thread {
                        val ms = AudioStudioTools.durationMs(this, path, uri)
                        runOnUiThread { result.success(ms) }
                    }.start()
                }
                "pauseRecord" -> result.success(pauseRecordingInternal())
                "resumeRecord" -> result.success(resumeRecordingInternal())
                "stopRecord" -> {
                    val saved = stopAndExportRecordingInternal()
                    result.success(saved)
                }
                // إيقاف التسجيل وإعادة مساره المحلي
                // كما هو، بلا تصدير لمجلد الموسيقى وبلا حذف الملف؛
                // "" لو لا تسجيل جارٍ أو الملف غير صالح.
                "stopRecordLocal" -> {
                    result.success(stopRecordLocalInternal())
                }
                "cancelRecord" -> {
                    cancelRecordingInternal()
                    result.success(true)
                }
                "exportToMusicFolder" -> {
                    val srcPath = call.argument<String>("srcPath") ?: ""
                    val title = call.argument<String>("title") ?: "Thalab_Audio"
                    val subFolder = call.argument<String>("subFolder") ?: "Thalab Recordings"
                    // نسخ الملف قد يطول مع التسجيلات الكبيرة: خيط
                    // خلفي حتى لا تتجمد واجهة المحرر أثناء الحفظ.
                    Thread {
                        val exportedPath = try {
                            saveAudioToPublicMusic(srcPath, title, subFolder)
                        } catch (e: Exception) {
                            android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                            ""
                        }
                        runOnUiThread { result.success(exportedPath) }
                    }.start()
                }
                "processAudioEdit" -> {
                    val srcPath = call.argument<String>("srcPath") ?: ""
                    val srcUri = call.argument<String>("srcUri") ?: ""
                    val dstPath = call.argument<String>("dstPath") ?: ""
                    val mode = call.argument<String>("mode") ?: "keep"
                    val startMs = (call.argument<Int>("startMs") ?: 0).toLong()
                    val endMs = (call.argument<Int>("endMs") ?: 0).toLong()
                    when {
                        !File(srcPath).exists() && srcUri.isEmpty() ->
                            result.error("EDIT_ERR", ThalabLocale.pick(this, "الملف غير موجود", "File not found"), null)
                        // وضع مجهول أو نطاق فاسد خطأ صريح: قبل كده كان
                        // أي وضع غير keep يتحول لحذف، ونطاق فاسد في
                        // التحويل ينسخ الملف كله بصمت.
                        mode != "keep" && mode != "cut" ->
                            result.error("EDIT_ERR", ThalabLocale.pick(this, "وضع تحرير غير معروف", "Unknown edit mode"), null)
                        dstPath.isEmpty() || startMs < 0L || endMs <= startMs ->
                            result.error("EDIT_ERR", ThalabLocale.pick(this, "نطاق التحديد غير صالح", "Invalid selection range"), null)
                        AudioStudioTools.isAacSource(this, srcPath, srcUri) -> {
                            // نسخ مضغوط سريع لكنه قد يطول مع الملفات الكبيرة:
                            // خيط خلفي حتى لا تتجمد الواجهة.
                            Thread {
                                try {
                                    editAudioTrack(
                                        srcPath, srcUri, dstPath, mode,
                                        startMs * 1000L, endMs * 1000L
                                    )
                                    runOnUiThread { result.success(true) }
                                } catch (e: Exception) {
                                    try { File(dstPath).delete() } catch (_: Exception) {}
                                    if (mode == "keep") {
                                        // نسخ AAC المضغوط فشل أو ناتجه
                                        // غير صالح: إعادة ترميز Media3
                                        // بديل حقيقي بدل ملف تالف.
                                        runOnUiThread {
                                            AudioStudioTools.transcodeToM4a(
                                                this, srcPath, srcUri, dstPath, startMs, endMs
                                            ) { ok, err ->
                                                if (ok) {
                                                    result.success(true)
                                                } else {
                                                    try { File(dstPath).delete() } catch (_: Exception) {}
                                                    result.error("EDIT_ERR", err ?: e.message, null)
                                                }
                                            }
                                        }
                                    } else {
                                        runOnUiThread {
                                            result.error("EDIT_ERR", e.message, null)
                                        }
                                    }
                                }
                            }.start()
                        }
                        mode == "keep" -> {
                            // غير AAC (MP3/WAV/FLAC...): تحويل Media3 إلى M4A.
                            AudioStudioTools.transcodeToM4a(
                                this, srcPath, srcUri, dstPath, startMs, endMs
                            ) { ok, err ->
                                if (ok) {
                                    result.success(true)
                                } else {
                                    try { File(dstPath).delete() } catch (_: Exception) {}
                                    result.error("EDIT_ERR", err, null)
                                }
                            }
                        }
                        else -> result.error(
                            "EDIT_ERR",
                            ThalabLocale.pick(this, "حذف جزء من ملف غير AAC غير مدعوم بعد — قصّ الأطراف يعمل", "Deleting part of a non-AAC file is not supported yet — trimming the ends works"),
                            null
                        )
                    }
                }
                "getWaveform" -> {
                    val path = call.argument<String>("path") ?: ""
                    val uri = call.argument<String>("uri") ?: ""
                    val bars = (call.argument<Int>("bars") ?: 64).coerceIn(1, 512)
                    // فك الترميز على خيط خلفي: الملفات الطويلة ما تجمّدش الواجهة.
                    Thread {
                        val wave = try {
                            AudioStudioTools.computeWaveform(this, path, uri, bars)?.toList()
                        } catch (e: Exception) {
                            android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                            // null فشل صريح؛ أصفار كانت تلتبس بصمت/خفوت حقيقي.
                            null
                        }
                        runOnUiThread { result.success(wave) }
                    }.start()
                }
                "deleteAudios" -> {
                    val ids = call.argument<List<String>>("ids") ?: emptyList()
                    val paths = call.argument<List<String>>("paths") ?: emptyList()
                    deleteDeviceAudios(ids, paths, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * حذف ملفات صوتية من مكتبة الجهاز. اللي التطبيق مالكه بيتمسح مباشرة،
     * والباقي في أندرويد 11+ محتاج موافقة المستخدم بنافذة النظام
     * (createDeleteRequest) — من غيرها الحذف كان بيفشل دايمًا بصمت.
     * لا حذف بالمسار الخام قبل الموافقة: كان يسبق النافذة فيجعل رفض
     * المستخدم بلا معنى إن كان المسار قابلًا للكتابة (AUD-04). المسار
     * تنظيف بقايا فقط بعد نجاح MediaStore أو بعد موافقة النظام.
     */
    private fun deleteDeviceAudios(
        ids: List<String>,
        paths: List<String>,
        result: MethodChannel.Result
    ) {
        // العقد: قائمة المعرّفات المحذوفة فعلًا، لا bool الكل أو لا شيء —
        // الدفعة المختلطة (ملكنا + غيرنا) لازم تبلّغ عن جزئها الناجح.
        val deleted = ArrayList<String>()
        val remaining = ArrayList<Triple<String, Uri, String>>()
        for ((index, id) in ids.withIndex()) {
            if (id.toLongOrNull() == null) continue
            // ids وpaths متوازيان من المتصلين؛ المسار لصاحبه وحده.
            val path = paths.getOrNull(index) ?: ""
            val uri = Uri.withAppendedPath(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id
            )
            val rows = try {
                contentResolver.delete(uri, null, null)
            } catch (e: Exception) {
                android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                0
            }
            if (rows > 0) {
                // مملوك وحُذف فعلًا: تنظيف بقايا مساره لا حذف جديد.
                deleted.add(id)
                deleteRawLeftover(path)
            } else {
                remaining.add(Triple(id, uri, path))
            }
        }
        if (remaining.isEmpty()) {
            result.success(deleted)
            return
        }
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.R -> {
                try {
                    pendingDeleteResult?.success(ArrayList<String>())
                    pendingDeleteResult = result
                    pendingDeletedIds = deleted
                    pendingDeleteBatch =
                        ArrayList(remaining.map { it.first to it.third })
                    val pending = MediaStore.createDeleteRequest(
                        contentResolver, remaining.map { it.second }
                    )
                    startIntentSenderForResult(
                        pending.intentSender, REQ_DELETE_AUDIOS, null, 0, 0, 0
                    )
                } catch (e: Exception) {
                    android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                    pendingDeleteResult = null
                    pendingDeleteBatch = ArrayList()
                    result.success(deleted)
                }
            }
            Build.VERSION.SDK_INT == Build.VERSION_CODES.Q -> {
                // أندرويد 10: موافقة لكل ملف عبر RecoverableSecurityException،
                // بالتسلسل واحدًا واحدًا.
                pendingDeleteResult?.success(ArrayList<String>())
                pendingDeleteResult = result
                pendingDeletedIds = deleted
                pendingDeleteQueue = ArrayList(remaining)
                requestNextRecoverableDelete()
            }
            Build.VERSION.SDK_INT < Build.VERSION_CODES.Q -> {
                // قبل أندرويد 10 لا موافقة نظام أصلًا؛ تأكيد المستخدم
                // داخل التطبيق وإذن التخزين القديم هما الموافقة، فالمسار
                // الخام هو البديل الوحيد، ويُحسب فقط إن زال الملف فعلًا.
                for (item in remaining) {
                    if (item.third.isEmpty()) continue
                    deleteRawLeftover(item.third)
                    if (!File(item.third).exists()) deleted.add(item.first)
                }
                result.success(deleted)
            }
            else -> result.success(deleted)
        }
    }

    /** تنظيف بقايا ملف حُذف مملوكًا أو بعد موافقة — لا حذف مستقل. */
    private fun deleteRawLeftover(path: String) {
        if (path.isEmpty()) return
        try {
            val f = File(path)
            if (f.exists()) f.delete()
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
        }
    }

    private fun requestNextRecoverableDelete() {
        val next = pendingDeleteQueue.firstOrNull()
        if (next == null) {
            pendingDeleteResult?.success(pendingDeletedIds)
            pendingDeleteResult = null
            return
        }
        try {
            // نجح بلا موافقة (مملوك): يُحسب ويُنظَّف مساره؛ صفر صفوف
            // يعني لم يُحذف فلا حساب ولا تنظيف خام.
            if (contentResolver.delete(next.second, null, null) > 0) {
                pendingDeletedIds.add(next.first)
                deleteRawLeftover(next.third)
            }
            pendingDeleteQueue.removeAt(0)
            requestNextRecoverableDelete()
        } catch (e: android.app.RecoverableSecurityException) {
            try {
                startIntentSenderForResult(
                    e.userAction.actionIntent.intentSender,
                    REQ_DELETE_AUDIOS, null, 0, 0, 0
                )
            } catch (e2: Exception) {
                android.util.Log.w("Thalab", "MainActivity: swallowed failure", e2)
                pendingDeleteQueue.removeAt(0)
                requestNextRecoverableDelete()
            }
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
            pendingDeleteQueue.removeAt(0)
            requestNextRecoverableDelete()
        }
    }

    private fun initMediaSession() {
        mediaSession = MediaSession(this, "ThalabMediaSession").apply {
            // جلسة وسائط جهاز حقيقية: أزرار السماعة/البلوتوث وشاشة
            // القفل وسحب شريط التقدم و±10 كلها تصل للمشغل نفسه،
            // لا أزرار إشعار شكلية فقط.
            @Suppress("DEPRECATION")
            setFlags(
                MediaSession.FLAG_HANDLES_MEDIA_BUTTONS or
                    MediaSession.FLAG_HANDLES_TRANSPORT_CONTROLS
            )
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "play") } }
                override fun onPause() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "pause") } }
                override fun onStop() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "stop") } }
                override fun onSkipToNext() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "next") } }
                override fun onSkipToPrevious() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "prev") } }
                override fun onSeekTo(pos: Long) {
                    runOnUiThread {
                        studioChannel?.invokeMethod(
                            "onMediaAction",
                            mapOf("action" to "seekTo", "positionMs" to pos.toInt())
                        )
                    }
                }
                override fun onRewind() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "rewind") } }
                override fun onFastForward() { runOnUiThread { studioChannel?.invokeMethod("onMediaAction", "fastForward") } }
            })
            isActive = false
        }
    }

    /**
     * غلاف المقطع المضمّن فعلًا، مخزّنًا بمساره. الفك خارج
     * الخيط الرئيسي (هو خيط المشغّل نفسه، وفك غلاف كبير لحظة
     * أول تشغيل كان يؤخر الصوت): الإشعار يظهر فورًا بلا غلاف
     * أو بالمخزّن، وبعد الفك يُعاد عرضه بأحدث وسائط إن بقي
     * المقطع نفسه هو الحالي.
     */
    private fun mediaArtwork(path: String, uri: String): Bitmap? {
        val key = uri.ifEmpty { path }
        if (key.isEmpty()) return null
        if (key == mediaArtPath) return mediaArtBitmap
        if (key == mediaArtLoadingKey) return null
        mediaArtLoadingKey = key
        Thread {
            var decoded: Bitmap? = null
            val retriever = MediaMetadataRetriever()
            try {
                // رابط المحتوى أولًا: المسار الخام قد لا يُفتح في
                // التخزين المقيّد فتضيع صورة الغلاف المضمّنة.
                if (uri.isNotEmpty()) {
                    retriever.setDataSource(this, Uri.parse(uri))
                } else {
                    retriever.setDataSource(path)
                }
                val bytes = retriever.embeddedPicture
                if (bytes != null && bytes.isNotEmpty()) {
                    // فك بمقاس مخفّض مباشرة بدل فك كامل ثم تصغير.
                    val bounds = BitmapFactory.Options().apply {
                        inJustDecodeBounds = true
                    }
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                    var sample = 1
                    while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= 512) {
                        sample *= 2
                    }
                    val opts = BitmapFactory.Options().apply {
                        inSampleSize = sample
                    }
                    decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
                }
            } catch (e: Exception) {
                android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
                decoded = null
            } finally {
                try { retriever.release() } catch (_: Exception) {}
            }
            runOnUiThread {
                if (mediaArtLoadingKey == key) mediaArtLoadingKey = null
                mediaArtPath = key
                mediaArtBitmap = decoded
                val args = lastMediaArgs ?: return@runOnUiThread
                val currentKey = (args[5] as String).ifEmpty { args[4] as String }
                if (currentKey == key && decoded != null) {
                    showMediaNotification(
                        args[0] as String, args[1] as String,
                        args[2] as String, args[3] as String,
                        args[4] as String, args[5] as String,
                        args[6] as Boolean, args[7] as Long,
                        args[8] as Long, args[9] as Float,
                        if (args.size > 10) args[10] as String else ""
                    )
                }
            }
        }.start()
        return null
    }

    /** صورة أصل مدمج (قارئ التلاوات) مخزّنة بمسارها؛ فشل الفك
     *  يرجع null فيظهر شعار التطبيق بدل صورة مكسورة. */
    private fun assetArtwork(asset: String): Bitmap? {
        if (asset == assetArtPath) return assetArtBitmap
        val decoded = try {
            assets.open("flutter_assets/$asset").use {
                BitmapFactory.decodeStream(it)
            }
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "MainActivity: asset artwork failed", e)
            null
        }
        assetArtPath = asset
        assetArtBitmap = decoded
        return decoded
    }

    private fun showMediaNotification(
        title: String,
        subtitle: String,
        artist: String,
        album: String,
        path: String,
        uri: String,
        isPlaying: Boolean,
        durationMs: Long,
        positionMs: Long,
        speed: Float,
        artAsset: String = ""
    ) {
        val session = mediaSession ?: return
        session.isActive = true
        lastMediaArgs = arrayOf(
            title, subtitle, artist, album, path, uri,
            isPlaying, durationMs, positionMs, speed, artAsset
        )
        val artwork = if (artAsset.isNotEmpty()) assetArtwork(artAsset)
            else mediaArtwork(path, uri)
        val metadata = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, artist)
            .putString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST, artist)
            .putString(MediaMetadata.METADATA_KEY_ALBUM, album)
            .putString(MediaMetadata.METADATA_KEY_DISPLAY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_DISPLAY_SUBTITLE, subtitle)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, durationMs)
        if (artwork != null) {
            metadata.putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, artwork)
            metadata.putBitmap(MediaMetadata.METADATA_KEY_DISPLAY_ICON, artwork)
        }
        session.setMetadata(metadata.build())
        session.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or
                    PlaybackState.ACTION_PAUSE or
                    PlaybackState.ACTION_PLAY_PAUSE or
                    PlaybackState.ACTION_SKIP_TO_NEXT or
                    PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                    PlaybackState.ACTION_SEEK_TO or
                    PlaybackState.ACTION_REWIND or
                    PlaybackState.ACTION_FAST_FORWARD or
                    PlaybackState.ACTION_STOP
                )
                .setState(
                    if (isPlaying) PlaybackState.STATE_PLAYING else PlaybackState.STATE_PAUSED,
                    positionMs.coerceIn(0L, if (durationMs > 0) durationMs else positionMs),
                    if (isPlaying) speed.coerceIn(0.5f, 2.0f) else 0.0f
                )
                .build()
        )

        val openPending = PendingIntent.getActivity(
            this, 20, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val prevPending = PendingIntent.getBroadcast(
            this, 21, Intent("THALAB_MEDIA_PREV").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val playPausePending = PendingIntent.getBroadcast(
            this, 22, Intent("THALAB_MEDIA_PLAY_PAUSE").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val nextPending = PendingIntent.getBroadcast(
            this, 23, Intent("THALAB_MEDIA_NEXT").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val rewindPending = PendingIntent.getBroadcast(
            this, 24, Intent("THALAB_MEDIA_REWIND").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val fastForwardPending = PendingIntent.getBroadcast(
            this, 25, Intent("THALAB_MEDIA_FAST_FORWARD").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val dismissedPending = PendingIntent.getBroadcast(
            this, 26, Intent("THALAB_MEDIA_DISMISSED").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, "thalab_media_channel")
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder.setSmallIcon(android.R.drawable.ic_media_play)
            .setLargeIcon(
                artwork ?: BitmapFactory.decodeResource(
                    resources, R.drawable.ic_launcher_foreground
                )
            )
            .setContentTitle(title)
            .setContentText(subtitle)
            .setContentIntent(openPending)
            .setOngoing(isPlaying)
            // مسح الإشعار الموقوف ينهي الجلسة عند مالكها بدل
            // تركها نشطة معلّقة (AUD-09)؛ الإلغاء البرمجي من
            // hideMediaNotification لا يطلق deleteIntent.
            .setDeleteIntent(dismissedPending)
            // PRIVATE تحترم إعداد قفل الشاشة عند المستخدم؛
            // PUBLIC كانت تفرض العنوان والغلاف دائمًا (AUD-09).
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_rew, ThalabLocale.pick(this, "رجوع 10 ثوانٍ", "Back 10 seconds"), rewindPending).build())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_previous, ThalabLocale.pick(this, "السابق", "Previous"), prevPending).build())
            .addAction(Notification.Action.Builder(
                if (isPlaying) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                if (isPlaying) ThalabLocale.pick(this, "إيقاف", "Pause") else ThalabLocale.pick(this, "تشغيل", "Play"), playPausePending).build())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_next, ThalabLocale.pick(this, "التالي", "Next"), nextPending).build())
            .addAction(Notification.Action.Builder(android.R.drawable.ic_media_ff, ThalabLocale.pick(this, "تقديم 10 ثوانٍ", "Forward 10 seconds"), fastForwardPending).build())
            .setStyle(Notification.MediaStyle()
                .setMediaSession(session.sessionToken)
                .setShowActionsInCompactView(1, 2, 3))

        val notification = builder.build()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(9092, notification)
        // خدمة أمامية أثناء التشغيل حتى لا يقتل النظام العملية في الخلفية؛
        // عند الإيقاف المؤقت تنفصل وتبقى الإشعار ظاهرة.
        AudioForegroundService.playNotification = notification
        if (isPlaying) {
            AudioForegroundService.start(this, AudioForegroundService.MODE_PLAY)
        } else {
            AudioForegroundService.detach(this, AudioForegroundService.MODE_PLAY)
        }
    }

    private fun pauseRecordingInternal(): Boolean {
        if (mediaRecorder == null) return false
        if (isRecPaused) return true
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                mediaRecorder?.pause()
                recAccumulatedMs +=
                    (SystemClock.elapsedRealtime() - recSegmentStartElapsed)
                        .coerceAtLeast(0L)
                isRecPaused = true
                showRecordingNotification(currentRecordTitle ?: ThalabLocale.pick(this, "تسجيل الثعلب", "Thalab recording"), true)
                // الخدمة الأمامية تبقى أثناء الإيقاف المؤقت: فصلها
                // كان يعرّض العملية للقتل فيضيع التسجيل الموقوف.
                return true
            }
            return false
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
            return false
        }
    }

    private fun resumeRecordingInternal(): Boolean {
        if (mediaRecorder == null) return false
        if (!isRecPaused) return true
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                mediaRecorder?.resume()
                recSegmentStartElapsed = SystemClock.elapsedRealtime()
                isRecPaused = false
                showRecordingNotification(currentRecordTitle ?: ThalabLocale.pick(this, "تسجيل الثعلب", "Thalab recording"), false)
                AudioForegroundService.start(this, AudioForegroundService.MODE_REC)
                return true
            }
            return false
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
            return false
        }
    }

    /** نتيجة إيقاف تسجيل: مساره المحلي وعنوانه وصلاحية ملفه. */
    private data class StoppedRecording(
        val path: String,
        val title: String,
        val valid: Boolean
    )

    /**
     * إيقاف التسجيل الجاري وتحرير المسجل وتصفير حالته، مع نفس تحقق
     * صلاحية الملف الذي كان في stopAndExportRecordingInternal:
     * إيقاف فاشل (فوري بعد البدء يترك ملفًا بلا ترويسة مكتملة) أو
     * ملف غائب/صغير/بلا مدة معروفة = غير صالح. لا تصدير هنا ولا
     * حذف؛ القرار لطالب الإيقاف. null لو لا تسجيل جارٍ أصلًا.
     */
    private fun stopRecordingInternal(): StoppedRecording? {
        unregisterRecConfigCallback()
        AudioForegroundService.stop(this, AudioForegroundService.MODE_REC)
        var stopFailed = false
        try {
            mediaRecorder?.stop()
        } catch (_: Exception) {
            stopFailed = true
        }
        try { mediaRecorder?.release() } catch (_: Exception) {}
        mediaRecorder = null
        isRecPaused = false
        recAccumulatedMs = 0L
        dismissRecordingNotification()
        val src = currentRecordPath ?: return null
        val title = currentRecordTitle ?: File(src).nameWithoutExtension
        currentRecordPath = null
        currentRecordTitle = null
        val srcFile = File(src)
        // AUD-05: فشل stop (خطأ/امتلاء/مكالمة) لا يعني ملفًا
        // ميتًا: ملف فيه محتوى ومدة معروفة يُنقذ (salvaged)
        // ويُصدَّر كتسجيل جزئي بدل حذف الكل.
        val salvaged = srcFile.exists() && srcFile.length() > 512L &&
            AudioStudioTools.durationMs(this, src, "") > 0L
        if (stopFailed && salvaged) {
            android.util.Log.w(
                "Thalab", "recording salvaged after stop failure"
            )
        }
        val valid = salvaged // stopFailed وحده لا يُبطل ملفًا صالح المدة
        return StoppedRecording(src, title, valid)
    }

    private fun stopAndExportRecordingInternal(): String {
        val stopped = stopRecordingInternal() ?: return ""
        if (!stopped.valid) {
            // AUD-05: ملف فيه محتوى يبقى في مجلد التسجيلات
            // الخاص فيظهر في «تسجيلاتي» بدل حذفه نهائيًا؛
            // الحذف لملف تافه الحجم لا صوت فيه أصلًا.
            val f = File(stopped.path)
            if (!f.exists() || f.length() <= 512L) {
                try { f.delete() } catch (_: Exception) {}
            }
            return ""
        }
        val exported = saveAudioToPublicMusic(stopped.path, stopped.title, "Thalab Recordings")
        if (exported.isNotEmpty() && exported != stopped.path) {
            try { File(stopped.path).delete() } catch (_: Exception) {}
            return exported
        }
        return exported.ifEmpty { stopped.path }
    }

    /**
     * إيقاف التسجيل: نفس الإيقاف ونفس تحقق الصلاحية،
     * لكن المسار المحلي يرجع كما هو بلا تصدير لمجلد الموسيقى وبلا
     * حذف — حتى الملف غير الصالح يبقى مكانه ويرجع "" فقط، فلا
     * يختفي ملف من تحت Dart بلا علمه.
     */
    private fun stopRecordLocalInternal(): String {
        val stopped = stopRecordingInternal() ?: return ""
        return if (stopped.valid) stopped.path else ""
    }

    private fun cancelRecordingInternal() {
        unregisterRecConfigCallback()
        AudioForegroundService.stop(this, AudioForegroundService.MODE_REC)
        try {
            mediaRecorder?.stop()
            mediaRecorder?.release()
        } catch (_: Exception) {}
        mediaRecorder = null
        isRecPaused = false
        recAccumulatedMs = 0L
        dismissRecordingNotification()
        currentRecordPath?.let { File(it).delete() }
        currentRecordPath = null
        currentRecordTitle = null
    }

    private fun saveAudioToPublicMusic(srcPath: String, title: String, subFolder: String): String {
        val srcFile = File(srcPath)
        if (!srcFile.exists() || srcFile.length() == 0L) return ""
        // الامتداد يطابق المحتوى: حفظ أصل MP3 كما هو لا يُسمّى .m4a.
        val knownExts = setOf("m4a", "aac", "mp3", "wav", "ogg", "oga", "opus", "flac", "amr", "3gp")
        val rawName = title.replace('/', ' ').replace('\\', ' ').trim()
            .ifEmpty { "Thalab_Audio" }
        val ext = rawName.substringAfterLast('.', "").lowercase()
        val named = if (ext in knownExts) rawName else "$rawName.m4a"
        val cleanName = if (named.length <= 100) named else {
            named.substringBeforeLast('.').take(96) + "." +
                named.substringAfterLast('.')
        }
        // مجلد فرعي آمن: مقاطع ".." كانت تخرج بالحفظ خارج Music.
        val safeSubFolder = subFolder.split('/', '\\')
            .map { it.trim() }
            .filter { it.isNotEmpty() && it != "." && it != ".." }
            .joinToString("/")
            .ifEmpty { "Thalab Recordings" }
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
        // فشل الحفظ يرجع "" صراحة: قبل كده كان يرجع مسارًا مُختلقًا أو
        // مسار المصدر المؤقت، فتعلن الواجهة نجاحًا لم يحدث.
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.DISPLAY_NAME, cleanName)
                    put(MediaStore.Audio.Media.TITLE, cleanName.substringBeforeLast('.'))
                    put(MediaStore.Audio.Media.MIME_TYPE, mime)
                    put(MediaStore.Audio.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MUSIC}/$safeSubFolder")
                    put(MediaStore.Audio.Media.IS_MUSIC, 1)
                    // معلّق حتى تكتمل الكتابة: بلا هذا يرى غيرنا
                    // ملفًا جزئيًا أثناء النسخ، وموت العملية يتركه
                    // منشورًا ناقصًا في مكتبة الجهاز.
                    put(MediaStore.Audio.Media.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
                    ?: return ""
                try {
                    val out = contentResolver.openOutputStream(uri) ?: throw IllegalStateException("no output stream")
                    val copied = out.use { o -> FileInputStream(srcFile).use { input -> input.copyTo(o) } }
                    if (copied != srcFile.length()) {
                        throw IllegalStateException("short copy: $copied/${srcFile.length()}")
                    }
                    // النشر بعد اكتمال الكتابة فقط، وفشله فشل
                    // التصدير كله لا نجاح لملف لا يراه أحد.
                    val publish = ContentValues().apply {
                        put(MediaStore.Audio.Media.IS_PENDING, 0)
                    }
                    val updated = contentResolver.update(uri, publish, null, null)
                    if (updated == 0) throw IllegalStateException("publish failed")
                } catch (e: Exception) {
                    try { contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                    throw e
                }
                // الاسم والمسار الفعليان قد يختلفان عند التصادم
                // (النظام يضيف (1))، فنقرأهما من النظام بدل ادّعاء
                // المطلوبين: السقوط للمطلوب قد يشير لملف قديم.
                var actualName: String? = null
                var actualRelPath: String? = null
                contentResolver.query(
                    uri,
                    arrayOf(
                        MediaStore.Audio.Media.DISPLAY_NAME,
                        MediaStore.Audio.Media.RELATIVE_PATH
                    ),
                    null, null, null
                )?.use { c ->
                    if (c.moveToFirst()) {
                        actualName = c.getString(0)
                        actualRelPath = c.getString(1)
                    }
                }
                if (actualName.isNullOrEmpty()) {
                    try { contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                    return ""
                }
                val rel = actualRelPath?.trim('/')?.takeIf { it.isNotEmpty() }
                    ?: "${Environment.DIRECTORY_MUSIC}/$safeSubFolder"
                val storageRoot = Environment
                    .getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC)
                    .parent
                "$storageRoot/$rel/$actualName"
            } else {
                val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC), safeSubFolder)
                if (!dir.exists()) dir.mkdirs()
                // بلا كتابة فوق ملف موجود: قصّة جديدة لا تمسح قصّة قديمة.
                var dst = File(dir, cleanName)
                var n = 1
                while (dst.exists()) {
                    dst = File(dir, "${cleanName.substringBeforeLast('.')} ($n).${cleanName.substringAfterLast('.')}")
                    n++
                }
                // فشل النسخ أو قصره لا يترك ملفًا جزئيًا في Music
                // يظهر ناقصًا ويصدم التصدير التالي باسم (1).
                try {
                    srcFile.copyTo(dst, overwrite = false)
                    if (dst.length() != srcFile.length()) {
                        throw IllegalStateException("short copy")
                    }
                } catch (e: Exception) {
                    try { dst.delete() } catch (_: Exception) {}
                    throw e
                }
                dst.absolutePath
            }
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
            ""
        }
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(
                NotificationChannel("thalab_voice_rec_channel", ThalabLocale.pick(this, "مسجل صوت الثعلب", "Thalab voice recorder"), NotificationManager.IMPORTANCE_HIGH)
            )
            nm.createNotificationChannel(
                NotificationChannel("thalab_media_channel", ThalabLocale.pick(this, "مشغل صوتيات الثعلب", "Thalab audio player"), NotificationManager.IMPORTANCE_LOW)
            )
        }
    }

    private fun showRecordingNotification(title: String, paused: Boolean) {
        val openPending = PendingIntent.getActivity(
            this, 10, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val pauseIntent = PendingIntent.getBroadcast(
            this, 11, Intent("THALAB_REC_PAUSE_RESUME").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = PendingIntent.getBroadcast(
            this, 12, Intent("THALAB_REC_STOP_SAVE").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val cancelIntent = PendingIntent.getBroadcast(
            this, 13, Intent("THALAB_REC_CANCEL").setPackage(packageName),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val elapsedMs = recAccumulatedMs + if (paused) 0L else
            (SystemClock.elapsedRealtime() - recSegmentStartElapsed)
                .coerceAtLeast(0L)
        val builder = NotificationCompat.Builder(this, "thalab_voice_rec_channel")
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setContentTitle(if (paused) ThalabLocale.pick(this, "التسجيل متوقف مؤقتاً • الثعلب", "Recording paused • Thalab") else ThalabLocale.pick(this, "جاري التسجيل الصوتي • الثعلب", "Recording audio • Thalab"))
            .setContentText(title)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setOngoing(true)
            // عدّاد حي في الإشعار بزمن التسجيل الفعلي (بلا زمن
            // الإيقاف المؤقت): when = الآن - المنقضي.
            .setWhen(System.currentTimeMillis() - elapsedMs)
            .setShowWhen(true)
            .setUsesChronometer(!paused)
            .setContentIntent(openPending)
            .addAction(0, if (paused) ThalabLocale.pick(this, "استئناف", "Resume") else ThalabLocale.pick(this, "إيقاف مؤقت", "Pause"), pauseIntent)
            .addAction(0, ThalabLocale.pick(this, "حفظ وإنهاء", "Save and finish"), stopIntent)
            .addAction(0, ThalabLocale.pick(this, "إلغاء", "Cancel"), cancelIntent)

        val notification = builder.build()
        AudioForegroundService.recNotification = notification
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(9091, notification)
    }

    private fun dismissRecordingNotification() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(9091)
    }

    private fun editAudioTrack(
        srcPath: String,
        srcUri: String,
        dstPath: String,
        mode: String,
        startUs: Long,
        endUs: Long
    ) {
        val extractor = MediaExtractor()
        AudioStudioTools.setExtractorSource(this, extractor, srcPath, srcUri)
        var audioTrackIndex = -1
        var format: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val fmt = extractor.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
            if (mime.startsWith("audio/")) {
                audioTrackIndex = i
                format = fmt
                break
            }
        }
        if (audioTrackIndex < 0 || format == null) {
            extractor.release()
            throw IllegalStateException("No audio track")
        }
        extractor.selectTrack(audioTrackIndex)
        val muxer = MediaMuxer(dstPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
        // صيغة نظيفة للمازج: صيغة المستخرج تحمل مدة الملف الأصلي
        // وحدّ إدخال ومعرّفات مسار، وتمريرها كما هي قد يكتب مدة
        // خاطئة أو يرفضه المازج على بعض الأجهزة. اللازم فقط:
        // النوع والمعدل والقنوات وملف AAC وبيانات التهيئة csd-0.
        val sampleRate = if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
            format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        } else 44100
        val channelCount = if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
            format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        } else 1
        val outFormat = MediaFormat.createAudioFormat(
            format.getString(MediaFormat.KEY_MIME) ?: "audio/mp4a-latm",
            sampleRate,
            channelCount
        )
        if (format.containsKey(MediaFormat.KEY_AAC_PROFILE)) {
            outFormat.setInteger(
                MediaFormat.KEY_AAC_PROFILE,
                format.getInteger(MediaFormat.KEY_AAC_PROFILE)
            )
        }
        if (format.containsKey(MediaFormat.KEY_BIT_RATE)) {
            outFormat.setInteger(
                MediaFormat.KEY_BIT_RATE,
                format.getInteger(MediaFormat.KEY_BIT_RATE)
            )
        }
        format.getByteBuffer("csd-0")?.let { csd ->
            outFormat.setByteBuffer("csd-0", csd.duplicate())
        }
        val outTrack = muxer.addTrack(outFormat)
        muxer.start()

        val maxInput = if (format.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
            format.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
        } else 0
        val buffer = ByteBuffer.allocate(maxInput.coerceIn(256 * 1024, 4 * 1024 * 1024))
        val info = MediaCodec.BufferInfo()
        var written = 0
        val cutGapUs = (endUs - startUs).coerceAtLeast(0L)
        // إطار AAC واحد 1024 عيّنة: حد أدنى لتباعد الطوابع الزمنية.
        val frameDurUs = (1024L * 1_000_000L / sampleRate.coerceAtLeast(8000))
            .coerceAtLeast(1L)
        var firstPtsUs: Long? = null
        var lastPtsUs = -frameDurUs

        fun writeSample(sampleSize: Int, computedPtsUs: Long) {
            // أول طابع يبدأ من صفر، والطوابع متزايدة حتمًا: مازج
            // MP4 يرفض أو يفسد ملفًا بطابع مكرر/راجع عند نقطة الدمج.
            val base = firstPtsUs ?: computedPtsUs.also { firstPtsUs = it }
            var pts = (computedPtsUs - base).coerceAtLeast(0L)
            if (pts <= lastPtsUs) pts = lastPtsUs + frameDurUs
            lastPtsUs = pts
            buffer.position(0)
            buffer.limit(sampleSize)
            info.offset = 0
            info.size = sampleSize
            info.presentationTimeUs = pts
            // أعلام المستخرج ليست أعلام BufferInfo كلها: نمرر
            // الإطار المفتاحي فقط حتى لا يُقرأ علم جزئي كنهاية بث.
            info.flags = if (
                (extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0
            ) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
            muxer.writeSampleData(outTrack, buffer, info)
            written++
        }

        if (mode == "keep") {
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            while (true) {
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val sampleTime = extractor.sampleTime
                if (sampleTime > endUs) break
                if (sampleTime >= startUs) {
                    writeSample(sampleSize, sampleTime - startUs)
                }
                extractor.advance()
            }
        } else {
            extractor.seekTo(0L, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            while (true) {
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val sampleTime = extractor.sampleTime
                if (sampleTime < startUs) {
                    writeSample(sampleSize, sampleTime)
                } else if (sampleTime > endUs) {
                    writeSample(
                        sampleSize,
                        (sampleTime - cutGapUs).coerceAtLeast(0L)
                    )
                }
                extractor.advance()
            }
        }

        if (written == 0) throw IllegalStateException(ThalabLocale.pick(this, "لا عيّنات صوتية داخل النطاق المحدد", "No audio samples in the selected range"))
        muxer.stop()
        } finally {
            try { muxer.release() } catch (_: Exception) {}
            try { extractor.release() } catch (_: Exception) {}
        }
        // تحقق الناتج قبل إعلان النجاح: ملف بلا مدة معروفة تالف
        // مهما قال المازج، فيفشل التحرير هنا ويبقى الأصل سالمًا
        // (أو تتولى إعادة الترميز في وضع القص).
        val outFile = File(dstPath)
        if (!outFile.exists() || outFile.length() <= 512L ||
            AudioStudioTools.durationMs(this, dstPath, "") <= 0L
        ) {
            throw IllegalStateException(
                ThalabLocale.pick(this, "ناتج التحرير غير صالح", "Edited output is invalid")
            )
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_DELETE_AUDIOS) {
            if (pendingDeleteQueue.isNotEmpty()) {
                // أندرويد 10: الموافقة على ملف واحد، نعيد حذفه ثم نكمل الطابور.
                val current = pendingDeleteQueue.removeAt(0)
                if (resultCode == RESULT_OK) {
                    // وافق المستخدم: الحذف الآن، وتنظيف المسار بعده.
                    // الرفض لا يمس الملف لا بـ MediaStore ولا خامًا.
                    try {
                        if (contentResolver.delete(current.second, null, null) > 0) {
                            pendingDeletedIds.add(current.first)
                            deleteRawLeftover(current.third)
                        }
                    } catch (_: Exception) {
                    }
                }
                requestNextRecoverableDelete()
            } else {
                // أندرويد 11+: النظام حذف الدفعة كلها عند الموافقة،
                // وتنظيف المسارات بعدها فقط؛ الرفض يبقي كل ملف كما هو.
                if (resultCode == RESULT_OK) {
                    for (item in pendingDeleteBatch) {
                        pendingDeletedIds.add(item.first)
                        deleteRawLeftover(item.second)
                    }
                }
                pendingDeleteBatch = ArrayList()
                pendingDeleteResult?.success(pendingDeletedIds)
                pendingDeleteResult = null
            }
        }
        Vault2Picker.handleResult(this, requestCode, resultCode, data)
    }

    // تركيز نافذة الثعلب نفسه: شاشة الأذان لا تظهر تلقائيًا
    // والمستخدم داخله. onPause/onDestroy يطفئانه احتياطًا حتى
    // لا يبقى علم قديم يمنع ظهورها على القفل/الرئيسية لاحقًا.
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        AdhanScreenVisibility.appWindowFocused = hasFocus
    }

    override fun onResume() {
        super.onResume()
        AdhanScreenVisibility.appActivityResumed = true
    }

    override fun onPause() {
        AdhanScreenVisibility.appWindowFocused = false
        AdhanScreenVisibility.appActivityResumed = false
        super.onPause()
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode)
        AdhanScreenVisibility.appInPictureInPicture =
            isInPictureInPictureMode
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        // ضغطة أذان/ودجت والتطبيق مفتوح: الحمولة تصل Dart فورًا.
        captureOpenPayload(intent)
    }

    /**
     * يلتقط حمولة الفتح من النية ويزيلها حتى لا تُعاد معالجة نفس
     * النية عند إعادة إنشاء النشاط. القيم المسموحة قائمة مغلقة:
     * أي حمولة غريبة من تطبيق آخر تُتجاهل.
     */
    private fun captureOpenPayload(intent: Intent?, coldStart: Boolean = false) {
        val payload = intent?.getStringExtra("thalab_payload")
        if (payload == null) {
            // دخول مقصود بلا حمولة (أيقونة/أخيرة) والنشاط حي:
            // المستخدم نفسه قدّم التطبيق، فإغلاق شاشة أذان
            // ظاهرة يرجع داخل التطبيق لا لما قبله. البارد بلا
            // حمولة لا يمس علمًا قائمًا (إعادة إنشاء النشاط).
            if (!coldStart) {
                AdhanScreenVisibility.adhanBroughtTaskForward = false
                AdhanScreenVisibility.adhanColdStart = false
            }
            return
        }
        intent.removeExtra("thalab_payload")
        // قائمة ويدجت/أذان مغلقة، تطابق isWidgetPayload في Dart:
        // وجهات ثابتة + أذكار بقسم معروف + آية بسورة/آية صالحتين.
        val fixed = setOf(
            "prayer", "mushaf", "wird", "khatma", "tasbih", "qibla",
            "calendar", "ramadan", "gallery", "music", "more",
            "notifications", "music:play", "music:next", "music:prev",
            "music:ff", "music:rw",
            "rafiqi", "alarm",
            "recitations", "notes" /* محذوفة: تهبط في المزيد */
        )
        val adhkarOk = payload.startsWith("adhkar:") &&
            payload.substring(7) in setOf("sabah", "masaa", "istiqaz", "nawm")
        // شاشة الأذان: adhan:<fajr|dhuhr|asr|maghrib|isha>:<whenMs>
        // قائمة مغلقة ووقت رقمي معقول؛ غيرها يُتجاهل كأي حمولة غريبة.
        val adhanParts = payload.split(":")
        val adhanOk = adhanParts.size == 3 && adhanParts[0] == "adhan" &&
            adhanParts[1] in setOf("fajr", "dhuhr", "asr", "maghrib", "isha") &&
            (adhanParts[2].toLongOrNull() ?: 0L) > 0L
        // شاشة رنين المنبّه: alarm:<id>:<whenMs>:<alarm|snooze|confirm>
        val alarmParts = payload.split(":")
        val alarmOk = alarmParts.size == 4 && alarmParts[0] == "alarm" &&
            alarmParts[1].matches(Regex("[a-zA-Z0-9_-]{1,64}")) &&
            (alarmParts[2].toLongOrNull() ?: 0L) > 0L &&
            alarmParts[3] in setOf("alarm", "snooze", "confirm")
        val verseParts = payload.split(":")
        val verseOk = verseParts.size == 3 && verseParts[0] == "verse" &&
            (verseParts[1].toIntOrNull() ?: 0) in 1..114 &&
            (verseParts[2].toIntOrNull() ?: 0) in 1..286
        if (payload !in fixed && !adhkarOk && !verseOk && !adhanOk && !alarmOk) return
        if (adhanOk) {
            // هل الأذان هو من قدّم المهمة؟ البارد نعم دائمًا.
            // الدافئ يُحسم الآن في onNewIntent قبل onResume:
            // مستأنف/صورة-داخل-صورة يعني المستخدم داخل الثعلب
            // أصلًا فيبقى إغلاق X داخله، وغير المستأنف كان على
            // الرئيسية/تطبيق آخر/قفل فيرجع إليه عند الإغلاق.
            AdhanScreenVisibility.adhanColdStart = coldStart
            AdhanScreenVisibility.adhanBroughtTaskForward = coldStart ||
                !(AdhanScreenVisibility.appActivityResumed ||
                    AdhanScreenVisibility.appInPictureInPicture)
        } else {
            // وجهة مقصودة أخرى (ودجت/مواقيت/منبّه): دخول
            // التطبيق نفسه هو القصد، فلا علم رجوع للأذان.
            AdhanScreenVisibility.adhanBroughtTaskForward = false
            AdhanScreenVisibility.adhanColdStart = false
        }
        // فوق القفل لشاشة الأذان فقط، ويُطفأ عند إغلاقها من Dart
        // أو عند وصول حمولة أخرى؛ لا يبقى وضعًا دائمًا للتطبيق.
        setAdhanLockScreen(adhanOk || alarmOk)
        val channel = openPayloadChannel
        if (channel != null && openPayloadDartReady) {
            channel.invokeMethod("onPayload", payload)
        } else {
            pendingOpenPayload = payload
        }
    }

    /**
     * إظهار شاشة الأذان فوق شاشة القفل وإيقاظ الشاشة عند وقتها.
     * لا طلب لفك قفل آمن: الشاشة تظهر فوقه ولا تعرض بيانات
     * حساسة، والخروج منها يرجع للقفل كما هو. أعلام النافذة
     * القديمة لما قبل API 27، وsetShowWhenLocked/setTurnScreenOn
     * للأحدث؛ KEEP_SCREEN_ON طوال الأذان فقط.
     */
    private fun setAdhanLockScreen(on: Boolean) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(on)
                setTurnScreenOn(on)
            } else {
                @Suppress("DEPRECATION")
                if (on) {
                    window.addFlags(
                        WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                    )
                } else {
                    window.clearFlags(
                        WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                    )
                }
            }
            if (on) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        } catch (_: Exception) {
            // فشل علم نافذة لا يكسر فتح الشاشة داخل التطبيق.
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            REQ_REC_PERMS -> {
                pendingRecPermResult?.success(hasMicPermission())
                pendingRecPermResult = null
            }
            REQ_AUDIO_PERMS -> {
                pendingAudioPermResult?.success(hasAudioReadPermission())
                pendingAudioPermResult = null
            }
        }
    }

    override fun onDestroy() {
        AdhanScreenVisibility.appWindowFocused = false
        AdhanScreenVisibility.appActivityResumed = false
        AdhanScreenVisibility.appInPictureInPicture = false
        setAdhanLockScreen(false)
        try { window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) } catch (_: Exception) {}
        try { unregisterReceiver(actionReceiver) } catch (_: Exception) {}
        unregisterRecConfigCallback()
        // مسجل/نقرة سبحة لا يعيشان بعد النشاط؛ ملف التسجيل يبقى
        // كما هو على القرص، لا يُحذف هنا.
        try {
            mediaRecorder?.stop()
        } catch (_: Exception) {}
        try { mediaRecorder?.release() } catch (_: Exception) {}
        mediaRecorder = null
        try { tasbihSoundPool?.release() } catch (_: Exception) {}
        tasbihSoundPool = null
        // AUD-24: إغلاق حقيقي لا إعادة تهيئة — المشغل والمسجل
        // يموتان مع النشاط، فلا تبقى حماية أمامية ولا إشعار
        // وسائط/تسجيل شبحي بأزرار ميتة إن عاشت العملية بعده.
        if (!isChangingConfigurations) {
            try {
                val nm = getSystemService(Context.NOTIFICATION_SERVICE)
                    as NotificationManager
                nm.cancel(9092)
                nm.cancel(9091)
            } catch (e: Exception) {
                android.util.Log.w("Thalab", "MainActivity: swallowed failure", e)
            }
            AudioForegroundService.stop(this, AudioForegroundService.MODE_PLAY)
            AudioForegroundService.stop(this, AudioForegroundService.MODE_REC)
            mediaSession?.isActive = false
        }
        mediaSession?.release()
        // مستمع إملاء/نتيجة كاميرا معلّقة لا يعيشان بعد النشاط.
        super.onDestroy()
    }
}
