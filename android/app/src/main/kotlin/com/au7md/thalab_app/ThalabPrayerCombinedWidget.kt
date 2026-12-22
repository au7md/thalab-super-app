package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

// =============================================================================
// ويدجت الصلاة كما في محاكاة widgets-adhan-v2.html بالضبط، بلا
// نجوم ولا هلال، وبنظام الويدجت الموحّد الهادئ والثعلب الشفاف:
//  - واسع: ثعلب 32 + مدينة وتاريخ هجري + حبة أذكار الصباح/المساء،
//    «المغرب · متبقٍّ» وعدّاد حي 36sp، واختصاران دائريان كاملان
//    44dp (أيقونة بالمنتصف والاسم تحت الدائرة، قابلان للتخصيص
//    من الإعدادات والافتراضي المصحف/الأذكار كما في المحاكاة)،
//    وست خلايا مواقيت والقادمة مضيئة برتقاليًا.
//  - مربع: اسم القادمة وثعلب، وقتها 34sp، «بعد ساعة و٢٤ دقيقة»،
//    شريط تقدّم الفترة، و«العشاء 6:31 · القاهرة» أسفل.
//  - شريط: أيقونة غروب في رقاقة 38، «المغرب 5:12» و«بعد
//    01:24:36» بعدّاد حي، وثعلب 34.
// العدّاد Chronometer من النظام بلا مؤقّت في التطبيق، ولمس
// الثعلب يحدّث، ولمس البطاقة يفتح المواقيت. اسم الصنف التاريخي
// باقٍ حتى لا تنكسر النسخ الموجودة على الشاشة الرئيسية.
// =============================================================================
class ThalabPrayerNightWidgetReceiver : ThalabWidgetBase() {

    private class State(
        val city: String,
        val hijri: String,
        val evening: Boolean,
        val nextKey: String?,
        val nextName: String?,
        val nextAtMs: Long,
        val today: List<Triple<String, String, Long>>,
        val progress: Int,
        val shortcut1: String,
        val shortcut2: String
    )

    private val colIds = intArrayOf(
        R.id.w_c1, R.id.w_c2, R.id.w_c3, R.id.w_c4, R.id.w_c5, R.id.w_c6
    )
    private val nameIds = intArrayOf(
        R.id.w_c1_name, R.id.w_c2_name, R.id.w_c3_name,
        R.id.w_c4_name, R.id.w_c5_name, R.id.w_c6_name
    )
    private val timeIds = intArrayOf(
        R.id.w_c1_time, R.id.w_c2_time, R.id.w_c3_time,
        R.id.w_c4_time, R.id.w_c5_time, R.id.w_c6_time
    )

    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val state = readState(context)
        return ThalabWidgetTheme.responsive(context, manager, appWidgetId) {
            bind(context, it, state)
        }
    }

    private fun readState(context: Context): State {
        val snapshot = ThalabWidgetStore.snapshot(context)
        val today = ThalabWidgetStore.todaySlots(context)
            .map { Triple(it.key, it.name, it.atMs) }
        val next = ThalabWidgetStore.nextSlot(context)
        val city = snapshot?.optString("locationLabel") ?: ""
        val (first, second) = readShortcuts(context)
        return State(
            city = city.ifEmpty {
                ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
            },
            hijri = hijriLine(context, snapshot),
            evening = Calendar.getInstance()
                .get(Calendar.HOUR_OF_DAY) >= 15,
            nextKey = next?.key,
            nextName = next?.name,
            nextAtMs = next?.atMs ?: 0L,
            today = today,
            progress = progressPermille(today, next?.atMs ?: 0L),
            shortcut1 = first,
            shortcut2 = second
        )
    }

    /**
     * تقدّم الفترة الحالية بين الصلاة السابقة والقادمة (٠–١٠٠٠)
     * لشريط المربع. قبل الفجر لا سابقة في لقطة اليوم، فيُقدَّر
     * بدء الفترة قبل الفجر بعشر ساعات حتى لا يقف الشريط فارغًا
     * أو ممتلئًا كذبًا.
     */
    private fun progressPermille(
        today: List<Triple<String, String, Long>>,
        nextAtMs: Long
    ): Int {
        if (nextAtMs <= 0L) return 0
        val now = System.currentTimeMillis()
        val previous = today.lastOrNull { it.third <= now }?.third
            ?: (nextAtMs - 10L * 60L * 60L * 1000L)
        val span = nextAtMs - previous
        if (span <= 0L) return 0
        return (((now - previous).coerceIn(0L, span)) * 1000L / span)
            .toInt()
    }

    private fun bind(
        context: Context,
        variant: ThalabWidgetTheme.Variant,
        state: State
    ): RemoteViews {
        val layout = when (variant) {
            ThalabWidgetTheme.Variant.WIDE -> R.layout.widget_prayer_wide
            ThalabWidgetTheme.Variant.SQUARE -> R.layout.widget_prayer_square
            ThalabWidgetTheme.Variant.STRIP -> R.layout.widget_prayer_strip
        }
        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
        )
        // لمس الثعلب الشفاف يحدّث فورًا بلا زر زائد عن التصميم.
        views.setOnClickPendingIntent(
            R.id.w_fox,
            ThalabWidgetUpdater.action(context, "widget_refresh")
        )
        val nextName = state.nextName
        val hasData = nextName != null && state.nextAtMs > 0L &&
            state.today.isNotEmpty()
        when (variant) {
            ThalabWidgetTheme.Variant.WIDE ->
                bindWide(context, views, state, hasData)
            ThalabWidgetTheme.Variant.SQUARE ->
                bindSquare(context, views, state, hasData)
            ThalabWidgetTheme.Variant.STRIP ->
                bindStrip(context, views, state, hasData)
        }
        return views
    }

    private fun bindWide(
        context: Context,
        views: RemoteViews,
        state: State,
        hasData: Boolean
    ) {
        views.setTextViewText(R.id.w_city, state.city)
        views.setTextViewText(
            R.id.w_dates_hijri,
            weekday(context) + " · " + state.hijri
        )
        // حبة الأذكار ديناميكية صباح/مساء وتفتح قسمها مباشرة،
        // بلا رموز شمس/هلال كما في المحاكاة.
        views.setTextViewText(
            R.id.w_footer_text,
            ThalabLocale.pick(
                context,
                if (state.evening) "أذكار المساء" else "أذكار الصباح",
                if (state.evening) "Evening adhkar" else "Morning adhkar"
            )
        )
        views.setOnClickPendingIntent(
            R.id.w_footer,
            ThalabWidgetUpdater.openApp(
                context, if (state.evening) "adhkar:masaa" else "adhkar:sabah"
            )
        )
        bindShortcuts(context, views, state)
        if (!hasData) {
            views.setTextViewText(
                R.id.w_next_label,
                ThalabLocale.pick(context, "لا توجد مواقيت", "No prayer times")
            )
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            views.setTextViewText(
                R.id.w_footer_text,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
            views.setOnClickPendingIntent(
                R.id.w_footer,
                ThalabWidgetUpdater.openApp(context, "prayer")
            )
            for (i in colIds.indices) {
                views.setInt(
                    colIds[i], "setBackgroundResource",
                    R.drawable.widget_v3_cell
                )
                views.setTextViewText(nameIds[i], "—")
                views.setTextViewText(timeIds[i], "—")
            }
            return
        }
        views.setTextViewText(
            R.id.w_next_label,
            ThalabLocale.pick(
                context, "${state.nextName} · متبقٍّ", "${state.nextName} · in"
            )
        )
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(
            views, R.id.w_chrono, state.nextAtMs
        )
        for (i in colIds.indices) {
            val slot = state.today.getOrNull(i)
            if (slot == null) {
                views.setInt(
                    colIds[i], "setBackgroundResource",
                    R.drawable.widget_v3_cell
                )
                views.setTextViewText(nameIds[i], "—")
                views.setTextViewText(timeIds[i], "—")
                views.setTextColor(nameIds[i], ThalabWidgetTheme.muted(context))
                views.setTextColor(timeIds[i], ThalabWidgetTheme.ink(context))
                continue
            }
            // النشطة هي القادمة؛ وبعد العشاء القادمة فجر الغد
            // فيتظلل عمود الفجر نفسه.
            val active = slot.first == state.nextKey
            views.setInt(
                colIds[i], "setBackgroundResource",
                if (active) R.drawable.widget_v3_cell_on
                else R.drawable.widget_v3_cell
            )
            views.setTextViewText(nameIds[i], slot.second)
            // الأوقات بلا لاحقة ص/م حتى لا تضيق الخلايا الست.
            val fullTime = ThalabWidgetStore.timeText(context, slot.third)
            views.setTextViewText(
                timeIds[i], fullTime.substringBeforeLast(' ')
            )
            views.setTextColor(
                nameIds[i],
                if (active) ThalabWidgetTheme.accent(context)
                else ThalabWidgetTheme.muted(context)
            )
            views.setTextColor(timeIds[i], ThalabWidgetTheme.ink(context))
        }
    }

    private fun bindSquare(
        context: Context,
        views: RemoteViews,
        state: State,
        hasData: Boolean
    ) {
        if (!hasData) {
            views.setTextViewText(
                R.id.w_next_name,
                ThalabLocale.pick(context, "الصلاة", "Prayer")
            )
            views.setTextViewText(R.id.w_next_time, "—")
            views.setTextViewText(
                R.id.w_body,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
            views.setProgressBar(R.id.w_progress, 1000, 0, false)
            views.setTextViewText(R.id.w_sub, state.city)
            return
        }
        views.setTextViewText(R.id.w_next_name, state.nextName)
        views.setTextViewText(
            R.id.w_next_time,
            ThalabWidgetStore.timeText(context, state.nextAtMs)
                .substringBeforeLast(' ')
        )
        views.setTextViewText(
            R.id.w_body, relativeText(context, state.nextAtMs)
        )
        views.setProgressBar(R.id.w_progress, 1000, state.progress, false)
        // الصلاة التي بعد القادمة ومدينتها: «العشاء 6:31 · القاهرة».
        val index = state.today.indexOfFirst { it.first == state.nextKey }
        val following = state.today.getOrNull(index + 1)
            ?: state.today.firstOrNull()
        views.setTextViewText(
            R.id.w_sub,
            if (following != null) {
                following.second + " " +
                    ThalabWidgetStore.timeText(context, following.third)
                        .substringBeforeLast(' ') +
                    " · " + state.city
            } else state.city
        )
    }

    private fun bindStrip(
        context: Context,
        views: RemoteViews,
        state: State,
        hasData: Boolean
    ) {
        if (!hasData) {
            views.setTextViewText(
                R.id.w_next_name,
                ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
            )
            views.setTextViewText(
                R.id.w_after,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            return
        }
        views.setTextViewText(
            R.id.w_next_name,
            state.nextName + " " +
                ThalabWidgetStore.timeText(context, state.nextAtMs)
                    .substringBeforeLast(' ')
        )
        views.setTextViewText(
            R.id.w_after,
            ThalabLocale.pick(context, "بعد ", "in ")
        )
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(
            views, R.id.w_chrono, state.nextAtMs
        )
    }

    /** «بعد ساعة و٢٤ دقيقة» بصياغة عربية سليمة للمربع. */
    private fun relativeText(context: Context, atMs: Long): String {
        val minutes = ((atMs - System.currentTimeMillis()) / 60000L)
            .coerceAtLeast(0)
        val hours = (minutes / 60).toInt()
        val mins = (minutes % 60).toInt()
        fun hourWord(h: Int): String = ThalabLocale.pick(
            context,
            when (h) {
                1 -> "ساعة"
                2 -> "ساعتين"
                in 3..10 -> "${ThalabWidgetStore.digits(context, h)} ساعات"
                else -> "${ThalabWidgetStore.digits(context, h)} ساعة"
            },
            if (h == 1) "1 h" else "$h h"
        )
        fun minuteWord(m: Int): String = ThalabLocale.pick(
            context,
            when (m) {
                1 -> "دقيقة"
                2 -> "دقيقتين"
                in 3..10 -> "${ThalabWidgetStore.digits(context, m)} دقائق"
                else -> "${ThalabWidgetStore.digits(context, m)} دقيقة"
            },
            if (m == 1) "1 m" else "$m m"
        )
        return when {
            hours > 0 && mins > 0 -> ThalabLocale.pick(
                context,
                "بعد ${hourWord(hours)} و${minuteWord(mins)}",
                "in ${hourWord(hours)} ${minuteWord(mins)}"
            )
            hours > 0 -> ThalabLocale.pick(
                context,
                "بعد ${hourWord(hours)}",
                "in ${hourWord(hours)}"
            )
            mins > 0 -> ThalabLocale.pick(
                context,
                "بعد ${minuteWord(mins)}",
                "in ${minuteWord(mins)}"
            )
            else -> ThalabLocale.pick(context, "الآن", "now")
        }
    }

    private fun weekday(context: Context): String {
        val day = Calendar.getInstance().get(Calendar.DAY_OF_WEEK)
        return ThalabLocale.pick(
            context,
            when (day) {
                1 -> "الأحد"
                2 -> "الاثنين"
                3 -> "الثلاثاء"
                4 -> "الأربعاء"
                5 -> "الخميس"
                6 -> "الجمعة"
                else -> "السبت"
            },
            when (day) {
                1 -> "Sunday"
                2 -> "Monday"
                3 -> "Tuesday"
                4 -> "Wednesday"
                5 -> "Thursday"
                6 -> "Friday"
                else -> "Saturday"
            }
        )
    }

    /** التاريخ الهجري من لقطة الـ14 يومًا: «٢٩ جمادى الآخرة». */
    private fun hijriLine(context: Context, snapshot: JSONObject?): String {
        val today = ThalabWidgetStore.dayKey(0)
        val days = snapshot?.optJSONArray("hijriDays")
        if (days != null) {
            for (i in 0 until days.length()) {
                val entry = days.optJSONObject(i) ?: continue
                if (entry.optString("day") == today) {
                    val day = entry.optInt("hijriDay")
                    val monthName = entry.optString("monthName")
                    if (day > 0 && monthName.isNotEmpty()) {
                        return ThalabLocale.pick(
                            context,
                            "${ThalabWidgetStore.digits(context, day)} $monthName",
                            "$day $monthName"
                        )
                    }
                }
            }
        }
        return ThalabWidgetStore.dateLine(context)
    }

    /**
     * الاختصاران الدائريان من SharedPreferences التطبيق نفسه
     * (بادئة flutter. كما يكتبها shared_preferences)، والافتراضي
     * المصحف/الأذكار كما في المحاكاة. أي قيمة غريبة أو مكررة
     * تعود لافتراضي آمن بلا كسر الويدجت.
     */
    private fun readShortcuts(context: Context): Pair<String, String> {
        val prefs = try {
            context.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
        } catch (e: Exception) {
            null
        }
        fun string(key: String, fallback: String): String = try {
            prefs?.getString(key, fallback) ?: fallback
        } catch (e: Exception) {
            fallback
        }
        val allowed = setOf(
            "mushaf", "tasbih", "qibla", "adhkar", "qr", "calendar"
        )
        var first = string("flutter.prayer_widget_shortcut_1", "mushaf")
        var second = string("flutter.prayer_widget_shortcut_2", "adhkar")
        if (first !in allowed) first = "mushaf"
        if (second !in allowed || second == first) {
            second = if (first == "adhkar") "mushaf" else "adhkar"
        }
        return first to second
    }

    /**
     * دائرتان كاملتان متساويتان 44dp، الأيقونة البرتقالية
     * بالمنتصف والاسم تحت الدائرة، وخلية اللمس 56×60dp.
     */
    private fun bindShortcuts(
        context: Context,
        views: RemoteViews,
        state: State
    ) {
        fun spec(key: String): Triple<Int, String, String> = when (key) {
            "tasbih" -> Triple(
                R.drawable.widget_v3_ic_beads,
                ThalabLocale.pick(context, "السبحة", "Tasbih"),
                "tasbih"
            )
            "qibla" -> Triple(
                R.drawable.widget_v3_ic_compass,
                ThalabLocale.pick(context, "القبلة", "Qibla"),
                "qibla"
            )
            "adhkar" -> Triple(
                R.drawable.widget_v3_ic_leaf,
                ThalabLocale.pick(context, "الأذكار", "Adhkar"),
                if (state.evening) "adhkar:masaa" else "adhkar:sabah"
            )
            "qr" -> Triple(R.drawable.widget_v3_ic_qr, "QR", "qr")
            "calendar" -> Triple(
                R.drawable.widget_v3_ic_focus,
                ThalabLocale.pick(context, "التقويم", "Calendar"),
                "calendar"
            )
            else -> Triple(
                R.drawable.widget_v3_ic_book,
                ThalabLocale.pick(context, "المصحف", "Mushaf"),
                "mushaf"
            )
        }
        val roots = intArrayOf(R.id.w_short1, R.id.w_short2)
        val iconIds = intArrayOf(R.id.w_short1_icon, R.id.w_short2_icon)
        val labelIds = intArrayOf(R.id.w_short1_label, R.id.w_short2_label)
        listOf(state.shortcut1, state.shortcut2)
            .forEachIndexed { index, key ->
                val (icon, label, payload) = spec(key)
                views.setImageViewResource(iconIds[index], icon)
                views.setTextViewText(labelIds[index], label)
                views.setContentDescription(roots[index], label)
                views.setOnClickPendingIntent(
                    roots[index],
                    ThalabWidgetUpdater.openApp(context, payload)
                )
            }
    }
}
