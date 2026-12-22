package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

// =============================================================================
// ويدجت الثعلب الست فقط كما في محاكاة widgets-adhan-v2.html:
// الصلاة (في ThalabPrayerCombinedWidget)، اختصارات الثعلب
// (المصحف/الأذكار/القبلة/السبحة دوائر كاملة)، عدّاد رمضان،
// الصوتيات، رفيقي اليوم، والسبحة. كل ويدجت واسع ومربع وشريط
// بنظام موحّد هادئ ولمسة لونية واحدة وثعلب شفاف، بلا نجوم ولا
// هلال، وبلا فراغ ميت أو قص: الأقسام بوزن تمتص أي ارتفاع،
// وأهداف اللمس 48dp فأكثر (الدائرة المرئية أصغر أحيانًا لكن
// خليتها كاملة اللمس). بياناتها لقطة حقيقية يدفعها التطبيق
// (WidgetSnapshotService) ومواقيت الصلاة المحفوظة. لا صور معرض
// ولا محتوى جيب في أي ويدجت.
// =============================================================================

private object W {
    fun digits(context: Context, value: Any): String =
        ThalabWidgetStore.digits(context, value)

    fun snapshot(context: Context): JSONObject? =
        ThalabWidgetStore.snapshot(context)

    fun section(context: Context, name: String): JSONObject? =
        snapshot(context)?.optJSONObject(name)

    /** اللقطة من يوم سابق: محتوى اليوم يُعاد ضبطه أو يُخفى بصدق. */
    fun stale(context: Context): Boolean {
        val day = snapshot(context)?.optString("day") ?: return true
        return day.isNotEmpty() && day != ThalabWidgetStore.dayKey(0)
    }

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

    fun openAppText(context: Context): String =
        ThalabLocale.pick(context, "افتح الثعلب لتحديث البيانات", "Open Thalab to refresh")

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
// اختصارات الثعلب: المصحف/الأذكار/القبلة/السبحة دوائر كاملة
// متساوية (aspect-ratio 1)، الأيقونة بالمنتصف تمامًا والاسم
// تحت الدائرة: واسع 58dp، مربع 44dp شبكة ٢×٢، شريط 46dp.
// خلية كل اختصار بوزنها هدف لمس كامل لا يقل عن 48dp.
// -----------------------------------------------------------------------------
class ThalabShortcutsWidgetReceiver : ThalabWidgetBase() {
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
                R.layout.widget_shortcuts_wide,
                R.layout.widget_shortcuts_square,
                R.layout.widget_shortcuts_strip
            )
        )
        // الأيقونات وألوانها والعناوين في التخطيط كما في
        // المحاكاة؛ هنا الوجهات والعناوين المترجمة فقط.
        val all = listOf(
            Triple(R.id.w_s1, R.id.w_s1_label,
                ThalabLocale.pick(context, "رفيق", "Rafiq") to "rafiqi"),
            Triple(R.id.w_s2, R.id.w_s2_label,
                ThalabLocale.pick(context, "المعرض", "Gallery") to "gallery"),
            Triple(R.id.w_s3, R.id.w_s3_label,
                ThalabLocale.pick(context, "الصوتيات", "Audio") to "music"),
            Triple(R.id.w_s4, R.id.w_s4_label,
                ThalabLocale.pick(context, "المزيد", "More") to "more"),
            Triple(R.id.w_s5, R.id.w_s5_label,
                ThalabLocale.pick(context, "المصحف", "Mushaf") to "mushaf"),
            Triple(R.id.w_s6, R.id.w_s6_label,
                ThalabLocale.pick(context, "الأذكار", "Adhkar") to
                    "adhkar:${W.adhkarKeyNow()}"),
            Triple(R.id.w_s7, R.id.w_s7_label,
                ThalabLocale.pick(context, "ملاحظات", "Notes") to "notes"),
            Triple(R.id.w_s8, R.id.w_s8_label, "QR" to "qr")
        )
        val items = if (variant == ThalabWidgetTheme.Variant.WIDE) {
            all
        } else {
            all.take(4)
        }
        when (variant) {
            ThalabWidgetTheme.Variant.WIDE -> {
                views.setTextViewText(
                    R.id.w_title,
                    ThalabLocale.pick(
                        context, "اختصارات الثعلب", "Thalab shortcuts"
                    )
                )
                views.setTextViewText(
                    R.id.w_sub,
                    ThalabLocale.pick(
                        context,
                        "كل أقسام التطبيق",
                        "Every section of the app"
                    )
                )
            }
            ThalabWidgetTheme.Variant.SQUARE -> views.setTextViewText(
                R.id.w_title,
                ThalabLocale.pick(context, "اختصارات", "Shortcuts")
            )
            ThalabWidgetTheme.Variant.STRIP -> Unit
        }
        for ((rootId, labelId, labelPayload) in items) {
            views.setTextViewText(labelId, labelPayload.first)
            views.setContentDescription(rootId, labelPayload.first)
            views.setOnClickPendingIntent(
                rootId,
                ThalabWidgetUpdater.openApp(context, labelPayload.second)
            )
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// عدّاد رمضان: قبل الشهر «٤٢ يومًا على رمضان» وتوقّع أوله وحبة
// «استعد» وشريط تقدّم العام الهجري، وفيه يوم الشهر والإفطار/
// السحور من المواقيت. أيقونة فانوس، بلا هلال.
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
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "ramadan")
        )
        val wide = variant == ThalabWidgetTheme.Variant.WIDE
        val strip = variant == ThalabWidgetTheme.Variant.STRIP
        if (!strip) {
            views.setTextViewText(
                R.id.w_title,
                ThalabLocale.pick(
                    context,
                    if (wide) "عدّاد رمضان" else "رمضان",
                    if (wide) "Ramadan countdown" else "Ramadan"
                )
            )
        }
        val ramadan = W.section(context, "ramadan")
        if (ramadan == null) {
            views.setTextViewText(R.id.w_big, "—")
            views.setTextViewText(R.id.w_body, W.openAppText(context))
            if (wide) {
                views.setTextViewText(R.id.w_sub, "")
                views.setTextViewText(R.id.w_sub2, "")
                views.setProgressBar(R.id.w_progress, 1000, 0, false)
            }
            if (variant == ThalabWidgetTheme.Variant.SQUARE) {
                views.setProgressBar(R.id.w_progress, 1000, 0, false)
            }
            if (strip) views.setTextViewText(R.id.w_sub, "")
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
                    context,
                    when (variant) {
                        ThalabWidgetTheme.Variant.SQUARE ->
                            "يومًا ويهلّ الشهر"
                        else -> "يومًا على رمضان"
                    },
                    "days until Ramadan"
                )
            )
            if (wide) {
                views.setTextViewText(
                    R.id.w_action,
                    ThalabLocale.pick(context, "استعد", "Get ready")
                )
                views.setTextViewText(
                    R.id.w_sub,
                    ThalabLocale.pick(
                        context,
                        "المتوقع: ${W.shortDate(context, expected)}",
                        "Expected: ${W.shortDate(context, expected)}"
                    )
                )
                views.setProgressBar(
                    R.id.w_progress, 1000, elapsed * 1000 / 354, false
                )
                views.setTextViewText(
                    R.id.w_sub2,
                    ThalabLocale.pick(
                        context,
                        "مضى ${W.digits(context, elapsed)} يومًا من العام الهجري",
                        "$elapsed days of the Hijri year have passed"
                    )
                )
            }
            if (variant == ThalabWidgetTheme.Variant.SQUARE) {
                views.setProgressBar(
                    R.id.w_progress, 1000, elapsed * 1000 / 354, false
                )
            }
            if (strip) {
                views.setTextViewText(
                    R.id.w_sub,
                    ThalabLocale.pick(
                        context,
                        "المتوقع ${W.shortDate(context, expected)}",
                        "Expected ${W.shortDate(context, expected)}"
                    )
                )
            }
            return views
        }
        // داخل الشهر: الإفطار مغرب اليوم، والسحور فجر الغد، من
        // مواقيت الصلاة المحفوظة نفسها.
        val slots = ThalabWidgetStore.slots(context)
        val now = System.currentTimeMillis()
        val maghrib = slots.firstOrNull { it.key == "maghrib" && it.atMs > now }
        val fajr = slots.firstOrNull { it.key == "fajr" && it.atMs > now }
        val nextIsIftar = maghrib != null &&
            (fajr == null || maghrib.atMs < fajr.atMs)
        val target = if (nextIsIftar) maghrib else fajr
        val body = if (target != null) {
            val label = if (nextIsIftar) {
                ThalabLocale.pick(context, "الإفطار", "Iftar")
            } else {
                ThalabLocale.pick(context, "السحور", "Suhoor")
            }
            val mins = ((target.atMs - now) / 60000L).coerceAtLeast(0)
            ThalabLocale.pick(
                context,
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)} · " +
                    "بعد ${W.digits(context, mins / 60)} س ${W.digits(context, mins % 60)} د",
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)} · " +
                    "in ${mins / 60} h ${mins % 60} m"
            )
        } else {
            W.openAppText(context)
        }
        views.setTextViewText(R.id.w_big, W.digits(context, hijriDay))
        if (!strip) {
            views.setTextViewText(
                R.id.w_title,
                ThalabLocale.pick(context, "رمضان", "Ramadan")
            )
        }
        views.setTextViewText(
            R.id.w_body,
            when (variant) {
                ThalabWidgetTheme.Variant.SQUARE -> ThalabLocale.pick(
                    context, "من رمضان، تقبل الله", "of Ramadan"
                )
                ThalabWidgetTheme.Variant.STRIP -> ThalabLocale.pick(
                    context,
                    "رمضان · اليوم ${W.digits(context, hijriDay)}",
                    "Ramadan · day $hijriDay"
                )
                else -> body
            }
        )
        if (wide) {
            views.setTextViewText(
                R.id.w_action,
                ThalabLocale.pick(context, "ركن رمضان", "Ramadan corner")
            )
            views.setTextViewText(
                R.id.w_sub,
                ThalabLocale.pick(
                    context,
                    "تقبل الله صيامك وقيامك",
                    "May Allah accept your fast"
                )
            )
            views.setProgressBar(
                R.id.w_progress, 1000,
                hijriDay.coerceIn(0, 30) * 1000 / 30, false
            )
            views.setTextViewText(
                R.id.w_sub2,
                ThalabLocale.pick(
                    context,
                    "اليوم ${W.digits(context, hijriDay)} من رمضان",
                    "Day $hijriDay of Ramadan"
                )
            )
        }
        if (variant == ThalabWidgetTheme.Variant.SQUARE) {
            views.setProgressBar(
                R.id.w_progress, 1000,
                hijriDay.coerceIn(0, 30) * 1000 / 30, false
            )
        }
        if (strip) views.setTextViewText(R.id.w_sub, body)
        return views
    }
}

// -----------------------------------------------------------------------------
// الصوتيات: غلاف واسم المقطع والفنان وأزرار سابق/تشغيل/تالي
// (أهداف لمس 48dp والدائرة المرئية 44/40/42) وشريط تقدّم
// ووقتان في الواسع. التشغيل والإيقاف والتقديم من الشاشة
// الرئيسية، ولمس البطاقة يفتح الصوتيات.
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
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "music")
        )
        val music = W.section(context, "music")
        val playing = music?.optBoolean("playing") ?: false
        val title = music?.optString("title") ?: ""
        val subtitle = music?.optString("subtitle") ?: ""
        // الموضع والمدة إن دفعتهما اللقطة؛ غيابهما يظهر شرطتين
        // بصدق بدل وقت مختلق.
        val positionMs = firstLong(
            music, "positionMs", "position", "posMs"
        )
        val durationMs = firstLong(
            music, "durationMs", "duration", "durMs"
        )
        if (variant == ThalabWidgetTheme.Variant.WIDE) {
            views.setTextViewText(
                R.id.w_title,
                ThalabLocale.pick(context, "الصوتيات", "Audio")
            )
            views.setProgressBar(
                R.id.w_progress, 1000,
                if (durationMs > 0) {
                    (positionMs.coerceIn(0, durationMs) * 1000 / durationMs)
                        .toInt()
                } else 0,
                false
            )
            views.setTextViewText(R.id.w_pos, clock(positionMs))
            views.setTextViewText(R.id.w_dur, clock(durationMs))
        }
        views.setOnClickPendingIntent(
            R.id.w_prev,
            ThalabWidgetUpdater.action(context, "music_rw")
        )
        views.setOnClickPendingIntent(
            R.id.w_action2,
            ThalabWidgetUpdater.action(context, "music_ff")
        )
        views.setTextViewText(
            R.id.w_body,
            title.ifEmpty {
                ThalabLocale.pick(context, "لا مقطع بعد", "No track yet")
            }
        )
        views.setTextViewText(
            R.id.w_sub,
            when (variant) {
                ThalabWidgetTheme.Variant.STRIP -> listOf(
                    subtitle,
                    if (positionMs > 0) clock(positionMs) else ""
                ).filter { it.isNotEmpty() }.joinToString(" · ")
                    .ifEmpty {
                        ThalabLocale.pick(
                            context, "افتح الصوتيات", "Open Audio"
                        )
                    }
                else -> subtitle.ifEmpty {
                    ThalabLocale.pick(
                        context,
                        if (playing) "يُشغَّل الآن" else "متوقف",
                        if (playing) "Playing now" else "Paused"
                    )
                }
            }
        )
        views.setImageViewResource(
            R.id.w_play_icon,
            if (playing) R.drawable.widget_v3_ic_pause
            else R.drawable.widget_v3_ic_play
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
            R.id.w_action, ThalabWidgetUpdater.action(context, "music_toggle")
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

    /** «11:24» كما في المحاكاة، و«—:—» عند غياب البيانات. */
    private fun clock(ms: Long): String {
        if (ms <= 0) return "—:—"
        val totalSeconds = ms / 1000
        return "%d:%02d".format(totalSeconds / 60, totalSeconds % 60)
    }
}

// -----------------------------------------------------------------------------
// رفيقي اليوم: واسع بثلاثة صفوف (ورد المصحف/خطوتك الجاية/
// الصلاة القادمة) وشريط تقدّم اليوم، ومربع بحلقة نسبة الورد،
// وشريط «أكمل وردك» وحبة «أكمل». كلها من تقدم حقيقي.
// -----------------------------------------------------------------------------
class ThalabRafiqiWidgetReceiver : ThalabWidgetBase() {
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
                R.layout.widget_rafiqi_wide,
                R.layout.widget_rafiqi_square,
                R.layout.widget_rafiqi_strip
            )
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "rafiqi")
        )
        if (variant == ThalabWidgetTheme.Variant.WIDE) {
            views.setOnClickPendingIntent(
                R.id.w_row1_wrap,
                ThalabWidgetUpdater.openApp(context, "wird")
            )
            views.setOnClickPendingIntent(
                R.id.w_row2_wrap,
                ThalabWidgetUpdater.openApp(context, "rafiqi")
            )
            views.setOnClickPendingIntent(
                R.id.w_row3_wrap,
                ThalabWidgetUpdater.openApp(context, "prayer")
            )
            views.setOnClickPendingIntent(
                R.id.w_app_gallery,
                ThalabWidgetUpdater.openApp(context, "gallery")
            )
            views.setOnClickPendingIntent(
                R.id.w_app_audio,
                ThalabWidgetUpdater.openApp(context, "music")
            )
            views.setOnClickPendingIntent(
                R.id.w_app_more,
                ThalabWidgetUpdater.openApp(context, "more")
            )
        }
        val rafiqi = W.section(context, "rafiqi")
        val wird = W.section(context, "wird")
        val fresh = rafiqi != null && !W.stale(context)
        val done = if (fresh) rafiqi?.optInt("doneSteps") ?: 0 else 0
        val total = if (fresh) {
            (rafiqi?.optInt("totalSteps", 5) ?: 5).coerceAtLeast(1)
        } else 5
        val wirdDone = wird?.optInt("done") ?: 0
        val wirdTotal = (wird?.optInt("total", 20) ?: 20).coerceAtLeast(1)
        val wirdPercent = wirdDone.coerceIn(0, wirdTotal) * 100 / wirdTotal
        val page = wird?.optInt("currentPage", 1) ?: 1
        val nextTitle = if (fresh) rafiqi?.optString("nextStepTitle") ?: "" else ""
        val nextSub = if (fresh) rafiqi?.optString("nextStepSub") ?: "" else ""

        when (variant) {
            ThalabWidgetTheme.Variant.WIDE -> {
                views.setTextViewText(
                    R.id.w_title,
                    ThalabLocale.pick(context, "يومي في الثعلب", "My Thalab day")
                )
                views.setTextViewText(
                    R.id.w_date, ThalabWidgetStore.dateLine(context)
                )
                // صف الورد
                views.setTextViewText(
                    R.id.w_row1,
                    ThalabLocale.pick(context, "ورد المصحف", "Quran wird")
                )
                views.setTextViewText(
                    R.id.w_row1_end,
                    ThalabLocale.pick(
                        context,
                        "${W.digits(context, wirdPercent)}٪ · ص ${W.digits(context, page)}",
                        "$wirdPercent% · p. $page"
                    )
                )
                // صف الخطوة الجاية
                views.setTextViewText(
                    R.id.w_row2,
                    nextTitle.ifEmpty {
                        ThalabLocale.pick(
                            context,
                            if (fresh) "أتممت خطوات يومك" else "خطوتك الجاية",
                            if (fresh) "Today's steps done" else "Your next step"
                        )
                    }
                )
                views.setTextViewText(
                    R.id.w_row2_end,
                    nextSub.ifEmpty {
                        ThalabLocale.pick(
                            context,
                            "${W.digits(context, done)}/${W.digits(context, total)}",
                            "$done/$total"
                        )
                    }
                )
                // صف الصلاة القادمة
                val next = ThalabWidgetStore.nextSlot(context)
                views.setTextViewText(
                    R.id.w_row3,
                    next?.name ?: ThalabLocale.pick(
                        context, "الصلاة القادمة", "Next prayer"
                    )
                )
                views.setTextViewText(
                    R.id.w_row3_end,
                    if (next != null) {
                        ThalabWidgetStore.timeText(context, next.atMs)
                            .substringBeforeLast(' ')
                    } else "—"
                )
                views.setProgressBar(
                    R.id.w_progress, 1000,
                    done.coerceIn(0, total) * 1000 / total, false
                )
                views.setTextViewText(
                    R.id.w_sub,
                    when {
                        !fresh -> W.openAppText(context)
                        done >= total -> ThalabLocale.pick(
                            context,
                            "أتممت يومك، تقبل الله منك",
                            "Day complete, may Allah accept it"
                        )
                        else -> ThalabLocale.pick(
                            context,
                            "يومك ماشي بهدوء — أكمل وردك",
                            "Your day is going calmly — continue your wird"
                        )
                    }
                )
            }
            ThalabWidgetTheme.Variant.SQUARE -> {
                views.setTextViewText(
                    R.id.w_title,
                    ThalabLocale.pick(context, "يومي", "My day")
                )
                views.setProgressBar(
                    R.id.w_progress, 1000, wirdPercent * 10, false
                )
                views.setTextViewText(
                    R.id.w_big,
                    ThalabLocale.pick(
                        context,
                        "${W.digits(context, wirdPercent)}٪",
                        "$wirdPercent%"
                    )
                )
                views.setTextViewText(
                    R.id.w_of,
                    ThalabLocale.pick(context, "ورد اليوم", "Today's wird")
                )
                views.setTextViewText(
                    R.id.w_sub,
                    when {
                        !fresh -> W.openAppText(context)
                        nextTitle.isNotEmpty() -> listOf(nextTitle, nextSub)
                            .filter { it.isNotEmpty() }.joinToString(" · ")
                        else -> ThalabLocale.pick(
                            context,
                            "أتممت خطوات يومك",
                            "Today's steps done"
                        )
                    }
                )
            }
            ThalabWidgetTheme.Variant.STRIP -> {
                views.setTextViewText(
                    R.id.w_body,
                    ThalabLocale.pick(
                        context,
                        "أكمل وردك · ص ${W.digits(context, page)}",
                        "Continue your wird · p. $page"
                    )
                )
                views.setTextViewText(
                    R.id.w_sub,
                    if (fresh) {
                        ThalabLocale.pick(
                            context,
                            "${W.digits(context, wirdPercent)}٪ من ورد اليوم",
                            "$wirdPercent% of today's wird"
                        )
                    } else W.openAppText(context)
                )
                views.setTextViewText(
                    R.id.w_action_text,
                    ThalabLocale.pick(context, "أكمل", "Continue")
                )
                views.setOnClickPendingIntent(
                    R.id.w_action,
                    ThalabWidgetUpdater.openApp(context, "wird")
                )
            }
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// السبحة: واسع بعدّاد كبير 44sp وزر + دائري 52 وتصفير بهدف
// لمس 48، ومربع بحلقة تقدّم لمسها يعدّ، وشريط بزر + 46 داخل
// هدف 52. العدّاد محلي ويُصفَّر مع يوم جديد، واهتزاز خفيف عند
// كل تسبيحة وأقوى عند الهدف ١٠٠.
// -----------------------------------------------------------------------------
object ThalabTasbihWidgetStore {
    private const val PREFS = "thalab_widget_tasbih"
    const val GOAL = 100

    fun count(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (prefs.getString("day", "") != ThalabWidgetStore.dayKey(0)) {
            prefs.edit().putString("day", ThalabWidgetStore.dayKey(0))
                .putInt("count", 0).apply()
            return 0
        }
        return prefs.getInt("count", 0).coerceIn(0, GOAL)
    }

    fun increment(context: Context): Int {
        val next = count(context) + 1
        val wrapped = if (next > GOAL) 1 else next
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("day", ThalabWidgetStore.dayKey(0))
            .putInt("count", wrapped).apply()
        return wrapped
    }

    fun reset(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("day", ThalabWidgetStore.dayKey(0))
            .putInt("count", 0).apply()
    }
}

class ThalabTasbihRingWidgetReceiver : ThalabWidgetBase() {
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
                R.layout.widget_tasbih_wide,
                R.layout.widget_tasbih_square,
                R.layout.widget_tasbih_strip
            )
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "tasbih")
        )
        views.setOnClickPendingIntent(
            R.id.w_plus, ThalabWidgetUpdater.action(context, "tasbih_plus")
        )
        val count = ThalabTasbihWidgetStore.count(context)
        val goal = ThalabTasbihWidgetStore.GOAL
        val dhikr = ThalabLocale.pick(context, "سبحان الله", "Subhan Allah")
        when (variant) {
            ThalabWidgetTheme.Variant.WIDE -> {
                views.setTextViewText(
                    R.id.w_title,
                    ThalabLocale.pick(context, "السبحة", "Tasbih")
                )
                views.setTextViewText(
                    R.id.w_reset_text,
                    ThalabLocale.pick(context, "تصفير", "Reset")
                )
                views.setOnClickPendingIntent(
                    R.id.w_reset,
                    ThalabWidgetUpdater.action(context, "tasbih_reset")
                )
                views.setTextViewText(R.id.w_body, dhikr)
                views.setTextViewText(
                    R.id.w_goal,
                    ThalabLocale.pick(
                        context,
                        "الهدف ${W.digits(context, goal)}",
                        "Goal $goal"
                    )
                )
                views.setTextViewText(R.id.w_big, W.digits(context, count))
                views.setProgressBar(R.id.w_progress, goal, count, false)
                views.setTextViewText(
                    R.id.w_sub,
                    ThalabLocale.pick(
                        context,
                        "بقي ${W.digits(context, goal - count)} على إتمام المئة",
                        "${goal - count} left to complete 100"
                    )
                )
            }
            ThalabWidgetTheme.Variant.SQUARE -> {
                views.setTextViewText(
                    R.id.w_title,
                    ThalabLocale.pick(context, "السبحة", "Tasbih")
                )
                views.setProgressBar(R.id.w_progress, goal, count, false)
                views.setTextViewText(R.id.w_big, W.digits(context, count))
                views.setTextViewText(
                    R.id.w_of,
                    ThalabLocale.pick(
                        context,
                        "من ${W.digits(context, goal)}",
                        "of $goal"
                    )
                )
                views.setTextViewText(
                    R.id.w_body,
                    ThalabLocale.pick(
                        context,
                        "سبحان الله · اضغط للعدّ",
                        "Subhan Allah · tap to count"
                    )
                )
            }
            ThalabWidgetTheme.Variant.STRIP -> {
                views.setTextViewText(R.id.w_body, dhikr)
                views.setTextViewText(
                    R.id.w_sub,
                    ThalabLocale.pick(
                        context,
                        "${W.digits(context, count)} من ${W.digits(context, goal)}",
                        "$count of $goal"
                    )
                )
            }
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// أفعال داخل الويدجت الست: تحديث يدوي وتشغيل الصوتيات وسبحة.
// -----------------------------------------------------------------------------
class ThalabWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("widget_action") ?: return
        when (name) {
            // تحديث يدوي فوري: إعادة رسم كل الويدجت من أحدث بيانات
            // محفوظة وإعادة ربط العدّادات الآن، بلا انتظار نبضة الدقيقة.
            "widget_refresh" -> Unit
            "music_toggle" -> musicAction(
                context, "THALAB_MEDIA_PLAY_PAUSE", "music:play"
            )
            "music_ff" -> musicAction(
                context, "THALAB_MEDIA_FAST_FORWARD", "music:ff"
            )
            // زر «السابق» في الواسع: إرجاع ١٠ ثوانٍ بنفس نمط
            // التقديم؛ يحتاج مستقبِل الوسائط وحمولة music:rw
            // في التطبيق (مسموحة في widget_data.dart).
            "music_rw" -> musicAction(
                context, "THALAB_MEDIA_REWIND", "music:rw"
            )
            "tasbih_plus" -> {
                val count = ThalabTasbihWidgetStore.increment(context)
                vibrate(
                    context,
                    if (count >= ThalabTasbihWidgetStore.GOAL) 90L else 18L
                )
            }
            "tasbih_reset" -> ThalabTasbihWidgetStore.reset(context)
        }
        ThalabWidgetUpdater.updateAll(context)
    }

    private fun vibrate(context: Context, ms: Long) {
        try {
            val vibrator = context.getSystemService(
                Context.VIBRATOR_SERVICE
            ) as? android.os.Vibrator ?: return
            if (android.os.Build.VERSION.SDK_INT >=
                android.os.Build.VERSION_CODES.O
            ) {
                vibrator.vibrate(
                    android.os.VibrationEffect.createOneShot(
                        ms, android.os.VibrationEffect.DEFAULT_AMPLITUDE
                    )
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(ms)
            }
        } catch (_: Exception) {
            // الاهتزاز تحسين لا شرط لعمل العدّاد
        }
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
