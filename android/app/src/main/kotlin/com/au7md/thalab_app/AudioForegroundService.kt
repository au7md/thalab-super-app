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

        /** النمط المطبق فعليًا داخل الخدمة؛ يُحدَّث عند معالجة النيات. */
        @Volatile var activeMode: String = ""

        // الرغبة الأحدث: تُسجَّل متزامنًا لحظة الأمر قبل إرسال النية،
        // فإيقاف أو فصل يصل قبل معالجة نية بدء سابقة لا يسقط بناء على
        // activeMode غير المحدَّث بعد، ولا يترك إشعارًا شبحيًا (AUD-01).
        // النيات نفسها مرتبة داخل الخدمة بترتيب إرسالها، والرغبة تحسم
        // ما تطبقه كل نية عند معالجتها إن سبقها أمر أحدث أو ضاعت نية.
        private val lock = Any()
        private var desiredMode: String = ""
        private var desiredDetach: Boolean = false

        fun start(ctx: Context, mode: String) {
            synchronized(lock) {
                // التسجيل يكسب: تشغيل موسيقى أثناء التسجيل لا يخطف
                // إشعاره، ولو لم تُعالج نية بدء التسجيل بعد.
                if (mode == MODE_PLAY && desiredMode == MODE_REC) return
                desiredMode = mode
                desiredDetach = false
            }
            try {
                val i = Intent(ctx, AudioForegroundService::class.java)
                    .setAction(ACTION_START)
                    .putExtra(EXTRA_MODE, mode)
                ContextCompat.startForegroundService(ctx, i)
            } catch (_: Exception) {
                // قد يُمنع التشغيل من الخلفية في أندرويد 12+؛ نكمل بدون
                // خدمة، ونسحب الرغبة إن لم تكن مطبقة أصلًا حتى لا
                // تُطبق لاحقًا بلا تشغيل فعلي.
                synchronized(lock) {
                    if (desiredMode == mode && activeMode != mode) {
                        desiredMode = ""
                    }
                }
            }
        }

        /** يترك الإشعار ظاهراً لكن يُنهي حماية الخدمة (عند الإيقاف المؤقت). */
        fun detach(ctx: Context, mode: String) =
            terminal(ctx, mode, ACTION_DETACH, detach = true)

        /** يوقف الخدمة ويزيل إشعارها. */
        fun stop(ctx: Context, mode: String) =
            terminal(ctx, mode, ACTION_STOP, detach = false)

        private fun terminal(
            ctx: Context,
            mode: String,
            action: String,
            detach: Boolean,
        ) {
            synchronized(lock) {
                // صاحب الرغبة الحالية فقط ينهيها؛ إيقاف نمط أقدم لا
                // يقتل نمطًا أحدث سُجل بعده.
                if (desiredMode != mode) return
                desiredMode = ""
                desiredDetach = detach
            }
            try {
                val i = Intent(ctx, AudioForegroundService::class.java)
                    .setAction(action)
                    .putExtra(EXTRA_MODE, mode)
                ctx.startService(i)
            } catch (_: Exception) {
                // ضاعت النية: الرغبة المسجلة تحسم عند معالجة نية
                // البدء إن لم تُعالج بعد، فلا إشعار شبحي منها.
            }
        }

        /** أحدث رغبة مسجلة: النمط المطلوب، وفصل بدل إزالة عند الفراغ. */
        internal fun desiredState(): Pair<String, Boolean> =
            synchronized(lock) { desiredMode to desiredDetach }

        /** فشل تطبيق نمط: اسحب رغبته إن كانت ما تزال هي الأحدث. */
        internal fun withdrawDesired(mode: String) {
            synchronized(lock) {
                if (desiredMode == mode) desiredMode = ""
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
                // startForeground واجب بعد startForegroundService ولو
                // سبقنا أمر أحدث؛ نطبق ثم نحسم بالرغبة الأحدث فورًا.
                if (goForeground(mode, startId)) {
                    val (desired, detach) = desiredState()
                    if (desired != mode) {
                        if (desired.isEmpty()) {
                            // إيقاف أو فصل سُجل قبل معالجة هذا البدء:
                            // طبّقه الآن بدل ترك إشعار شبحي.
                            if (detach) detachForeground() else removeForeground()
                            activeMode = ""
                            stopSelf(startId)
                        }
                        // رغبة نمط آخر: نيته مرتبة بعدنا وستستبدل
                        // الإشعار والنوع؛ لا نوقف الخدمة من تحتها.
                    }
                }
            }
            ACTION_DETACH -> {
                if (activeMode == mode) {
                    detachForeground()
                    activeMode = ""
                }
                // برقم البدء: نية بدء أحدث مرتبة بعدنا تبقي الخدمة.
                stopSelf(startId)
            }
            ACTION_STOP -> {
                if (activeMode == mode) {
                    removeForeground()
                    activeMode = ""
                }
                stopSelf(startId)
            }
            else -> {
                // استدعاء غير متوقع: لا نترك خدمة أمامية بدون إشعار.
                goForeground(mode, startId)
            }
        }
        return START_NOT_STICKY
    }

    private fun goForeground(mode: String, startId: Int): Boolean {
        val isRec = mode == MODE_REC
        val id = if (isRec) ID_REC else ID_PLAY
        val notification = (if (isRec) recNotification else playNotification) ?: fallbackNotification(isRec)
        return try {
            if (Build.VERSION.SDK_INT >= 29) {
                val type = if (isRec && Build.VERSION.SDK_INT >= 30) TYPE_MICROPHONE else TYPE_MEDIA_PLAYBACK
                startForeground(id, notification, type)
            } else {
                startForeground(id, notification)
            }
            activeMode = mode
            true
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "AudioForegroundService: swallowed failure", e)
            activeMode = ""
            withdrawDesired(mode)
            // برقم البدء: فشل هذا البدء لا يقتل نية أحدث مرتبة بعده.
            stopSelf(startId)
            false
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
        activeMode = ""
        super.onDestroy()
    }
}
