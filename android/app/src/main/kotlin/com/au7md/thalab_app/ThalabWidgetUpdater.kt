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
import java.util.Calendar

// =============================================================================
// معمارية واحدة للويدجت الأربع المعتمدة: قاعدة مشتركة + مُحدِّث مركزي.
// التحديث: عند وقت الصلاة القادمة بالضبط (منبّه دقيق كما كان)،
// وكل دقيقة بمنبّه غير دقيق لنصوص «بعد كذا دقيقة» وذكر الوقت —
// لا تحديث كل ثانية مكلف للبطارية، والعدّادات الحية Chronometer
// من النظام نفسه. منتصف الليل يدخل في نبضة الدقيقة نفسها.
// =============================================================================

/** القاعدة: أي ويدجت ترسم RemoteViews وخلاص؛ التحديث والجدولة هنا. */
abstract class ThalabWidgetBase : AppWidgetProvider() {
    abstract fun build(context: Context, appWidgetId: Int, manager: AppWidgetManager): RemoteViews

    /**
     * بناء محمي: أي استثناء أثناء الرسم لا يصل للنظام فيعرض
     * «An error occurred when loading widget»، بل بطاقة سقوط
     * هادئة تفتح التطبيق، والنبضة التالية تعيد المحاولة.
     */
    fun safeBuild(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews = try {
        build(context, appWidgetId, manager)
    } catch (e: Exception) {
        RemoteViews(context.packageName, R.layout.widget_fallback).apply {
            setOnClickPendingIntent(
                R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
            )
            setInt(
                R.id.w_root, "setBackgroundResource",
                ThalabWidgetTheme.backgroundResource(
                    ThalabWidgetTheme.custom(context)
                )
            )
            setTextColor(
                R.id.w_fallback_text,
                ThalabWidgetTheme.custom(context).ink
            )
            setTextViewText(
                R.id.w_fallback_text,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                id, safeBuild(context, id, appWidgetManager)
            )
        }
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        appWidgetManager.updateAppWidget(
            appWidgetId, safeBuild(context, appWidgetId, appWidgetManager)
        )
    }

    override fun onEnabled(context: Context) {
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }

    override fun onDisabled(context: Context) {
        // آخر ويدجت من هذا النوع حُذفت: إن لم يبقَ أي ويدجت أصلًا
        // تُلغى المنبهات بدل نبضة دقيقة تعيش بلا شاشة.
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }
}

object ThalabWidgetUpdater {
    const val ACTION_REFRESH = "com.au7md.thalab_app.WIDGET_REFRESH"
    const val ACTION_WIDGET = "com.au7md.thalab_app.WIDGET_ACTION"
    private const val REQ_REFRESH = 4242
    private const val REQ_MINUTE = 4243

    /** الويدجت المعتمدة + انتقالية لنسخ قديمة على الشاشة. */
    val providers: List<Class<out ThalabWidgetBase>> = listOf(
        ThalabPrayerNightWidgetReceiver::class.java,
        ThalabRamadanWidgetReceiver::class.java,
        ThalabMusicWidgetReceiver::class.java,
        ThalabShortcutsWidgetReceiver::class.java,
        ThalabQuranWidgetReceiver::class.java,
        ThalabAdhkarSingleWidgetReceiver::class.java,
        ThalabRecitationsWidgetReceiver::class.java,
        ThalabQiblaSingleWidgetReceiver::class.java,
        ThalabCalendarWidgetReceiver::class.java,
        ThalabGalleryWidgetReceiver::class.java,
        ThalabSadaqahSingleWidgetReceiver::class.java,
        ThalabAlarmWidgetReceiver::class.java,
        ThalabFocusSingleWidgetReceiver::class.java,
        ThalabNotesWidgetReceiver::class.java,
        ThalabStudentsSingleWidgetReceiver::class.java,
        ThalabQrWidgetReceiver::class.java,
        // سبحة محذوفة: tombstone يرسم الاختصارات للنسخ القديمة.
        ThalabTasbihRingWidgetReceiver::class.java,
        // tombstones: مزوّدات محذوفة نهائيًا، تُحدَّث مع النبضة
        // وترسم أقرب ويدجت باقية، ولا تظهر في المنتقي (keyguard).
        ThalabPrayerWidgetReceiver::class.java,
        ThalabDhikrTasbihWidgetReceiver::class.java,
        ThalabQiblaHijriWidgetReceiver::class.java,
        ThalabSadaqahWidgetReceiver::class.java,
        ThalabSectionShortcutsWidgetReceiver::class.java,
        ThalabPrayerDayWidgetReceiver::class.java,
        ThalabAdhkarWidgetReceiver::class.java,
        ThalabWirdWidgetReceiver::class.java,
        ThalabTasbihWidgetReceiver::class.java,
        ThalabDhikrNightWidgetReceiver::class.java,
        ThalabQiblaWidgetReceiver::class.java,
        ThalabHijriWidgetReceiver::class.java,
        ThalabRamadanNightWidgetReceiver::class.java,
        ThalabVerseWidgetReceiver::class.java,
        ThalabMemoryWidgetReceiver::class.java,
        ThalabFocusWidgetReceiver::class.java,
        ThalabPocketWidgetReceiver::class.java,
        ThalabStudentsWidgetReceiver::class.java,
        ThalabBackupWidgetReceiver::class.java,
        ThalabRafiqiWidgetReceiver::class.java
    )

    /**
     * فتح التطبيق على وجهة بعينها. الحمولة من قائمة مغلقة يفحصها
     * MainActivity وDart معًا، فلا وجهة غريبة من خارج الثعلب.
     */
    fun openApp(context: Context, payload: String = "prayer"): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("thalab_payload", payload)
            // نية مختلفة لكل وجهة حتى لا يدمج النظام PendingIntents.
            data = android.net.Uri.parse("thalab://widget/" + payload)
        }
        return PendingIntent.getActivity(
            context, 4100 + payload.hashCode().mod(500), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /** فعل داخل الويدجت (تحديث، تشغيل...) لمستقبل الأفعال. */
    fun action(context: Context, name: String, extra: String = ""): PendingIntent {
        val intent = Intent(context, ThalabWidgetActionReceiver::class.java).apply {
            action = ACTION_WIDGET
            putExtra("widget_action", name)
            putExtra("widget_extra", extra)
            data = android.net.Uri.parse("thalab://widget-action/$name/$extra")
        }
        return PendingIntent.getBroadcast(
            context, 4300 + (name + extra).hashCode().mod(500), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /** يحدّث كل الويدجت الموجودة على الشاشة، ثم يعيد جدولة المنبّهين. */
    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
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
                    manager.updateAppWidget(
                        id, provider.safeBuild(context, id, manager)
                    )
                } catch (e: Exception) {
                    // ويدجت واحدة بايظة ما توقفش الباقي
                }
            }
        }
        scheduleNextRefresh(context)
    }

    private fun refreshPending(context: Context, request: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context, request,
            Intent(context, ThalabWidgetRefreshReceiver::class.java)
                .setAction(ACTION_REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    /** منبّه دقيق عند الصلاة القادمة + نبضة دقيقة غير دقيقة. */
    fun scheduleNextRefresh(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return
        val manager = AppWidgetManager.getInstance(context)
        val anyWidget = providers.any {
            manager.getAppWidgetIds(ComponentName(context, it)).isNotEmpty()
        }
        if (!anyWidget) {
            try {
                am.cancel(refreshPending(context, REQ_MINUTE))
                am.cancel(refreshPending(context, REQ_REFRESH))
            } catch (_: Exception) {
            }
            return
        }
        // نبضة الدقيقة: أقرب بداية دقيقة قادمة، غير دقيقة وغير
        // موقظة من النوم العميق (الشاشة الرئيسية ظاهرة أصلًا).
        try {
            val cal = Calendar.getInstance().apply {
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.MINUTE, 1)
            }
            am.setAndAllowWhileIdle(
                AlarmManager.RTC, cal.timeInMillis,
                refreshPending(context, REQ_MINUTE)
            )
        } catch (e: Exception) {
            // نبضة فائتة تلحقها التالية أو فتح التطبيق
        }
        val next = ThalabWidgetStore.nextSlot(context) ?: return
        val at = next.atMs + 2000L
        if (at <= System.currentTimeMillis()) return
        val pi = refreshPending(context, REQ_REFRESH)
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
