package com.au7md.thalab_app

// مصدر هذه النسخة: نُسخت حرفيًا من
// thalab-work/units/final-audit/.../AdhanSystem.kt
// (md5 fde47e3ee3f5d62ea6ecaa1527c6e0e2، قاعدة PR #201 بعد #200،
// 14 صوتًا) ثم أُضيفت شاشة الأذان كاملة الشاشة فوقها. نسخة
// asr-adhan-fix-export أقدم قاعدةً وتحمل 4 مؤذنين محذوفين نهائيًا
// فلا تُستخدم أساسًا.


import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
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
import java.util.Calendar
import java.util.TimeZone
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process
import android.os.PowerManager
import android.os.UserManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugins.GeneratedPluginRegistrant
import java.util.concurrent.atomic.AtomicBoolean
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

// اختيار «تنبيه النظام الافتراضي» — لازم يطابق kNativeDefaultSound في Dart.
// نغمة إشعار قصيرة، لا الأذان الكامل.
private const val DEFAULT_SOUND = "__default__"

/**
 * 14 تسجيل مؤذن مدمجًا في res/raw يعمل أوفلاين (رفعها أحمد بنفسه
 * 2026-12-16): 12 لأي صلاة و2 أذان فجر للفجر فقط. المفتاح معرّف
 * الكتالوج في Dart والقيمة اسم مورد raw بلا امتداد؛ لازم تطابق
 * MuezzinCatalog.bundled وملفات res/raw فعليًا.
 */
/**
 * مؤذن احتياطي مدمج برخصة CC0 1.0 (ويكيميديا كومنز، المؤلف
 * Adam-synagda، ملف Beautiful_adhan.ogg). يُشغَّل لو الملف المطلوب
 * غاب لأي سبب: تسجيل مدمج اتشال من البناء، أو ملف استورده المستخدم
 * واتمسح من الجهاز. الهدف إن المنبّه ما يبقاش أخرس أبدًا.
 */
private const val FALLBACK_ADHAN_RAW = "fallback_cc0_adhan"

private val BUNDLED_ADHAN = mapOf(
    "catalog_abdul_basit" to "abdul_basit_abdul_samad",
    "catalog_mustafa_ismail" to "mustafa_ismail",
    "catalog_ali_mulla" to "ali_bin_ahmed_almulla",
    "catalog_essam_bukhari" to "essam_bukhari",
    "catalog_afasy" to "mishary_alafasy",
    "catalog_hamza_majali" to "hamza_almajali",
    "catalog_ahmed_haddad" to "ahmed_alhaddad",
    "catalog_nasser_qatami" to "nasser_alqatami",
    "catalog_nour_eldin_maghribi" to "nour_eldin_hamza_almaghribi",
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
 * أصوات «قبل الفجر»: ملفات يرفعها مالك التطبيق في res/raw
 * بأسماء fajr_pre_* (مثل fajr_pre_mishary.mp3). لا قائمة
 * ثابتة: تُقرأ أسماء موارد raw ديناميكيًا من R.raw، فملف
 * جديد يظهر في قائمة الاختيار وحده في البناء التالي، وغياب
 * أي ملف يعني قائمة فارغة بلا كسر. لازم يطابق
 * FajrPreAlarmSettings.isValidSoundName في Dart.
 */
private val FAJR_PRE_PATTERN = Regex("^fajr_pre_[a-z][a-z0-9_]*$")

private fun listFajrPreSounds(ctx: Context): List<String> {
    for (pkg in listOf(ctx.packageName, "com.au7md.thalab_app")) {
        try {
            val rawClass = Class.forName(pkg + ".R\$raw")
            return rawClass.fields.map { it.name }
                .filter { FAJR_PRE_PATTERN.matches(it) }
                .sorted()
        } catch (e: Exception) {
            Log.w(TAG, "R.raw scan failed for " + pkg, e)
        }
    }
    return emptyList()
}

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
    val prayerKey: String = "",
    // منبّه قبل الفجر: تكرار الصوت 1..5، مستوى صوت خاص
    // (-1 = مستوى الأذان العام)، واسم زر الإيقاف بلغة الواجهة.
    val repeatCount: Int = 1,
    val volumePct: Int = -1,
    val stopLabel: String = "",
    // شاشة الأذان: اسم الصلاة والمؤذن كما جُدولا (بلغة الواجهة
    // وقت الجدولة) حتى تعرض الشاشة ما يُشغَّل فعلًا ولو تغيّر
    // الاختيار بعد الجدولة. فارغان في مداخل قديمة/قبل الفجر.
    val prayerName: String = "",
    val muezzinName: String = "",
    // وقت الحائط المحلي وقت الجدولة (yyyy-MM-ddTHH:mm:ss):
    // منه يُعاد حساب whenMs عند تغيير المنطقة الزمنية، على
    // نمط منبّه الثعلب، فلا يؤذّن بتوقيت بلد سابق حتى يُفتح
    // التطبيق. فارغ في مداخل إصدار أقدم.
    val wall: String = ""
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
        put("repeatCount", repeatCount)
        put("volumePct", volumePct)
        put("stopLabel", stopLabel)
        put("prayerName", prayerName)
        put("muezzinName", muezzinName)
        put("wall", wall)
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
            o.optString("prayerKey"),
            o.optInt("repeatCount", 1).coerceIn(1, 5),
            o.optInt("volumePct", -1).coerceIn(-1, 100),
            o.optString("stopLabel"),
            // مداخل محفوظة من إصدار أقدم بلا الحقلين: optString
            // يعيدهما فارغين فلا تنكسر إعادة التسليح بعد التحديث.
            o.optString("prayerName"),
            o.optString("muezzinName"),
            o.optString("wall")
        )
    }
}

/**
 * نية فتح المواقيت من إشعار الأذان: حمولة «prayer» يلتقطها
 * MainActivity ويمررها لـDart فتُفتح شاشة المواقيت نفسها.
 */
private fun prayerOpenIntent(ctx: Context): Intent =
    Intent(ctx, MainActivity::class.java).putExtra("thalab_payload", "prayer")

/** مفاتيح الفروض الخمسة التي لها شاشة أذان؛ قبل الفجر لا شاشة له. */
internal val ADHAN_SCREEN_PRAYERS = setOf("fajr", "dhuhr", "asr", "maghrib", "isha")

/**
 * حمولة فتح شاشة الأذان: adhan:<prayerKey>:<whenMs>. يتحقق منها
 * MainActivity بقائمة مغلقة وDart بتحليل صارم؛ أي قيمة خارج
 * الفروض الخمسة ترجع لحمولة المواقيت القديمة.
 */
private fun adhanScreenPayload(prayerKey: String, whenMs: Long): String =
    if (prayerKey in ADHAN_SCREEN_PRAYERS && whenMs > 0L) {
        "adhan:" + prayerKey + ":" + whenMs
    } else {
        "prayer"
    }

private fun adhanOpenIntent(ctx: Context, prayerKey: String, whenMs: Long): Intent =
    Intent(ctx, MainActivity::class.java)
        .putExtra("thalab_payload", adhanScreenPayload(prayerKey, whenMs))
        .addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
        )

/**
 * قرار إظهار شاشة الأذان تلقائيًا بلا مضايقة المستخدم:
 * تظهر فقط والهاتف مقفول/شاشته مطفأة، أو وهو مفتوح على
 * الشاشة الرئيسية. داخل الثعلب أو تطبيق آخر لا fullScreen
 * إطلاقًا؛ الصوت والإشعار (بضغطته وإيقافه) يستمران كما هما.
 *
 * أندرويد لا يكشف التطبيق الأمامي/اللانشر لتطبيق عادي بلا
 * «وصول الاستخدام» (PACKAGE_USAGE_STATS) الذي يمنحه المستخدم
 * بنفسه من الإعدادات ولا يُطلب هنا أبدًا. بدونه الحالة مجهولة
 * والقرار الآمن: لا إظهار تلقائي والهاتف مفتوح، حتى لا تقتحم
 * الشاشة تطبيقًا آخر. لا يُحفظ ولا يُسجَّل اسم أي حزمة؛ القرار
 * يُحسب لحظة الأذان فقط ويُثبَّت طوال تشغيله فلا يتبدل فجأة
 * عند تحديث الإشعار (صامت/انتهاء) أثناء الأذان نفسه.
 */
internal object AdhanScreenVisibility {
    /** نافذة الثعلب مركّزة الآن؟ يضبطها MainActivity فقط. */
    @Volatile
    var appWindowFocused: Boolean = false

    /** نشاط الثعلب مستأنف (مرئي ولو بلا تركيز في شاشة مقسومة). */
    @Volatile
    var appActivityResumed: Boolean = false

    /** الثعلب في صورة داخل صورة: استخدام جارٍ فلا اقتحام. */
    @Volatile
    var appInPictureInPicture: Boolean = false

    /**
     * شاشة الأذان الحالية هي التي قدّمت مهمة الثعلب للأمام
     * (فتح بارد، أو مهمة بالخلفية على الرئيسية/تطبيق آخر/قفل):
     * إغلاقها بـX يرجع لما كان قبلها ولا يكشف واجهة التطبيق.
     * لو كان المستخدم داخل الثعلب أصلًا تبقى false فيرجع
     * الإغلاق لشاشته التي كان عليها. يضبطها MainActivity لحظة
     * وصول حمولة الأذان (قبل onResume في الفتح الدافئ) وتُستهلك
     * عند الإغلاق أو عند أي دخول مقصود للتطبيق؛ ساكنة هنا حتى
     * تنجو من إعادة إنشاء النشاط داخل العملية نفسها.
     */
    @Volatile
    var adhanBroughtTaskForward: Boolean = false

    /**
     * الفتح بارد: النشاط أُنشئ للأذان وحده بلا واجهة تطبيق
     * سابقة، فإغلاق X ينهي النشاط نفسه بدل نقل مهمة لم يفتحها
     * المستخدم للخلفية. الدافئ بالخلفية يُنقل للخلفية فقط
     * حفاظًا على حالة التطبيق التي تركها.
     */
    @Volatile
    var adhanColdStart: Boolean = false

    private val appInForeground: Boolean
        get() = appWindowFocused || appActivityResumed || appInPictureInPicture

    data class Decision(val showAutomatically: Boolean, val reason: String)

    /** قاعدة صافية قابلة للعقد: قفل/إطفاء، ثم الثعلب، ثم لانشر معروف. */
    internal fun decide(
        screenInteractive: Boolean,
        keyguardLocked: Boolean,
        appWindowFocused: Boolean,
        ownPackage: String,
        foregroundPackage: String?,
        homePackages: Set<String>
    ): Decision = when {
        !screenInteractive -> Decision(true, "screen_off")
        keyguardLocked -> Decision(true, "locked")
        appWindowFocused || foregroundPackage == ownPackage ->
            Decision(false, "inside_thalab")
        foregroundPackage != null && foregroundPackage in homePackages ->
            Decision(true, "home")
        foregroundPackage != null -> Decision(false, "other_app")
        else -> Decision(false, "foreground_unknown")
    }

    internal fun current(ctx: Context): Decision = try {
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val km = ctx.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val interactive = pm.isInteractive
        val locked = km.isKeyguardLocked
        // لا حاجة لمعرفة التطبيق الأمامي أصلًا والقفل/الإطفاء
        // يحسمان الإظهار، ولا داخل الثعلب المركّز يحسم المنع:
        // أقل قراءة ممكنة لبيانات الاستخدام.
        val foreground = if (!interactive || locked || appInForeground) {
            null
        } else {
            foregroundPackage(ctx)
        }
        val homes = if (foreground == null) emptySet() else homePackages(ctx)
        decide(
            screenInteractive = interactive,
            keyguardLocked = locked,
            appWindowFocused = appInForeground,
            ownPackage = ctx.packageName,
            foregroundPackage = foreground,
            homePackages = homes
        )
    } catch (e: Exception) {
        // أي فشل كشف = لا اقتحام؛ الصوت والإشعار لا يتأثران.
        Log.w(TAG, "adhan screen visibility check failed", e)
        Decision(false, "foreground_unknown")
    }

    internal fun hasUsageAccess(ctx: Context): Boolean = try {
        val ops = ctx.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ops.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                ctx.packageName
            )
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                ctx.packageName
            )
        }
        mode == AppOpsManager.MODE_ALLOWED
    } catch (e: Exception) {
        android.util.Log.w("Thalab", "AdhanSystem: swallowed failure", e)
        false
    }

    /**
     * أحدث حزمة نشاط مستأنف غير متوقف خلال آخر 24 ساعة، أو
     * null بلا وصول استخدام/بلا حدث. القيم الرقمية لأن أسماء
     * ACTIVITY_RESUMED/PAUSED أُضيفت في API 29 بينما قيمها
     * (1/2/23) ثابتة منذ MOVE_TO_FOREGROUND/BACKGROUND.
     */
    private fun foregroundPackage(ctx: Context): String? {
        if (!hasUsageAccess(ctx)) return null
        val usm = ctx.getSystemService(Context.USAGE_STATS_SERVICE)
            as? UsageStatsManager ?: return null
        val now = System.currentTimeMillis()
        val events = usm.queryEvents(now - 24L * 60L * 60L * 1000L, now)
            ?: return null
        val resumedAt = HashMap<String, Long>()
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val pkg = event.packageName ?: continue
            when (event.eventType) {
                1 -> resumedAt[pkg] = event.timeStamp // ACTIVITY_RESUMED
                2, 23 -> resumedAt.remove(pkg) // ACTIVITY_PAUSED/STOPPED
            }
        }
        return resumedAt.maxByOrNull { it.value }?.key
    }

    /** حزم اللانشرات (رئيسي وثانوي) كما يعلنها النظام. */
    private fun homePackages(ctx: Context): Set<String> {
        val out = HashSet<String>()
        for (category in listOf(Intent.CATEGORY_HOME, Intent.CATEGORY_SECONDARY_HOME)) {
            val intent = Intent(Intent.ACTION_MAIN).addCategory(category)
            try {
                @Suppress("DEPRECATION")
                val resolved = ctx.packageManager.queryIntentActivities(intent, 0)
                resolved.forEach { out.add(it.activityInfo.packageName) }
            } catch (_: Exception) {
                // لانشر غير قابل للاستعلام لا يُخمَّن.
            }
            try {
                ctx.packageManager.resolveActivity(intent, 0)
                    ?.activityInfo?.packageName?.let { out.add(it) }
            } catch (_: Exception) {
            }
        }
        return out
    }
}

object AdhanScheduler {
    // يشاركه AdhanRenewal: موعد التجديد وآخر تشغيل في نفس الملف.
    internal const val PREFS = "thalab_adhan"
    private const val KEY_ENTRIES = "entries"
    private const val KEY_TZ_ID = "tz_id"
    const val ACTION_FIRE = "com.au7md.thalab_app.ADHAN_FIRE"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    // GEN-06 بقرار أحمد: نسخة حد أدنى في تخزين الجهاز DE حتى
    // يرن الأذان بعد إعادة التشغيل قبل أول فك قفل. ما يدخل DE
    // وقت ونوع حدث ومؤذن وإعدادات رنين فقط — لا موقع ولا أسماء
    // مستخدم ولا نصوص حرة (العنوان/الجسم/أسماء الشاشة تُترك
    // فارغة وتُشتق وقت الرنين). تُكتب وتُمسح مع كل حفظ/إلغاء.
    private const val DE_PREFS = "thalab_adhan_de"
    private const val KEY_LAST_FIRED = "last_fired"

    internal fun isUserUnlocked(ctx: Context): Boolean = try {
        (ctx.getSystemService(Context.USER_SERVICE) as UserManager)
            .isUserUnlocked
    } catch (e: Exception) {
        true
    }

    private fun dePrefs(ctx: Context) =
        ctx.createDeviceProtectedStorageContext()
            .getSharedPreferences(DE_PREFS, Context.MODE_PRIVATE)

    private fun minimal(e: AdhanEntry) = e.copy(
        title = "", body = "", stopLabel = "",
        prayerName = "", muezzinName = ""
    )

    private fun saveDe(ctx: Context, list: List<AdhanEntry>) {
        try {
            val arr = JSONArray()
            list.forEach { arr.put(minimal(it).toJson()) }
            dePrefs(ctx).edit().putString(KEY_ENTRIES, arr.toString())
                .commit()
        } catch (e: Exception) {
            Log.e(TAG, "DE save failed", e)
        }
    }

    private fun loadDe(ctx: Context): List<AdhanEntry> = try {
        val raw = dePrefs(ctx).getString(KEY_ENTRIES, null)
            ?: return emptyList()
        val arr = JSONArray(raw)
        (0 until arr.length()).map {
            AdhanEntry.fromJson(arr.getJSONObject(it))
        }
    } catch (e: Exception) {
        Log.e(TAG, "DE load failed", e)
        emptyList()
    }

    /**
     * آخر أذان أطلق فعلًا (معرّف:موعد) في DE: أذان رن قبل
     * أول فك قفل لا يُحذف من قائمة CE (غير متاحة وقتها)،
     * فبلا هذا الختم يعيد BOOT_COMPLETED بعد الفك تسليحه
     * داخل مهلة العشر دقائق فيرن ثانية. الختم في DE لأنه
     * يُكتب قبل الفك ويُقرأ بعده، ولا يحمل إلا معرّفًا ووقتًا.
     */
    fun markFired(ctx: Context, id: Int, whenMs: Long) {
        if (id < 0 || whenMs <= 0L) return
        try {
            dePrefs(ctx).edit()
                .putString(KEY_LAST_FIRED, "$id:$whenMs").commit()
        } catch (e: Exception) {
            Log.e(TAG, "DE markFired failed", e)
        }
    }

    private fun isLastFired(ctx: Context, e: AdhanEntry): Boolean = try {
        dePrefs(ctx).getString(KEY_LAST_FIRED, null) ==
            "${e.id}:${e.whenMs}"
    } catch (ex: Exception) {
        false
    }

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
        // commit لا apply: قائمة المنبهات يجب أن تنجو من إعادة
        // تشغيل/قتل فوري بعد الجدولة وإلا ضاع الأذان القادم.
        prefs(ctx).edit().putString(KEY_ENTRIES, arr.toString()).commit()
        saveDe(ctx, list)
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
            // وقت الأذان نفسه: منه يُحسب الموضع التقديري لو بدأ
            // صامتًا ثم أُلغي الصامت أثناء مدته.
            putExtra("whenMs", e.whenMs)
            // منبّه قبل الفجر: التكرار ومستوى الصوت واسم الإيقاف.
            putExtra("repeatCount", e.repeatCount)
            putExtra("volumePct", e.volumePct)
            putExtra("stopLabel", e.stopLabel)
            putExtra("prayerName", e.prayerName)
            putExtra("muezzinName", e.muezzinName)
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
        // فشل تسليح منبّه (قيود OEM/إذن) لا يمنع بقية الصلوات:
        // بدائل متدرجة وكل منبّه مستقل عن غيره.
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(e.whenMs, showPi), pi)
        } catch (ex: Exception) {
            Log.e(TAG, "setAlarmClock failed id=" + e.id, ex)
            try {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.whenMs, pi)
            } catch (ex2: Exception) {
                Log.e(TAG, "setExact failed id=" + e.id, ex2)
                try {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.whenMs, pi)
                } catch (ex3: Exception) {
                    Log.e(TAG, "setAndAllowWhileIdle failed id=" + e.id, ex3)
                }
            }
        }
    }

    /** مهلة الأذان المستحق للتو: نفس مهلة المستقبِل (10 دقائق). */
    private const val JUST_DUE_WINDOW_MS = 10 * 60 * 1000L

    fun schedule(ctx: Context, entries: List<AdhanEntry>): Int {
        // القائمة القديمة قبل المسح: مزامنة بدأت قبل الصلاة وعبرتها
        // أثناء التنفيذ كانت تحذف أذانها لأن موعده صار ماضيًا عند
        // التسليح. المستحق للتو وكان مسلّحًا فعلًا يبقى ويُطلق
        // فورًا؛ الجديد الماضي (فتح التطبيق بعد الصلاة) لا يُخترع.
        val previous = load(ctx)
        cancelAll(ctx)
        val now = System.currentTimeMillis()
        // معرّف مكرر كان يسلّح منبّهين لنفس الصلاة؛ الأخير يفوز
        // (نفس PendingIntent) والقائمة المحفوظة بلا تكرار.
        val kept = entries.filter { e ->
            !isLastFired(ctx, e) &&
                (e.whenMs > now ||
                (now - e.whenMs <= JUST_DUE_WINDOW_MS &&
                    previous.any {
                        // بعد إعادة تفسير منطقة قد يختلف whenMs
                        // المحفوظ عن المحسوب شمسيًا لنفس الصلاة؛
                        // وقت الحائط يطابقها فلا يضيع المستحق.
                        it.prayerKey == e.prayerKey &&
                            (it.whenMs == e.whenMs || it.wall == wallOf(e.whenMs))
                    }))
        }
            .distinctBy { it.id }
            .sortedBy { it.whenMs }
            // ختم وقت الحائط والمنطقة لحظة الجدولة: مرجع إعادة
            // الحساب لو تغيّرت المنطقة قبل فتح التطبيق التالي.
            .map { it.copy(wall = wallOf(it.whenMs)) }
        stampTimezone(ctx)
        save(ctx, kept)
        kept.forEach { arm(ctx, it) }
        // أفق جديد بُني الآن: أسبوع التجديد يبدأ من لحظة البناء
        // لا من موعد قديم قد يسبق انقضاء الأفق (ADH-01).
        try { AdhanRenewal.arm(ctx) } catch (e: Exception) {
            Log.e(TAG, "renewal arm after schedule failed", e)
        }
        return kept.size
    }

    /** وقت الحائط المحلي للحظة مطلقة بصيغة yyyy-MM-ddTHH:mm:ss. */
    private fun wallOf(whenMs: Long): String {
        val c = Calendar.getInstance().apply { timeInMillis = whenMs }
        return String.format(
            java.util.Locale.US, "%04d-%02d-%02dT%02d:%02d:%02d",
            c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1,
            c.get(Calendar.DAY_OF_MONTH), c.get(Calendar.HOUR_OF_DAY),
            c.get(Calendar.MINUTE), c.get(Calendar.SECOND)
        )
    }

    /** لحظة وقت الحائط في المنطقة الحالية؛ فشل التحليل يبقي
     *  الموعد الأصلي فلا يضيع أذان بسبب صيغة تالفة. */
    fun wallEpoch(wall: String, fallbackMs: Long): Long {
        if (wall.isEmpty()) return fallbackMs
        return try {
            val (date, time) = wall.substringBefore('.').split('T')
            val (y, mo, d) = date.split('-').map { it.toInt() }
            val parts = time.split(':').map { it.toInt() }
            Calendar.getInstance().apply {
                clear()
                set(y, mo - 1, d, parts[0], parts[1], parts.getOrElse(2) { 0 })
            }.timeInMillis
        } catch (ex: Exception) {
            Log.w(TAG, "wall parse failed: " + wall, ex)
            fallbackMs
        }
    }

    private fun stampTimezone(ctx: Context) {
        prefs(ctx).edit().putString(KEY_TZ_ID, TimeZone.getDefault().id).commit()
    }

    /**
     * تغيير المنطقة الزمنية (سفر/ضبط تلقائي): المواعيد المطلقة
     * المحفوظة محسوبة لبلد سابق، وإعادة تسليحها كما هي تؤذّن
     * بتوقيته حتى يُفتح التطبيق. تُعاد قراءة وقت حائط كل مدخل
     * في المنطقة الجديدة — نفس ساعة الصلاة على حائط البلد
     * الجديد — ثم يُختم اسمها فلا تتكرر إعادة التفسير. فتح
     * التطبيق بعدها يعيد الجدولة كاملة من الموقع المحفوظ/
     * المحدّث فيحلّ الحساب الشمسي الدقيق محل هذا التقريب.
     * تغيير الساعة وحده بنفس المنطقة لا يحرّك شيئًا: اللحظة
     * الشمسية المطلقة صحيحة أصلًا وتصحيح الساعة لا ينقلها.
     * مداخل إصدار أقدم بلا حائط/ختم: تُختم وتُشتق حيطانها من
     * مواعيدها الحالية فتعمل من التغيير التالي، ومواعيدها
     * الحالية تبقى كما هي حتى المزامنة التالية.
     */
    private fun reinterpretForTimezone(
        ctx: Context,
        entries: List<AdhanEntry>
    ): List<AdhanEntry> {
        val currentTz = TimeZone.getDefault().id
        val stampedTz = prefs(ctx).getString(KEY_TZ_ID, null)
        if (stampedTz == currentTz) return entries
        stampTimezone(ctx)
        if (stampedTz == null) {
            return entries.map {
                if (it.wall.isEmpty()) it.copy(wall = wallOf(it.whenMs)) else it
            }
        }
        Log.i(TAG, "timezone changed " + stampedTz + " -> " + currentTz +
            ", reinterpreting " + entries.size + " adhan entries")
        return entries.map {
            it.copy(whenMs = wallEpoch(it.wall, it.whenMs))
        }
    }

    /** إلغاء منبّهات مداخل سقطت من القائمة: تغيير المنطقة لا
     *  يمسح منبّهات النظام، فالساقط بلا إلغاء يطلق بموعد
     *  البلد السابق رغم حذفه — أذان شبحي مكرر. */
    private fun cancelDropped(ctx: Context, dropped: List<AdhanEntry>) {
        if (dropped.isEmpty()) return
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        dropped.forEach { e ->
            pending(ctx, e, false)?.let {
                am.cancel(it)
                it.cancel()
            }
        }
    }

    fun rearm(ctx: Context, excludeId: Int? = null) {
        val now = System.currentTimeMillis()
        if (!isUserUnlocked(ctx)) {
            // قبل أول فك قفل CE غير متاح: التسليح من نسخة DE
            // فقط، وبلا حفظ في CE حتى لا تُمسح القائمة
            // الحقيقية بقائمة فارغة. نسخة DE نفسها تُنقّى
            // وتُحفظ (هي متاحة قبل الفك) فلا يبقى فيها ما
            // أطلق أو فات. المستحق داخل المهلة يطلق فورًا.
            val deKept = loadDe(ctx).filter {
                it.id != excludeId && !isLastFired(ctx, it) &&
                    it.whenMs > now - JUST_DUE_WINDOW_MS
            }
            saveDe(ctx, deKept)
            deKept.forEach { arm(ctx, it) }
            return
        }
        // إعادة تشغيل/تحديث بعد الصلاة بدقائق: المستحق داخل مهلة
        // المستقبِل يُسلَّح بموعد ماضٍ فيُطلق فورًا بدل حذفه.
        // المستقبِل نفسه يستثني من أطلق للتو حتى لا يدور.
        // إعادة تفسير الحائط عند تغيير المنطقة قبل الترشيح:
        // صلاة فاتت في المنطقة الجديدة تسقط (لا أذان متأخر
        // بلا معنى) وداخل المهلة تطلق فورًا كالمستحق تمامًا.
        val all = reinterpretForTimezone(ctx, load(ctx))
        val kept = all.filter {
            it.id != excludeId && !isLastFired(ctx, it) &&
                it.whenMs > now - JUST_DUE_WINDOW_MS
        }
        cancelDropped(ctx, all.filter { e -> kept.none { it.id == e.id } })
        save(ctx, kept)
        kept.forEach { arm(ctx, it) }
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
        prefs(ctx).edit().remove(KEY_TZ_ID).commit()
        save(ctx, emptyList())
        // الإلغاء الكلي بداية كل مزامنة، ومسار إيقاف الإشعارات
        // العام لا يصل لجدولة أصلية أصلًا: التسليح هنا أيضًا
        // حتى لا تنقطع سلسلة التجديد في أي مسار مزامنة. التجديد
        // نفسه يحترم الإعدادات المحفوظة فلا يعيد ما أوقفه
        // المستخدم؛ يعيد بناء ما تسمح به إعداداته فقط.
        try { AdhanRenewal.arm(ctx) } catch (e: Exception) {
            Log.e(TAG, "renewal arm after cancelAll failed", e)
        }
    }

    /** معرّف منبّه تجربة الأذان؛ خارج نطاق معرّفات الجدولة الحقيقية. */
    const val TEST_ID = 9999
}

class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // منبّه قديم جدًا (تأخر النظام/تغيّرت الساعة): أذان فات
        // بأكثر من 10 دقائق لا يُشغَّل فجأة في وقت غلط؛ الشاشة
        // والإشعار معه. داخل 10 دقائق يشتغل بموضعه التقديري.
        val whenMs = intent.getLongExtra("whenMs", 0L)
        if (whenMs > 0L && System.currentTimeMillis() - whenMs > 10 * 60 * 1000L) {
            Log.w(TAG, "stale adhan alarm ignored, late by " +
                (System.currentTimeMillis() - whenMs) + "ms")
            try { AdhanScheduler.rearm(context) } catch (e: Exception) {
                Log.e(TAG, "rearm after stale failed", e)
            }
            return
        }
        // ختم الإطلاق قبل أي شيء: لو رن قبل فك القفل ثم فُتح
        // خلال المهلة لا يعيد BOOT_COMPLETED تسليحه ثانية.
        AdhanScheduler.markFired(
            context,
            intent.getIntExtra("id", -1),
            whenMs
        )
        // سلسلة بلا انقطاع: كل إطلاق يعيد تسليح الباقي من القائمة
        // المحفوظة، فلا تعتمد الصلاة التالية على فتح التطبيق.
        try {
            AdhanScheduler.rearm(context, intent.getIntExtra("id", -1))
        } catch (e: Exception) {
            Log.e(TAG, "chain rearm failed", e)
        }
        // كتم مرة واحدة من ويدجت الصلاة القادمة: الأذان نفسه لا
        // يُشغَّل لهذه الصلاة اليوم، والإعداد الدائم لا يُمسّ.
        val prayerKey = intent.getStringExtra("prayerKey") ?: ""
        if (prayerKey.isNotEmpty() &&
            ThalabWidgetStore.isPrayerMutedOnce(context, prayerKey)
        ) {
            return
        }
        // نسخة DE بلا عنوان (نص فارغ لا غائب): البديل عند الفراغ.
        val title = intent.getStringExtra("title")
            ?.takeIf { it.isNotEmpty() }
            ?: ThalabLocale.pick(context, "الأذان", "Adhan")
        val body = intent.getStringExtra("body") ?: ""
        val svc = Intent(context, AdhanService::class.java).apply {
            action = AdhanService.ACTION_PLAY
            intent.extras?.let { putExtras(it) }
        }
        try {
            ContextCompat.startForegroundService(context, svc)
        } catch (e: Exception) {
            Log.e(TAG, "startForegroundService failed", e)
            AdhanService.postFallback(
                context, title, body, prayerKey,
                intent.getLongExtra("whenMs", 0L)
            )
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
        // منبّهات AlarmManager لا تنجو من إعادة التشغيل/التحديث:
        // التجديد يُعاد تسليحه من موعده المحفوظ، وإن فات موعده
        // والجهاز مطفأ يُجدَّد بعد الإقلاع بدقيقة فيُبنى الأفق
        // من جديد بدل انتظار أسبوع آخر بلا أذان (ADH-01).
        // التجديد يحتاج تخزين CE ومحرك Flutter: بعد فك القفل
        // فقط. قبل الفك يكفي تسليح DE أعلاه، وBOOT_COMPLETED
        // بعد الفك يعيد التجديد من موعده المحفوظ.
        if (AdhanScheduler.isUserUnlocked(context)) {
            try {
                // تغيير الساعة/المنطقة: الأذان والمنبّه أعيد تفسيرهما
                // حائطيًا أعلاه، لكن تنبيهات flutter_local_notifications
                // (قبل/بعد والأذكار) مجدولة بمواعيد مطلقة ومستقبل
                // الإضافة لا يستمع لهذين الحدثين أصلًا، فتبقى على
                // الحائط القديم حتى فتح التطبيق أو التجديد الأسبوعي.
                // تجديد قريب يعيد بناءها كلها بالحائط الجديد.
                if (intent.action == Intent.ACTION_TIME_CHANGED ||
                    intent.action == Intent.ACTION_TIMEZONE_CHANGED
                ) {
                    AdhanRenewal.armSoon(context)
                } else {
                    AdhanRenewal.armFromStored(context)
                }
            } catch (e: Exception) {
                Log.e(TAG, "renewal rearm failed", e)
            }
        }
    }
}

/**
 * تجديد جدولة الأذان ذاتيًا بلا فتح التطبيق (ADH-01).
 *
 * الأفق المبني عند كل مزامنة: أذان أصلي 30 يومًا وتنبيهات
 * قبل/بعد 14 يومًا، وكان ينقضي بصمت لو غاب المستخدم أسابيع.
 * الحل سلسلة منبّه تجديد أسبوعي: كل إطلاق يعيد تسليح التالي
 * أولًا ثم يشغّل محرك Flutter بلا واجهة يعيد المزامنة الكاملة
 * من الموقع المحفوظ (نفس مسار إعادة جدولة الإقلاع)، فيُبنى
 * أفق جديد قبل انقضاء الحالي بهامش فشل مرة كاملة للتنبيهات
 * وثلاث مرات للأذان نفسه. بلا dependency ولا permission جديد:
 * AlarmManager ومستقبلات الإقلاع وقناتا الأذان والودجات
 * القائمة فقط، ومنبّه دقيق بلا أيقونة شريط حالة وبلا صوت ولا
 * إشعار فلا إزعاج. إعادة التسليح اليومية عند كل أذان
 * (AdhanScheduler.rearm) لا تصفّر الأسبوع وإلا تأجل التجديد
 * للأبد ما دام الأذان يرن.
 */
object AdhanRenewal {
    const val ACTION = "com.au7md.thalab_app.ADHAN_RENEWAL"
    const val CHANNEL = "com.au7md.thalab_app/adhan_renewal"
    const val RENEWAL_INTERVAL_MS = 7L * 24L * 60L * 60L * 1000L

    // خارج معرّفات الأذان (20000+) والتجربة (9999) وعرض المنبّه (7).
    private const val REQUEST_CODE = 31001
    private const val KEY_NEXT = "renewal_next_ms"
    private const val KEY_LAST = "renewal_last_ms"

    /** فات الموعد والجهاز مطفأ: تجديد بعد دقيقة من الإقلاع. */
    private const val OVERDUE_DELAY_MS = 60_000L

    /** أول تسليح بعد تحديث بلا موعد محفوظ: قريبًا لبناء الأفق. */
    private const val FIRST_DELAY_MS = 5 * 60_000L

    private fun prefs(ctx: Context) =
        ctx.getSharedPreferences(AdhanScheduler.PREFS, Context.MODE_PRIVATE)

    /** تسليح التجديد بعد أسبوع من الآن (كل مزامنة/إطلاق). */
    fun arm(ctx: Context) =
        armAt(ctx, System.currentTimeMillis() + RENEWAL_INTERVAL_MS)

    /**
     * إعادة تسليح بعد إقلاع/تحديث/تغيير وقت من الموعد المحفوظ:
     * القادم كما هو، والفائت بعد دقيقة، وبلا موعد محفوظ (أول
     * تشغيل لهذا الإصدار بعد تحديث) بعد خمس دقائق حتى يُبنى
     * الأفق وتُثبَّت السلسلة بلا انتظار فتح التطبيق.
     */
    /** تجديد قريب بعد تغيير ساعة/منطقة زمنية (دقيقة واحدة). */
    fun armSoon(ctx: Context) =
        armAt(ctx, System.currentTimeMillis() + OVERDUE_DELAY_MS)

    fun armFromStored(ctx: Context) {
        val stored = prefs(ctx).getLong(KEY_NEXT, 0L)
        val now = System.currentTimeMillis()
        when {
            stored > now -> armAt(ctx, stored)
            stored > 0L -> armAt(ctx, now + OVERDUE_DELAY_MS)
            else -> armAt(ctx, now + FIRST_DELAY_MS)
        }
    }

    private fun armAt(ctx: Context, whenMs: Long) {
        // commit لا apply: موعد التجديد يجب أن ينجو من قتل فوري
        // أو إعادة تشغيل وإلا انقطعت السلسلة بصمت.
        prefs(ctx).edit().putLong(KEY_NEXT, whenMs).commit()
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx,
            REQUEST_CODE,
            Intent(ctx, AdhanRenewalReceiver::class.java).setAction(ACTION),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        // دقيق ويتجاوز Doze بالإذن القائم أصلًا (USE_EXACT_ALARM)،
        // وبلا setAlarmClock فلا أيقونة منبّه دائمة لعمل صامت.
        // منع الدقة (سحب إذن/قيود OEM) يرجع لمنبّه غير دقيق
        // قد يتأخر ساعات: هامش الأسبوع داخل الأفق يحتمله.
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            am.canScheduleExactAlarms()
        try {
            if (!exact) throw SecurityException("exact alarms not allowed")
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pi)
        } catch (ex: Exception) {
            Log.w(TAG, "renewal exact arm failed, inexact fallback", ex)
            try {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, whenMs, pi)
            } catch (ex2: Exception) {
                Log.e(TAG, "renewal arm failed", ex2)
            }
        }
    }

    fun markRan(ctx: Context) {
        prefs(ctx).edit()
            .putLong(KEY_LAST, System.currentTimeMillis()).commit()
    }

    fun nextMs(ctx: Context): Long = prefs(ctx).getLong(KEY_NEXT, 0L)

    fun lastMs(ctx: Context): Long = prefs(ctx).getLong(KEY_LAST, 0L)
}

/**
 * مستقبل منبّه التجديد: يعيد تسليح الأسبوع التالي أولًا حتى
 * لا يقطع فشل المحرك السلسلة، ثم يشغّل المزامنة بلا واجهة
 * تحت goAsync وقفل يقظة قصير (إذنه قائم أصلًا).
 */
class AdhanRenewalReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            AdhanRenewal.arm(context)
        } catch (e: Exception) {
            Log.e(TAG, "renewal rearm on fire failed", e)
        }
        try {
            AdhanRenewal.markRan(context)
        } catch (e: Exception) {
            Log.e(TAG, "renewal markRan failed", e)
        }
        val pending = goAsync()
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val lock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK, "thalab:adhan-renewal"
        )
        try {
            lock.acquire(60_000L)
        } catch (e: Exception) {
            Log.w(TAG, "renewal wakelock failed", e)
        }
        AdhanRenewalRunner.run(context) {
            try {
                if (lock.isHeld) lock.release()
            } catch (e: Exception) {
                Log.w(TAG, "renewal wakelock release failed", e)
            }
            pending.finish()
        }
    }
}

/**
 * محرك Flutter بلا واجهة لمزامنة التجديد فقط: يسجّل الإضافات
 * وقناتي الأذان والودجات كما في النشاط الرئيسي، وينفّذ نقطة
 * دخول adhanRenewalEntrypoint التي تعيد المزامنة من الموقع
 * المحفوظ ثم ترسل done على قناة التجديد فيُدمَّر المحرك
 * فورًا. حارس خمسين ثانية يدمّره لو علّق أي مسار، وتشغيل
 * متزامن ثانٍ يُرفض فلا تتنافس مزامنتا تجديد. المزامنة نفسها
 * إعادة بناء كاملة من الإعدادات المحفوظة، فتزامنها النادر مع
 * فتح المستخدم التطبيق في اللحظة نفسها ينتهي بنفس النتيجة.
 */
object AdhanRenewalRunner {
    private val running = AtomicBoolean(false)
    private const val WATCHDOG_MS = 50_000L

    fun run(ctx: Context, onDone: () -> Unit) {
        if (!running.compareAndSet(false, true)) {
            onDone()
            return
        }
        val appCtx = ctx.applicationContext
        val handler = Handler(Looper.getMainLooper())
        var engine: FlutterEngine? = null
        var finished = false
        fun finish() {
            if (finished) return
            finished = true
            handler.removeCallbacksAndMessages(null)
            try {
                engine?.destroy()
            } catch (e: Exception) {
                Log.w(TAG, "renewal engine destroy failed", e)
            }
            running.set(false)
            onDone()
        }
        handler.postDelayed({
            Log.w(TAG, "renewal watchdog: destroying engine")
            finish()
        }, WATCHDOG_MS)
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(appCtx)
            loader.ensureInitializationComplete(appCtx, null)
            val e = FlutterEngine(appCtx)
            engine = e
            GeneratedPluginRegistrant.registerWith(e)
            AdhanChannel.register(e, appCtx)
            ThalabWidgetChannel.register(e, appCtx)
            MethodChannel(e.dartExecutor.binaryMessenger, AdhanRenewal.CHANNEL)
                .setMethodCallHandler { call, result ->
                    if (call.method == "done") {
                        result.success(true)
                        // التدمير بعد الرد لا أثناء معالجة النداء.
                        handler.post { finish() }
                    } else {
                        result.notImplemented()
                    }
                }
            e.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    loader.findAppBundlePath(), "adhanRenewalEntrypoint"
                )
            )
        } catch (ex: Exception) {
            Log.e(TAG, "renewal engine failed", ex)
            finish()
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

        /** نسخة الخدمة الحية لقناة Dart (كتم/حالة/إيقاف بلا بدء خدمة من الخلفية). */
        @Volatile
        var instance: AdhanService? = null
            private set

        /**
         * لقطة حالة الأذان الجاري لشاشة Flutter: تبقى بعد انتهاء
         * الخدمة حتى تعرف الشاشة المفتوحة أنه انتهى بدل عدّاد
         * وهمي، وتُستبدل كاملة عند كل أذان جديد.
         */
        @Volatile
        var snapshot: Map<String, Any?> = mapOf("active" to false)
            private set

        internal fun publishSnapshot(s: Map<String, Any?>) {
            snapshot = s
        }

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

        fun postFallback(
            ctx: Context,
            title: String,
            body: String,
            prayerKey: String = "",
            whenMs: Long = 0L,
            showScreenAutomatically: Boolean =
                AdhanScreenVisibility.current(ctx).showAutomatically
        ) {
            ensureChannels(ctx)
            val open = PendingIntent.getActivity(
                ctx, 8, adhanOpenIntent(ctx, prayerKey, whenMs),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val b = NotificationCompat.Builder(ctx, FALLBACK_CHANNEL_ID)
                .setSmallIcon(ctx.applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(body)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_ALARM)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(open)
            // حتى لو منع النظام الخدمة الأمامية، شاشة الأذان
            // تصل كإشعار كامل الشاشة فقط بقرار الظهور نفسه:
            // قفل/إطفاء/شاشة رئيسية، لا داخل تطبيق آخر أو الثعلب.
            if (showScreenAutomatically && prayerKey in ADHAN_SCREEN_PRAYERS) {
                b.setFullScreenIntent(open, true)
            }
            val n = b.build()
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
    private var repeatRemaining = 1
    private var volumePctOverride = -1
    private var stopLabel = ""
    private var prayerKey = ""
    private var prayerName = ""
    private var muezzinName = ""
    private var muezzinId = ""
    // قرار ظهور الشاشة يُحسب مرة عند بدء هذا الأذان ويُثبَّت:
    // تحديث الإشعار أثناء التشغيل لا يقلبه فجأة.
    private var showScreenAutomatically = false
    private var screenVisibilityReason = "foreground_unknown"
    // كتم صريح من شاشة الأذان: مستقل عن الصامت؛ الأذان يكمل
    // تقدّمه صامتًا وإلغاء الكتم يرجّع الصوت عند موضعه.
    private var userMuted = false
    // كتمان مؤقتان منفصلان (ADH-03): مكالمة جارية، وفقدان تركيز
    // صوت. كانا علمًا واحدًا فمراقب المكالمة يلغي كتم فقدان
    // التركيز خلال ثانية وعودة التركيز تلغي كتم المكالمة. كل
    // مسار يكتب علمه فقط، ولا يرجع الصوت إلا بزوال السببين،
    // والأذان يكمل تقدّمه صامتًا فلا يضيع موضعه.
    private var callMuted = false
    private var focusMuted = false
    private val callWatcher = object : Runnable {
        override fun run() {
            if (finished || !playbackStarted) return
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val inCall = audio.mode == AudioManager.MODE_IN_CALL ||
                audio.mode == AudioManager.MODE_IN_COMMUNICATION
            if (inCall != callMuted) {
                callMuted = inCall
                applyEffectiveVolume()
                publishState()
            }
            mainHandler.postDelayed(this, 1000L)
        }
    }
    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                focusMuted = true
                applyEffectiveVolume()
                publishState()
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                // عودة التركيز تزيل كتم التركيز وحده؛ مكالمة
                // جارية يبقى كتمها بعلمها حتى تنتهي.
                focusMuted = false
                applyEffectiveVolume()
                publishState()
            }
        }
    }

    // قناة صوت الأذان: false قناة الإشعارات كالمعتاد، true قناة
    // الوسائط (STREAM_MUSIC) فزرار الصوت يوطّي الأذان. وvolumeKeyStop
    // تابع لها: أي ضغطة زرار صوت أثناء التشغيل توقّف الأذان.
    // يُقرآن من تفضيلات Flutter لحظة التشغيل (كنسبة الصوت)، فلا
    // حاجة لإعادة جدولة عند تغييرهما ويسافران في النسخ الاحتياطي.
    private var mediaChannel = false
    private var volumeKeyStop = false
    private var curAttrs: AudioAttributes? = null

    // احترام الصامت تقديريًا: لحظة بدء الأذان الفعلية (whenMs من
    // المنبّه، أو الآن للمعاينة) هي مرجع الموضع؛ لو بدأ صامتًا
    // وأُلغي الصامت بعد س ثانية يبدأ الصوت من الثانية س في
    // المقطع لا من البداية، ولو انتهت مدة المقطع أثناء الصمت
    // لا يُشغَّل شيء. ولو صمت الهاتف أثناء التشغيل يُكتم الصوت
    // والمشغّل يكمل تقدّمه، فيرجع الصوت عند موضعه الحالي.
    private var adhanStartMs = 0L
    private var beganSilent = false
    private var waitingForNormal = false
    private var preparedDurationMs = -1
    private var playbackStarted = false
    private var finished = false
    private var ringerReceiver: BroadcastReceiver? = null
    private val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())
    private val waitTimeout = Runnable { finish(keepNotification = true) }
    private val seekFallback = Runnable { startNow() }

    // رصد ضغطة زرار الصوت أثناء أذان الوسائط: الخدمة بلا نافذة
    // فلا تصلها أحداث مفاتيح؛ نرصد أثر الضغطة نفسه (تغيّر مستوى
    // STREAM_MUSIC) بفحص قصير متكرر طوال التشغيل فقط. ضغطة عند
    // أقصى/أدنى مستوى لا تغيّر المستوى فلا تُرصد — حدّ معروف.
    private var musicVolumeBaseline = -1
    private val volumeWatcher = object : Runnable {
        override fun run() {
            if (finished || !playbackStarted) return
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val cur = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
            if (musicVolumeBaseline >= 0 && cur != musicVolumeBaseline) {
                Log.i(TAG, "volume key during media adhan -> stopping")
                finish(keepNotification = true)
                return
            }
            mainHandler.postDelayed(this, 200L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            // أول ضغطة إيقاف: الصوت يقف والإشعار نفسه يبقى
            // انسيابيًا قابلًا للمسح فورًا، بلا ضغطة ثانية.
            finish(keepNotification = true, forceNotification = true)
            return START_NOT_STICKY
        }
        curTitle = intent?.getStringExtra("title")
            ?.takeIf { it.isNotEmpty() }
            ?: ThalabLocale.pick(this, "الأذان", "Adhan")
        curBody = intent?.getStringExtra("body") ?: ""
        val muezzin = intent?.getStringExtra("muezzin") ?: ""
        useRinger = intent?.getBooleanExtra("followRinger", true) ?: true
        strength = (intent?.getIntExtra("strength", 1) ?: 1).coerceIn(0, 2)
        vibrate = intent?.getBooleanExtra("vibrate", false) ?: false
        val whenMs = intent?.getLongExtra("whenMs", 0L) ?: 0L
        adhanStartMs = if (whenMs > 0L) whenMs else System.currentTimeMillis()
        readChannelPrefs()
        finished = false
        playbackStarted = false
        preparedDurationMs = -1
        repeatRemaining = (intent?.getIntExtra("repeatCount", 1) ?: 1).coerceIn(1, 5)
        volumePctOverride = (intent?.getIntExtra("volumePct", -1) ?: -1).coerceIn(-1, 100)
        stopLabel = intent?.getStringExtra("stopLabel") ?: ""
        prayerKey = intent?.getStringExtra("prayerKey") ?: ""
        prayerName = intent?.getStringExtra("prayerName") ?: ""
        muezzinName = intent?.getStringExtra("muezzinName") ?: ""
        muezzinId = muezzin
        userMuted = false
        callMuted = false
        focusMuted = false
        val visibility = AdhanScreenVisibility.current(this)
        showScreenAutomatically = visibility.showAutomatically
        screenVisibilityReason = visibility.reason
        Log.i(TAG, "adhan screen automatic show=" + showScreenAutomatically +
            " reason=" + screenVisibilityReason)
        instance = this

        ensureChannels(this)
        cleanup() // لو كان أذان سابق يعمل
        instance = this
        publishState()

        try {
            val n = buildNotification(withStop = true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(NOTIF_ID, n)
            }
        } catch (e: Exception) {
            Log.e(TAG, "startForeground failed", e)
            postFallback(this, curTitle, curBody, prayerKey, adhanStartMs, showScreenAutomatically)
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
        beganSilent = useRinger && audio.ringerMode != AudioManager.RINGER_MODE_NORMAL
        // نجهّز المشغّل دائمًا حتى في الصمت: مدة المقطع لازمة
        // لحساب الموضع التقديري ومهلة الانتظار، والتحضير صامت.
        prepare(muezzin)
        return START_NOT_STICKY
    }

    /** ينشر لقطة الحالة لشاشة Flutter عبر قناة الأذان. */
    internal fun publishState() {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        publishSnapshot(
            mapOf<String, Any?>(
                "active" to !finished,
                "prayerKey" to prayerKey,
                "prayerName" to prayerName,
                "muezzinName" to muezzinName,
                "muezzinId" to muezzinId,
                "startedMs" to adhanStartMs,
                "durationMs" to if (preparedDurationMs > 0) {
                    preparedDurationMs.toLong() * repeatRemaining
                } else {
                    0L
                },
                "playing" to playbackStarted,
                "waitingSilent" to waitingForNormal,
                "userMuted" to userMuted,
                // الشاشة تعرض سببًا واحدًا «مكالمة/تركيز»:
                // أيٌّ من العلمين يعني كتمًا مؤقتًا قائمًا.
                "focusMuted" to (callMuted || focusMuted),
                "ringer" to when (audio.ringerMode) {
                    AudioManager.RINGER_MODE_NORMAL -> "normal"
                    AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
                    else -> "silent"
                },
                "followRinger" to useRinger,
                "screenAutoShow" to showScreenAutomatically,
                "screenVisibilityReason" to screenVisibilityReason
            )
        )
    }

    /** الحجم الفعلي: صامت/كتم مستخدم/مكالمة/فقدان تركيز أيٌّ منها يكتم. */
    internal fun applyEffectiveVolume() {
        val mp = player ?: return
        try {
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val silent = useRinger &&
                audio.ringerMode != AudioManager.RINGER_MODE_NORMAL
            val v = if (userMuted || callMuted || focusMuted || silent) 0f else adhanVolume()
            mp.setVolume(v, v)
        } catch (e: Exception) {
            Log.e(TAG, "setVolume failed", e)
        }
    }

    /**
     * كتم/إلغاء كتم من شاشة الأذان. يرجع الحالة الجديدة أو null
     * لو لا أذان جارٍ (انتهى قبل الضغطة) فلا كتم وهمي في الواجهة.
     */
    internal fun toggleUserMute(): Boolean? {
        if (finished) return null
        userMuted = !userMuted
        applyEffectiveVolume()
        publishState()
        return userMuted
    }

    internal fun stopFromScreen() {
        finish(keepNotification = true, forceNotification = true)
    }

    /** إعدادا قناة الصوت من تفضيلات Flutter (مفاتيح Dart نفسها). */
    private fun readChannelPrefs() {
        try {
            val p = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            mediaChannel = p.getBoolean("flutter.adhan_media_channel", false)
            volumeKeyStop = mediaChannel &&
                p.getBoolean("flutter.adhan_volume_key_stop", false)
        } catch (e: Exception) {
            mediaChannel = false
            volumeKeyStop = false
        }
    }

    /** الثواني المنقضية من مدة الأذان حتى الآن (لا سالبة أبدًا). */
    private fun elapsedMs(): Long =
        (System.currentTimeMillis() - adhanStartMs).coerceAtLeast(0L)

    /**
     * المدة الكلية قبل بدء التشغيل: مدة المقطع × التكرارات
     * الباقية (منبّه قبل الفجر يكرر 1..5؛ الأذان مرة واحدة).
     * سالبة لو المدة مجهولة.
     */
    private fun totalDurationMs(): Long =
        if (preparedDurationMs > 0) preparedDurationMs.toLong() * repeatRemaining else -1L

    /**
     * استئناف بعد صمت عند الموضع التقديري: التكرارات التي مرت
     * كاملة أثناء الصمت تُخصم، والبدء من باقي القسمة داخل
     * المقطع الحالي. انتهت المدة الكلية فلا صوت.
     */
    private fun resumeAtElapsed() {
        val elapsed = elapsedMs()
        val total = totalDurationMs()
        if (total > 0 && elapsed >= total) {
            Log.i(TAG, "unmuted after adhan duration -> no playback")
            finish(keepNotification = true)
            return
        }
        var offset = elapsed
        if (preparedDurationMs > 0 && repeatRemaining > 1) {
            val skipped = (elapsed / preparedDurationMs).toInt()
            if (skipped > 0) {
                repeatRemaining = (repeatRemaining - skipped).coerceAtLeast(1)
                offset = elapsed % preparedDurationMs
            }
        }
        Log.i(TAG, "ringer back to normal -> resuming at " + offset + "ms")
        startPlayback(offset)
    }

    /**
     * بدأ الأذان صامتًا والمشغّل جاهز: ننتظر إلغاء الصامت داخل
     * مدة المقطع فقط. انتهت المدة أصلًا (أو أثناء الانتظار
     * بالمهلة) فلا صوت ولا إعادة من البداية.
     */
    private fun waitForNormalMode() {
        val elapsed = elapsedMs()
        val total = totalDurationMs()
        if (total > 0 && elapsed >= total) {
            Log.i(TAG, "adhan duration already over while silent -> no playback")
            finish(keepNotification = true)
            return
        }
        waitingForNormal = true
        curBody = if (prayerKey == "fajr_pre") {
            ThalabLocale.pick(
                this,
                "الموبايل صامت: حوّله للوضع العادي وسيكمل المنبه من موضعه",
                "Phone is silent: switch to normal mode and the alarm resumes at its position"
            )
        } else {
            ThalabLocale.pick(
                this,
                "الموبايل صامت: حوّله للوضع العادي وسيكمل الأذان من موضعه",
                "Phone is silent: switch to normal mode and the adhan resumes at its position"
            )
        }
        (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .notify(NOTIF_ID, buildNotification(withStop = true))
        publishState()
        registerRingerListener()
        // المهلة بقية مدة المقطع؛ مدة مجهولة تُحصر بعشر دقائق.
        val remaining = if (total > 0) {
            (total - elapsed).coerceAtLeast(0L)
        } else {
            10 * 60 * 1000L
        }
        mainHandler.removeCallbacks(waitTimeout)
        mainHandler.postDelayed(waitTimeout, remaining)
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
                    resumeAtElapsed()
                } else if (player != null && playbackStarted) {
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
        // منبّه قبل الفجر له مستوى صوته الخاص إن حُدّد.
        if (volumePctOverride >= 0) return volumePctOverride / 100f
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

    /**
     * صمت أثناء التشغيل: كتم فوري والمشغّل يكمل تقدّمه (الموضع
     * التقديري نفسه)، وإلغاء الصمت يرجّع الصوت عند موضعه الحالي.
     * في قناة الوسائط الصامت لا يكتم STREAM_MUSIC نظاميًا، فالكتم
     * هنا هو ما يجعل الأذان يحترم الصامت في الوضعين.
     */
    private fun applyRingerToPlayer(mode: Int) {
        if (!useRinger) return
        // الحجم الفعلي يجمع الصامت وكتم الشاشة والمكالمة معًا:
        // إلغاء الصامت لا يلغي كتمًا صريحًا من المستخدم.
        applyEffectiveVolume()
        publishState()
    }

    /**
     * تجهيز المشغّل بلا صوت: خصائص القناة المختارة (إشعارات كما
     * هو افتراضيًا، أو وسائط USAGE_MEDIA فيتحكم زرار الصوت في
     * STREAM_MUSIC)، والمصدر، وعند الجاهزية إما الانتظار صامتًا
     * أو البدء. تركيز الصوت يُطلب عند البدء الفعلي فقط، فلا
     * يُخفت صوت غيره أثناء انتظار صامت قد لا ينتهي بصوت.
     */
    private fun prepare(muezzin: String) {
        try {
            val usage = when {
                mediaChannel -> AudioAttributes.USAGE_MEDIA
                useRinger && strength < 2 -> AudioAttributes.USAGE_NOTIFICATION
                else -> AudioAttributes.USAGE_ALARM
            }
            val attrs = AudioAttributes.Builder()
                .setUsage(usage)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            curAttrs = attrs

            val mp = MediaPlayer()
            mp.setAudioAttributes(attrs)
            if (!setAdhanSource(mp, muezzin, attrs)) {
                Log.w(TAG, "no adhan source for '" + muezzin + "' -> default sound")
                mp.setDataSource(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            }
            mp.setOnCompletionListener {
                // تكرار صوت قبل الفجر 1..5: إعادة من البداية
                // بنفس المشغّل، وزر الإيقاف يقطع الكل فورًا.
                if (repeatRemaining > 1) {
                    repeatRemaining--
                    try {
                        it.seekTo(0)
                        it.start()
                        vibrateNow()
                    } catch (e: Exception) {
                        Log.e(TAG, "repeat failed", e)
                        finish(keepNotification = true)
                    }
                } else {
                    finish(keepNotification = true)
                }
            }
            mp.setOnErrorListener { _, what, extra ->
                Log.e(TAG, "player error " + what + "/" + extra)
                finish(keepNotification = true)
                true
            }
            mp.setOnPreparedListener {
                if (finished) return@setOnPreparedListener
                preparedDurationMs = try { it.duration } catch (e: Exception) {
                    android.util.Log.w("Thalab", "AdhanSystem: swallowed failure", e)
                    -1
                }
                publishState()
                // وضع الرنين لحظة الجاهزية هو الحكم، لا لحظة
                // البدء: إلغاء الصمت أثناء التحضير يبدأ من الموضع
                // التقديري فورًا، والصمت الطارئ ينتظر كالبدء صامتًا.
                val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                val silentNow = useRinger &&
                    audio.ringerMode != AudioManager.RINGER_MODE_NORMAL
                when {
                    silentNow -> {
                        Log.i(TAG, "ringer not normal -> waiting, duration=" + preparedDurationMs)
                        waitForNormalMode()
                    }
                    beganSilent -> resumeAtElapsed()
                    else -> startPlayback(0L)
                }
            }
            if (useRinger) registerRingerListener()
            // الإسناد قبل التحضير: إيقاف يصل أثناء التحضير يجب أن
            // يجد المشغل فيوقفه، لا أن يفوته فيبدأ الأذان بعد الإيقاف.
            player = mp
            mp.prepareAsync()
        } catch (e: Exception) {
            Log.e(TAG, "prepare failed", e)
            finish(keepNotification = true)
        }
    }

    /**
     * بدء الصوت عند [offsetMs] من المقطع (الموضع التقديري بعد
     * صمت، أو صفر للبدء العادي). البحث قبل البدء حتى لا يُسمع
     * أول المقطع لحظة ثم يقفز؛ ومهلة احتياطية تبدأ لو لم يصل
     * إشعار اكتمال البحث.
     */
    private fun startPlayback(offsetMs: Long) {
        val mp = player ?: return
        if (playbackStarted || finished) return
        curAttrs?.let { requestFocus(it) }
        // خط أساس مستوى الوسائط قبل أي بحث، حتى تُرصد ضغطة
        // زرار صوت أثناء انتظار اكتمال البحث أيضًا.
        if (mediaChannel && volumeKeyStop) {
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            musicVolumeBaseline = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
        }
        if (offsetMs > 50L) {
            try {
                mp.setOnSeekCompleteListener {
                    mainHandler.removeCallbacks(seekFallback)
                    startNow()
                }
                mp.seekTo(offsetMs.toInt())
                mainHandler.postDelayed(seekFallback, 1500L)
                return
            } catch (e: Exception) {
                Log.e(TAG, "seek failed, starting from beginning", e)
            }
        }
        startNow()
    }

    private fun startNow() {
        val mp = player ?: return
        if (playbackStarted || finished) return
        playbackStarted = true
        try {
            // مكالمة جارية لحظة البدء: يبدأ صامتًا ويكمل موضعه،
            // والصوت يرجع وحده عند انتهاء المكالمة (callWatcher).
            // علم المكالمة فقط: فقدان تركيز وصل أثناء البحث
            // يبقى قائمًا حتى تعود عودة التركيز.
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            callMuted = audio.mode == AudioManager.MODE_IN_CALL ||
                audio.mode == AudioManager.MODE_IN_COMMUNICATION
            applyEffectiveVolume()
            mp.start()
        } catch (e: Exception) {
            Log.e(TAG, "start failed", e)
            finish(keepNotification = true)
            return
        }
        publishState()
        mainHandler.removeCallbacks(callWatcher)
        mainHandler.postDelayed(callWatcher, 1000L)
        vibrateNow()
        if (mediaChannel && volumeKeyStop) {
            if (musicVolumeBaseline < 0) {
                val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                musicVolumeBaseline = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
            }
            mainHandler.removeCallbacks(volumeWatcher)
            mainHandler.postDelayed(volumeWatcher, 200L)
        }
    }

    /**
     * يحدد مصدر صوت الأذان:
     * 0) اختيار «تنبيه النظام الافتراضي» الصريح: نغمة إشعار قصيرة
     * 1) ملف مستورد من المستخدم في filesDir/adhan/<id>.<ext>
     * أي معرّف آخر (اختيار قديم من إصدار سابق، أو فارغ، أو ملف
     * تالف/غائب) يرجع false فيشغّل [prepare] نغمة إشعار النظام —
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
        if (FAJR_PRE_PATTERN.matches(muezzin)) {
            // صوت قبل الفجر: اسم المورد نفسه هو المعرّف، يُحلّ
            // ديناميكيًا فلا خريطة ثابتة تحتاج تحديثًا مع كل ملف.
            // ملف غائب في هذا البناء يقع على نغمة النظام في
            // play فلا يغيب المنبّه بصمت.
            val resId = resources.getIdentifier(muezzin, "raw", packageName)
            if (resId != 0) {
                return try {
                    val afd = resources.openRawResourceFd(resId)
                    mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    afd.close()
                    true
                } catch (e: Exception) {
                    Log.w(TAG, "fajr pre sound unreadable: " + muezzin, e)
                    resetPlayer(mp, attrs)
                    false
                }
            }
            return false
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
        // آخر ملاذ قبل نغمة النظام: المؤذن الاحتياطي CC0 المدمج.
        // يوصل هنا فقط لما يكون فيه مؤذن مطلوب فشل تحميله.
        if (muezzin.isNotEmpty()) {
            val fbId = resources.getIdentifier(FALLBACK_ADHAN_RAW, "raw", packageName)
            if (fbId != 0) {
                try {
                    val afd = resources.openRawResourceFd(fbId)
                    mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    afd.close()
                    Log.i(TAG, "adhan fallback (cc0) used for: " + muezzin)
                    return true
                } catch (e: Exception) {
                    Log.w(TAG, "cc0 fallback unreadable", e)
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
                .setOnAudioFocusChangeListener(focusListener, mainHandler)
                .build()
            focusRequest = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                focusListener,
                if (mediaChannel) AudioManager.STREAM_MUSIC else AudioManager.STREAM_NOTIFICATION,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
            )
        }
    }

    private fun abandonFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { am.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(focusListener)
        }
    }

    private fun buildNotification(withStop: Boolean): Notification {
        val open = PendingIntent.getActivity(
            this, 8, adhanOpenIntent(this, prayerKey, adhanStartMs),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val b = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(curTitle)
            .setContentText(curBody)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(withStop)
            .setAutoCancel(!withStop)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
        // شاشة الأذان كاملة فقط بقرار الظهور المثبّت عند بدء
        // الأذان: قفل/شاشة مطفأة/شاشة رئيسية. داخل الثعلب أو
        // تطبيق آخر (أو حالة أمامية مجهولة والهاتف مفتوح) لا
        // fullScreen إطلاقًا فلا مقاطعة؛ الإشعار العالي نفسه
        // يبقى بضغطته (تفتح الشاشة باختيار المستخدم) وزر
        // إيقافه، والصوت لا يتأثر. أندرويد 14+ قد يحجبها بلا
        // منح USE_FULL_SCREEN_INTENT فيبقى التنبيه العالي.
        // قبل الفجر بلا شاشة فلا fullScreen له.
        if (withStop && showScreenAutomatically &&
            prayerKey in ADHAN_SCREEN_PRAYERS
        ) {
            b.setFullScreenIntent(open, true)
        }
        if (withStop) {
            val stop = PendingIntent.getService(
                this, 9, Intent(this, AdhanService::class.java).setAction(ACTION_STOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            b.addAction(
                0,
                stopLabel.ifEmpty { ThalabLocale.pick(this, "إيقاف الأذان", "Stop adhan") },
                stop
            )
        }
        return b.build()
    }

    private fun cleanup() {
        mainHandler.removeCallbacks(callWatcher)
        mainHandler.removeCallbacks(volumeWatcher)
        mainHandler.removeCallbacks(seekFallback)
        musicVolumeBaseline = -1
        playbackStarted = false
        unregisterRingerListener()
        try { player?.stop() } catch (_: Exception) {}
        try { player?.release() } catch (_: Exception) {}
        player = null
        try { abandonFocus() } catch (_: Exception) {}
        try { wakeLock?.let { if (it.isHeld) it.release() } } catch (_: Exception) {}
        wakeLock = null
    }

    private fun finish(
        keepNotification: Boolean,
        forceNotification: Boolean = false
    ) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (finished && !forceNotification) return
        if (!finished) {
            finished = true
            cleanup()
            // الشاشة المفتوحة تقرأ اللقطة فتعرف الانتهاء/الإيقاف.
            publishState()
        }
        // إزالة ارتباط المقدمة أولًا ثم إعادة نشر الإشعار
        // عاديًا (ongoing=false وautoCancel=true وبلا زر
        // إيقاف/ملء شاشة): أول ضغطة إيقاف تجعله قابلًا
        // للمسح انسيابيًا، لا متجمدًا حتى ضغطة ثانية.
        // خدمة بدأت بالإيقاف وحده بلا عنوان لا تنشئ إشعارًا.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(Service.STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        if (keepNotification && curTitle.isNotEmpty()) {
            nm.notify(NOTIF_ID, buildNotification(withStop = false))
        } else {
            nm.cancel(NOTIF_ID)
        }
        stopSelf()
    }

    override fun onDestroy() {
        if (instance === this) instance = null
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
                                prayerKey = m["prayerKey"] as? String ?: "",
                                repeatCount = ((m["repeatCount"] as? Number)?.toInt() ?: 1).coerceIn(1, 5),
                                volumePct = ((m["volumePct"] as? Number)?.toInt() ?: -1).coerceIn(-1, 100),
                                stopLabel = m["stopLabel"] as? String ?: "",
                                prayerName = m["prayerName"] as? String ?: "",
                                muezzinName = m["muezzinName"] as? String ?: ""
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
                            vibrate = call.argument<Boolean>("vibrate") ?: false,
                            prayerKey = call.argument<String>("prayerKey") ?: "",
                            prayerName = call.argument<String>("prayerName") ?: "",
                            muezzinName = call.argument<String>("muezzinName") ?: ""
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
                            putExtra("repeatCount", (call.argument<Number>("repeatCount")?.toInt() ?: 1).coerceIn(1, 5))
                            putExtra("volumePct", (call.argument<Number>("volumePct")?.toInt() ?: -1).coerceIn(-1, 100))
                            putExtra("stopLabel", call.argument<String>("stopLabel") ?: "")
                            putExtra("prayerKey", call.argument<String>("prayerKey") ?: "")
                            putExtra("prayerName", call.argument<String>("prayerName") ?: "")
                            putExtra("muezzinName", call.argument<String>("muezzinName") ?: "")
                            putExtra("whenMs", System.currentTimeMillis())
                        }
                        ContextCompat.startForegroundService(ctx, svc)
                        result.success(true)
                    }
                    "stop" -> {
                        // النسخة الحية أولًا: finish ينظّف ويحدّث
                        // اللقطة والإشعار معًا؛ stopService وحده كان
                        // يترك لقطة «جارٍ» لشاشة مفتوحة.
                        val live = AdhanService.instance
                        if (live != null) {
                            live.stopFromScreen()
                        } else {
                            ctx.stopService(Intent(ctx, AdhanService::class.java))
                            (ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                                .cancel(AdhanService.NOTIF_ID)
                        }
                        result.success(true)
                    }
                    "toggleMute" -> {
                        // null = لا أذان جارٍ؛ الواجهة لا تعرض كتمًا وهميًا.
                        result.success(AdhanService.instance?.toggleUserMute())
                    }
                    "state" -> result.success(AdhanService.snapshot)
                    "openFullScreenSettings" -> result.success(openFullScreenSettings(ctx))
                    "listFajrPreSounds" -> result.success(listFajrPreSounds(ctx))
                    "diagnostics" -> result.success(diagnostics(ctx, call.argument<List<String>>("muezzinIds") ?: emptyList()))
                    "openBatterySettings" -> result.success(openBattery(ctx))
                    "openAutoStart" -> result.success(openAutoStart(ctx))
                    "openAppSettings" -> result.success(openAppSettings(ctx))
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
        // حالة سلسلة التجديد (ADH-01) للتحقق من الهاتف: موعد
        // التجديد التالي وآخر تجديد أطلق فعلًا.
        out["renewalNextMs"] = AdhanRenewal.nextMs(ctx)
        out["renewalLastMs"] = AdhanRenewal.lastMs(ctx)

        val files = HashMap<String, Boolean>()
        muezzinIds.forEach {
            files[it] = BUNDLED_ADHAN.containsKey(it) || adhanFileOnDevice(ctx.filesDir, it) != null
        }
        out["fileFound"] = files

        out["canUseFullScreenIntent"] = canUseFullScreenIntent(ctx)
        out["usageAccessGranted"] = AdhanScreenVisibility.hasUsageAccess(ctx)
        out["adhanScreenVisibilityReason"] =
            AdhanScreenVisibility.current(ctx).reason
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

    /**
     * أندرويد 14+: fullScreenIntent إذن خاص لا يُمنح تلقائيًا إلا
     * لتطبيقات المكالمات/المنبهات؛ غيره يحتاج منح المستخدم من
     * الإعدادات، وبدونه يظهر تنبيه عالٍ فقط. قبل 14 متاح دائمًا
     * مع إذن المانيفست.
     */
    private fun canUseFullScreenIntent(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < 34) return true
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return try {
            nm.canUseFullScreenIntent()
        } catch (e: Exception) {
            false
        }
    }

    private fun openFullScreenSettings(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 34) {
            val i = Intent(
                "android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT",
                Uri.parse("package:" + ctx.packageName)
            )
            if (start(ctx, i)) return true
        }
        return openAppSettings(ctx)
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
