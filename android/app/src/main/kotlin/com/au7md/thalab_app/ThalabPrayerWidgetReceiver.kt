package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews

/** ودجة الصلاة القادمة: عدّاد تنازلي حي + لون بيتغيّر مع كل صلاة. */
class ThalabPrayerWidgetReceiver : ThalabWidgetBase() {

    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val options = manager.getAppWidgetOptions(appWidgetId)
        val minWidth = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val wide = minWidth >= 250

        val views = RemoteViews(
            context.packageName,
            if (wide) R.layout.widget_prayer_wide else R.layout.widget_prayer_small
        )
        views.setOnClickPendingIntent(R.id.w_root, ThalabWidgetUpdater.openApp(context))
        views.setTextViewText(
            R.id.w_countdown_label,
            ThalabLocale.pick(context, "يتبقى", "Remaining")
        )

        val next = ThalabWidgetStore.nextSlot(context)
        val today = ThalabWidgetStore.todaySlots(context)

        if (next == null) {
            views.setInt(R.id.w_bg, "setBackgroundResource", R.drawable.widget_bg_default)
            views.setTextViewText(R.id.w_prayer_name, ThalabLocale.pick(context, "لا توجد مواقيت", "No prayer times"))
            views.setTextViewText(R.id.w_prayer_time, ThalabLocale.pick(context, "افتح التطبيق لتحديث المواقيت", "Open the app to update prayer times"))
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            views.setViewVisibility(R.id.w_countdown_label, View.GONE)
        } else {
            views.setInt(R.id.w_bg, "setBackgroundResource", ThalabWidgetStore.bgFor(next.key))
            views.setTextViewText(R.id.w_prayer_name, ThalabLocale.pick(context, "الصلاة القادمة: ${next.name}", "Next prayer: ${next.name}"))
            views.setTextViewText(R.id.w_prayer_time, ThalabWidgetStore.timeText(context, next.atMs))
            views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
            views.setViewVisibility(R.id.w_countdown_label, View.VISIBLE)
            ThalabWidgetUpdater.bindCountdown(views, R.id.w_chrono, next.atMs)
        }

        // سطر اليوم: الصلوات الباقية النهارده
        val remaining = today.filter { it.atMs > System.currentTimeMillis() }
        val line = if (remaining.isEmpty()) {
            ThalabWidgetStore.dateLine(context)
        } else {
            remaining.joinToString("  •  ") { "${it.name} ${ThalabWidgetStore.timeText(context, it.atMs)}" }
        }
        views.setTextViewText(R.id.w_day_line, line)

        // كتم أذان الصلاة القادمة مرة واحدة من الويدجت نفسها،
        // بلا مساس بإعداد التنبيه الدائم. الشروق بلا أذان فلا زر.
        if (next == null || next.key == "sunrise") {
            views.setViewVisibility(R.id.w_mute, View.GONE)
        } else {
            views.setViewVisibility(R.id.w_mute, View.VISIBLE)
            val flutterPrefs = context.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
            val adhanEnabled = try {
                flutterPrefs.getBoolean("flutter.prayer_notif_${next.key}_adhan", true)
            } catch (e: Exception) {
                true
            }
            // الفجر بلا تنبيه قبل الأذان (قرار أحمد) مهما حُفظ.
            val beforeMins = if (next.key == "fajr") 0 else try {
                flutterPrefs.getLong(
                    "flutter.prayer_notif_${next.key}_before", 10L
                ).toInt()
            } catch (e: Exception) {
                10
            }
            val muted = ThalabWidgetStore.mutedOnce(context)
                .contains(next.key + "|" + next.day)
            views.setTextViewText(
                R.id.w_mute,
                when {
                    !adhanEnabled -> ThalabLocale.pick(
                        context,
                        "التنبيه مطفأ من الإعدادات",
                        "Alert off in settings"
                    )
                    muted -> ThalabLocale.pick(
                        context,
                        "مكتوم مرة واحدة — إلغاء الكتم",
                        "Muted once — unmute"
                    )
                    beforeMins > 0 -> ThalabLocale.pick(
                        context,
                        "التنبيه مفعّل · قبلها بـ${ThalabWidgetStore.arabic(beforeMins.toString())} د · كتم مرة",
                        "Alert on · $beforeMins min before · mute once"
                    )
                    else -> ThalabLocale.pick(
                        context,
                        "التنبيه مفعّل · كتم مرة",
                        "Alert on · mute once"
                    )
                }
            )
            views.setOnClickPendingIntent(
                R.id.w_mute,
                if (adhanEnabled) {
                    ThalabWidgetUpdater.action(
                        context, "prayer_mute", next.key + "|" + next.day
                    )
                } else {
                    ThalabWidgetUpdater.openApp(context, "prayer")
                }
            )
        }

        return views
    }
}
