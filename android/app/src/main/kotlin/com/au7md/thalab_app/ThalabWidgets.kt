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
// ويدجت الثعلب الثلاث فقط «الكحلي العملي» رقم ١ كما اعتمدها أحمد:
// الصلاة ٤×٢ (في ThalabPrayerCombinedWidget)، الصوتيات ٤×٢ متكاملة،
// الاختصارات ٢×٢ (المصحف/الأذكار/المعرض/المزيد افتراضيًا) في المنتقي.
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

    private data class Shortcut(
        val label: String,
        val payload: String,
        val icon: Int
    )

    private fun shortcut(context: Context, key: String): Shortcut =
        when (key) {
            "adhkar" -> Shortcut(
                ThalabLocale.pick(context, "الأذكار", "Adhkar"),
                "adhkar:${W.adhkarKeyNow()}",
                R.drawable.widget_navy_ic_leaf
            )
            "gallery" -> Shortcut(
                ThalabLocale.pick(context, "المعرض", "Gallery"),
                "gallery",
                R.drawable.widget_navy_ic_gallery
            )
            "more" -> Shortcut(
                ThalabLocale.pick(context, "المزيد", "More"),
                "more",
                R.drawable.widget_navy_ic_more
            )
            "qibla" -> Shortcut(
                ThalabLocale.pick(context, "القبلة", "Qibla"),
                "qibla",
                R.drawable.widget_navy_ic_qibla
            )
            "calendar" -> Shortcut(
                ThalabLocale.pick(context, "التقويم", "Calendar"),
                "calendar",
                R.drawable.widget_navy_ic_calendar
            )
            "qr" -> Shortcut(
                "QR",
                "qr",
                R.drawable.widget_navy_ic_qr
            )
            "music" -> Shortcut(
                ThalabLocale.pick(context, "الصوتيات", "Audio"),
                "music",
                R.drawable.widget_navy_ic_music
            )
            else -> Shortcut(
                ThalabLocale.pick(context, "المصحف", "Mushaf"),
                "mushaf",
                R.drawable.widget_navy_ic_book
            )
        }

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
            ThalabWidgetTheme.tint(views, iconIds[i], custom.ink)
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
// الصوتيات ٤×٢ افتراضيًا متكاملة: غلاف واسم المقطع والفنان
// وشريط تقدم ووقتان وسابق/تشغيل/تالي بلا فرد يدوي ولا فراغ؛
// التصغير لصف واحد يرسم الشريط بنفس الأزرار. السابق والتالي
// ينقلان مقطعًا فعليًا عبر جلسة الوسائط لا تقديم/إرجاع وقت.
// الاتجاه بلغة التطبيق لا النظام: العربية _rtl (السابق يمينًا
// والتالي يسارًا بأيقونتيهما العربيتين) والإنجليزية LTR.
// -----------------------------------------------------------------------------
class ThalabMusicWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews = ThalabWidgetTheme.responsive(
        context, manager, appWidgetId, wideMinHeight = 165
    ) { variant -> bind(context, variant) }

    private fun bind(
        context: Context,
        variant: ThalabWidgetTheme.Variant
    ): RemoteViews {
        val rtl = !ThalabLocale.isEnglish(context)
        val views = RemoteViews(
            context.packageName,
            if (rtl) {
                W.layout(
                    variant,
                    R.layout.widget_music_wide_rtl,
                    R.layout.widget_music_square_rtl,
                    R.layout.widget_music_strip_rtl
                )
            } else {
                W.layout(
                    variant,
                    R.layout.widget_music_wide,
                    R.layout.widget_music_square,
                    R.layout.widget_music_strip
                )
            }
        )
        val custom = ThalabWidgetTheme.custom(context)
        ThalabWidgetTheme.applyRoot(views, custom)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "music")
        )
        val music = W.section(context, "music")
        val playing = music?.optBoolean("playing") ?: false
        val title = music?.optString("title") ?: ""
        val subtitle = music?.optString("subtitle") ?: ""
        val durationMs = firstLong(music, "durationMs", "duration", "durMs")
        var positionMs = firstLong(music, "positionMs", "position", "posMs")
        val updatedAt = music?.optLong("updatedAt", 0L) ?: 0L
        if (playing && updatedAt > 0L && durationMs > 0L) {
            positionMs = (positionMs +
                (System.currentTimeMillis() - updatedAt).coerceAtLeast(0L))
                .coerceIn(0L, durationMs)
        }
        views.setInt(
            R.id.w_cover, "setBackgroundResource",
            ThalabWidgetTheme.coverResource(custom)
        )
        ThalabWidgetTheme.tint(views, R.id.w_cover_icon, custom.ink)
        views.setTextViewText(
            R.id.w_body,
            title.ifEmpty {
                ThalabLocale.pick(context, "لا مقطع بعد", "No track yet")
            }
        )
        views.setTextViewText(
            R.id.w_sub,
            subtitle.ifEmpty {
                ThalabLocale.pick(
                    context,
                    if (playing) "يُشغَّل الآن" else "افتح الصوتيات",
                    if (playing) "Playing now" else "Open Audio"
                )
            }
        )
        val titleSp = if (variant == ThalabWidgetTheme.Variant.WIDE) {
            18f
        } else {
            16f
        }
        ThalabWidgetTheme.text(
            views, R.id.w_body, custom.ink, titleSp, custom
        )
        ThalabWidgetTheme.text(
            views, R.id.w_sub, custom.muted, 12.5f, custom
        )
        ThalabWidgetTheme.visible(
            views, R.id.w_progress, custom.showAudioProgress
        )
        ThalabWidgetTheme.applyProgress(
            views, R.id.w_progress, custom
        )
        views.setProgressBar(
            R.id.w_progress, 1000,
            if (durationMs > 0) {
                (positionMs.coerceIn(0, durationMs) * 1000 / durationMs).toInt()
            } else {
                0
            },
            false
        )
        if (variant == ThalabWidgetTheme.Variant.WIDE) {
            ThalabWidgetTheme.visible(views, R.id.w_fox, custom.showFox)
            views.setTextViewText(R.id.w_pos, clock(positionMs))
            views.setTextViewText(R.id.w_dur, clock(durationMs))
            ThalabWidgetTheme.text(
                views, R.id.w_pos, custom.muted, 11.5f, custom
            )
            ThalabWidgetTheme.text(
                views, R.id.w_dur, custom.muted, 11.5f, custom
            )
        }
        views.setInt(
            R.id.w_play_bg, "setBackgroundResource",
            ThalabWidgetTheme.playResource(custom)
        )
        views.setImageViewResource(
            R.id.w_play_icon,
            if (playing) R.drawable.widget_navy_ic_pause
            else R.drawable.widget_navy_ic_play
        )
        ThalabWidgetTheme.tint(views, R.id.w_play_icon, custom.onAccent)
        // أيقونتا السابق/التالي باتجاه اللغة نفسه: عربيًا السابق
        // يشير يمينًا والتالي يسارًا، وإنجليزيًا العكس، بلا قلب صورة.
        views.setImageViewResource(
            R.id.w_prev_icon,
            if (rtl) R.drawable.widget_navy_ic_prev
            else R.drawable.widget_navy_ic_prev_ltr
        )
        views.setImageViewResource(
            R.id.w_next_icon,
            if (rtl) R.drawable.widget_navy_ic_next
            else R.drawable.widget_navy_ic_next_ltr
        )
        ThalabWidgetTheme.tint(views, R.id.w_prev_icon, custom.ink)
        ThalabWidgetTheme.tint(views, R.id.w_next_icon, custom.ink)
        views.setContentDescription(
            R.id.w_prev,
            ThalabLocale.pick(
                context, "المقطع السابق", "Previous track"
            )
        )
        views.setContentDescription(
            R.id.w_next,
            ThalabLocale.pick(
                context, "المقطع التالي", "Next track"
            )
        )
        views.setContentDescription(
            R.id.w_action,
            ThalabLocale.pick(
                context,
                if (playing) "إيقاف" else "تشغيل",
                if (playing) "Pause" else "Play"
            )
        )
        views.setOnClickPendingIntent(
            R.id.w_prev, ThalabWidgetUpdater.action(context, "music_prev")
        )
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.action(context, "music_toggle")
        )
        views.setOnClickPendingIntent(
            R.id.w_next, ThalabWidgetUpdater.action(context, "music_next")
        )
        return views
    }

    private fun firstLong(json: JSONObject?, vararg keys: String): Long {
        if (json == null) return 0L
        for (key in keys) {
            val value = json.optLong(key, 0L)
            if (value > 0) return value
        }
        return 0L
    }

    /** «11:24» و«—:—» عند غياب البيانات. */
    private fun clock(ms: Long): String {
        if (ms <= 0) return "—:—"
        val totalSeconds = ms / 1000
        return "%d:%02d".format(totalSeconds / 60, totalSeconds % 60)
    }
}

// -----------------------------------------------------------------------------
// أفعال داخل الويدجت الأربع: تحديث يدوي وتشغيل الصوتيات.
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
     * تشغيل من الويدجت: لو جلسة الوسائط حية يصلها نفس بث أزرار
     * الإشعار؛ ولو التطبيق مقتول يُفتح على الصوتيات وينفذ القصد
     * بعد استرجاع آخر مقطع، بدل بث لا يسمعه أحد.
     */
    private fun musicAction(context: Context, broadcast: String, payload: String) {
        if (ThalabWidgetStore.mediaAlive(context)) {
            context.sendBroadcast(
                Intent(broadcast).setPackage(context.packageName)
            )
        } else {
            val open = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("thalab_payload", payload)
            }
            context.startActivity(open)
        }
    }
}
