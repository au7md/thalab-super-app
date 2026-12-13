package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews

/** ودجة جدول اليوم: الصلوات الست كاملة بمواعيدها، مع تمييز الصلاة القادمة. */
class ThalabPrayerDayWidgetReceiver : ThalabWidgetBase() {

    private val rowNameIds = intArrayOf(
        R.id.w_p1_name, R.id.w_p2_name, R.id.w_p3_name,
        R.id.w_p4_name, R.id.w_p5_name, R.id.w_p6_name
    )
    private val rowTimeIds = intArrayOf(
        R.id.w_p1_time, R.id.w_p2_time, R.id.w_p3_time,
        R.id.w_p4_time, R.id.w_p5_time, R.id.w_p6_time
    )
    private val rowIds = intArrayOf(
        R.id.w_p1, R.id.w_p2, R.id.w_p3,
        R.id.w_p4, R.id.w_p5, R.id.w_p6
    )

    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_prayer_day)
        views.setOnClickPendingIntent(R.id.w_root, ThalabWidgetUpdater.openApp(context))

        val slots = ThalabWidgetStore.todaySlots(context)
        val now = System.currentTimeMillis()
        val next = slots.firstOrNull { it.atMs > now }

        views.setTextViewText(
            R.id.w_day_title,
            ThalabLocale.pick(context, "مواقيت اليوم", "Today's prayer times") + "  •  " + ThalabWidgetStore.dateLine(context)
        )

        if (slots.isEmpty()) {
            views.setInt(R.id.w_bg, "setBackgroundResource", R.drawable.widget_bg_default)
            views.setTextViewText(R.id.w_day_title, ThalabLocale.pick(context, "لا توجد مواقيت محفوظة", "No saved prayer times"))
            for (i in rowIds.indices) views.setViewVisibility(rowIds[i], View.GONE)
            return views
        }

        views.setInt(
            R.id.w_bg, "setBackgroundResource",
            ThalabWidgetStore.bgFor(next?.key ?: slots.first().key)
        )

        for (i in rowIds.indices) {
            val slot = slots.getOrNull(i)
            if (slot == null) {
                views.setViewVisibility(rowIds[i], View.GONE)
                continue
            }
            views.setViewVisibility(rowIds[i], View.VISIBLE)
            val isNext = next != null && slot.atMs == next.atMs
            views.setTextViewText(
                rowNameIds[i],
                (if (isNext) "◀ " else "") + slot.name
            )
            views.setTextViewText(rowTimeIds[i], ThalabWidgetStore.timeText(context, slot.atMs))
            views.setTextColor(
                rowNameIds[i],
                if (isNext) 0xFFFFD48A.toInt() else 0xFFFFFFFF.toInt()
            )
            views.setTextColor(
                rowTimeIds[i],
                if (isNext) 0xFFFFD48A.toInt() else 0xE6FFFFFF.toInt()
            )
        }

        val remainText = if (next != null) {
            val mins = ((next.atMs - now) / 60000L).coerceAtLeast(0L)
            val h = mins / 60
            val m = mins % 60
            val span = if (h > 0) ThalabLocale.pick(context, "${ThalabWidgetStore.arabic(h.toString())} س ${ThalabWidgetStore.arabic(m.toString())} د", "$h h $m m")
            else ThalabLocale.pick(context, "${ThalabWidgetStore.arabic(m.toString())} دقيقة", "$m min")
            ThalabLocale.pick(context, "متبقي $span على ${next.name}", "$span left until ${next.name}")
        } else {
            ThalabLocale.pick(context, "انتهت مواقيت اليوم — افتح التطبيق للتحديث", "Today's prayer times are done — open the app to update")
        }
        views.setTextViewText(R.id.w_day_footer, remainText)
        return views
    }
}
