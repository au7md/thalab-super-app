package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews

// =============================================================================
// مستقبلات انتقالية (tombstones) للويدجت المحذوفة نهائيًا بعد
// اعتماد الأربع فقط: أي نسخة قديمة ما تزال على الشاشة الرئيسية
// لمستخدم حدّث التطبيق كان مزوّدها قد حُذف، فعرض النظام «An error
// occurred when loading widget». هذه المستقبلات بنفس أسماء
// الأصناف القديمة حرفيًا ترسم أقرب ويدجت باقية من الأربع بدل شاشة
// الخطأ، ومعلومات مزوّدها بفئة keyguard فلا تظهر في منتقي
// الويدجت ولا تزيد الأربع المعتمدة. لا محتوى ولا أفعال خاصة بها.
// =============================================================================

// الصلاة المصغرة ← المجمعة
class ThalabPrayerWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabPrayerNightWidgetReceiver().build(context, appWidgetId, manager)
}

// ذكر وسبحة ← اختصارات (الأذكار فيها)
class ThalabDhikrTasbihWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// قبلة وتقويم ← اختصارات (القبلة فيها)
class ThalabQiblaHijriWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// صدقة جارية ← اختصارات الثعلب
class ThalabSadaqahWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// اختصارات الأقسام ← اختصارات الثعلب
class ThalabSectionShortcutsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// مواقيت نهارية قديمة ← المجمعة
class ThalabPrayerDayWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabPrayerNightWidgetReceiver().build(context, appWidgetId, manager)
}

// أذكار قديمة ← اختصارات
class ThalabAdhkarWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// ورد قديمة ← اختصارات
class ThalabWirdWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// سبحة قديمة ← اختصارات
class ThalabTasbihWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// ذكر ليلي قديمة ← اختصارات
class ThalabDhikrNightWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// قبلة قديمة ← اختصارات
class ThalabQiblaWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// هجرية قديمة ← المجمعة (الهجري فيها)
class ThalabHijriWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabPrayerNightWidgetReceiver().build(context, appWidgetId, manager)
}

// رمضان المحذوفة نهائيًا (والليلية القديمة) ← اختصارات:
// النسخة الموضوعة على الشاشة ترسم الاختصارات بدل خطأ التحميل،
// ولا تظهر في المنتقي لأن مزوّدها keyguard.
class ThalabRamadanWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabRamadanNightWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// آية قديمة ← اختصارات
class ThalabVerseWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// ذكرى محذوفة ← اختصارات
class ThalabMemoryWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// تركيز محذوفة ← اختصارات
class ThalabFocusWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// جيب محذوفة ← اختصارات
class ThalabPocketWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// طلاب محذوفة ← اختصارات
class ThalabStudentsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// نسخ محذوفة ← اختصارات
class ThalabBackupWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}


// رفيقي اليوم (يومي) ← اختصارات الثعلب: حُذفت نهائيًا بأمر
// أحمد، والنسخة القديمة على الشاشة ترسم الاختصارات بدل الخطأ.
class ThalabRafiqiWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// سبحة الحلقة المحذوفة بأمر أحمد ← اختصارات الثعلب: النسخة
// القديمة على الشاشة ترسم الاختصارات بدل خطأ التحميل، ولا
// تظهر في المنتقي لأن مزوّدها keyguard.
class ThalabTasbihRingWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// الصوتيات المحذوفة بأمر أحمد ← اختصارات: النسخة الموضوعة على
// الشاشة ترسم الاختصارات بدل خطأ التحميل، ولا تظهر في المنتقي.
class ThalabMusicWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// بلاطات مفردة محذوفة نهائيًا بأمر أحمد (واحة التركيز وركن
// الطلاب ومنشئ QR وصدقة جارية): النسخ الموضوعة على الشاشة ترسم
// الاختصارات بدل خطأ التحميل، ولا تظهر في المنتقي لأن
// معلومات مزوّدها keyguard (widget_legacy_shortcuts_info).
class ThalabFocusSingleWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabStudentsSingleWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

// بلاطة دفتر الملاحظات المفردة محذوفة نهائيًا بأمر أحمد
// 2026-12-26: النسخ الموضوعة ترسم الاختصارات، ولا تظهر
// في المنتقي (widget_legacy_shortcuts_info).
class ThalabNotesWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabQrWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}

class ThalabSadaqahSingleWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews =
        ThalabShortcutsWidgetReceiver().build(context, appWidgetId, manager)
}
