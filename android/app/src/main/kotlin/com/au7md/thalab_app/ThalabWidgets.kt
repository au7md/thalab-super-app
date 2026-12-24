package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

// =============================================================================
// ويدجت الثعلب «الكحلي العملي» رقم ١ كما اعتمدها أحمد:
// الصلاة ٤×٢ (في ThalabPrayerCombinedWidget)، الاختصارات ٢×٢
// (المصحف/الأذكار/المعرض/المزيد افتراضيًا)، واختصارات مفردة
// بلاطة واحدة من أماكن كثيرة بالتطبيق في المنتقي.
// الصوتيات محذوفة بأمر أحمد؛ نسخها الموضوعة ترسم الاختصارات.
// رمضان محذوفة نهائيًا من المنتقي والتخصيص؛ نسخها الموضوعة ترسم
// الاختصارات عبر tombstone. لا سبحة ولا «يومي»؛ النسخ القديمة
// على الشاشة ترسم الاختصارات عبر tombstone بنفس اسم الصنف.
// كل درجة تحجيم بنفس السطح والخطوط والتباعدات، بلا فراغ ميت
// أو قص، وأهداف اللمس 48dp والدائرة المرئية كما في التصور.
// =============================================================================

private object W {
    fun digits(context: Context, value: Any): String =
        ThalabWidgetStore.digits(context, value)

    fun snapshot(context: Context): JSONObject? =
        ThalabWidgetStore.snapshot(context)

    fun section(context: Context, name: String): JSONObject? =
        snapshot(context)?.optJSONObject(name)

    fun layout(
        variant: ThalabWidgetTheme.Variant,
        wide: Int,
        square: Int,
        strip: Int
    ): Int = when (variant) {
        ThalabWidgetTheme.Variant.WIDE -> wide
        ThalabWidgetTheme.Variant.SQUARE -> square
        ThalabWidgetTheme.Variant.STRIP -> strip
    }

    /** قسم الأذكار المرتبط بالوقت، لوجهة اختصار الأذكار فقط. */
    fun adhkarKeyNow(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when {
            hour in 4..6 -> "istiqaz"
            hour in 7..14 -> "sabah"
            hour in 15..19 -> "masaa"
            else -> "nawm"
        }
    }

}

// -----------------------------------------------------------------------------
// اختصارات الثعلب ٢×٢: أربع دوائر كاملة 48dp بلا عنوان يزحم
// الشبكة، الافتراضي المصحف/الأذكار/المعرض/المزيد، وقاعدة
// التخصيص تختار أربعة من قائمة عملية مغلقة بلا سبحة.
// -----------------------------------------------------------------------------
class ThalabShortcutsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews = ThalabWidgetTheme.responsive(
        context, manager, appWidgetId
    ) { variant -> bind(context, variant) }

    private fun shortcut(context: Context, key: String): ThalabShortcut =
        ThalabShortcutCatalog.of(context, key)

    private fun bind(
        context: Context,
        variant: ThalabWidgetTheme.Variant
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            W.layout(
                variant,
                R.layout.widget_shortcuts_wide,
                R.layout.widget_shortcuts_square,
                R.layout.widget_shortcuts_strip
            )
        )
        val custom = ThalabWidgetTheme.custom(context)
        ThalabWidgetTheme.applyRoot(views, custom)
        val rootIds = intArrayOf(R.id.w_s1, R.id.w_s2, R.id.w_s3, R.id.w_s4)
        val circleIds = intArrayOf(
            R.id.w_s1_circle, R.id.w_s2_circle,
            R.id.w_s3_circle, R.id.w_s4_circle
        )
        val iconIds = intArrayOf(
            R.id.w_s1_icon, R.id.w_s2_icon, R.id.w_s3_icon, R.id.w_s4_icon
        )
        val labelIds = intArrayOf(
            R.id.w_s1_label, R.id.w_s2_label, R.id.w_s3_label, R.id.w_s4_label
        )
        val labelSp = when (variant) {
            ThalabWidgetTheme.Variant.WIDE -> 12.5f
            ThalabWidgetTheme.Variant.SQUARE -> 12f
            ThalabWidgetTheme.Variant.STRIP -> 11.5f
        }
        for (i in rootIds.indices) {
            val item = shortcut(context, custom.shortcuts[i])
            views.setInt(
                circleIds[i], "setBackgroundResource",
                ThalabWidgetTheme.circleResource(custom)
            )
            views.setImageViewResource(iconIds[i], item.icon)
            ThalabWidgetTheme.tint(views, iconIds[i], custom.accentColor)
            views.setTextViewText(labelIds[i], item.label)
            ThalabWidgetTheme.text(
                views, labelIds[i], custom.ink, labelSp, custom
            )
            ThalabWidgetTheme.visible(
                views, labelIds[i], custom.showShortcutLabels
            )
            views.setContentDescription(rootIds[i], item.label)
            views.setOnClickPendingIntent(
                rootIds[i],
                ThalabWidgetUpdater.openApp(context, item.payload)
            )
        }
        return views
    }
}


// -----------------------------------------------------------------------------
// كتالوج وجهات الاختصارات الواحد: تخدمه ويدجت الاختصارات ٢×٢
// والاختصارات المفردة وقاعدة التخصيص، فلا وجهة في مكان وغائبة
// في آخر. لا سبحة ولا رمضان ولا رفيقي اليوم.
// -----------------------------------------------------------------------------
data class ThalabShortcut(val label: String, val payload: String, val icon: Int)

object ThalabShortcutCatalog {
    fun of(context: Context, key: String): ThalabShortcut = when (key) {
        "adhkar" -> ThalabShortcut(
            ThalabLocale.pick(context, "الأذكار", "Adhkar"),
            "adhkar:${W.adhkarKeyNow()}", R.drawable.widget_navy_ic_leaf
        )
        "recitations" -> ThalabShortcut(
            ThalabLocale.pick(context, "التلاوات", "Recitations"),
            "recitations", R.drawable.widget_navy_ic_headphones
        )
        "gallery" -> ThalabShortcut(
            ThalabLocale.pick(context, "المعرض", "Gallery"),
            "gallery", R.drawable.widget_navy_ic_gallery
        )
        "more" -> ThalabShortcut(
            ThalabLocale.pick(context, "المزيد", "More"),
            "more", R.drawable.widget_navy_ic_more
        )
        "qibla" -> ThalabShortcut(
            ThalabLocale.pick(context, "القبلة", "Qibla"),
            "qibla", R.drawable.widget_navy_ic_qibla
        )
        "calendar" -> ThalabShortcut(
            ThalabLocale.pick(context, "التقويم", "Calendar"),
            "calendar", R.drawable.widget_navy_ic_calendar
        )
        "sadaqah" -> ThalabShortcut(
            ThalabLocale.pick(context, "صدقة جارية", "Sadaqah"),
            "sadaqah", R.drawable.widget_navy_ic_sadaqah
        )
        "alarm" -> ThalabShortcut(
            ThalabLocale.pick(context, "المنبّه", "Alarm"),
            "alarm", R.drawable.widget_navy_ic_alarm
        )
        "focus" -> ThalabShortcut(
            ThalabLocale.pick(context, "واحة التركيز", "Focus"),
            "focus", R.drawable.widget_navy_ic_focus
        )
        "notes" -> ThalabShortcut(
            ThalabLocale.pick(context, "ملاحظات سريعة", "Quick notes"),
            "notes", R.drawable.widget_navy_ic_notes
        )
        "students" -> ThalabShortcut(
            ThalabLocale.pick(context, "ركن الطلاب", "Students"),
            "students", R.drawable.widget_navy_ic_students
        )
        "qr" -> ThalabShortcut("QR", "qr", R.drawable.widget_navy_ic_qr)
        "music" -> ThalabShortcut(
            ThalabLocale.pick(context, "الصوتيات", "Audio"),
            "music", R.drawable.widget_navy_ic_music
        )
        else -> ThalabShortcut(
            ThalabLocale.pick(context, "القرآن", "Quran"),
            "mushaf", R.drawable.widget_navy_ic_book
        )
    }
}

// -----------------------------------------------------------------------------
// اختصارات مفردة بأمر أحمد: بلاطة واحدة زي «القرآن» من أماكن
// كثيرة بالتطبيق، بنفس سطح التخصيص ولمسته وحوافه وخطه.
// -----------------------------------------------------------------------------
abstract class ThalabSingleWidgetReceiver(
    private val key: String
) : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_single)
        val custom = ThalabWidgetTheme.custom(context)
        val item = ThalabShortcutCatalog.of(context, key)
        ThalabWidgetTheme.applyRoot(views, custom)
        views.setInt(
            R.id.w_single_circle, "setBackgroundResource",
            ThalabWidgetTheme.circleResource(custom)
        )
        views.setImageViewResource(R.id.w_single_icon, item.icon)
        ThalabWidgetTheme.tint(views, R.id.w_single_icon, custom.accentColor)
        views.setTextViewText(R.id.w_single_label, item.label)
        ThalabWidgetTheme.text(
            views, R.id.w_single_label, custom.ink, 13f, custom
        )
        views.setContentDescription(R.id.w_root, item.label)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, item.payload)
        )
        return views
    }
}

class ThalabQuranWidgetReceiver : ThalabSingleWidgetReceiver("mushaf")
class ThalabAdhkarSingleWidgetReceiver : ThalabSingleWidgetReceiver("adhkar")
class ThalabRecitationsWidgetReceiver : ThalabSingleWidgetReceiver("recitations")
class ThalabQiblaSingleWidgetReceiver : ThalabSingleWidgetReceiver("qibla")
class ThalabCalendarWidgetReceiver : ThalabSingleWidgetReceiver("calendar")
class ThalabGalleryWidgetReceiver : ThalabSingleWidgetReceiver("gallery")
class ThalabSadaqahSingleWidgetReceiver : ThalabSingleWidgetReceiver("sadaqah")
class ThalabAlarmWidgetReceiver : ThalabSingleWidgetReceiver("alarm")
class ThalabFocusSingleWidgetReceiver : ThalabSingleWidgetReceiver("focus")
class ThalabNotesWidgetReceiver : ThalabSingleWidgetReceiver("notes")
class ThalabStudentsSingleWidgetReceiver : ThalabSingleWidgetReceiver("students")
class ThalabQrWidgetReceiver : ThalabSingleWidgetReceiver("qr")

// -----------------------------------------------------------------------------
// أفعال داخل الويدجت: تحديث يدوي، وأفعال صوتيات قديمة في الطريق.
// -----------------------------------------------------------------------------
class ThalabWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("widget_action") ?: return
        when (name) {
            "widget_refresh" -> Unit
            "music_toggle" -> musicAction(
                context, "THALAB_MEDIA_PLAY_PAUSE", "music:play"
            )
            // السابق/التالي مقطع فعلي عبر نفس بث جلسة الوسائط
            // (ACTION_SKIP_TO_NEXT/PREVIOUS في MainActivity) لا
            // تقديم/إرجاع وقت. الاسمان القديمان ff/rw من نسخ
            // موضوعة قبل التحديث يصلان لنفس الفعل الجديد.
            "music_next", "music_ff" -> musicAction(
                context, "THALAB_MEDIA_NEXT", "music:next"
            )
            "music_prev", "music_rw" -> musicAction(
                context, "THALAB_MEDIA_PREV", "music:prev"
            )
            else -> return
        }
        ThalabWidgetUpdater.updateAll(context)
    }

    /**
     * أفعال صوتيات قديمة في الطريق من نسخ موضوعة قبل حذف
     * الويدجت: تفتح التطبيق على الصوتيات وتنفذ القصد هناك.
     */
    private fun musicAction(context: Context, broadcast: String, payload: String) {
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("thalab_payload", payload)
        }
        context.startActivity(open)
    }
}
