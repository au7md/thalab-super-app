package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews

// =============================================================================
// مستقبلات انتقالية للويدجت المحذوفة في إعادة التعيين (21 ← 10):
// أي نسخة قديمة ما تزال على الشاشة الرئيسية لمستخدم حدّث التطبيق
// كان مزوّدها قد حُذف، فعرض النظام «An error occurred when loading
// widget». هذه المستقبلات بنفس أسماء الأصناف القديمة حرفيًا ترسم
// أقرب ويدجت باقية بدل شاشة الخطأ، ومعلومات مزوّدها بفئة keyguard
// فلا تظهر في منتقي الويدجت ولا تزيد العشر المعتمدة.
// =============================================================================

class ThalabPrayerDayWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabPrayerNightWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabAdhkarWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabDhikrTasbihWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabWirdWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabDhikrTasbihWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabTasbihWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabDhikrTasbihWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabDhikrNightWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabDhikrTasbihWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabQiblaWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabQiblaHijriWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabHijriWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabQiblaHijriWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabRamadanNightWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabRamadanWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabVerseWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabSectionShortcutsWidgetReceiver()
            .build(context, appWidgetId, manager)
}

class ThalabMemoryWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabFocusWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabPocketWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabStudentsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabBackupWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}
