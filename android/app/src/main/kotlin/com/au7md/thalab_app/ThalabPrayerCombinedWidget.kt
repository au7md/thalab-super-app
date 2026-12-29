package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews

// =============================================================================
// ويدجت الصلاة «الكحلي العملي» رقم ١ كما اعتمدها أحمد بالحجم
// نفسه: واسعة ٤×٢ فيها ثعلب شفاف صغير بجانب «الفجر خلال»، عدّاد
// كبير واضح، زرّا إشعارات وتحديث، الموقع والتاريخ الهجري،
// والمواقيت الستة بأيقوناتها والقادمة مميزة. المربع والشريط
// درجتا تحجيم بنفس النظام والخطوط والتباعدات، بلا زحمة.
// العدّاد Chronometer من النظام؛ وإخفاء الثواني من قاعدة
// التخصيص يعرض ساعة:دقيقة يتجدد مع نبضة الدقيقة.
// الاتجاه بلغة التطبيق لا النظام: العربية _rtl فيبدأ الفجر
// يمينًا ثم الشروق فالظهر فالعصر فالمغرب فالعشاء، و«الفجر خلال»
// والعدّاد يمينًا والجرس والثعلب والموقع يسارًا؛ الأرقام
// والأيقونات لا تُقلب (العدّاد LTR داخليًا كما هو).
// اسم الصنف التاريخي باقٍ حتى لا تنكسر النسخ الموجودة.
// =============================================================================
class ThalabPrayerNightWidgetReceiver : ThalabWidgetBase() {

    private class State(
        val city: String,
        val hijri: String,
        val nextName: String?,
        val nextAtMs: Long,
        val followingName: String?,
        val followingAtMs: Long,
        val today: List<Triple<String, String, Long>>,
        val progress: Int,
        val custom: ThalabWidgetCustom
    )

    private val colIds = intArrayOf(
        R.id.w_c1, R.id.w_c2, R.id.w_c3, R.id.w_c4, R.id.w_c5, R.id.w_c6
    )
    private val iconIds = intArrayOf(
        R.id.w_c1_icon, R.id.w_c2_icon, R.id.w_c3_icon,
        R.id.w_c4_icon, R.id.w_c5_icon, R.id.w_c6_icon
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
        return ThalabWidgetTheme.responsive(
            context, manager, appWidgetId, wideMinHeight = 165
        ) {
            bind(context, it, state)
        }
    }

    private fun readState(context: Context): State {
        val snapshot = ThalabWidgetStore.snapshot(context)
        val today = ThalabWidgetStore.todaySlots(context)
            .map { Triple(it.key, it.name, it.atMs) }
        val next = ThalabWidgetStore.nextSlot(context)
        // GEN-03: الذي بعد القادم من كل الخانات، فبعد العشاء
        // «بعدها» فجر الغد، وبعد فجر الغد شروقه، لا أوقات مضت.
        val following = if (next == null) null
            else ThalabWidgetStore.slotAfter(context, next.atMs)
        val city = snapshot?.optString("locationLabel") ?: ""
        return State(
            city = city.ifEmpty {
                ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
            },
            hijri = hijriLabel(context),
            nextName = next?.name,
            nextAtMs = next?.atMs ?: 0L,
            followingName = following?.name,
            followingAtMs = following?.atMs ?: 0L,
            today = today,
            progress = progressPermille(today, next?.atMs ?: 0L),
            custom = ThalabWidgetTheme.custom(context)
        )
    }

    /**
     * الهجري من لقطة ١٤ يومًا حتى لا يبلى عند منتصف الليل،
     * وبعد انتهائها بلا فتح التطبيق يُحسب أصليًا لليوم الحالي
     * (GEN-02) — لا سقوط على تاريخ يوم اللقطة المجمد أبدًا.
     */
    private fun hijriLabel(context: Context): String {
        val snapshot = ThalabWidgetStore.snapshot(context)
        val days = snapshot?.optJSONArray("hijriDays")
        val today = ThalabWidgetStore.dayKey(0)
        if (days != null) {
            for (i in 0 until days.length()) {
                val item = days.optJSONObject(i) ?: continue
                if (item.optString("day") == today) {
                    val label = item.optString("label")
                    if (label.isNotEmpty()) return label
                }
            }
        }
        return ThalabWidgetStore.hijriLine(context)
    }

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
        return (((now - previous).coerceIn(0L, span)) * 1000L / span).toInt()
    }

    private fun bind(
        context: Context,
        variant: ThalabWidgetTheme.Variant,
        state: State
    ): RemoteViews {
        val rtl = !ThalabLocale.isEnglish(context)
        val layout = when (variant) {
            ThalabWidgetTheme.Variant.WIDE ->
                if (rtl) R.layout.widget_prayer_wide_rtl
                else R.layout.widget_prayer_wide
            ThalabWidgetTheme.Variant.SQUARE ->
                if (rtl) R.layout.widget_prayer_square_rtl
                else R.layout.widget_prayer_square
            ThalabWidgetTheme.Variant.STRIP ->
                if (rtl) R.layout.widget_prayer_strip_rtl
                else R.layout.widget_prayer_strip
        }
        val views = RemoteViews(context.packageName, layout)
        val custom = state.custom
        ThalabWidgetTheme.applyRoot(views, custom)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
        )
        views.setOnClickPendingIntent(
            R.id.w_fox_frame,
            ThalabWidgetUpdater.openApp(context, "prayer")
        )
        views.setOnClickPendingIntent(
            R.id.w_bell,
            ThalabWidgetUpdater.openApp(context, "notifications")
        )
        views.setContentDescription(
            R.id.w_bell,
            ThalabLocale.pick(context, "الإشعارات", "Notifications")
        )
        ThalabWidgetTheme.visible(views, R.id.w_fox_frame, custom.showFox)
        for (id in intArrayOf(R.id.w_bell_bg)) {
            views.setInt(
                id, "setBackgroundResource",
                ThalabWidgetTheme.toolResource(custom)
            )
        }
        for (id in intArrayOf(R.id.w_bell_icon)) {
            ThalabWidgetTheme.tint(views, id, custom.ink)
        }
        val hasData = state.nextName != null && state.nextAtMs > 0L &&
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

    private fun nextLabel(context: Context, state: State): String =
        ThalabLocale.pick(
            context,
            "${state.nextName} خلال",
            "${state.nextName} in"
        )

    private fun bindCountdown(
        context: Context,
        views: RemoteViews,
        state: State,
        hasData: Boolean,
        baseSp: Float
    ) {
        val custom = state.custom
        ThalabWidgetTheme.text(
            views, R.id.w_chrono, custom.ink, baseSp, custom
        )
        ThalabWidgetTheme.text(
            views, R.id.w_countdown_text, custom.ink, baseSp, custom
        )
        if (!hasData) {
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            views.setViewVisibility(R.id.w_countdown_text, View.VISIBLE)
            views.setTextViewText(R.id.w_countdown_text, "—")
            return
        }
        if (custom.countdownSeconds) {
            views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
            views.setViewVisibility(R.id.w_countdown_text, View.GONE)
            ThalabWidgetUpdater.bindCountdown(
                views, R.id.w_chrono, state.nextAtMs
            )
        } else {
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            views.setViewVisibility(R.id.w_countdown_text, View.VISIBLE)
            val remainMs =
                (state.nextAtMs - System.currentTimeMillis()).coerceAtLeast(0L)
            val totalMinutes = ((remainMs + 59999L) / 60000L).toInt()
            // GEN-08: العدّاد النصي بأرقام لغة التطبيق عبر
            // digits: مشرقية بالعربية وغربية بالإنجليزية،
            // كالمواقيت حوله لا تنسيق خام غربي دائمًا.
            views.setTextViewText(
                R.id.w_countdown_text,
                ThalabWidgetStore.digits(
                    context,
                    "%d:%02d".format(totalMinutes / 60, totalMinutes % 60)
                )
            )
        }
    }

    private fun bindMeta(
        views: RemoteViews,
        state: State,
        locationSp: Float,
        hijriSp: Float,
        hasLocationRow: Boolean
    ) {
        val custom = state.custom
        if (hasLocationRow) {
            ThalabWidgetTheme.visible(
                views, R.id.w_location_row, custom.showLocation
            )
            ThalabWidgetTheme.tint(
                views, R.id.w_location_icon, custom.muted
            )
        } else {
            ThalabWidgetTheme.visible(
                views, R.id.w_location, custom.showLocation
            )
        }
        views.setTextViewText(R.id.w_location, state.city)
        ThalabWidgetTheme.text(
            views, R.id.w_location, custom.ink, locationSp, custom
        )
        if (hijriSp > 0f) {
            ThalabWidgetTheme.visible(
                views, R.id.w_hijri, custom.showHijri
            )
            views.setTextViewText(R.id.w_hijri, state.hijri)
            ThalabWidgetTheme.text(
                views, R.id.w_hijri, custom.muted, hijriSp, custom
            )
        }
    }

    private fun prayerIcon(key: String): Int = when (key) {
        "sunrise" -> R.drawable.widget_navy_ic_prayer_sunrise
        "dhuhr" -> R.drawable.widget_navy_ic_prayer_dhuhr
        "asr" -> R.drawable.widget_navy_ic_prayer_asr
        "maghrib" -> R.drawable.widget_navy_ic_prayer_maghrib
        "isha" -> R.drawable.widget_navy_ic_prayer_isha
        else -> R.drawable.widget_navy_ic_prayer_fajr
    }

    private fun bindWide(
        context: Context,
        views: RemoteViews,
        state: State,
        hasData: Boolean
    ) {
        val custom = state.custom
        // GEN-01: بيات صريح بلا مواقيت ماضية متنكرة كاليوم —
        // أعمدة اليوم الحقيقية وحدها تبقى، وبلا قادم مخزّن
        // تدعو التسمية لفتح الثعلب، وبلا يوم أصلًا «لا توجد
        // مواقيت» والعدّاد والأعمدة فارغة.
        views.setTextViewText(
            R.id.w_next_label,
            when {
                hasData -> nextLabel(context, state)
                state.today.isNotEmpty() -> ThalabLocale.pick(
                    context, "افتح الثعلب للتحديث", "Open Thalab to refresh"
                )
                else -> ThalabLocale.pick(
                    context, "لا توجد مواقيت", "No prayer times"
                )
            }
        )
        ThalabWidgetTheme.text(
            views, R.id.w_next_label, custom.ink, 16f, custom
        )
        bindCountdown(context, views, state, hasData, 42f)
        bindMeta(views, state, 14f, 13f, true)
        for (i in colIds.indices) {
            val slot = state.today.getOrNull(i)
            // GEN-03: التمييز بلحظة القادم نفسها، فبعد العشاء
            // لا يتميز فجر اليوم والقادم فجر الغد بالمفتاح نفسه.
            val active = hasData && slot?.third == state.nextAtMs
            views.setInt(
                colIds[i], "setBackgroundResource",
                ThalabWidgetTheme.cellResource(custom, active)
            )
            ThalabWidgetTheme.visible(
                views, iconIds[i], custom.showPrayerIcons
            )
            if (slot != null) {
                views.setImageViewResource(iconIds[i], prayerIcon(slot.first))
            }
            ThalabWidgetTheme.tint(
                views, iconIds[i],
                if (active) custom.accentColor else custom.ink
            )
            views.setTextViewText(nameIds[i], slot?.second ?: "—")
            views.setTextViewText(
                timeIds[i],
                if (slot == null) "—"
                else ThalabWidgetStore.timeText(context, slot.third)
                    .substringBeforeLast(' ')
            )
            ThalabWidgetTheme.text(
                views, nameIds[i], custom.ink, 12.5f, custom
            )
            ThalabWidgetTheme.text(
                views, timeIds[i], custom.ink, 13f, custom
            )
        }
    }

    private fun bindSquare(
        context: Context,
        views: RemoteViews,
        state: State,
        hasData: Boolean
    ) {
        val custom = state.custom
        views.setTextViewText(
            R.id.w_next_label,
            if (hasData) nextLabel(context, state)
            else ThalabLocale.pick(context, "الصلاة", "Prayer")
        )
        ThalabWidgetTheme.text(
            views, R.id.w_next_label, custom.ink, 15f, custom
        )
        bindCountdown(context, views, state, hasData, 38f)
        bindMeta(views, state, 13.5f, 12.5f, true)
        ThalabWidgetTheme.applyProgress(
            views, R.id.w_progress, custom
        )
        views.setProgressBar(
            R.id.w_progress, 1000,
            if (hasData) state.progress else 0, false
        )
        if (!hasData) {
            views.setTextViewText(R.id.w_next_time, "—")
            views.setTextViewText(R.id.w_sub, "")
            views.setTextViewText(
                R.id.w_body,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
        } else {
            views.setTextViewText(
                R.id.w_next_time,
                ThalabWidgetStore.timeText(context, state.nextAtMs)
            )
            views.setTextViewText(
                R.id.w_sub,
                if (state.followingName != null && state.followingAtMs > 0L) {
                    ThalabLocale.pick(context, "بعدها ", "then ") +
                        state.followingName + " " +
                        ThalabWidgetStore.timeText(
                            context, state.followingAtMs
                        ).substringBeforeLast(' ')
                } else ""
            )
            views.setTextViewText(
                R.id.w_body, relativeText(context, state.nextAtMs)
            )
        }
        ThalabWidgetTheme.text(
            views, R.id.w_next_time, custom.ink, 15f, custom
        )
        ThalabWidgetTheme.text(
            views, R.id.w_sub, custom.muted, 12.5f, custom
        )
        ThalabWidgetTheme.text(
            views, R.id.w_body, custom.muted, 12.5f, custom
        )
    }

    private fun bindStrip(
        context: Context,
        views: RemoteViews,
        state: State,
        hasData: Boolean
    ) {
        val custom = state.custom
        views.setTextViewText(
            R.id.w_next_label,
            if (hasData) nextLabel(context, state)
            else ThalabLocale.pick(
                context, "مواقيت الصلاة", "Prayer times"
            )
        )
        ThalabWidgetTheme.text(
            views, R.id.w_next_label, custom.ink, 13.5f, custom
        )
        bindMeta(views, state, 12f, 0f, false)
        ThalabWidgetTheme.text(
            views, R.id.w_location, custom.muted, 12f, custom
        )
        bindCountdown(context, views, state, hasData, 30f)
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
