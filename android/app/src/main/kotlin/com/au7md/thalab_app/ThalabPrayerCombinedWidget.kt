package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews

// =============================================================================
// ويدجت الصلاة المجمعة — واحدة من الويدجت الخمس المعتمدة فقط:
// ثعلب شفاف بلا أي خلفية + تحديث يدوي + الصلاة القادمة وعدّادها +
// ستة أوقات والنشطة بنية هادئة. الحجم الافتراضي واسع ٤×٢
// بنسخته القصيرة، والواسعة الطويلة عند ارتفاع ١٤٠ فأكثر،
// والمربعة (الستة في صفين) عند تصغيرها لمربع. الشكل فاتح/ليلي هادئ من
// وضع التطبيق نفسه (ThalabWidgetTheme)، بلا ألوان صارخة حسب الفرض.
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
        val shortWide = wide && minHeight in 1 until 140
        val views = RemoteViews(
            context.packageName,
            when {
                shortWide -> R.layout.widget_prayer_wide_short
                wide -> R.layout.widget_prayer_wide
                else -> R.layout.widget_prayer_square
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
        )

        // اختصار تحديث يدوي: تحديث فوري للبيانات والعدّاد الآن
        // بدل انتظار نبضة الدقيقة. الثعلب شفاف بلا أي خلفية،
        // ولمسه يحدّث كالزر.
        views.setTextViewText(R.id.w_refresh, "↻")
        val refreshAction =
            ThalabWidgetUpdater.action(context, "widget_refresh")
        views.setOnClickPendingIntent(R.id.w_refresh, refreshAction)
        views.setOnClickPendingIntent(R.id.w_fox, refreshAction)

        val pal = ThalabWidgetTheme.palette(context)
        views.setInt(R.id.w_root, "setBackgroundResource", pal.cardBg)
        views.setInt(R.id.w_refresh, "setBackgroundResource", pal.refreshBg)
        views.setTextColor(R.id.w_refresh, pal.accentText)
        views.setTextColor(R.id.w_next_label, pal.muted)
        views.setTextColor(R.id.w_chrono, pal.ink)
        if (wide) {
            views.setTextColor(R.id.w_city, pal.muted)
            views.setTextColor(R.id.w_hijri, pal.muted)
        }
        if (wide && !shortWide) {
            views.setTextColor(R.id.w_next_time, pal.ink)
        }
        if (!wide) {
            views.setTextColor(R.id.w_next_time, pal.ink)
            views.setTextViewText(
                R.id.w_next_label,
                ThalabLocale.pick(context, "الصلاة القادمة", "Next prayer")
            )
        }

        val today = ThalabWidgetStore.todaySlots(context)
        val next = ThalabWidgetStore.nextSlot(context)

        if (wide) {
            val city =
                ThalabWidgetStore.snapshot(context)?.optString("locationLabel")
                    ?: ""
            views.setTextViewText(
                R.id.w_city,
                city.ifEmpty {
                    ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
                }
            )
            views.setTextViewText(R.id.w_hijri, hijriLine(context))
        }

        if (next == null || today.isEmpty()) {
            if (wide) {
                views.setTextViewText(
                    R.id.w_next_label,
                    ThalabLocale.pick(
                        context, "لا توجد مواقيت", "No prayer times"
                    )
                )
            }
            if (!shortWide) {
                views.setTextViewText(
                    R.id.w_next_time,
                    ThalabLocale.pick(
                        context,
                        "افتح الثعلب لتحديث البيانات",
                        "Open Thalab to refresh"
                    )
                )
            }
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            for (i in colIds.indices) {
                views.setViewVisibility(colIds[i], View.INVISIBLE)
            }
            return views
        }

        if (wide) {
            // القصيرة بصياغة أضيق حتى لا يلتف الاسم على سطرين
            // فيقصّ العدّاد أو الخلايا عند ارتفاع ٤×٢.
            views.setTextViewText(
                R.id.w_next_label,
                if (shortWide) {
                    ThalabLocale.pick(
                        context,
                        "القادمة · ${next.name} " +
                            ThalabWidgetStore.timeText(context, next.atMs),
                        "Next · ${next.name} " +
                            ThalabWidgetStore.timeText(context, next.atMs)
                    )
                } else {
                    ThalabLocale.pick(
                        context,
                        "الصلاة القادمة · ${next.name}",
                        "Next prayer · ${next.name}"
                    )
                }
            )
        }
        if (!shortWide) {
            // المربعة: الاسم والوقت فقط بصف الثعلب، والعدّاد
            // أسفله يقول المتبقي فلا حاجة لتكراره فيقصّ الصف.
            views.setTextViewText(
                R.id.w_next_time,
                "${next.name} " +
                    ThalabWidgetStore.timeText(context, next.atMs)
            )
        }
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(views, R.id.w_chrono, next.atMs)

        for (i in colIds.indices) {
            val slot = today.getOrNull(i)
            if (slot == null) {
                views.setViewVisibility(colIds[i], View.INVISIBLE)
                continue
            }
            views.setViewVisibility(colIds[i], View.VISIBLE)
            // النشطة هي القادمة؛ وبعد العشاء القادمة فجر الغد
            // فيتظلل عمود الفجر نفسه.
            val active = slot.key == next.key
            views.setInt(
                colIds[i], "setBackgroundResource",
                if (active) pal.cellOnBg else pal.cellBg
            )
            views.setTextViewText(nameIds[i], slot.name)
            // وقت الخلية بلا ص/م كما في التصور المعتمد.
            views.setTextViewText(
                timeIds[i],
                ThalabWidgetStore.timeText(context, slot.atMs)
                    .substringBeforeLast(' ')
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
