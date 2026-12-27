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
 *
 * الأنماط مجموعة لا نمط وحيد (AUD-02): تشغيل وتسجيل معًا محميان بنوع
 * مركب، وإنهاء أحدهما يبقي حماية الآخر ويعيد إعلانها بنوعه وحده،
 * فإيقاف التسجيل لا يقتل حماية موسيقى جارية ولا العكس. إشعار
 * التسجيل هو المعروض عند اجتماعهما، وإشعار التشغيل منشور أصلًا
 * من MainActivity فيعود واجهة الخدمة عند انتهاء التسجيل.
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

        /** الأنماط المطبقة فعليًا داخل الخدمة؛ تُحدَّث عند معالجة النيات. */
        @Volatile var activeModes: Set<String> = emptySet()

        // الرغبة الأحدث: مجموعة الأنماط المطلوب حمايتها، تُسجَّل
        // متزامنًا لحظة الأمر قبل إرسال النية، فإيقاف أو فصل يصل قبل
        // معالجة نية بدء سابقة لا يسقط بناء على حالة غير محدَّثة بعد،
        // ولا يترك إشعارًا شبحيًا (AUD-01). النيات نفسها مرتبة داخل
        // الخدمة بترتيب إرسالها، والرغبة تحسم ما تطبقه كل نية عند
        // معالجتها إن سبقها أمر أحدث أو ضاعت نية.
        private val lock = Any()
        private val desiredModes = mutableSetOf<String>()
        private var desiredDetach: Boolean = false

        fun start(ctx: Context, mode: String) {
            synchronized(lock) {
                desiredModes.add(mode)
                desiredDetach = false
            }
            try {
                val i = Intent(ctx, AudioForegroundService::class.java)
                    .setAction(ACTION_START)
                    .putExtra(EXTRA_MODE, mode)
                ContextCompat.startForegroundService(ctx, i)
            } catch (_: Exception) {
                // قد يُمنع التشغيل من الخلفية في أندرويد 12+؛ نكمل بدون
                // خدمة، ونسحب رغبة هذا النمط إن لم يكن مطبقًا أصلًا
                // حتى لا تُطبق لاحقًا بلا تشغيل فعلي.
                synchronized(lock) {
                    if (mode !in activeModes) desiredModes.remove(mode)
                }
            }
        }

        /** يترك الإشعار ظاهراً لكن يُنهي حماية الخدمة (عند الإيقاف المؤقت). */
        fun detach(ctx: Context, mode: String) =
            terminal(ctx, mode, ACTION_DETACH, detach = true)

        /** يوقف حماية هذا النمط ويزيل إشعاره إن لم يبقَ غيره. */
        fun stop(ctx: Context, mode: String) =
            terminal(ctx, mode, ACTION_STOP, detach = false)

        private fun terminal(
            ctx: Context,
            mode: String,
            action: String,
            detach: Boolean,
        ) {
            synchronized(lock) {
                // صاحب رغبة قائمة فقط ينهيها؛ إيقاف نمط غير مرغوب
                // لا يقتل حماية نمط آخر جارٍ.
                if (mode !in desiredModes) return
                desiredModes.remove(mode)
                desiredDetach = detach
            }
            try {
                val i = Intent(ctx, AudioForegroundService::class.java)
                    .setAction(action)
                    .putExtra(EXTRA_MODE, mode)
                ctx.startService(i)
            } catch (_: Exception) {
                // ضاعت النية: الرغبة المسجلة تحسم عند معالجة النية
                // التالية، فلا حماية شبحية للنمط المنتهي منها.
            }
        }

        /** أحدث رغبة مسجلة: الأنماط المطلوبة، وفصل بدل إزالة عند الفراغ. */
        internal fun desiredState(): Pair<Set<String>, Boolean> =
            synchronized(lock) { desiredModes.toSet() to desiredDetach }

        /** فشل تطبيق أنماط: اسحب رغبتها إن كانت ما تزال مسجلة. */
        internal fun withdrawDesired(modes: Collection<String>) {
            synchronized(lock) { desiredModes.removeAll(modes.toSet()) }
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
                val (desired, detach) = desiredState()
                if (desired.isNotEmpty()) {
                    // startForeground واجب بعد startForegroundService
                    // ولو سبقنا أمر أحدث؛ نعلن حماية المجموعة كلها
                    // بنوعها المركب وإشعار أولويتها.
                    goForeground(desired, startId)
                } else if (goForeground(setOf(mode), startId)) {
                    // إيقاف أو فصل سُجل قبل معالجة هذا البدء: طبّقه
                    // الآن بدل ترك إشعار شبحي.
                    if (detach) detachForeground() else removeForeground()
                    activeModes = emptySet()
                    stopSelf(startId)
                }
            }
            ACTION_DETACH, ACTION_STOP -> {
                val (desired, _) = desiredState()
                if (desired.isNotEmpty()) {
                    // باقٍ مرغوب: حمايته تبقى وتُعاد إعلانها بنوعه
                    // وحده، فيسقط نوع الميكروفون بانتهاء التسجيل
                    // وتبقى الموسيقى محمية، والعكس.
                    goForeground(desired, startId)
                } else {
                    if (intent.action == ACTION_DETACH) {
                        detachForeground()
                    } else {
                        removeForeground()
                    }
                    activeModes = emptySet()
                    // برقم البدء: نية بدء أحدث مرتبة بعدنا تبقي الخدمة.
                    stopSelf(startId)
                }
            }
            else -> {
                // استدعاء غير متوقع: لا نترك خدمة أمامية بدون إشعار.
                val (desired, _) = desiredState()
                goForeground(if (desired.isEmpty()) setOf(mode) else desired, startId)
            }
        }
        return START_NOT_STICKY
    }

    /**
     * يعلن الأمامية لمجموعة أنماط: إشعار التسجيل عند وجوده وإلا
     * التشغيل، ونوع مركب من المجموعة كلها. فشل الإعلان المركب مع
     * بقاء تشغيل مرغوب يرجع لحماية التشغيل وحده بدل قتلها معه.
     */
    private fun goForeground(modes: Set<String>, startId: Int): Boolean {
        if (tryForeground(modes)) return true
        if (modes.size > 1 && MODE_PLAY in modes) {
            withdrawDesired(listOf(MODE_REC))
            if (tryForeground(setOf(MODE_PLAY))) return true
        }
        activeModes = emptySet()
        withdrawDesired(modes)
        // برقم البدء: فشل هذا الإعلان لا يقتل نية أحدث مرتبة بعده.
        stopSelf(startId)
        return false
    }

    private fun tryForeground(modes: Set<String>): Boolean {
        val isRec = MODE_REC in modes
        val id = if (isRec) ID_REC else ID_PLAY
        val notification = (if (isRec) recNotification else playNotification) ?: fallbackNotification(isRec)
        return try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(id, notification, foregroundType(modes))
            } else {
                startForeground(id, notification)
            }
            activeModes = modes
            true
        } catch (e: Exception) {
            android.util.Log.w("Thalab", "AudioForegroundService: swallowed failure", e)
            false
        }
    }

    /** نوع مركب: تشغيل وتسجيل معًا بالنوعين، وكل وحده بنوعه. */
    private fun foregroundType(modes: Set<String>): Int {
        val play = MODE_PLAY in modes
        val rec = MODE_REC in modes && Build.VERSION.SDK_INT >= 30
        return when {
            play && rec -> TYPE_MEDIA_PLAYBACK or TYPE_MICROPHONE
            rec -> TYPE_MICROPHONE
            else -> TYPE_MEDIA_PLAYBACK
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
