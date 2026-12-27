package com.au7md.thalab_app

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat

/**
 * خدمة أمامية خفيفة تُبقي التطبيق حيّاً أثناء تشغيل الصوتيات أو التسجيل
 * عند خروج المستخدم من التطبيق أو إطفاء الشاشة.
 *
 * الإشعار نفسه يبنيه MainActivity ويمرّره هنا عبر متغيّرات ثابتة (نفس العملية)،
 * فيظهر إشعار واحد فقط بدل إشعارين.
 */
class AudioForegroundService : Service() {

    companion object {
        const val ACTION_START = "THALAB_FGS_START"
        const val ACTION_DETACH = "THALAB_FGS_DETACH"
        const val ACTION_STOP = "THALAB_FGS_STOP"
        const val EXTRA_MODE = "mode"
        const val MODE_PLAY = "play"
        const val MODE_REC = "rec"

        const val ID_REC = 9091
        const val ID_PLAY = 9092

        // قيم ثابتة لأنواع الخدمة (تفادياً لاختلاف ثوابت الـ SDK بين الإصدارات)
        private const val TYPE_MEDIA_PLAYBACK = 2
        private const val TYPE_MICROPHONE = 128

        @Volatile var playNotification: Notification? = null
        @Volatile var recNotification: Notification? = null
        @Volatile var running: Boolean = false
        // AUD-02: مجموعة أنماط لا نمط وحيد — إيقاف التسجيل
        // لا يقتل حماية موسيقى جارية والعكس.
        @Volatile var activeModes: Set<String> = emptySet()

        // AUD-01: النيات مرتبة داخل الخدمة وحدها. النداء يرسل
        // دائمًا بلا قرار من حالة ثابتة قد لا تكون لحقت (إيقاف
        // فوري بعد بدء كان يُسقَط لأن running لم تُضبط بعد،
        // فيبقى إشعار شبحي)، والخدمة تحسم بترتيب الوصول.
        fun start(ctx: Context, mode: String) {
            try {
                val i = Intent(ctx, AudioForegroundService::class.java)
                    .setAction(ACTION_START)
                    .putExtra(EXTRA_MODE, mode)
                ContextCompat.startForegroundService(ctx, i)
            } catch (_: Exception) {
                // قد يُمنع التشغيل من الخلفية في أندرويد 12+؛ نكمل بدون خدمة.
            }
        }

        /** يترك الإشعار ظاهراً لكن يُنهي حماية الخدمة (عند الإيقاف المؤقت). */
        fun detach(ctx: Context, mode: String) {
            try {
                val i = Intent(ctx, AudioForegroundService::class.java)
                    .setAction(ACTION_DETACH)
                    .putExtra(EXTRA_MODE, mode)
                ctx.startService(i)
            } catch (_: Exception) {
            }
        }

        /** يوقف الخدمة ويزيل إشعارها. */
        fun stop(ctx: Context, mode: String) {
            try {
                val i = Intent(ctx, AudioForegroundService::class.java)
                    .setAction(ACTION_STOP)
                    .putExtra(EXTRA_MODE, mode)
                ctx.startService(i)
            } catch (_: Exception) {
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val mode = intent?.getStringExtra(EXTRA_MODE) ?: MODE_PLAY
        when (intent?.action) {
            ACTION_START -> {
                activeModes = activeModes + mode
                goForeground()
            }
            ACTION_DETACH -> {
                activeModes = activeModes - mode
                if (activeModes.isEmpty()) {
                    detachForeground()
                    stopSelf()
                } else {
                    // الباقي يبقى أماميًا؛ المفصول يبقى إشعاره
                    // ظاهرًا بنشر MainActivity نفسه.
                    goForeground()
                }
            }
            ACTION_STOP -> {
                activeModes = activeModes - mode
                if (activeModes.isEmpty()) {
                    removeForeground()
                    stopSelf()
                } else {
                    goForeground()
                }
            }
            else -> {
                // استدعاء غير متوقع: لا نترك خدمة أمامية بدون إشعار.
                activeModes = activeModes + mode
                goForeground()
            }
        }
        return START_NOT_STICKY
    }

    private fun goForeground() {
        // إشعار التسجيل يتصدر العرض عند اجتماعهما، ونوع
        // الخدمة مركب كما يعلن المانيفست mediaPlayback|microphone.
        val isRec = MODE_REC in activeModes
        val isPlay = MODE_PLAY in activeModes
        val id = if (isRec) ID_REC else ID_PLAY
        val notification = (if (isRec) recNotification else playNotification) ?: fallbackNotification(isRec)
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                val type = when {
                    isRec && isPlay && Build.VERSION.SDK_INT >= 30 ->
                        TYPE_MEDIA_PLAYBACK or TYPE_MICROPHONE
                    isRec && Build.VERSION.SDK_INT >= 30 -> TYPE_MICROPHONE
                    else -> TYPE_MEDIA_PLAYBACK
                }
                startForeground(id, notification, type)
            } else {
                startForeground(id, notification)
            }
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "AudioForegroundService: swallowed failure", e)
            activeModes = emptySet()
            stopSelf()
        }
    }

    private fun fallbackNotification(isRec: Boolean): Notification {
        val channel = if (isRec) "thalab_voice_rec_channel" else "thalab_media_channel"
        return NotificationCompat.Builder(this, channel)
            .setSmallIcon(if (isRec) android.R.drawable.ic_btn_speak_now else android.R.drawable.ic_media_play)
            .setContentTitle(if (isRec) ThalabLocale.pick(this, "جاري التسجيل الصوتي • الثعلب", "Recording audio • Thalab") else ThalabLocale.pick(this, "الثعلب يشغّل الصوتيات", "Thalab is playing audio"))
            .setOngoing(true)
            .build()
    }

    @Suppress("DEPRECATION")
    private fun detachForeground() {
        try {
            if (Build.VERSION.SDK_INT >= 24) {
                stopForeground(Service.STOP_FOREGROUND_DETACH)
            } else {
                stopForeground(false)
            }
        } catch (_: Exception) {
        }
    }

    @Suppress("DEPRECATION")
    private fun removeForeground() {
        try {
            if (Build.VERSION.SDK_INT >= 24) {
                stopForeground(Service.STOP_FOREGROUND_REMOVE)
            } else {
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        running = false
        activeModes = emptySet()
        super.onDestroy()
    }
}
