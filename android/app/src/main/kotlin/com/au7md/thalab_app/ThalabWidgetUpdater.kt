package com.au7md.thalab_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.widget.RemoteViews

// =============================================================================
// معمارية واحدة لكل الودجات: قاعدة مشتركة + مُحدِّث مركزي + منبّه واحد
// بيصحّى عند وقت الصلاة القادمة فتتغيّر الصلاة واللون من غير ما حد يفتح التطبيق.
// =============================================================================

/** القاعدة: أي ودجة جديدة ترسم RemoteViews وخلاص؛ التحديث والجدولة هنا. */
abstract class ThalabWidgetBase : AppWidgetProvider() {
    abstract fun build(context: Context, appWidgetId: Int, manager: AppWidgetManager): RemoteViews

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, build(context, id, appWidgetManager))
        }
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        appWidgetManager.updateAppWidget(appWidgetId, build(context, appWidgetId, appWidgetManager))
    }

    override fun onEnabled(context: Context) {
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }
}

object ThalabWidgetUpdater {
    const val ACTION_REFRESH = "com.au7md.thalab_app.WIDGET_REFRESH"
    private const val REQ_REFRESH = 4242

    fun openApp(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            // ضغطة ودجت المواقيت تفتح المواقيت نفسها عبر حمولة
            // يلتقطها MainActivity ويمررها لـDart.
            putExtra("thalab_payload", "prayer")
        }
        return PendingIntent.getActivity(
            context, 4100, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /** يحدّث كل الودجات الموجودة على الشاشة، ثم يعيد جدولة المنبّه. */
    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val providers = listOf(
            ThalabPrayerWidgetReceiver::class.java,
            ThalabPrayerDayWidgetReceiver::class.java
        )
        for (cls in providers) {
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isEmpty()) continue
            val provider = try {
                cls.getDeclaredConstructor().newInstance()
            } catch (e: Exception) {
                null
            } ?: continue
            for (id in ids) {
                try {
                    manager.updateAppWidget(id, provider.build(context, id, manager))
                } catch (e: Exception) {
                    // ودجة واحدة بايظة ما توقفش الباقي
                }
            }
        }
        scheduleNextRefresh(context)
    }

    /** ينبّهنا عند وقت الصلاة القادمة بالظبط لتتغيّر الودجة لحظيًا. */
    fun scheduleNextRefresh(context: Context) {
        val next = ThalabWidgetStore.nextSlot(context) ?: return
        val at = next.atMs + 2000L
        if (at <= System.currentTimeMillis()) return
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val pi = PendingIntent.getBroadcast(
            context, REQ_REFRESH,
            Intent(context, ThalabWidgetRefreshReceiver::class.java).setAction(ACTION_REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (e: Exception) {
            try {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } catch (ignored: Exception) {
            }
        }
    }

    /** العدّاد التنازلي حي بدون أي مؤقّت في التطبيق: Chronometer بيعدّ في النظام. */
    fun bindCountdown(views: RemoteViews, viewId: Int, targetMs: Long) {
        val remain = (targetMs - System.currentTimeMillis()).coerceAtLeast(0L)
        views.setChronometerCountDown(viewId, true)
        views.setChronometer(viewId, SystemClock.elapsedRealtime() + remain, null, true)
    }
}
