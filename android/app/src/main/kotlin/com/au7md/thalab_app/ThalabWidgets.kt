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
// ويدجت الثعلب الأربع فقط «الكحلي العملي» رقم ١ كما اعتمدها أحمد:
// الصلاة ٤×٢ (في ThalabPrayerCombinedWidget)، الصوتيات ٤×١،
// الاختصارات ٢×٢ (المصحف/الأذكار/المعرض/المزيد افتراضيًا)،
// وعدّاد رمضان ٢×٢. لا سبحة ولا «يومي» نهائيًا؛ النسخ القديمة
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

    fun dayDiffFromSnapshot(context: Context): Int {
        val day = snapshot(context)?.optString("day") ?: return 0
        val parts = day.split("-")
        if (parts.size != 3) return 0
        val y = parts[0].toIntOrNull() ?: return 0
        val m = parts[1].toIntOrNull() ?: return 0
        val d = parts[2].toIntOrNull() ?: return 0
        val then = Calendar.getInstance().apply {
            set(y, m - 1, d, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val now = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return ((now.timeInMillis - then.timeInMillis) / 86400000L).toInt()
    }

    fun openAppText(context: Context): String = ThalabLocale.pick(
        context, "افتح الثعلب لتحديث البيانات", "Open Thalab to refresh"
    )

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

    /** تاريخ ميلادي قصير «١٨ فبراير» لتوقّع رمضان. */
    fun shortDate(context: Context, cal: Calendar): String {
        val monthsAr =
            java.text.DateFormatSymbols(java.util.Locale("ar")).months
        val monthsEn =
            java.text.DateFormatSymbols(java.util.Locale.ENGLISH).months
        val day = cal.get(Calendar.DAY_OF_MONTH)
        val month = cal.get(Calendar.MONTH)
        return ThalabLocale.pick(
            context,
            "${digits(context, day)} ${monthsAr[month]}",
            "$day ${monthsEn[month]}"
        )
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
            "ramadan" -> Shortcut(
                ThalabLocale.pick(context, "رمضان", "Ramadan"),
                "ramadan",
                R.drawable.widget_navy_ic_lantern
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
// عدّاد رمضان ٢×٢: فانوس وعدد كبير و«يومًا لرمضان» ودعاء هادئ
// كما في التصور، وفي الشهر يومه والإفطار/السحور من المواقيت.
// -----------------------------------------------------------------------------
class ThalabRamadanWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews = ThalabWidgetTheme.responsive(
        context, manager, appWidgetId
    ) { variant -> bind(context, variant) }

    private fun bind(
        context: Context,
        variant: ThalabWidgetTheme.Variant
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            W.layout(
                variant,
                R.layout.widget_ramadan_wide,
                R.layout.widget_ramadan_square,
                R.layout.widget_ramadan_strip
            )
        )
        val custom = ThalabWidgetTheme.custom(context)
        ThalabWidgetTheme.applyRoot(views, custom)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "ramadan")
        )
        ThalabWidgetTheme.tint(views, R.id.w_icon, custom.accentColor)
        val wide = variant == ThalabWidgetTheme.Variant.WIDE
        val strip = variant == ThalabWidgetTheme.Variant.STRIP
        if (wide) {
            views.setInt(
                R.id.w_icon_bg, "setBackgroundResource",
                ThalabWidgetTheme.circleResource(custom)
            )
            ThalabWidgetTheme.visible(views, R.id.w_fox, custom.showFox)
            ThalabWidgetTheme.applyProgress(
                views, R.id.w_progress, custom
            )
        }
        val bigSp = if (strip) 32f else 46f
        val bodySp = if (strip) 14f else 16f
        fun styleTexts() {
            ThalabWidgetTheme.text(
                views, R.id.w_big, custom.ink, bigSp, custom
            )
            ThalabWidgetTheme.text(
                views, R.id.w_body, custom.ink, bodySp, custom
            )
            ThalabWidgetTheme.text(
                views, R.id.w_sub, custom.muted, 12f, custom
            )
            if (wide) {
                ThalabWidgetTheme.text(
                    views, R.id.w_sub2, custom.muted, 12f, custom
                )
            }
        }
        val dua = ThalabLocale.pick(
            context,
            "اللهم بلّغنا رمضان",
            "O Allah, let us reach Ramadan"
        )
        val ramadan = W.section(context, "ramadan")
        if (ramadan == null) {
            views.setTextViewText(R.id.w_big, "—")
            views.setTextViewText(R.id.w_body, W.openAppText(context))
            views.setTextViewText(R.id.w_sub, dua)
            ThalabWidgetTheme.visible(
                views, R.id.w_sub, custom.showRamadanDua
            )
            if (wide) {
                views.setTextViewText(R.id.w_sub2, "")
                views.setProgressBar(R.id.w_progress, 1000, 0, false)
            }
            styleTexts()
            return views
        }
        val diff = W.dayDiffFromSnapshot(context)
        var inRamadan = ramadan.optBoolean("inRamadan")
        var hijriDay = ramadan.optInt("hijriDay") + diff
        var daysUntil = ramadan.optInt("daysUntil") - diff
        if (!inRamadan && daysUntil <= 0) {
            inRamadan = true
            hijriDay = 1 - daysUntil
        }
        if (inRamadan && hijriDay > 30) {
            inRamadan = false
            daysUntil = 0
        }
        if (!inRamadan) {
            val days = daysUntil.coerceAtLeast(0)
            val expected = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, days)
            }
            val elapsed = (354 - days).coerceIn(0, 354)
            views.setTextViewText(R.id.w_big, W.digits(context, days))
            views.setTextViewText(
                R.id.w_body,
                ThalabLocale.pick(
                    context, "يومًا لرمضان", "days to Ramadan"
                )
            )
            when {
                wide -> {
                    views.setTextViewText(
                        R.id.w_sub,
                        ThalabLocale.pick(
                            context,
                            "المتوقع: ${W.shortDate(context, expected)}",
                            "Expected: ${W.shortDate(context, expected)}"
                        )
                    )
                    views.setTextViewText(
                        R.id.w_sub2,
                        if (custom.showRamadanDua) dua
                        else ThalabLocale.pick(
                            context,
                            "مضى ${W.digits(context, elapsed)} يومًا من العام الهجري",
                            "$elapsed days of the Hijri year have passed"
                        )
                    )
                    views.setProgressBar(
                        R.id.w_progress, 1000, elapsed * 1000 / 354, false
                    )
                }
                strip -> views.setTextViewText(
                    R.id.w_sub,
                    ThalabLocale.pick(
                        context,
                        "المتوقع ${W.shortDate(context, expected)}",
                        "Expected ${W.shortDate(context, expected)}"
                    )
                )
                else -> {
                    views.setTextViewText(R.id.w_sub, dua)
                    ThalabWidgetTheme.visible(
                        views, R.id.w_sub, custom.showRamadanDua
                    )
                }
            }
            styleTexts()
            return views
        }
        val slots = ThalabWidgetStore.slots(context)
        val now = System.currentTimeMillis()
        val maghrib = slots.firstOrNull { it.key == "maghrib" && it.atMs > now }
        val fajr = slots.firstOrNull { it.key == "fajr" && it.atMs > now }
        val nextIsIftar = maghrib != null &&
            (fajr == null || maghrib.atMs < fajr.atMs)
        val target = if (nextIsIftar) maghrib else fajr
        val detail = if (target != null) {
            val label = if (nextIsIftar) {
                ThalabLocale.pick(context, "الإفطار", "Iftar")
            } else {
                ThalabLocale.pick(context, "السحور", "Suhoor")
            }
            val mins = ((target.atMs - now) / 60000L).coerceAtLeast(0)
            ThalabLocale.pick(
                context,
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)} · " +
                    "بعد ${W.digits(context, mins / 60)} س " +
                    "${W.digits(context, mins % 60)} د",
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)} · " +
                    "in ${mins / 60} h ${mins % 60} m"
            )
        } else {
            W.openAppText(context)
        }
        views.setTextViewText(R.id.w_big, W.digits(context, hijriDay))
        views.setTextViewText(
            R.id.w_body,
            ThalabLocale.pick(context, "من رمضان", "of Ramadan")
        )
        when {
            wide -> {
                views.setTextViewText(R.id.w_sub, detail)
                views.setTextViewText(
                    R.id.w_sub2,
                    ThalabLocale.pick(
                        context,
                        "تقبل الله صيامك وقيامك",
                        "May Allah accept your fast"
                    )
                )
                ThalabWidgetTheme.visible(
                    views, R.id.w_sub2, custom.showRamadanDua
                )
                views.setProgressBar(
                    R.id.w_progress, 1000,
                    hijriDay.coerceIn(0, 30) * 1000 / 30, false
                )
            }
            strip -> views.setTextViewText(R.id.w_sub, detail)
            else -> {
                views.setTextViewText(R.id.w_sub, detail)
                ThalabWidgetTheme.visible(views, R.id.w_sub, true)
            }
        }
        styleTexts()
        return views
    }
}

// -----------------------------------------------------------------------------
// الصوتيات ٤×١: غلاف 52dp واسم المقطع والفنان وشريط تقدم رفيع
// وسابق/تشغيل/تالي كما في التصور. السابق والتالي إرجاع وتقديم
// ١٠ ثوانٍ بصدق في الوصف، والتشغيل من الشاشة الرئيسية.
// -----------------------------------------------------------------------------
class ThalabMusicWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews = ThalabWidgetTheme.responsive(
        context, manager, appWidgetId
    ) { variant -> bind(context, variant) }

    private fun bind(
        context: Context,
        variant: ThalabWidgetTheme.Variant
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName,
            W.layout(
                variant,
                R.layout.widget_music_wide,
                R.layout.widget_music_square,
                R.layout.widget_music_strip
            )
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
        ThalabWidgetTheme.tint(views, R.id.w_prev_icon, custom.ink)
        ThalabWidgetTheme.tint(views, R.id.w_next_icon, custom.ink)
        views.setContentDescription(
            R.id.w_prev,
            ThalabLocale.pick(
                context, "إرجاع ١٠ ثوانٍ", "Back 10 seconds"
            )
        )
        views.setContentDescription(
            R.id.w_next,
            ThalabLocale.pick(
                context, "تقديم ١٠ ثوانٍ", "Forward 10 seconds"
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
            R.id.w_prev, ThalabWidgetUpdater.action(context, "music_rw")
        )
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.action(context, "music_toggle")
        )
        views.setOnClickPendingIntent(
            R.id.w_next, ThalabWidgetUpdater.action(context, "music_ff")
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
            "music_ff" -> musicAction(
                context, "THALAB_MEDIA_FAST_FORWARD", "music:ff"
            )
            "music_rw" -> musicAction(
                context, "THALAB_MEDIA_REWIND", "music:rw"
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
