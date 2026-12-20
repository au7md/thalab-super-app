package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

// =============================================================================
// ويدجت الثعلب الست فقط كما في التصميم المعتمد v3: الصلاة
// المجمعة (في ThalabPrayerCombinedWidget)، عدّاد رمضان،
// الصوتيات، رفيقي اليوم، اختصارات (المصحف/الأذكار/القبلة/QR)،
// والسبحة بحلقة تقدّم وعدّاد يعمل من الشاشة الرئيسية. كلها بشكل ديناميكي
// فاتح/ليلي هادئ، وحجم افتراضي واسع ٤×٢ ومربع عند تصغيرها،
// بلا قص نص ولا نقاط حذف. بياناتها لقطة حقيقية يدفعها التطبيق
// (WidgetSnapshotService) ومواقيت الصلاة المحفوظة، وتتحدث كل دقيقة
// وعند الصلاة القادمة. لا صور معرض ولا محتوى جيب في أي ويدجت.
// =============================================================================

private object W {
    fun digits(context: Context, value: Any): String =
        ThalabWidgetStore.digits(context, value)

    fun snapshot(context: Context): JSONObject? =
        ThalabWidgetStore.snapshot(context)

    fun section(context: Context, name: String): JSONObject? =
        snapshot(context)?.optJSONObject(name)

    /** اللقطة من يوم سابق: محتوى اليوم يُعاد ضبطه أو يُخفى بصدق. */
    fun stale(context: Context): Boolean {
        val day = snapshot(context)?.optString("day") ?: return true
        return day.isNotEmpty() && day != ThalabWidgetStore.dayKey(0)
    }

    fun dayDiffFromSnapshot(context: Context): Int {
        val day = snapshot(context)?.optString("day") ?: return 0
        val parts = day.split("-")
        if (parts.size != 3) return 0
        val y = parts[0].toIntOrNull() ?: return 0
        val m = parts[1].toIntOrNull() ?: return 0
        val d = parts[2].toIntOrNull() ?: return 0
        val then = Calendar.getInstance().apply {
            set(y, m - 1, d, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val now = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return ((now.timeInMillis - then.timeInMillis) / 86400000L).toInt()
    }

    fun openAppText(context: Context): String =
        ThalabLocale.pick(context, "افتح الثعلب لتحديث البيانات", "Open Thalab to refresh")

    /** الواسعة هي الافتراضية ٤×٢ (٢٥٠dp فأكثر)؛ دونها المربعة. */
    fun wide(manager: AppWidgetManager, appWidgetId: Int): Boolean =
        manager.getAppWidgetOptions(appWidgetId)
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) >= 250

    /** شريط ٤×١ عند تصغير الارتفاع دون ١١٠dp مع بقاء العرض واسعًا. */
    fun strip(manager: AppWidgetManager, appWidgetId: Int): Boolean =
        wide(manager, appWidgetId) &&
            manager.getAppWidgetOptions(appWidgetId)
                .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT) in 1..109

    /** قسم الأذكار المرتبط بالوقت، لوجهة اختصار الأذكار فقط. */
    fun adhkarKeyNow(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when {
            hour in 4..6 -> "istiqaz"
            hour in 7..14 -> "sabah"
            hour in 15..19 -> "masaa"
            else -> "nawm"
        }
    }
}

// -----------------------------------------------------------------------------
// عدّاد رمضان: قبل الشهر عدّاد، وفيه إفطار/سحور من المواقيت.
// الواسعة والمربعة برقم كبير داخل سطح بوزن يملأ الارتفاع،
// وشارة ركن رمضان في الرأس، بلا فراغ وسط في أي حجم.
// -----------------------------------------------------------------------------
class ThalabRamadanWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            when {
                W.strip(manager, appWidgetId) -> R.layout.widget_ramadan_strip
                W.wide(manager, appWidgetId) -> R.layout.widget_ramadan_wide
                else -> R.layout.widget_ramadan_square
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "ramadan")
        )
        views.setImageViewResource(R.id.w_icon, R.drawable.widget_ic_moon)
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(context, "عدّاد رمضان", "Ramadan countdown")
        )
        views.setTextViewText(
            R.id.w_action,
            ThalabLocale.pick(context, "ركن رمضان", "Ramadan corner")
        )
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.openApp(context, "ramadan")
        )
        ThalabWidgetTheme.apply(
            views, context,
            cardRes = R.drawable.widget_glass_ramadan,
            accentColor = 0xFFC9C2FF.toInt(),
            actionRes = R.drawable.widget_glass_action_ramadan,
            inkIds = intArrayOf(R.id.w_body),
            mutedIds = intArrayOf(R.id.w_title, R.id.w_sub),
            accentIds = intArrayOf(R.id.w_big),
            topSurface = true,
            chipIds = intArrayOf(R.id.w_action),
            iconIds = intArrayOf(R.id.w_icon)
        )

        val ramadan = W.section(context, "ramadan")
        if (ramadan == null) {
            views.setProgressBar(R.id.w_progress, 100, 0, false)
            views.setTextViewText(R.id.w_big, "☾")
            views.setTextViewText(R.id.w_body, W.openAppText(context))
            views.setTextViewText(R.id.w_sub, "")
            return views
        }
        val diff = W.dayDiffFromSnapshot(context)
        var inRamadan = ramadan.optBoolean("inRamadan")
        var hijriDay = ramadan.optInt("hijriDay") + diff
        var daysUntil = ramadan.optInt("daysUntil") - diff
        if (!inRamadan && daysUntil <= 0) {
            inRamadan = true
            hijriDay = 1 - daysUntil
        }
        if (inRamadan && hijriDay > 30) {
            inRamadan = false
            daysUntil = 0
        }
        if (!inRamadan) {
            val days = daysUntil.coerceAtLeast(0)
            views.setTextViewText(R.id.w_big, W.digits(context, days))
            views.setTextViewText(
                R.id.w_body,
                ThalabLocale.pick(
                    context, "يومًا على رمضان", "days until Ramadan"
                )
            )
            views.setTextViewText(
                R.id.w_sub,
                ThalabLocale.pick(
                    context,
                    "اللهم بلّغنا رمضان وأعنّا على صيامه وقيامه",
                    "May we reach Ramadan and fast and pray it"
                )
            )
            // شريط تقدّم السنة نحو رمضان كما في v3.
            views.setProgressBar(
                R.id.w_progress, 100,
                ((354 - days).coerceIn(0, 354) * 100 / 354), false
            )
            return views
        }
        // داخل الشهر: الإفطار مغرب اليوم، والسحور فجر الغد، من
        // مواقيت الصلاة المحفوظة نفسها.
        val slots = ThalabWidgetStore.slots(context)
        val now = System.currentTimeMillis()
        val maghrib = slots.firstOrNull { it.key == "maghrib" && it.atMs > now }
        val fajr = slots.firstOrNull { it.key == "fajr" && it.atMs > now }
        val nextIsIftar = maghrib != null &&
            (fajr == null || maghrib.atMs < fajr.atMs)
        val target = if (nextIsIftar) maghrib else fajr
        val body = if (target != null) {
            val label = if (nextIsIftar) {
                ThalabLocale.pick(context, "الإفطار", "Iftar")
            } else {
                ThalabLocale.pick(context, "السحور", "Suhoor")
            }
            val mins = ((target.atMs - now) / 60000L).coerceAtLeast(0)
            ThalabLocale.pick(
                context,
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)} · " +
                    "بعد ${W.digits(context, mins / 60)} س ${W.digits(context, mins % 60)} د",
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)} · " +
                    "in ${mins / 60} h ${mins % 60} m"
            )
        } else {
            W.openAppText(context)
        }
        views.setProgressBar(
            R.id.w_progress, 100, hijriDay.coerceIn(0, 30) * 100 / 30, false
        )
        views.setTextViewText(R.id.w_big, W.digits(context, hijriDay))
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(context, "رمضان", "Ramadan")
        )
        views.setTextViewText(R.id.w_body, body)
        views.setTextViewText(
            R.id.w_sub,
            ThalabLocale.pick(
                context,
                "تقبل الله صيامك · اضغط لفتح ركن رمضان",
                "Tap to open the Ramadan corner"
            )
        )
        return views
    }
}

// -----------------------------------------------------------------------------
// اختصارات الثعلب: المصحف/الأذكار/القبلة/QR. واسعة صفًا واحدًا،
// ومربعة شبكة ٢×٢ بعنوان ووصول سريع.
// -----------------------------------------------------------------------------
class ThalabShortcutsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            when {
                W.strip(manager, appWidgetId) -> R.layout.widget_shortcuts_strip
                W.wide(manager, appWidgetId) -> R.layout.widget_shortcuts_wide
                else -> R.layout.widget_shortcuts_square
            }
        )
        val items = listOf(
            Triple(
                R.id.w_s1, R.id.w_s1_label,
                ThalabLocale.pick(context, "المصحف", "Mushaf") to "mushaf"
            ),
            Triple(
                R.id.w_s2, R.id.w_s2_label,
                ThalabLocale.pick(context, "الأذكار", "Adhkar") to
                    "adhkar:${W.adhkarKeyNow()}"
            ),
            Triple(
                R.id.w_s3, R.id.w_s3_label,
                ThalabLocale.pick(context, "القبلة", "Qibla") to "qibla"
            ),
            Triple(
                R.id.w_s4, R.id.w_s4_label,
                "QR" to "qr"
            )
        )
        val pal = ThalabWidgetTheme.apply(
            views, context,
            cardRes = R.drawable.widget_glass_shortcuts,
            accentColor = 0xFFA9D4FF.toInt(),
            actionRes = R.drawable.widget_glass_action_shortcuts,
            inkIds = intArrayOf(
                R.id.w_s1_label, R.id.w_s2_label,
                R.id.w_s3_label, R.id.w_s4_label
            ),
            iconIds = intArrayOf(
                R.id.w_s1_icon, R.id.w_s2_icon,
                R.id.w_s3_icon, R.id.w_s4_icon
            )
        )
        for (tile in intArrayOf(R.id.w_s1, R.id.w_s2, R.id.w_s3, R.id.w_s4)) {
            views.setInt(tile, "setBackgroundResource", pal.tileBg)
        }
        if (!W.wide(manager, appWidgetId)) {
            views.setTextViewText(
                R.id.w_title,
                ThalabLocale.pick(context, "اختصارات الثعلب", "Thalab shortcuts")
            )
            views.setTextColor(R.id.w_title, pal.ink)
            views.setTextViewText(
                R.id.w_sub,
                ThalabLocale.pick(
                    context,
                    "وصول سريع",
                    "Quick access"
                )
            )
            views.setTextColor(R.id.w_sub, pal.muted)
        }
        for ((rootId, labelId, labelPayload) in items) {
            views.setTextViewText(labelId, labelPayload.first)
            views.setOnClickPendingIntent(
                rootId,
                ThalabWidgetUpdater.openApp(context, labelPayload.second)
            )
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// رفيقي اليوم: خطوتك الجاية ونقاط خطوات اليوم، وبجانبها شارتا
// الورد/الختمة وآية اليوم. المربعة بنفس المحتوى مكدّسًا.
// -----------------------------------------------------------------------------
class ThalabRafiqiWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            when {
                W.strip(manager, appWidgetId) -> R.layout.widget_rafiqi_strip
                W.wide(manager, appWidgetId) -> R.layout.widget_rafiqi_wide
                else -> R.layout.widget_rafiqi_square
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "rafiqi")
        )
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(context, "رفيقي اليوم", "My companion today")
        )
        fun theme() {
            ThalabWidgetTheme.apply(
                views, context,
            cardRes = R.drawable.widget_glass_rafiqi,
            accentColor = 0xFFA5E8C6.toInt(),
            actionRes = R.drawable.widget_glass_action_rafiqi,
                inkIds = intArrayOf(R.id.w_body),
                mutedIds = intArrayOf(R.id.w_title, R.id.w_sub),
                accentIds = intArrayOf(R.id.w_dots),
                topSurface = true,
                chipIds = intArrayOf(R.id.w_chip_wird, R.id.w_chip_verse),
                iconIds = intArrayOf(R.id.w_icon)
            )
        }
        val rafiqi = W.section(context, "rafiqi")
        if (rafiqi == null || W.stale(context)) {
            views.setTextViewText(R.id.w_dots, "")
            views.setTextViewText(
                R.id.w_body,
                ThalabLocale.pick(context, "خطوتك الجاية", "Your next step")
            )
            views.setTextViewText(R.id.w_sub, W.openAppText(context))
            views.setViewVisibility(R.id.w_chip_wird, View.GONE)
            views.setViewVisibility(R.id.w_chip_verse, View.GONE)
            if (W.wide(manager, appWidgetId)) {
                // بلا شارات يتمدد سطح الخطوة لعرض الويدجت كله
                // بدل عمود فارغ بجانبه.
                views.setViewVisibility(R.id.w_side, View.GONE)
            }
            views.setViewVisibility(R.id.w_progress, View.GONE)
            theme()
            return views
        }
        val nextTitle = rafiqi.optString("nextStepTitle")
        val done = rafiqi.optInt("doneSteps")
        val total = rafiqi.optInt("totalSteps", 5).coerceAtLeast(1)
        views.setTextViewText(
            R.id.w_dots,
            "●".repeat(done.coerceIn(0, total)) +
                "○".repeat((total - done).coerceIn(0, total))
        )
        views.setTextViewText(
            R.id.w_body,
            nextTitle.ifEmpty {
                ThalabLocale.pick(
                    context,
                    "أتممت خطوات يومك، تقبل الله منك",
                    "You finished today's steps"
                )
            }
        )
        views.setTextViewText(
            R.id.w_sub,
            listOf(
                rafiqi.optString("nextStepSub"),
                ThalabLocale.pick(
                    context,
                    "${W.digits(context, done)} من ${W.digits(context, total)} خطوات",
                    "$done of $total steps"
                )
            ).filter { it.isNotEmpty() }.joinToString(" · ")
        )
        views.setViewVisibility(R.id.w_progress, View.VISIBLE)
        views.setProgressBar(R.id.w_progress, 100, done * 100 / total, false)

        // شارة الورد/الختمة: تقدّم ورد اليوم وصفحة الإكمال.
        val wird = W.section(context, "wird")
        if (wird == null) {
            views.setViewVisibility(R.id.w_chip_wird, View.GONE)
        } else {
            val wirdDone = wird.optInt("done")
            val wirdTotal = wird.optInt("total", 20).coerceAtLeast(1)
            val page = wird.optInt("currentPage", 1)
            views.setViewVisibility(R.id.w_chip_wird, View.VISIBLE)
            views.setTextViewText(
                R.id.w_chip_wird,
                if (wird.optBoolean("hasKhatma")) {
                    ThalabLocale.pick(
                        context,
                        "الورد ${W.digits(context, wirdDone)}/${W.digits(context, wirdTotal)}" +
                            " · ص ${W.digits(context, page)}",
                        "Wird $wirdDone/$wirdTotal · p. $page"
                    )
                } else {
                    ThalabLocale.pick(
                        context,
                        "ابدأ ختمة · ص ${W.digits(context, page)}",
                        "Start khatma · p. $page"
                    )
                }
            )
            views.setOnClickPendingIntent(
                R.id.w_chip_wird, ThalabWidgetUpdater.openApp(context, "wird")
            )
        }

        // شارة آية اليوم بمصدرها؛ لمسها يفتح الآية في المصحف.
        val verses = W.snapshot(context)?.optJSONArray("verses")
        val todayKey = ThalabWidgetStore.dayKey(0)
        var verse: JSONObject? = null
        if (verses != null) {
            for (i in 0 until verses.length()) {
                val candidate = verses.optJSONObject(i) ?: continue
                if (candidate.optString("day") == todayKey) {
                    verse = candidate
                    break
                }
            }
        }
        if (verse == null) {
            views.setViewVisibility(R.id.w_chip_verse, View.GONE)
        } else {
            views.setViewVisibility(R.id.w_chip_verse, View.VISIBLE)
            views.setTextViewText(
                R.id.w_chip_verse,
                ThalabLocale.pick(context, "آية اليوم", "Verse") +
                    " · " + verse.optString("source")
            )
            views.setOnClickPendingIntent(
                R.id.w_chip_verse,
                ThalabWidgetUpdater.openApp(
                    context,
                    "verse:${verse.optInt("surah")}:${verse.optInt("verse")}"
                )
            )
        }
        theme()
        return views
    }
}

// -----------------------------------------------------------------------------
// الصوتيات: مقطعك الحالي وتشغيل/إيقاف وتقديم ١٠ ثوانٍ.
// واسعة شريطًا، ومربعة مكدّسة بنفس الأزرار.
// -----------------------------------------------------------------------------
class ThalabMusicWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val wide = W.wide(manager, appWidgetId)
        val music = W.section(context, "music")
        val views = RemoteViews(
            context.packageName,
            when {
                W.strip(manager, appWidgetId) -> R.layout.widget_music_strip
                wide -> R.layout.widget_music_wide
                else -> R.layout.widget_music_square
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "music")
        )
        val playing = music?.optBoolean("playing") ?: false
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(context, "الصوتيات", "Audio") +
                if (playing) {
                    " · " + ThalabLocale.pick(context, "يُشغَّل الآن", "Playing now")
                } else {
                    ""
                }
        )
        val title = music?.optString("title") ?: ""
        views.setTextViewText(
            R.id.w_body,
            title.ifEmpty {
                ThalabLocale.pick(context, "لا مقطع بعد", "No track yet")
            }
        )
        val subtitle = music?.optString("subtitle") ?: ""
        views.setTextViewText(
            R.id.w_sub,
            listOf(
                subtitle,
                if (playing) ThalabLocale.pick(context, "المس للإيقاف", "Tap to pause")
                else ThalabLocale.pick(context, "متوقف · المس للتشغيل", "Paused · tap to play")
            ).filter { it.isNotEmpty() }.joinToString(" · ")
        )
        views.setTextViewText(
            R.id.w_action,
            if (playing) ThalabLocale.pick(context, "❚❚ إيقاف", "❚❚ Pause")
            else ThalabLocale.pick(context, "▶ تشغيل", "▶ Play")
        )
        // زر التشغيل ممتلئ بالبني الهادئ وهو متوقف، وشارة وهو يعمل.
        val pal = ThalabWidgetTheme.apply(
            views, context,
            cardRes = R.drawable.widget_glass_music,
            accentColor = 0xFFF4B8DC.toInt(),
            actionRes = R.drawable.widget_glass_action_music,
            inkIds = intArrayOf(R.id.w_body),
            mutedIds = intArrayOf(R.id.w_title, R.id.w_sub),
            chipIds = intArrayOf(R.id.w_action2),
            topSurface = true,
            iconIds = intArrayOf(R.id.w_icon)
        )
        views.setInt(
            R.id.w_action, "setBackgroundResource",
            if (playing) pal.chipBg else pal.actionBg
        )
        views.setTextColor(
            R.id.w_action,
            if (playing) pal.accentText else pal.onAccent
        )
        views.setInt(R.id.w_icon, "setBackgroundResource", pal.chipBg)
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.action(context, "music_toggle")
        )
        views.setTextViewText(
            R.id.w_action2,
            ThalabLocale.pick(context, "+${W.digits(context, 10)}ث", "+10s")
        )
        views.setOnClickPendingIntent(
            R.id.w_action2, ThalabWidgetUpdater.action(context, "music_ff")
        )
        return views
    }
}


// -----------------------------------------------------------------------------
// السبحة (سادسة v3): حلقة تقدّم وعدّاد وهدف ١٠٠ وزر + وتصفير
// يعملان من الشاشة الرئيسية بلا فتح التطبيق. العدّاد محلي في
// تفضيلات الويدجت ويُصفَّر مع يوم جديد، ولمس البطاقة يفتح
// سبحة التطبيق. اهتزاز خفيف عند كل تسبيحة وأقوى عند الهدف.
// -----------------------------------------------------------------------------
object ThalabTasbihWidgetStore {
    private const val PREFS = "thalab_widget_tasbih"
    const val GOAL = 100

    fun count(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (prefs.getString("day", "") != ThalabWidgetStore.dayKey(0)) {
            prefs.edit().putString("day", ThalabWidgetStore.dayKey(0))
                .putInt("count", 0).apply()
            return 0
        }
        return prefs.getInt("count", 0).coerceIn(0, GOAL)
    }

    fun increment(context: Context): Int {
        val next = count(context) + 1
        val wrapped = if (next > GOAL) 1 else next
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("day", ThalabWidgetStore.dayKey(0))
            .putInt("count", wrapped).apply()
        return wrapped
    }

    fun reset(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("day", ThalabWidgetStore.dayKey(0))
            .putInt("count", 0).apply()
    }
}

class ThalabTasbihRingWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            when {
                W.strip(manager, appWidgetId) -> R.layout.widget_tasbih_strip
                W.wide(manager, appWidgetId) -> R.layout.widget_tasbih_wide
                else -> R.layout.widget_tasbih_square
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "tasbih")
        )
        val count = ThalabTasbihWidgetStore.count(context)
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(context, "السبحة", "Tasbih")
        )
        views.setTextViewText(
            R.id.w_goal,
            ThalabLocale.pick(
                context,
                "الهدف ${W.digits(context, ThalabTasbihWidgetStore.GOAL)}",
                "Goal ${ThalabTasbihWidgetStore.GOAL}"
            )
        )
        views.setTextViewText(R.id.w_big, W.digits(context, count))
        views.setTextViewText(
            R.id.w_of,
            ThalabLocale.pick(
                context,
                "من ${W.digits(context, ThalabTasbihWidgetStore.GOAL)}",
                "of ${ThalabTasbihWidgetStore.GOAL}"
            )
        )
        views.setProgressBar(
            R.id.w_progress, ThalabTasbihWidgetStore.GOAL, count, false
        )
        views.setTextViewText(
            R.id.w_body,
            ThalabLocale.pick(context, "سُبْحَانَ اللَّه", "Subhan Allah")
        )
        views.setTextViewText(
            R.id.w_sub,
            ThalabLocale.pick(
                context,
                "اضغط + للتسبيح من الشاشة الرئيسية",
                "Tap + to count from the home screen"
            )
        )
        views.setTextViewText(
            R.id.w_reset,
            ThalabLocale.pick(context, "تصفير", "Reset")
        )
        views.setOnClickPendingIntent(
            R.id.w_plus, ThalabWidgetUpdater.action(context, "tasbih_plus")
        )
        views.setOnClickPendingIntent(
            R.id.w_reset, ThalabWidgetUpdater.action(context, "tasbih_reset")
        )
        val pal = ThalabWidgetTheme.apply(
            views, context,
            cardRes = R.drawable.widget_glass_tasbih,
            accentColor = 0xFF9FE8DC.toInt(),
            actionRes = R.drawable.widget_glass_action_tasbih,
            inkIds = intArrayOf(R.id.w_big, R.id.w_body),
            mutedIds = intArrayOf(R.id.w_of, R.id.w_sub),
            accentIds = intArrayOf(R.id.w_title),
            chipIds = intArrayOf(R.id.w_goal, R.id.w_reset),
            actionIds = intArrayOf(R.id.w_plus),
            iconIds = intArrayOf(R.id.w_icon)
        )
        views.setTextColor(R.id.w_plus, pal.onAccent)
        return views
    }
}

// -----------------------------------------------------------------------------
// أفعال داخل الويدجت الست: تحديث يدوي وتشغيل الصوتيات فقط.
// -----------------------------------------------------------------------------
class ThalabWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("widget_action") ?: return
        when (name) {
            // تحديث يدوي فوري: إعادة رسم كل الويدجت من أحدث بيانات
            // محفوظة وإعادة ربط العدّادات الآن، بلا انتظار نبضة الدقيقة.
            "widget_refresh" -> Unit
            "music_toggle" -> musicAction(
                context, "THALAB_MEDIA_PLAY_PAUSE", "music:play"
            )
            "music_ff" -> musicAction(
                context, "THALAB_MEDIA_FAST_FORWARD", "music:ff"
            )
            "tasbih_plus" -> {
                val count = ThalabTasbihWidgetStore.increment(context)
                vibrate(
                    context,
                    if (count >= ThalabTasbihWidgetStore.GOAL) 90L else 18L
                )
            }
            "tasbih_reset" -> ThalabTasbihWidgetStore.reset(context)
        }
        ThalabWidgetUpdater.updateAll(context)
    }

    /**
     * تشغيل من الويدجت: لو جلسة الوسائط حية يصلها نفس بث أزرار
     * الإشعار؛ ولو التطبيق مقتول يُفتح على الصوتيات وينفذ القصد
     * بعد استرجاع آخر مقطع، بدل بث لا يسمعه أحد.
     */
    private fun vibrate(context: Context, ms: Long) {
        try {
            val vibrator = context.getSystemService(
                Context.VIBRATOR_SERVICE
            ) as? android.os.Vibrator ?: return
            if (android.os.Build.VERSION.SDK_INT >=
                android.os.Build.VERSION_CODES.O
            ) {
                vibrator.vibrate(
                    android.os.VibrationEffect.createOneShot(
                        ms, android.os.VibrationEffect.DEFAULT_AMPLITUDE
                    )
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(ms)
            }
        } catch (_: Exception) {
            // الاهتزاز تحسين لا شرط لعمل العدّاد
        }
    }

    private fun musicAction(context: Context, broadcast: String, payload: String) {
        if (ThalabWidgetStore.mediaAlive(context)) {
            context.sendBroadcast(
                Intent(broadcast).setPackage(context.packageName)
            )
        } else {
            val open = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("thalab_payload", payload)
            }
            context.startActivity(open)
        }
    }
}
