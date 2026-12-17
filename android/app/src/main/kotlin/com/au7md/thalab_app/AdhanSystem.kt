package com.au7md.thalab_app


import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import java.io.File
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

// اختيار «تنبيه النظام الافتراضي» — لازم يطابق kNativeDefaultSound في Dart.
// نغمة إشعار قصيرة، لا الأذان الكامل.
private const val DEFAULT_SOUND = "__default__"

/**
 * 18 تسجيل مؤذن مدمجًا في res/raw يعمل أوفلاين (رفعها أحمد بنفسه
 * 2026-12-16): 13 لأي صلاة و5 أذان فجر للفجر فقط. المفتاح معرّف
 * الكتالوج في Dart والقيمة اسم مورد raw بلا امتداد؛ لازم تطابق
 * MuezzinCatalog.bundled وملفات res/raw فعليًا.
 */
private val BUNDLED_ADHAN = mapOf(
    "catalog_abdul_basit" to "abdul_basit_abdul_samad",
    "catalog_mustafa_ismail" to "mustafa_ismail",
    "catalog_minshawi" to "muhammad_siddiq_alminshawi",
    "catalog_ali_mulla" to "ali_bin_ahmed_almulla",
    "catalog_essam_bukhari" to "essam_bukhari",
    "catalog_afasy" to "mishary_alafasy",
    "catalog_hamza_majali" to "hamza_almajali",
    "catalog_ahmed_haddad" to "ahmed_alhaddad",
    "catalog_ibrahim_jabr" to "ibrahim_jabr",
    "catalog_naji_qazzaz" to "naji_qazzaz",
    "catalog_nasser_qatami" to "nasser_alqatami",
    "catalog_nour_eldin_maghribi" to "nour_eldin_hamza_almaghribi",
    "catalog_yasser_dosari" to "yasser_aldosari",
    "catalog_fajr_refaat" to "mohamed_refaat",
    "catalog_fajr_daghreeri" to "hamad_aldaghreeri",
    "catalog_fajr_afasy" to "fajr_mishary_alafasy",
    "catalog_fajr_mansour_zahrani" to "alfajr_mansour_alzahrani",
    "catalog_fajr_islam_sobhi" to "fajr_islam_sobhi"
)

/**
 * امتدادات ملفات الأذان المستوردة من المستخدم بصيغتها الحقيقية
 * (نفس قائمة UserAdhanSounds في Dart).
 */
private val ADHAN_FILE_EXTENSIONS = listOf("mp3", "m4a", "aac", "ogg", "wav", "flac")

/**
 * ملف صوت أذان على الجهاز لمعرّف مؤذن، أو null. المعرّف يأتي من
 * إعدادات محفوظة/نسخة مستوردة، فأي معرّف فيه فواصل مسار يُرفض حتى
 * لا يقرأ التشغيل ملفًا خارج مجلد الأذان.
 */
private fun adhanFileOnDevice(filesDir: File, muezzin: String): File? {
    if (muezzin.isEmpty() || muezzin.contains('/') || muezzin.contains('\\') ||
        muezzin.contains("..")
    ) return null
    val dir = File(filesDir, "adhan")
    for (ext in ADHAN_FILE_EXTENSIONS) {
        val f = File(dir, muezzin + "." + ext)
        if (f.exists() && f.length() > 0L) return f
    }
    return null
}

// =============================================================================
// نظام الأذان الأصلي (Native): منبه دقيق -> مستقبل -> خدمة أمامية تشغّل الصوت.
// يحترم وضع الصامت/الاهتزاز عبر AudioManager.ringerMode وقناة الإشعارات.
// =============================================================================

private const val TAG = "ThalabAdhan"

data class AdhanEntry(
    val id: Int,
    val whenMs: Long,
    val title: String,
    val body: String,
    val muezzin: String,
    val followRinger: Boolean,
    // قوة التنبيه 0 هادئ/1 عادي/2 أقوى + اهتزاز (إعدادات رفيق).
    val strength: Int = 1,
    val vibrate: Boolean = false,
    // مفتاح الصلاة (fajr..isha) لكتم مرة واحدة من ويدجت الصلاة
    // القادمة؛ فارغ لتجربة الأذان فلا تُكتم أبدًا.
    val prayerKey: String = ""
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("whenMs", whenMs)
        put("title", title)
        put("body", body)
        put("muezzin", muezzin)
        put("followRinger", followRinger)
        put("strength", strength)
        put("vibrate", vibrate)
        put("prayerKey", prayerKey)
    }

    companion object {
        fun fromJson(o: JSONObject) = AdhanEntry(
            o.getInt("id"),
            o.getLong("whenMs"),
            o.optString("title"),
            o.optString("body"),
            o.optString("muezzin"),
            o.optBoolean("followRinger", true),
            o.optInt("strength", 1),
            o.optBoolean("vibrate", false),
            o.optString("prayerKey")
        )
    }
}

/**
 * نية فتح المواقيت من إشعار الأذان: حمولة «prayer» يلتقطها
 * MainActivity ويمررها لـDart فتُفتح شاشة المواقيت نفسها.
 */
private fun prayerOpenIntent(ctx: Context): Intent =
    Intent(ctx, MainActivity::class.java).putExtra("thalab_payload", "prayer")

object AdhanScheduler {
    private const val PREFS = "thalab_adhan"
    private const val KEY_ENTRIES = "entries"
    const val ACTION_FIRE = "com.au7md.thalab_app.ADHAN_FIRE"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun load(ctx: Context): List<AdhanEntry> {
        val raw = prefs(ctx).getString(KEY_ENTRIES, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { AdhanEntry.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            Log.e(TAG, "load failed", e)
            emptyList()
        }
    }

    private fun save(ctx: Context, list: List<AdhanEntry>) {
        val arr = JSONArray()
        list.forEach { arr.put(it.toJson()) }
        prefs(ctx).edit().putString(KEY_ENTRIES, arr.toString()).apply()
    }

    private fun pending(ctx: Context, e: AdhanEntry, create: Boolean): PendingIntent? {
        val intent = Intent(ctx, AdhanReceiver::class.java).apply {
            action = ACTION_FIRE
            putExtra("id", e.id)
            putExtra("title", e.title)
            putExtra("body", e.body)
            putExtra("muezzin", e.muezzin)
            putExtra("followRinger", e.followRinger)
            putExtra("strength", e.strength)
            putExtra("vibrate", e.vibrate)
            putExtra("prayerKey", e.prayerKey)
        }
        val flags = if (create) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(ctx, e.id, intent, flags)
    }

    fun arm(ctx: Context, e: AdhanEntry) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pending(ctx, e, true) ?: return
        val showPi = PendingIntent.getActivity(
            ctx, 7, prayerOpenIntent(ctx),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // setAlarmClock: دقيق، يتجاوز Doze، ولا يحتاج إذن المنبهات الدقيقة.
        am.setAlarmClock(AlarmManager.AlarmClockInfo(e.whenMs, showPi), pi)
    }

    fun schedule(ctx: Context, entries: List<AdhanEntry>): Int {
        cancelAll(ctx)
        val now = System.currentTimeMillis()
        val future = entries.filter { it.whenMs > now }
        save(ctx, future)
        future.forEach { arm(ctx, it) }
        return future.size
    }

    fun rearm(ctx: Context) {
        val now = System.currentTimeMillis()
        val future = load(ctx).filter { it.whenMs > now }
        save(ctx, future)
        future.forEach { arm(ctx, it) }
    }

    fun cancelAll(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        load(ctx).forEach { e ->
            pending(ctx, e, false)?.let {
                am.cancel(it)
                it.cancel()
            }
        }
        // منبّه تجربة الأذان (9999) يُسلَّح بلا حفظ في القائمة،
        // فكان ينجو من الإلغاء الكلي ويطلق بعد إيقاف كل شيء.
        pending(
            ctx,
            AdhanEntry(TEST_ID, 0L, "", "", "", true),
            false
        )?.let {
            am.cancel(it)
            it.cancel()
        }
        save(ctx, emptyList())
    }

    /** معرّف منبّه تجربة الأذان؛ خارج نطاق معرّفات الجدولة الحقيقية. */
    const val TEST_ID = 9999
}

class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // كتم مرة واحدة من ويدجت الصلاة القادمة: الأذان نفسه لا
        // يُشغَّل لهذه الصلاة اليوم، والإعداد الدائم لا يُمسّ.
        val prayerKey = intent.getStringExtra("prayerKey") ?: ""
        if (prayerKey.isNotEmpty() &&
            ThalabWidgetStore.isPrayerMutedOnce(context, prayerKey)
        ) {
            return
        }
        val title = intent.getStringExtra("title") ?: ThalabLocale.pick(context, "الأذان", "Adhan")
        val body = intent.getStringExtra("body") ?: ""
        val svc = Intent(context, AdhanService::class.java).apply {
            action = AdhanService.ACTION_PLAY
            intent.extras?.let { putExtras(it) }
        }
        try {
            ContextCompat.startForegroundService(context, svc)
        } catch (e: Exception) {
            Log.e(TAG, "startForegroundService failed", e)
            AdhanService.postFallback(context, title, body)
        }
    }
}

class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            AdhanScheduler.rearm(context)
        } catch (e: Exception) {
            Log.e(TAG, "rearm failed", e)
        }
    }
}

class AdhanService : Service() {
    companion object {
        const val ACTION_PLAY = "com.au7md.thalab_app.ADHAN_PLAY"
        const val ACTION_STOP = "com.au7md.thalab_app.ADHAN_STOP"
        const val CHANNEL_ID = "thalab_adhan_native_v1"
        const val FALLBACK_CHANNEL_ID = "thalab_adhan_fallback_v1"
        const val NOTIF_ID = 7001

        fun ensureChannels(ctx: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val main = NotificationChannel(CHANNEL_ID, ThalabLocale.pick(ctx, "الأذان", "Adhan"), NotificationManager.IMPORTANCE_HIGH).apply {
                description = ThalabLocale.pick(ctx, "تشغيل الأذان في وقته (يحترم وضع الصامت)", "Plays the adhan on time (respects silent mode)")
                setSound(null, null)
                enableVibration(true)
            }
            nm.createNotificationChannel(main)
            val fb = NotificationChannel(FALLBACK_CHANNEL_ID, ThalabLocale.pick(ctx, "الأذان (احتياطي)", "Adhan (fallback)"), NotificationManager.IMPORTANCE_HIGH).apply {
                description = ThalabLocale.pick(ctx, "يُستعمل فقط إذا منع النظام تشغيل خدمة الأذان", "Used only if the system blocks the adhan service")
            }
            nm.createNotificationChannel(fb)
        }

        fun postFallback(ctx: Context, title: String, body: String) {
            ensureChannels(ctx)
            val open = PendingIntent.getActivity(
                ctx, 8, prayerOpenIntent(ctx),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val n = NotificationCompat.Builder(ctx, FALLBACK_CHANNEL_ID)
                .setSmallIcon(ctx.applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(body)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(open)
                .build()
            try {
                NotificationManagerCompat.from(ctx).notify(NOTIF_ID + 1, n)
            } catch (e: SecurityException) {
                Log.e(TAG, "no notification permission", e)
            }
        }
    }

    private var player: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private var curTitle = ""
    private var curBody = ""
    private var useRinger = true
    private var strength = 1
    private var vibrate = false

    // انتظار تحويل الموبايل من صامت لعادي أثناء الأذان
    private var pendingMuezzin: String = ""
    private var waitingForNormal = false
    private var ringerReceiver: BroadcastReceiver? = null
    private val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val waitTimeout = Runnable { finish(keepNotification = true) }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            finish(keepNotification = false)
            return START_NOT_STICKY
        }
        curTitle = intent?.getStringExtra("title") ?: ThalabLocale.pick(this, "الأذان", "Adhan")
        curBody = intent?.getStringExtra("body") ?: ""
        val muezzin = intent?.getStringExtra("muezzin") ?: ""
        useRinger = intent?.getBooleanExtra("followRinger", true) ?: true
        strength = (intent?.getIntExtra("strength", 1) ?: 1).coerceIn(0, 2)
        vibrate = intent?.getBooleanExtra("vibrate", false) ?: false

        ensureChannels(this)
        cleanup() // لو كان أذان سابق يعمل

        try {
            val n = buildNotification(withStop = true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(NOTIF_ID, n)
            }
        } catch (e: Exception) {
            Log.e(TAG, "startForeground failed", e)
            postFallback(this, curTitle, curBody)
            stopSelf()
            return START_NOT_STICKY
        }

        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "thalab:adhan").apply {
                acquire(10 * 60 * 1000L)
            }
        } catch (e: Exception) {
            Log.e(TAG, "wakelock failed", e)
        }

        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (useRinger && audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) {
            // صامت أو اهتزاز: الخدمة تبقى حيّة وتنتظر تحويل الموبايل لوضع الصوت العادي.
            Log.i(TAG, "ringer not normal -> waiting for normal mode")
            waitForNormalMode(muezzin)
            return START_NOT_STICKY
        }

        play(muezzin)
        return START_NOT_STICKY
    }

    private fun waitForNormalMode(muezzin: String) {
        pendingMuezzin = muezzin
        waitingForNormal = true
        curBody = ThalabLocale.pick(this, "الموبايل صامت: حوّله للوضع العادي ليُسمع الأذان", "Phone is silent: switch to normal mode to hear the adhan")
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .notify(NOTIF_ID, buildNotification(withStop = true))
        registerRingerListener()
        // لو استمر الصمت أكثر من 10 دقائق نغلق الأذان (مدة الأذان نفسها أقل من ذلك).
        mainHandler.postDelayed(waitTimeout, 10 * 60 * 1000L)
    }

    private fun registerRingerListener() {
        if (ringerReceiver != null) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action != AudioManager.RINGER_MODE_CHANGED_ACTION) return
                val mode = intent.getIntExtra(AudioManager.EXTRA_RINGER_MODE, -1)
                if (mode == AudioManager.RINGER_MODE_NORMAL && waitingForNormal) {
                    waitingForNormal = false
                    mainHandler.removeCallbacks(waitTimeout)
                    Log.i(TAG, "ringer back to normal -> playing adhan")
                    play(pendingMuezzin)
                } else if (player != null) {
                    applyRingerToPlayer(mode)
                }
            }
        }
        ContextCompat.registerReceiver(
            this,
            r,
            IntentFilter(AudioManager.RINGER_MODE_CHANGED_ACTION),
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
        ringerReceiver = r
    }

    private fun unregisterRingerListener() {
        ringerReceiver?.let {
            try { unregisterReceiver(it) } catch (_: Exception) {}
        }
        ringerReceiver = null
        waitingForNormal = false
        mainHandler.removeCallbacks(waitTimeout)
    }

    /// مستوى صوت الأذان الذي يحدده المستخدم (0..100)، يحفظه واجهة الإعدادات.
    private fun adhanVolume(): Float {
        val base = try {
            val p = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val pct = p.getLong("flutter.adhan_volume_pct", 100L).coerceIn(0L, 100L)
            pct / 100f
        } catch (e: Exception) {
            1f
        }
        // هادئ: نصف مستوى المستخدم؛ أقوى: كامل بغض النظر عن المنزلق.
        return when (strength) {
            0 -> base * 0.5f
            2 -> 1f
            else -> base
        }
    }

    private fun vibrateNow() {
        if (!vibrate && strength < 2) return
        try {
            val pattern = longArrayOf(0, 400, 200, 400, 200, 600)
            val effect = VibrationEffect.createWaveform(pattern, -1)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                (getSystemService(Context.VIBRATOR_SERVICE) as Vibrator).vibrate(effect)
            }
        } catch (e: Exception) {
            Log.e(TAG, "vibrate failed", e)
        }
    }

    /// الكتم الفوري أثناء الأذان: صامت/اهتزاز يكتم، وعادي يرجّع الصوت ويكمل من حيث وقف.
    private fun applyRingerToPlayer(mode: Int) {
        val mp = player ?: return
        try {
            if (mode == AudioManager.RINGER_MODE_NORMAL) {
                val v = adhanVolume()
                mp.setVolume(v, v)
            } else {
                mp.setVolume(0f, 0f)
            }
        } catch (e: Exception) {
            Log.e(TAG, "setVolume failed", e)
        }
    }

    private fun play(muezzin: String) {
        try {
            // قناة المنبّه بدل الإشعارات: صوت الإشعارات قد يبقى صفراً بعد الخروج من الصامت،
            // أما المنبّه فله مستوى صوت مستقل. البوابة على وضع الرنين تتم قبل هذه الدالة.
            val attrs = AudioAttributes.Builder()
                .setUsage(if (useRinger && strength < 2) AudioAttributes.USAGE_NOTIFICATION else AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            requestFocus(attrs)

            val mp = MediaPlayer()
            mp.setAudioAttributes(attrs)
            if (!setAdhanSource(mp, muezzin, attrs)) {
                Log.w(TAG, "no adhan source for '" + muezzin + "' -> default sound")
                mp.setDataSource(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            }
            mp.setOnCompletionListener { finish(keepNotification = true) }
            mp.setOnErrorListener { _, what, extra ->
                Log.e(TAG, "player error " + what + "/" + extra)
                finish(keepNotification = true)
                true
            }
            mp.setOnPreparedListener {
                val v = adhanVolume()
                it.setVolume(v, v)
                it.start()
                vibrateNow()
            }
            if (useRinger) registerRingerListener()
            mp.prepareAsync()
            player = mp
        } catch (e: Exception) {
            Log.e(TAG, "play failed", e)
            finish(keepNotification = true)
        }
    }

    /**
     * يحدد مصدر صوت الأذان:
     * 0) اختيار «تنبيه النظام الافتراضي» الصريح: نغمة إشعار قصيرة
     * 1) ملف مستورد من المستخدم في filesDir/adhan/<id>.<ext>
     * أي معرّف آخر (اختيار قديم من إصدار سابق، أو فارغ، أو ملف
     * تالف/غائب) يرجع false فيشغّل [play] نغمة إشعار النظام —
     * الأذان لا يغيب ولا ينهار أبدًا.
     */
    private fun setAdhanSource(mp: MediaPlayer, muezzin: String, attrs: AudioAttributes): Boolean {
        if (muezzin == DEFAULT_SOUND) {
            return try {
                mp.setDataSource(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
                true
            } catch (e: Exception) {
                Log.w(TAG, "default notification sound unreadable", e)
                false
            }
        }
        val rawName = BUNDLED_ADHAN[muezzin]
        if (rawName != null) {
            val resId = resources.getIdentifier(rawName, "raw", packageName)
            if (resId != 0) {
                return try {
                    val afd = resources.openRawResourceFd(resId)
                    mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    afd.close()
                    true
                } catch (e: Exception) {
                    Log.w(TAG, "bundled adhan unreadable: " + muezzin, e)
                    resetPlayer(mp, attrs)
                    false
                }
            }
        }
        if (muezzin.isNotEmpty()) {
            val file = adhanFileOnDevice(filesDir, muezzin)
            if (file != null) {
                try {
                    mp.setDataSource(file.absolutePath)
                    return true
                } catch (e: Exception) {
                    Log.w(TAG, "adhan file unreadable: " + file.absolutePath, e)
                    resetPlayer(mp, attrs)
                }
            }
        }
        return false
    }

    // setDataSource الفاشل يترك المشغّل في حالة خطأ؛ إعادة الضبط تعيده
    // لخامل، وخصائص الصوت لازم تتضبط من جديد بعدها.
    private fun resetPlayer(mp: MediaPlayer, attrs: AudioAttributes) {
        try { mp.reset() } catch (_: Exception) {}
        try { mp.setAudioAttributes(attrs) } catch (_: Exception) {}
    }

    private fun requestFocus(attrs: AudioAttributes) {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attrs)
                .build()
            focusRequest = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_NOTIFICATION, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun abandonFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { am.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
    }

    private fun buildNotification(withStop: Boolean): Notification {
        val open = PendingIntent.getActivity(
            this, 8, prayerOpenIntent(this),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val b = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(curTitle)
            .setContentText(curBody)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(open)
        if (withStop) {
            val stop = PendingIntent.getService(
                this, 9, Intent(this, AdhanService::class.java).setAction(ACTION_STOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            b.addAction(0, ThalabLocale.pick(this, "إيقاف الأذان", "Stop adhan"), stop)
        }
        return b.build()
    }

    private fun cleanup() {
        unregisterRingerListener()
        try { player?.stop() } catch (_: Exception) {}
        try { player?.release() } catch (_: Exception) {}
        player = null
        try { abandonFocus() } catch (_: Exception) {}
        try { wakeLock?.let { if (it.isHeld) it.release() } } catch (_: Exception) {}
        wakeLock = null
    }

    private fun finish(keepNotification: Boolean) {
        cleanup()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(Service.STOP_FOREGROUND_DETACH)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(false)
        }
        if (keepNotification) {
            nm.notify(NOTIF_ID, buildNotification(withStop = false))
        } else {
            nm.cancel(NOTIF_ID)
        }
        stopSelf()
    }

    override fun onDestroy() {
        cleanup()
        super.onDestroy()
    }
}

// =============================================================================
// القناة بين Dart و Native
// =============================================================================
object AdhanChannel {
    private const val NAME = "com.au7md.thalab_app/adhan"

    fun register(engine: FlutterEngine, host: Context) {
        val ctx = host.applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, NAME).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "schedule" -> {
                        val list = call.argument<List<Map<String, Any?>>>("entries") ?: emptyList()
                        val entries = list.map { m ->
                            AdhanEntry(
                                id = (m["id"] as Number).toInt(),
                                whenMs = (m["whenMs"] as Number).toLong(),
                                title = m["title"] as? String ?: "",
                                body = m["body"] as? String ?: "",
                                muezzin = m["muezzin"] as? String ?: "",
                                followRinger = m["followRinger"] as? Boolean ?: true,
                                strength = (m["strength"] as? Number)?.toInt() ?: 1,
                                vibrate = m["vibrate"] as? Boolean ?: false,
                                prayerKey = m["prayerKey"] as? String ?: ""
                            )
                        }
                        result.success(AdhanScheduler.schedule(ctx, entries))
                    }
                    "cancelAll" -> {
                        AdhanScheduler.cancelAll(ctx)
                        result.success(true)
                    }
                    "scheduleTest" -> {
                        val delay = (call.argument<Number>("delaySeconds") ?: 10).toLong()
                        val e = AdhanEntry(
                            id = AdhanScheduler.TEST_ID,
                            whenMs = System.currentTimeMillis() + delay * 1000L,
                            title = call.argument<String>("title") ?: ThalabLocale.pick(ctx, "تجربة الأذان", "Adhan test"),
                            body = call.argument<String>("body") ?: "",
                            muezzin = call.argument<String>("muezzin") ?: "",
                            followRinger = call.argument<Boolean>("followRinger") ?: true,
                            strength = call.argument<Number>("strength")?.toInt() ?: 1,
                            vibrate = call.argument<Boolean>("vibrate") ?: false
                        )
                        AdhanScheduler.arm(ctx, e)
                        result.success(true)
                    }
                    "playNow" -> {
                        val svc = Intent(ctx, AdhanService::class.java).apply {
                            action = AdhanService.ACTION_PLAY
                            putExtra("title", call.argument<String>("title") ?: ThalabLocale.pick(ctx, "تجربة الأذان", "Adhan test"))
                            putExtra("body", call.argument<String>("body") ?: "")
                            putExtra("muezzin", call.argument<String>("muezzin") ?: "")
                            putExtra("followRinger", call.argument<Boolean>("followRinger") ?: true)
                            putExtra("strength", call.argument<Number>("strength")?.toInt() ?: 1)
                            putExtra("vibrate", call.argument<Boolean>("vibrate") ?: false)
                        }
                        ContextCompat.startForegroundService(ctx, svc)
                        result.success(true)
                    }
                    "stop" -> {
                        ctx.stopService(Intent(ctx, AdhanService::class.java))
                        (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                            .cancel(AdhanService.NOTIF_ID)
                        result.success(true)
                    }
                    "diagnostics" -> result.success(diagnostics(ctx, call.argument<List<String>>("muezzinIds") ?: emptyList()))
                    "openBatterySettings" -> result.success(openBattery(ctx))
                    "openAutoStart" -> result.success(openAutoStart(ctx))
                    "openAppSettings" -> result.success(openAppSettings(ctx))
                    "openExactAlarmSettings" -> result.success(openExactAlarm(ctx))
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                Log.e(TAG, "channel error: " + call.method, e)
                result.error("ADHAN_ERR", e.message, null)
            }
        }
    }

    private fun diagnostics(ctx: Context, muezzinIds: List<String>): HashMap<String, Any?> {
        val out = HashMap<String, Any?>()
        out["notificationsEnabled"] = NotificationManagerCompat.from(ctx).areNotificationsEnabled()

        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        out["canExact"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) am.canScheduleExactAlarms() else true

        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        out["batteryIgnored"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            pm.isIgnoringBatteryOptimizations(ctx.packageName)
        } else true

        val audio = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        out["ringer"] = when (audio.ringerMode) {
            AudioManager.RINGER_MODE_NORMAL -> "normal"
            AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
            else -> "silent"
        }

        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        out["dnd"] = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL
        } else false

        // المنبّهات التي أطلقت وانتهت تبقى في القائمة المحفوظة
        // حتى إعادة الجدولة؛ التشخيص يعرض القادمة فقط وإلا بدا
        // العدد منتفخًا وأقرب منبّه في الماضي.
        val nowMs = System.currentTimeMillis()
        val entries = AdhanScheduler.load(ctx).filter { it.whenMs > nowMs }
        out["scheduledCount"] = entries.size
        out["nextAlarmMs"] = entries.minByOrNull { it.whenMs }?.whenMs ?: 0L

        val files = HashMap<String, Boolean>()
        muezzinIds.forEach {
            files[it] = BUNDLED_ADHAN.containsKey(it) || adhanFileOnDevice(ctx.filesDir, it) != null
        }
        out["fileFound"] = files

        out["device"] = Build.MANUFACTURER + " " + Build.MODEL
        out["sdk"] = Build.VERSION.SDK_INT
        return out
    }

    private fun start(ctx: Context, i: Intent): Boolean = try {
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
        true
    } catch (e: Exception) {
        false
    }

    private fun openAppSettings(ctx: Context): Boolean =
        start(ctx, Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + ctx.packageName)))

    private fun openBattery(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            if (start(ctx, Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + ctx.packageName)))) return true
            if (start(ctx, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))) return true
        }
        return openAppSettings(ctx)
    }

    private fun openExactAlarm(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return start(ctx, Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:" + ctx.packageName)))
        }
        return false
    }

    // شاشات "التشغيل التلقائي" الخاصة بـ Oppo / ColorOS / Realme
    private fun openAutoStart(ctx: Context): Boolean {
        val candidates = listOf(
            "com.coloros.safecenter" to "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.startupapp.StartupAppListActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.permission.startupapp.StartupAppListActivity",
            "com.oppo.safe" to "com.oppo.safe.permission.startup.StartupAppListActivity",
            "com.coloros.oppoguardelf" to "com.coloros.powermanager.fuelgaue.PowerUsageModelActivity"
        )
        for (c in candidates) {
            val i = Intent().setComponent(ComponentName(c.first, c.second))
            if (start(ctx, i)) return true
        }
        return false
    }
}
