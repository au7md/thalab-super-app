package com.au7md.thalab_app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar

private const val ALARM_TAG = "ThalabAlarm"
private const val ALARM_PREFS = "thalab_alarm"
private const val ALARM_ENTRIES = "entries"
private const val ALARM_EVENTS = "events"
private const val ALARM_RINGING = "ringing"
private const val ALARM_CHANNEL_ID = "thalab_alarm_ringing"
// معرّف قناة قديم باقٍ كما هو حتى لا تتكرر القناة عند المستخدم؛
// اسمها المعروض الآن «منبّه فائت» لا تذكير نوم.
private const val ALARM_MISSED_CHANNEL_ID = "thalab_alarm_bedtime"
private const val ALARM_NOTIFICATION_ID = 730001
private const val ALARM_MISSED_NOTIFICATION_ID = 730002

data class AlarmEntry(
    val occurrenceId: Int,
    val alarmId: String,
    val kind: String,
    val whenMs: Long,
    val wall: String = "",
    val title: String,
    val body: String,
    val soundKind: String,
    val soundValue: String,
    val gradualVolume: Boolean,
    val sunrise: Boolean,
    val vibration: String,
    val snoozeMinutes: Int,
    val snoozeMax: Int,
    val snoozeCount: Int,
    val challenge: String,
    val wakeConfirmation: Boolean,
    val stopLabel: String,
    val snoozeLabel: String,
    val confirmTitle: String,
    val confirmBody: String,
    val confirmLabel: String,
    val volumePct: Int = 100
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("occurrenceId", occurrenceId); put("alarmId", alarmId)
        put("kind", kind); put("whenMs", whenMs); put("wall", wall)
        put("title", title)
        put("body", body); put("soundKind", soundKind)
        put("soundValue", soundValue); put("gradualVolume", gradualVolume)
        put("volumePct", volumePct)
        put("sunrise", sunrise); put("vibration", vibration)
        put("snoozeMinutes", snoozeMinutes); put("snoozeMax", snoozeMax)
        put("snoozeCount", snoozeCount); put("challenge", challenge)
        put("wakeConfirmation", wakeConfirmation); put("stopLabel", stopLabel)
        put("snoozeLabel", snoozeLabel); put("confirmTitle", confirmTitle)
        put("confirmBody", confirmBody); put("confirmLabel", confirmLabel)
    }

    companion object {
        fun fromJson(o: JSONObject) = AlarmEntry(
            occurrenceId = o.optInt("occurrenceId"),
            alarmId = o.optString("alarmId"),
            kind = o.optString("kind", "alarm"),
            whenMs = o.optLong("whenMs"),
            wall = o.optString("wall"),
            title = o.optString("title"),
            body = o.optString("body"),
            soundKind = o.optString("soundKind", "raw"),
            soundValue = o.optString("soundValue", "alarm_marimba_morning"),
            gradualVolume = o.optBoolean("gradualVolume", true),
            volumePct = o.optInt("volumePct", 100).coerceIn(10, 100),
            sunrise = o.optBoolean("sunrise", true),
            vibration = o.optString("vibration", "pulse"),
            snoozeMinutes = o.optInt("snoozeMinutes", 5).coerceIn(0, 30),
            snoozeMax = o.optInt("snoozeMax", 3).coerceIn(0, 10),
            snoozeCount = o.optInt("snoozeCount", 0).coerceIn(0, 10),
            challenge = o.optString("challenge", "none"),
            wakeConfirmation = o.optBoolean("wakeConfirmation", false),
            stopLabel = o.optString("stopLabel"),
            snoozeLabel = o.optString("snoozeLabel"),
            confirmTitle = o.optString("confirmTitle"),
            confirmBody = o.optString("confirmBody"),
            confirmLabel = o.optString("confirmLabel")
        )

        fun fromMap(m: Map<*, *>): AlarmEntry {
            fun s(k: String, d: String = "") = (m[k] as? String) ?: d
            fun i(k: String, d: Int = 0) = (m[k] as? Number)?.toInt() ?: d
            fun l(k: String) = (m[k] as? Number)?.toLong() ?: 0L
            fun b(k: String, d: Boolean = false) = (m[k] as? Boolean) ?: d
            return AlarmEntry(
                occurrenceId = i("occurrenceId"), alarmId = s("alarmId"),
                kind = s("kind", "alarm"), whenMs = l("whenMs"),
                wall = s("wall"),
                title = s("title"), body = s("body"),
                soundKind = s("soundKind", "raw"),
                soundValue = s("soundValue", "alarm_marimba_morning"),
                gradualVolume = b("gradualVolume", true),
                volumePct = i("volumePct", 100).coerceIn(10, 100),
                sunrise = b("sunrise", true), vibration = s("vibration", "pulse"),
                snoozeMinutes = i("snoozeMinutes", 5).coerceIn(0, 30),
                snoozeMax = i("snoozeMax", 3).coerceIn(0, 10),
                snoozeCount = i("snoozeCount").coerceIn(0, 10),
                challenge = s("challenge", "none"),
                wakeConfirmation = b("wakeConfirmation"),
                stopLabel = s("stopLabel"), snoozeLabel = s("snoozeLabel"),
                confirmTitle = s("confirmTitle"), confirmBody = s("confirmBody"),
                confirmLabel = s("confirmLabel")
            )
        }
    }
}

object AlarmScheduler {
    const val ACTION_FIRE = "com.au7md.thalab_app.ALARM_FIRE"
    const val ACTION_STOP = "com.au7md.thalab_app.ALARM_STOP"
    const val ACTION_SNOOZE = "com.au7md.thalab_app.ALARM_SNOOZE"

    private fun prefs(ctx: Context) =
        ctx.getSharedPreferences(ALARM_PREFS, Context.MODE_PRIVATE)

    fun load(ctx: Context): List<AlarmEntry> {
        val raw = prefs(ctx).getString(ALARM_ENTRIES, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { AlarmEntry.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "load entries failed", e)
            emptyList()
        }
    }

    private fun save(ctx: Context, entries: List<AlarmEntry>) {
        val arr = JSONArray()
        entries.forEach { arr.put(it.toJson()) }
        prefs(ctx).edit().putString(ALARM_ENTRIES, arr.toString()).commit()
    }

    private fun pending(ctx: Context, e: AlarmEntry, create: Boolean): PendingIntent? {
        val intent = Intent(ctx, AlarmReceiver::class.java).apply {
            action = ACTION_FIRE
            putExtra("occurrenceId", e.occurrenceId)
            putExtra("entry", e.toJson().toString())
        }
        val flags = if (create) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(ctx, e.occurrenceId, intent, flags)
    }

    private fun arm(ctx: Context, e: AlarmEntry) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pending(ctx, e, true) ?: return
        val showIntent = Intent(ctx, MainActivity::class.java)
            .putExtra("thalab_payload", "alarm")
        val showPi = PendingIntent.getActivity(
            ctx, 730003, showIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(e.whenMs, showPi), pi)
        } catch (ex: Exception) {
            Log.e(ALARM_TAG, "setAlarmClock failed ${e.occurrenceId}", ex)
            try {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.whenMs, pi)
            } catch (ex2: Exception) {
                Log.e(ALARM_TAG, "setExact failed ${e.occurrenceId}", ex2)
                try {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.whenMs, pi)
                } catch (ex3: Exception) {
                    Log.e(ALARM_TAG, "setAndAllowWhileIdle failed ${e.occurrenceId}", ex3)
                }
            }
        }
    }

    private fun cancel(ctx: Context, entries: List<AlarmEntry>) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        entries.forEach { e ->
            pending(ctx, e, false)?.let {
                am.cancel(it)
                it.cancel()
            }
        }
    }

    fun sync(
        ctx: Context,
        incoming: List<AlarmEntry>,
        alarmIds: Set<String>? = null,
        cancelTransientIds: Set<String> = emptySet()
    ): Int {
        val now = System.currentTimeMillis()
        val old = load(ctx)
        // الغفوة/التأكيد الجاريان لا تلغيهما مزامنة عادية، لكن
        // حذف المنبّه أو إطفاءه أو استعادة نسخة بدونه يلغيهما:
        // كان منبّه محذوف يرنّ من غفوته بعد حذفه. المستحق منهما
        // للتو (جهاز كان مغلقًا) يبقى ضمن مهلة الرنين المتأخر
        // فيرنّ فورًا بدل أن تحذفه المزامنة.
        val lateWindowMs = 15 * 60 * 1000L
        val transient = old.filter {
            (it.kind == "snooze" || it.kind == "confirm") &&
                it.whenMs > now - lateWindowMs &&
                (alarmIds == null || it.alarmId in alarmIds) &&
                it.alarmId !in cancelTransientIds
        }
        // موعد «مرة واحدة»/بتاريخ استحق للتو ولم يرنّ بعد (إقلاع
        // متأخر): المزامنة القادمة من Dart لا تحمله لأنه ماضٍ،
        // فكان يُلغى قبل رنينه. يبقى إن لم يأتِ بديل له لنفس
        // المنبّه (تعديل الوقت يأتي بموعد جديد فيُلغى القديم).
        // ما رنّ فعلًا حذفه المستقبِل من القائمة فلا يعود.
        val justDue = old.filter { entry ->
            entry.kind == "alarm" && entry.whenMs <= now &&
                now - entry.whenMs <= lateWindowMs &&
                (alarmIds == null || entry.alarmId in alarmIds) &&
                entry.alarmId !in cancelTransientIds &&
                incoming.none { it.alarmId == entry.alarmId && it.kind == "alarm" }
        }
        cancel(ctx, old.filterNot { it in transient || it in justDue })
        val future = (incoming + transient + justDue)
            .filter {
                (it.whenMs > now || it in transient || it in justDue) &&
                    it.occurrenceId != 0
            }
            .distinctBy { it.occurrenceId }
            .sortedBy { it.whenMs }
        save(ctx, future)
        future.forEach { arm(ctx, it) }
        return future.size
    }

    fun add(ctx: Context, entry: AlarmEntry) {
        val future = (load(ctx).filter { it.occurrenceId != entry.occurrenceId } + entry)
            .filter { it.whenMs > System.currentTimeMillis() }
            .sortedBy { it.whenMs }
        save(ctx, future)
        arm(ctx, entry)
    }

    fun remove(ctx: Context, occurrenceId: Int) {
        val old = load(ctx)
        cancel(ctx, old.filter { it.occurrenceId == occurrenceId })
        save(ctx, old.filter { it.occurrenceId != occurrenceId })
    }

    /** لحظة وقت الحائط المحلي الحالي: بعد تغيير المنطقة الزمنية
     *  يرنّ المنبّه بساعة الحائط نفسها لا بلحظة المنطقة القديمة.
     *  الغفوة/التأكيد نسبيان فلا يُعاد حسابهما. */
    private fun wallEpoch(e: AlarmEntry): Long {
        if (e.kind != "alarm" || e.wall.isEmpty()) {
            return e.whenMs
        }
        return try {
            val dateTime = e.wall.substringBefore('.')
            val (date, time) = dateTime.split('T')
            val (y, mo, d) = date.split('-').map { it.toInt() }
            val parts = time.split(':').map { it.toInt() }
            Calendar.getInstance().apply {
                clear()
                set(y, mo - 1, d, parts[0], parts[1], parts.getOrElse(2) { 0 })
            }.timeInMillis
        } catch (ex: Exception) {
            Log.w(ALARM_TAG, "wall parse failed ${e.occurrenceId}", ex)
            e.whenMs
        }
    }

    fun rearm(ctx: Context) {
        val now = System.currentTimeMillis()
        // موعد فات أثناء إغلاق الجهاز/تغيير الساعة بمهلة قصيرة
        // يرنّ فورًا (المستقبِل يرفض الأقدم من ١٥ دقيقة) بدل أن
        // يُحذف بصمت.
        val kept = load(ctx).map { it.copy(whenMs = wallEpoch(it)) }.filter {
            // تذكيرات النوم القديمة لا تُعاد جدولتها بعد حذفها.
            it.kind != "bedtime" &&
                (it.whenMs > now || now - it.whenMs <= 15 * 60 * 1000L)
        }
        save(ctx, kept)
        kept.forEach { arm(ctx, it) }
    }

    fun recordEvent(ctx: Context, alarmId: String, action: String, snoozeCount: Int) {
        try {
            val raw = prefs(ctx).getString(ALARM_EVENTS, "[]") ?: "[]"
            val arr = JSONArray(raw)
            arr.put(JSONObject().apply {
                put("alarmId", alarmId)
                put("atMs", System.currentTimeMillis())
                put("action", action)
                put("snoozeCount", snoozeCount)
            })
            while (arr.length() > 365) arr.remove(0)
            prefs(ctx).edit().putString(ALARM_EVENTS, arr.toString()).commit()
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "record event failed", e)
        }
    }

    fun consumeEvents(ctx: Context): List<Map<String, Any>> {
        val raw = prefs(ctx).getString(ALARM_EVENTS, "[]") ?: "[]"
        prefs(ctx).edit().putString(ALARM_EVENTS, "[]").commit()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map {
                val o = arr.getJSONObject(it)
                mapOf<String, Any>(
                    "alarmId" to o.optString("alarmId"),
                    "atMs" to o.optLong("atMs"),
                    "action" to o.optString("action"),
                    "snoozeCount" to o.optInt("snoozeCount")
                )
            }
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "consume events failed", e)
            emptyList()
        }
    }

    fun setRinging(ctx: Context, entry: AlarmEntry?) {
        val edit = prefs(ctx).edit()
        if (entry == null) edit.remove(ALARM_RINGING)
        else edit.putString(ALARM_RINGING, entry.toJson().toString())
        edit.commit()
    }

    fun ringing(ctx: Context): AlarmEntry? {
        val raw = prefs(ctx).getString(ALARM_RINGING, null) ?: return null
        return try {
            AlarmEntry.fromJson(JSONObject(raw))
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "ringing parse failed", e)
            null
        }
    }
}

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            AlarmScheduler.ACTION_STOP -> {
                context.startService(
                    Intent(context, AlarmService::class.java)
                        .setAction(AlarmScheduler.ACTION_STOP)
                )
                return
            }
            AlarmScheduler.ACTION_SNOOZE -> {
                context.startService(
                    Intent(context, AlarmService::class.java)
                        .setAction(AlarmScheduler.ACTION_SNOOZE)
                )
                return
            }
        }
        val raw = intent.getStringExtra("entry") ?: return
        val entry = try {
            AlarmEntry.fromJson(JSONObject(raw))
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "fire entry parse failed", e)
            return
        }
        AlarmScheduler.remove(context, entry.occurrenceId)
        // تذكير نوم قديم مجدول قبل حذف الميزة: يُلغى صامتًا
        // ولا يتحول لرنين منبّه.
        if (entry.kind == "bedtime") return
        if (System.currentTimeMillis() - entry.whenMs > 15 * 60 * 1000L) {
            Log.w(ALARM_TAG, "stale alarm ignored ${entry.occurrenceId}")
            AlarmScheduler.recordEvent(
                context, entry.alarmId, "missed", entry.snoozeCount
            )
            AlarmNotifier.showMissed(context, entry)
            AlarmScheduler.rearm(context)
            return
        }
        val service = Intent(context, AlarmService::class.java).apply {
            action = AlarmScheduler.ACTION_FIRE
            putExtra("entry", raw)
        }
        try {
            ContextCompat.startForegroundService(context, service)
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "foreground alarm service failed", e)
            AlarmNotifier.showMissed(context, entry)
        }
    }
}

class AlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AlarmScheduler.rearm(context)
    }
}

object AlarmNotifier {
    fun ensureChannels(ctx: Context) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(
                    ALARM_CHANNEL_ID,
                    ThalabLocale.pick(ctx, "منبّه الثعلب", "Fox Alarm"),
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = ThalabLocale.pick(
                        ctx, "رنين المنبّه وشاشته", "Alarm ringing and screen"
                    )
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
            )
            nm.createNotificationChannel(
                NotificationChannel(
                    ALARM_MISSED_CHANNEL_ID,
                    ThalabLocale.pick(ctx, "منبّه فائت", "Missed alarm"),
                    NotificationManager.IMPORTANCE_DEFAULT
                )
            )
        }
    }

    private fun openIntent(ctx: Context, entry: AlarmEntry): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java).apply {
            putExtra(
                "thalab_payload",
                "alarm:${entry.alarmId}:${entry.whenMs}:${entry.kind}"
            )
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        }
        return PendingIntent.getActivity(
            ctx, entry.occurrenceId, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun actionIntent(ctx: Context, action: String, id: Int): PendingIntent {
        val intent = Intent(ctx, AlarmReceiver::class.java).setAction(action)
        return PendingIntent.getBroadcast(
            ctx, id, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    fun ringing(ctx: Context, entry: AlarmEntry): Notification {
        ensureChannels(ctx)
        val confirm = entry.kind == "confirm"
        val builder = NotificationCompat.Builder(ctx, ALARM_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(if (confirm) entry.confirmTitle else entry.title)
            .setContentText(if (confirm) entry.confirmBody else entry.body)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(openIntent(ctx, entry))
            .setFullScreenIntent(openIntent(ctx, entry), true)
        if (entry.snoozeMax > entry.snoozeCount && entry.snoozeMinutes > 0) {
            builder.addAction(
                0, entry.snoozeLabel,
                actionIntent(ctx, AlarmScheduler.ACTION_SNOOZE, 730010)
            )
        }
        // مع تحدّي لا زر إيقاف مباشر في الإشعار؛ الحل في شاشة الرنين.
        if (entry.challenge == "none" || confirm) {
            builder.addAction(
                0,
                if (confirm) entry.confirmLabel else entry.stopLabel,
                actionIntent(ctx, AlarmScheduler.ACTION_STOP, 730011)
            )
        }
        return builder.build()
    }

    fun preview(ctx: Context, entry: AlarmEntry): Notification {
        ensureChannels(ctx)
        return NotificationCompat.Builder(ctx, ALARM_MISSED_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(entry.title)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setContentIntent(
                PendingIntent.getActivity(
                    ctx, 730013,
                    Intent(ctx, MainActivity::class.java)
                        .putExtra("thalab_payload", "alarm"),
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        PendingIntent.FLAG_IMMUTABLE
                )
            )
            .build()
    }

    fun showMissed(ctx: Context, entry: AlarmEntry) {
        ensureChannels(ctx)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        val notification = NotificationCompat.Builder(ctx, ALARM_MISSED_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(entry.title)
            .setContentText(entry.body)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setAutoCancel(true)
            .setContentIntent(
                PendingIntent.getActivity(
                    ctx, 730012,
                    Intent(ctx, MainActivity::class.java)
                        .putExtra("thalab_payload", "alarm"),
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        PendingIntent.FLAG_IMMUTABLE
                )
            )
            .build()
        nm.notify(ALARM_MISSED_NOTIFICATION_ID, notification)
    }
}

class AlarmService : Service() {
    private var player: MediaPlayer? = null
    private var previewPlayer: MediaPlayer? = null
    private var entry: AlarmEntry? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private val handler = Handler(Looper.getMainLooper())
    private var volumeStep = 0
    private var maxVolume = 1f
    // مكالمة جارية: يُكتم صوت المنبّه وحده (على سابقة الأذان)
    // ويبقى الاهتزاز والإشعار وسقف العشر دقائق كما هي، فلا
    // يطغى الرنين على المكالمة ولا يضيع المنبّه؛ انتهاء
    // المكالمة يرجّع الصوت عند مستواه المتدرّج الحالي.
    private var callMuted = false
    private val callWatcher = object : Runnable {
        override fun run() {
            if (entry == null) return
            val inCall = isInCall()
            if (inCall != callMuted) {
                callMuted = inCall
                applyVolume()
            }
            handler.postDelayed(this, 1000L)
        }
    }

    private fun isInCall(): Boolean {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return audio.mode == AudioManager.MODE_IN_CALL ||
            audio.mode == AudioManager.MODE_IN_COMMUNICATION
    }

    private fun applyVolume() {
        val mp = player ?: return
        val v = if (callMuted) 0f else volumeStep / 10f * maxVolume
        try {
            mp.setVolume(v, v)
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "volume apply failed", e)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            AlarmScheduler.ACTION_STOP -> stopRinging(confirmed = entry?.kind == "confirm")
            AlarmScheduler.ACTION_SNOOZE -> snoozeRinging()
            "preview" -> preview(
                intent.getStringExtra("soundKind") ?: "raw",
                intent.getStringExtra("soundValue") ?: "alarm_marimba_morning"
            )
            "stopPreview" -> stopPreview()
            else -> {
                val raw = intent?.getStringExtra("entry")
                if (intent == null) {
                    val saved = AlarmScheduler.ringing(this)
                    if (saved != null && saved.kind != "preview" &&
                        System.currentTimeMillis() - saved.whenMs < 10 * 60 * 1000L
                    ) {
                        startRinging(saved)
                    } else {
                        // قتل العملية أثناء الرنين ثم عودتها بعد
                        // المهلة: يُسجَّل فواتًا حتى يُطفأ «مرة
                        // واحدة» عند أول تحميل، ولا تبقى حالة
                        // رنين قديمة تُعرض كأنها جارية.
                        if (saved != null && saved.kind != "preview") {
                            AlarmScheduler.recordEvent(
                                this, saved.alarmId, "missed", saved.snoozeCount
                            )
                        }
                        AlarmScheduler.setRinging(this, null)
                        stopSelf()
                    }
                } else if (raw != null) {
                    try {
                        startRinging(AlarmEntry.fromJson(JSONObject(raw)))
                    } catch (e: Exception) {
                        Log.e(ALARM_TAG, "service entry parse failed", e)
                        stopSelf()
                    }
                } else if (entry == null) {
                    // بدء بلا عمل (إيقاف معاينة غير جارية مثلًا) لا
                    // يترك خدمة لاصقة خاملة بلا إشعار.
                    stopSelf()
                }
            }
        }
        return START_STICKY
    }

    private fun startRinging(e: AlarmEntry) {
        // رنين يزيح رنينًا قائمًا: المُزاح يُسجَّل فائتًا حتى
        // يُطفأ إن كان «مرة واحدة»، لا يبقى مفعّلًا بلا حدث.
        val displaced = entry
        if (displaced != null && displaced.kind != "preview" &&
            displaced.occurrenceId != e.occurrenceId
        ) {
            AlarmScheduler.recordEvent(
                this, displaced.alarmId, "missed", displaced.snoozeCount
            )
        }
        // المعاينة منفصلة بمشغّلها: الرنين يوقفها هي وحدها.
        stopPreviewPlayer()
        stopPlayer()
        entry = e
        AlarmScheduler.setRinging(this, e)
        AlarmNotifier.ensureChannels(this)
        val notification = AlarmNotifier.ringing(this, e)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    ALARM_NOTIFICATION_ID, notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(ALARM_NOTIFICATION_ID, notification)
            }
        } catch (ex: Exception) {
            Log.e(ALARM_TAG, "startForeground failed", ex)
        }
        acquireWakeLock()
        requestFocus()
        // مسح المؤقتات قبل التشغيل: كان بعده فيلغي مؤقت تدرّج
        // الصوت فيبقى الرنين عند خُمس مستواه إلى الأبد.
        handler.removeCallbacksAndMessages(null)
        play(e.soundKind, e.soundValue, e.gradualVolume, e.volumePct)
        vibrate(e.vibration)
        // سقف أمان: لا رنين أبدي إن غاب المستخدم؛ الغفوة/الإيقاف
        // قبلها. انتهاؤه يمرّ بمسار الإيقاف نفسه فيُسجَّل حدثًا
        // ويُطفأ «مرة واحدة» عند أول تحميل.
        handler.postDelayed({ stopRinging(confirmed = false) }, 10 * 60 * 1000L)
        handler.post(callWatcher)
    }

    private fun play(kind: String, value: String, gradual: Boolean, volumePct: Int = 100) {
        stopPlayer()
        val mp = MediaPlayer()
        player = mp
        try {
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            mp.isLooping = true
            when {
                kind == "file" && File(value).exists() -> mp.setDataSource(value)
                else -> {
                    // الصوت المختار نفسه، والبديل المدمج عند
                    // غياب المورد (اسم قديم محذوف مثلًا).
                    var resId = resources.getIdentifier(value, "raw", packageName)
                    if (resId == 0) {
                        resId = resources.getIdentifier(
                            "alarm_marimba_morning", "raw", packageName
                        )
                    }
                    mp.setDataSource(
                        this,
                        Uri.parse("android.resource://$packageName/$resId")
                    )
                }
            }
            volumeStep = if (gradual) 2 else 10
            maxVolume = volumePct.coerceIn(10, 100) / 100f
            // بدء أثناء مكالمة يبدأ صامتًا من أول لحظة.
            callMuted = isInCall()
            val initial = if (callMuted) 0f else volumeStep / 10f * maxVolume
            mp.setVolume(initial, initial)
            mp.prepare()
            mp.start()
            if (gradual) rampVolume()
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "alarm playback failed, trying bundled", e)
            if (kind != "raw") play("raw", "alarm_marimba_morning", gradual, volumePct)
        }
    }

    private fun rampVolume() {
        handler.postDelayed({
            if (player == null) return@postDelayed
            if (volumeStep < 10) {
                volumeStep++
                // التدرّج يتقدّم حتى أثناء كتم المكالمة، فيرجع
                // الصوت عند مستواه الحالي لا من أوله.
                applyVolume()
                rampVolume()
            }
        }, 4000L)
    }

    /** رنين فعلي جارٍ الآن؟ مدخل الخدمة أو حالة محفوظة لم
     *  تنتهِ مهلتها (عملية قُتلت ولم تعد بعد). المعاينة لا
     *  تُحفظ في حالة الرنين أبدًا. */
    private fun isRingingNow(): Boolean {
        val current = entry
        if (current != null) return current.kind != "preview"
        val saved = AlarmScheduler.ringing(this) ?: return false
        return saved.kind != "preview" &&
            System.currentTimeMillis() - saved.whenMs < 10 * 60 * 1000L
    }

    private fun preview(kind: String, value: String): Boolean {
        // المعاينة لا تقتحم رنينًا جاريًا: كانت تستبدل مدخله
        // وإشعاره ثم إيقافها يقتل المنبّه نفسه متجاوزًا التحدي.
        if (isRingingNow()) return false
        // حالة رنين قديمة من عملية قُتلت: تُسجَّل فائتة قبل
        // مسحها، لا تختفي بلا حدث يطفئ «مرة واحدة».
        val saved = AlarmScheduler.ringing(this)
        if (entry == null && saved != null && saved.kind != "preview") {
            AlarmScheduler.recordEvent(
                this, saved.alarmId, "missed", saved.snoozeCount
            )
            AlarmScheduler.setRinging(this, null)
        }
        stopPreview(stopService = false)
        // المعاينة خدمة أمامية قصيرة حتى لا يقتلها النظام؛ إشعارها
        // نفس إشعار رنين خفيف بلا شاشة كاملة.
        val e = AlarmEntry(
            730020, "preview", "preview", System.currentTimeMillis(), "",
            ThalabLocale.pick(this, "معاينة صوت المنبّه", "Alarm sound preview"),
            "", kind, value, false, false, "off", 0, 0, 0,
            "none", false,
            ThalabLocale.pick(this, "إيقاف", "Stop"), "", "", "", ""
        )
        entry = e
        try {
            startForeground(ALARM_NOTIFICATION_ID, AlarmNotifier.preview(this, e))
        } catch (ex: Exception) {
            Log.e(ALARM_TAG, "preview foreground failed", ex)
        }
        playPreview(kind, value)
        handler.postDelayed({ stopPreview() }, 8000L)
        return true
    }

    /** مشغّل معاينة مستقل تمامًا عن مشغّل الرنين: إيقاف أحدهما
     *  أو تبديله لا يمسّ الآخر. */
    private fun playPreview(kind: String, value: String) {
        stopPreviewPlayer()
        val mp = MediaPlayer()
        previewPlayer = mp
        try {
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            mp.isLooping = true
            when {
                kind == "file" && File(value).exists() -> mp.setDataSource(value)
                else -> {
                    // الصوت المختار نفسه، والبديل المدمج عند
                    // غياب المورد (اسم قديم محذوف مثلًا).
                    var resId = resources.getIdentifier(value, "raw", packageName)
                    if (resId == 0) {
                        resId = resources.getIdentifier(
                            "alarm_marimba_morning", "raw", packageName
                        )
                    }
                    mp.setDataSource(
                        this,
                        Uri.parse("android.resource://$packageName/$resId")
                    )
                }
            }
            mp.prepare()
            mp.start()
        } catch (e: Exception) {
            Log.e(ALARM_TAG, "preview playback failed, trying bundled", e)
            if (kind != "raw") playPreview("raw", "alarm_marimba_morning")
        }
    }

    private fun stopPreviewPlayer() {
        try {
            previewPlayer?.stop()
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "preview player stop failed", e)
        }
        try {
            previewPlayer?.release()
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "preview player release failed", e)
        }
        previewPlayer = null
    }

    private fun stopPreview(stopService: Boolean = true) {
        when {
            entry?.kind == "preview" -> {
                cleanup()
                // عند تبديل صوت المعاينة لا stopSelf: كان يقتل
                // الخدمة بعد إعداد المعاينة الجديدة فلا تُسمع.
                if (stopService) stopSelf()
            }
            entry == null && stopService && !isRingingNow() -> stopSelf()
            else -> Unit // رنين جارٍ: إيقاف المعاينة لا يمسّه
        }
    }

    /** معرّف غفوة/تأكيد في نطاق لا تستخدمه مواعيد Dart
     *  (٧٠٠ مليون فأعلى): الإزاحة الثابتة القديمة قد تصطدم
     *  بموعد مجدول آخر فتلغيه أو تُلغى به. */
    private fun transientId(e: AlarmEntry, kind: String, whenMs: Long): Int {
        var hash = 2166136261L
        for (ch in "$kind|${e.alarmId}|$whenMs|${e.snoozeCount}") {
            hash = hash xor ch.code.toLong()
            hash = (hash * 16777619L) and 0x7fffffffL
        }
        return 100000000 + (hash % 500000000L).toInt()
    }

    private fun snoozeRinging() {
        val e = entry ?: AlarmScheduler.ringing(this) ?: return
        if (e.kind == "confirm" || e.snoozeMinutes <= 0 ||
            e.snoozeCount >= e.snoozeMax
        ) return
        val snoozeWhen =
            System.currentTimeMillis() + e.snoozeMinutes * 60 * 1000L
        val next = e.copy(
            occurrenceId = transientId(e, "snooze", snoozeWhen),
            kind = "snooze",
            whenMs = snoozeWhen,
            wall = "",
            snoozeCount = e.snoozeCount + 1,
            wakeConfirmation = e.wakeConfirmation
        )
        AlarmScheduler.add(this, next)
        AlarmScheduler.recordEvent(this, e.alarmId, "snoozed", next.snoozeCount)
        cleanup()
        stopSelf()
    }

    private fun stopRinging(confirmed: Boolean) {
        val e = entry ?: AlarmScheduler.ringing(this)
        if (e != null && e.kind != "preview") {
            AlarmScheduler.recordEvent(
                this, e.alarmId,
                if (confirmed || e.kind == "confirm") "confirmed" else "stopped",
                e.snoozeCount
            )
            if (e.kind != "confirm" && e.wakeConfirmation) {
                val confirmWhen =
                    System.currentTimeMillis() + 10 * 60 * 1000L
                val confirm = e.copy(
                    occurrenceId = transientId(e, "confirm", confirmWhen),
                    kind = "confirm",
                    whenMs = confirmWhen,
                    wall = "",
                    challenge = "none",
                    // تأكيد الاستيقاظ لا يُغفى: غفوته كانت تحوّله
                    // لمنبّه عادي بلا تحدٍّ ولا تأكيد.
                    snoozeMax = 0,
                    wakeConfirmation = false
                )
                AlarmScheduler.add(this, confirm)
            }
        }
        cleanup()
        stopSelf()
    }

    private fun cleanup(clearRinging: Boolean = true) {
        handler.removeCallbacksAndMessages(null)
        callMuted = false
        stopPlayer()
        stopPreviewPlayer()
        entry = null
        // تدمير الخدمة أثناء رنين فعلي (قتل عملية) لا يمسح
        // حالة الرنين المحفوظة: العودة اللاصقة تستأنفها داخل
        // المهلة أو تسجّلها فائتة بعدها. المسح للإيقاف/الغفوة/
        // سقف الأمان وحدهم.
        if (clearRinging) AlarmScheduler.setRinging(this, null)
        try {
            val vibrator = vibrator()
            vibrator?.cancel()
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "vibration cancel failed", e)
        }
        abandonFocus()
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "wake lock release failed", e)
        }
        wakeLock = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun stopPlayer() {
        try {
            player?.stop()
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "player stop failed", e)
        }
        try {
            player?.release()
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "player release failed", e)
        }
        player = null
    }

    private fun vibrator(): Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE)
                as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }

    private fun vibrate(pattern: String) {
        if (pattern == "off") return
        val timings = when (pattern) {
            "light" -> longArrayOf(0, 180, 700, 180, 700)
            "strong" -> longArrayOf(0, 650, 250, 650, 250)
            else -> longArrayOf(0, 350, 250, 350, 650)
        }
        val amplitudes = when (pattern) {
            "light" -> intArrayOf(0, 90, 0, 90, 0)
            "strong" -> intArrayOf(0, 255, 0, 255, 0)
            else -> intArrayOf(0, 190, 0, 190, 0)
        }
        try {
            vibrator()?.vibrate(
                VibrationEffect.createWaveform(timings, amplitudes, 0)
            )
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "vibration failed", e)
        }
    }

    private fun acquireWakeLock() {
        try {
            // رنين ثانٍ فوق أول كان يسرّب قفل اليقظة الأول حتى
            // مهلته لأن الحقل يُستبدل دون تحرير.
            wakeLock?.let { if (it.isHeld) it.release() }
            wakeLock = null
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK, "Thalab:Alarm"
            ).apply {
                setReferenceCounted(false)
                acquire(11 * 60 * 1000L)
            }
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "wake lock failed", e)
        }
    }

    private fun requestFocus() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val req = AudioFocusRequest.Builder(
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
                ).setAudioAttributes(attrs).build()
                focusRequest = req
                am.requestAudioFocus(req)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(
                    null, AudioManager.STREAM_ALARM,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
                )
            }
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "audio focus failed", e)
        }
    }

    private fun abandonFocus() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                am.abandonAudioFocus(null)
            }
        } catch (e: Exception) {
            Log.w(ALARM_TAG, "audio focus abandon failed", e)
        }
        focusRequest = null
    }

    override fun onDestroy() {
        // بعد إيقاف/غفوة/سقف أمان يكون entry فارغًا أصلًا؛
        // بقاؤه رنينًا هنا يعني تدميرًا قسريًا، فتبقى حالته
        // المحفوظة للاستئناف أو تسجيل الفوات.
        cleanup(clearRinging = entry?.kind == "preview" || entry == null)
        super.onDestroy()
    }
}

object AlarmChannel {
    fun register(engine: FlutterEngine, activity: Context) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.au7md.thalab_app/alarm")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sync" -> {
                        val raw = call.argument<List<*>>("entries") ?: emptyList<Any>()
                        val entries = raw.filterIsInstance<Map<*, *>>()
                            .map { AlarmEntry.fromMap(it) }
                        val alarmIds = call.argument<List<*>>("alarmIds")
                            ?.filterIsInstance<String>()?.toSet()
                        val cancelIds =
                            call.argument<List<*>>("cancelTransientIds")
                                ?.filterIsInstance<String>()?.toSet()
                                ?: emptySet()
                        result.success(
                            AlarmScheduler.sync(
                                activity, entries, alarmIds, cancelIds
                            )
                        )
                    }
                    "consumeEvents" ->
                        result.success(AlarmScheduler.consumeEvents(activity))
                    "ringingState" -> {
                        val e = AlarmScheduler.ringing(activity)
                        result.success(
                            e?.let {
                                mapOf<String, Any>(
                                    "alarmId" to it.alarmId,
                                    "kind" to it.kind,
                                    "whenMs" to it.whenMs,
                                    "title" to it.title,
                                    "challenge" to it.challenge,
                                    "snoozeMinutes" to it.snoozeMinutes,
                                    "snoozeMax" to it.snoozeMax,
                                    "snoozeCount" to it.snoozeCount,
                                    "sunrise" to it.sunrise
                                )
                            }
                        )
                    }
                    "stop" -> {
                        activity.startService(
                            Intent(activity, AlarmService::class.java)
                                .setAction(AlarmScheduler.ACTION_STOP)
                        )
                        result.success(null)
                    }
                    "snooze" -> {
                        activity.startService(
                            Intent(activity, AlarmService::class.java)
                                .setAction(AlarmScheduler.ACTION_SNOOZE)
                        )
                        result.success(null)
                    }
                    "confirmAwake" -> {
                        activity.startService(
                            Intent(activity, AlarmService::class.java)
                                .setAction(AlarmScheduler.ACTION_STOP)
                        )
                        result.success(null)
                    }
                    "preview" -> {
                        // رنين فعلي جارٍ: تُرفض المعاينة هنا
                        // وترجع false لتُظهر الواجهة ذلك؛ الخدمة
                        // نفسها تعيد الفحص عند وصولها.
                        val saved = AlarmScheduler.ringing(activity)
                        val ringingNow = saved != null &&
                            saved.kind != "preview" &&
                            System.currentTimeMillis() - saved.whenMs <
                            10 * 60 * 1000L
                        if (ringingNow) {
                            result.success(false)
                        } else {
                            val kind = call.argument<String>("kind") ?: "raw"
                            val value = call.argument<String>("value")
                                ?: "alarm_marimba_morning"
                            val intent = Intent(activity, AlarmService::class.java)
                                .setAction("preview")
                                .putExtra("soundKind", kind)
                                .putExtra("soundValue", value)
                            ContextCompat.startForegroundService(activity, intent)
                            result.success(true)
                        }
                    }
                    "stopPreview" -> {
                        activity.startService(
                            Intent(activity, AlarmService::class.java)
                                .setAction("stopPreview")
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
