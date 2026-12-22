package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews

// =============================================================================
// ويدجت الصلاة «اللوح الزجاجي» كما في التصور المعتمد بالضبط،
// بلا نجوم ولا هلال، سطح شفاف فوق خلفية الهاتف وثعلب شفاف:
//  - واسع ٤×٢: حلقة عدّاد فيها المتبقي حيًا، «الصلاة القادمة ·
//    المدينة»، اسم القادمة ووقتها كبيرًا، «بعدها …»، ثعلب،
//    والمواقيت الستة في خلايا والقادمة مضيئة برتقاليًا.
//  - مربع: اسم القادمة وثعلب، وقتها، «بعد ساعة و٢٤ دقيقة»،
//    شريط تقدّم الفترة، والتي بعدها ومدينتها أسفل.
//  - شريط: «المغرب 5:12» وعدّاد حي وثعلب.
// العدّاد Chronometer من النظام بلا مؤقّت في التطبيق، ولمس
// الثعلب يحدّث، ولمس البطاقة يفتح المواقيت. اسم الصنف التاريخي
// باقٍ حتى لا تنكسر النسخ الموجودة على الشاشة الرئيسية.
// =============================================================================
class ThalabPrayerNightWidgetReceiver : ThalabWidgetBase() {

    private class State(
        val city: String,
        val nextKey: String?,
        val nextName: String?,
        val nextAtMs: Long,
        val today: List<Triple<String, String, Long>>,
        val progress: Int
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
        return State(
            city = city.ifEmpty {
                ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
            },
            nextKey = next?.key,
            nextName = next?.name,
            nextAtMs = next?.atMs ?: 0L,
            today = today,
            progress = progressPermille(today, next?.atMs ?: 0L)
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
        views.setProgressBar(
            R.id.w_progress, 1000,
            if (hasData) state.progress else 0, false
        )
        if (!hasData) {
            views.setTextViewText(
                R.id.w_next_label,
                ThalabLocale.pick(context, "لا توجد مواقيت", "No prayer times")
            )
            views.setTextViewText(R.id.w_next_name, "—")
            views.setTextViewText(
                R.id.w_after,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            views.setViewVisibility(R.id.w_ring_label, View.GONE)
            for (i in colIds.indices) {
                views.setInt(
                    colIds[i], "setBackgroundResource",
                    R.drawable.widget_glass_cell
                )
                views.setTextViewText(nameIds[i], "—")
                views.setTextViewText(timeIds[i], "—")
                views.setTextColor(nameIds[i], ThalabWidgetTheme.MUTED)
                views.setTextColor(timeIds[i], ThalabWidgetTheme.INK)
            }
            return
        }
        views.setTextViewText(
            R.id.w_next_label,
            ThalabLocale.pick(
                context,
                "الصلاة القادمة · ${state.city}",
                "Next prayer · ${state.city}"
            )
        )
        // الاسم والوقت سطر واحد كبير كما في التصور: «المغرب ٥:١٢».
        views.setTextViewText(
            R.id.w_next_name,
            state.nextName + " " +
                ThalabWidgetStore.timeText(context, state.nextAtMs)
                    .substringBeforeLast(' ')
        )
        val index = state.today.indexOfFirst { it.first == state.nextKey }
        val following = state.today.getOrNull(index + 1)
            ?: state.today.firstOrNull()
        views.setTextViewText(
            R.id.w_after,
            if (following != null) {
                ThalabLocale.pick(context, "بعدها ", "then ") +
                    following.second + " " +
                    ThalabWidgetStore.timeText(context, following.third)
                        .substringBeforeLast(' ')
            } else ""
        )
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        views.setViewVisibility(R.id.w_ring_label, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(
            views, R.id.w_chrono, state.nextAtMs
        )
        for (i in colIds.indices) {
            val slot = state.today.getOrNull(i)
            if (slot == null) {
                views.setInt(
                    colIds[i], "setBackgroundResource",
                    R.drawable.widget_glass_cell
                )
                views.setTextViewText(nameIds[i], "—")
                views.setTextViewText(timeIds[i], "—")
                views.setTextColor(nameIds[i], ThalabWidgetTheme.MUTED)
                views.setTextColor(timeIds[i], ThalabWidgetTheme.INK)
                continue
            }
            // النشطة هي القادمة؛ وبعد العشاء القادمة فجر الغد
            // فيتظلل عمود الفجر نفسه.
            val active = slot.first == state.nextKey
            views.setInt(
                colIds[i], "setBackgroundResource",
                if (active) R.drawable.widget_glass_on
                else R.drawable.widget_glass_cell
            )
            views.setTextViewText(nameIds[i], slot.second)
            // الأوقات بلا لاحقة ص/م حتى لا تضيق الخلايا الست.
            val fullTime = ThalabWidgetStore.timeText(context, slot.third)
            views.setTextViewText(
                timeIds[i], fullTime.substringBeforeLast(' ')
            )
            // على الخلية المضيئة البرتقالية النص داكن كما في التصور.
            views.setTextColor(
                nameIds[i],
                if (active) ThalabWidgetTheme.ON_ACCENT
                else ThalabWidgetTheme.MUTED
            )
            views.setTextColor(
                timeIds[i],
                if (active) ThalabWidgetTheme.ON_ACCENT
                else ThalabWidgetTheme.INK
            )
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

}
