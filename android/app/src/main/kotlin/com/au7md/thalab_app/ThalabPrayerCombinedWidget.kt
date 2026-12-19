package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews

// =============================================================================
// ويدجت الصلاة «تذكرة الصلاة» — واحدة من الويدجت الست المعتمدة فقط:
// جسم التذكرة فيه الثعلب الشفاف (لمسه يحدّث) والمكان والهجري
// و«القادمة خلال» وعدّادها الكبير وحبة أذكار الصباح/المساء،
// وكعب جانبي مفصول بخط مقصوص متقطع فيه الصلوات الست خلايا
// ممتلئة والقادمة مضيئة. تخصيص ديناميكي هادئ: لون القادمة
// يتبدّل حسب وقتها (فجر/شروق/ظهر/عصر/مغرب/عشاء) في الخلية
// والعنوان وحبة الأذكار، والفاتح/الداكن من وضع التطبيق نفسه
// (ThalabWidgetTheme). ثلاث درجات واسعة بالارتفاع الفعلي:
// قصيرة دون ١٤٠، وواسعة ١٤٠–١٦٤، وطويلة ١٦٥ فأكثر، والمربعة
// تذكرة عمودية: الجسم فوق والكعب تحت بصفين. كل قسم بوزن يتمدد
// مع ارتفاع اللانشر فلا فراغ ميت ولا قص في أي حجم.
// اسم الصنف التاريخي باقٍ حرفيًا حتى لا تنكسر النسخ الموجودة على
// الشاشة الرئيسية؛ الاسم الظاهر في المنتقي «الصلاة المجمعة».
// =============================================================================
class ThalabPrayerNightWidgetReceiver : ThalabWidgetBase() {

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
        val options = manager.getAppWidgetOptions(appWidgetId)
        val minWidth =
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val minHeight =
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
        val wide = minWidth >= 250
        // الارتفاع المجهول (٠) يأخذ القصيرة الممتلئة التي تناسب
        // الأدنى وتتمدد، لا الطويلة التي قد تُقص عند ١١٠.
        val shortWide = wide && minHeight < 140
        val tallWide = wide && minHeight >= 165
        val views = RemoteViews(
            context.packageName,
            when {
                tallWide -> R.layout.widget_prayer_wide_tall
                shortWide -> R.layout.widget_prayer_wide_short
                wide -> R.layout.widget_prayer_wide
                else -> R.layout.widget_prayer_square
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
        )

        // لمس الثعلب الشفاف يحدّث فورًا بلا زر زائد عن التصميم.
        views.setOnClickPendingIntent(
            R.id.w_fox,
            ThalabWidgetUpdater.action(context, "widget_refresh")
        )

        val pal = ThalabWidgetTheme.palette(context)
        views.setInt(R.id.w_root, "setBackgroundResource", pal.cardBg)
        // كل أسطح التذكرة من لوحة التطبيق: مصدر لون واحد.
        views.setInt(R.id.w_footer, "setBackgroundResource", pal.chipBg)
        views.setInt(
            R.id.w_ticket_stub, "setBackgroundResource",
            if (pal.dark) R.drawable.widget_ticket_stub_dark
            else R.drawable.widget_ticket_stub_light
        )
        views.setInt(
            R.id.w_ticket_dash, "setBackgroundResource",
            if (pal.dark) R.drawable.widget_ticket_dash_dark
            else R.drawable.widget_ticket_dash
        )
        val dotBg = if (pal.dark) {
            R.drawable.widget_prayer_dot_next_dark
        } else {
            R.drawable.widget_prayer_dot_next
        }
        views.setInt(R.id.w_ticket_dot_top, "setBackgroundResource", dotBg)
        views.setInt(R.id.w_ticket_dot_bottom, "setBackgroundResource", dotBg)
        views.setTextColor(R.id.w_footer_text, pal.accentText)
        views.setTextColor(R.id.w_next_label, pal.accentText)
        views.setTextColor(R.id.w_chrono, pal.ink)
        views.setTextColor(R.id.w_city, pal.muted)
        views.setTextColor(R.id.w_hijri, pal.muted)

        val today = ThalabWidgetStore.todaySlots(context)
        val next = ThalabWidgetStore.nextSlot(context)

        run {
            val city =
                ThalabWidgetStore.snapshot(context)?.optString("locationLabel")
                    ?: ""
            views.setTextViewText(
                R.id.w_city,
                if (city.isEmpty()) {
                    ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
                } else "📍 $city"
            )
            views.setTextViewText(R.id.w_hijri, hijriLine(context))
        }
        val evening = java.util.Calendar.getInstance()
            .get(java.util.Calendar.HOUR_OF_DAY) >= 15
        views.setTextViewText(
            R.id.w_footer_text,
            ThalabLocale.pick(
                context,
                if (evening) "🌙 أذكار المساء" else "☀️ أذكار الصباح",
                if (evening) "🌙 Evening adhkar" else "☀️ Morning adhkar"
            )
        )
        views.setOnClickPendingIntent(
            R.id.w_footer,
            ThalabWidgetUpdater.openApp(
                context, if (evening) "adhkar:masaa" else "adhkar:sabah"
            )
        )

        if (next == null || today.isEmpty()) {
            views.setTextViewText(
                R.id.w_next_label,
                ThalabLocale.pick(
                    context, "لا توجد مواقيت", "No prayer times"
                )
            )
            views.setTextViewText(
                R.id.w_footer_text,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            for (i in colIds.indices) {
                views.setViewVisibility(colIds[i], View.VISIBLE)
                views.setInt(colIds[i], "setBackgroundResource", pal.cellBg)
                views.setTextViewText(nameIds[i], "—")
                views.setTextViewText(timeIds[i], "—")
                views.setTextColor(nameIds[i], pal.muted)
                views.setTextColor(timeIds[i], pal.ink)
            }
            return views
        }

        // التخصيص الديناميكي: لون القادمة حسب وقتها في العنوان
        // وحبة الأذكار وخليتها بالكعب، هادئ في الوضعين.
        val accent = ticketAccent(next.key, pal)
        views.setTextColor(R.id.w_next_label, accent.second)
        views.setTextColor(R.id.w_footer_text, accent.second)
        // «الفجر خلال» فوق العدّاد الكبير، بلا تكرار الاسم.
        views.setTextViewText(
            R.id.w_next_label,
            ThalabLocale.pick(
                context,
                "${next.name} خلال",
                "${next.name} in"
            )
        )
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(views, R.id.w_chrono, next.atMs)

        for (i in colIds.indices) {
            val slot = today.getOrNull(i)
            if (slot == null) {
                views.setViewVisibility(colIds[i], View.VISIBLE)
                views.setInt(colIds[i], "setBackgroundResource", pal.cellBg)
                views.setTextViewText(nameIds[i], "—")
                views.setTextViewText(timeIds[i], "—")
                continue
            }
            views.setViewVisibility(colIds[i], View.VISIBLE)
            // النشطة هي القادمة؛ وبعد العشاء القادمة فجر الغد
            // فيتظلل عمود الفجر نفسه.
            val active = slot.key == next.key
            views.setInt(
                colIds[i], "setBackgroundResource",
                if (active) accent.first else pal.cellBg
            )
            views.setTextViewText(nameIds[i], slot.name)
            // وقت النشطة بلاحقته كما في التذكرة، والباقي بلا ص/م.
            val fullTime = ThalabWidgetStore.timeText(context, slot.atMs)
            views.setTextViewText(
                timeIds[i],
                if (active) fullTime else fullTime.substringBeforeLast(' ')
            )
            views.setTextColor(
                nameIds[i],
                if (active) pal.onAccent else pal.muted
            )
            views.setTextColor(
                timeIds[i],
                if (active) pal.onAccent else pal.ink
            )
        }
        return views
    }

    /**
     * لون القادمة الديناميكي: خلية الكعب المضيئة ولون العنوان
     * والحبة. درجات هادئة من وقت الصلاة، والعنوان أفتح ليليًا
     * حتى يبقى التباين ≥4.5:1 على سطح التذكرة في الوضعين.
     */
    private fun ticketAccent(
        key: String,
        pal: ThalabWidgetTheme.Palette
    ): Pair<Int, Int> = when (key) {
        "fajr" -> R.drawable.widget_ticket_on_fajr to
            if (pal.dark) 0xFFA9B8D8.toInt() else 0xFF5B6B8C.toInt()
        "sunrise" -> R.drawable.widget_ticket_on_sunrise to
            if (pal.dark) 0xFFE3B96B.toInt() else 0xFF8A5F1E.toInt()
        "dhuhr" -> R.drawable.widget_ticket_on_dhuhr to
            if (pal.dark) 0xFF93C2D1.toInt() else 0xFF446E7E.toInt()
        "asr" -> R.drawable.widget_ticket_on_asr to
            if (pal.dark) 0xFFE0AA74.toInt() else 0xFF96592B.toInt()
        "maghrib" -> R.drawable.widget_ticket_on_maghrib to
            if (pal.dark) 0xFFE3A49C.toInt() else 0xFF9C5A54.toInt()
        "isha" -> R.drawable.widget_ticket_on_isha to
            if (pal.dark) 0xFFBDB2E0.toInt() else 0xFF5E5480.toInt()
        else -> pal.cellOnBg to pal.accentText
    }

    /** سطر هجري اليوم من أيام اللقطة الـ14، أو التاريخ الميلادي. */
    private fun hijriLine(context: Context): String {
        val today = ThalabWidgetStore.dayKey(0)
        val days = ThalabWidgetStore.snapshot(context)
            ?.optJSONArray("hijriDays")
        if (days != null) {
            for (i in 0 until days.length()) {
                val entry = days.optJSONObject(i) ?: continue
                if (entry.optString("day") == today) {
                    val day = entry.optInt("hijriDay")
                    val monthName = entry.optString("monthName")
                    val year = entry.optInt("year")
                    if (day > 0 && monthName.isNotEmpty()) {
                        return ThalabLocale.pick(
                            context,
                            "${ThalabWidgetStore.digits(context, day)} " +
                                "$monthName " +
                                "${ThalabWidgetStore.digits(context, year)}هـ",
                            "$day $monthName $year AH"
                        )
                    }
                }
            }
        }
        return ThalabWidgetStore.dateLine(context)
    }
}
