package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

// =============================================================================
// ويدجت الصلاة — إعادة بناء كاملة بعد رفض v14 على الهاتف (بطاقة
// كريمية ضخمة وفراغات ودوائر صغيرة وتواريخ مضغوطة وخلايا صغيرة
// عند المقاس الطويل). ما كان ناقصًا في v14 وعالجته هذه النسخة:
// ١) الأقسام كانت ثابتة الحجم داخل مساحة تتمدد، فالطول الزائد
//    صار فراغًا. الآن كل قسم سطح ملوّن بوزن (هيرو/بلاطات/خلايا)
//    يمتص أي ارتفاع، والنصوص داخل شرائح وزن بتصغير تلقائي فلا
//    قص ولا تداخل عند أدنى مقاس لكل درجة.
// ٢) اختيار التخطيط كان بحدّين فقط وبـ minHeight (ارتفاع الوضع
//    الأفقي) فأخطأ الدرجة في الوضع العمودي. الآن ست درجات
//    حقيقية، وعلى أندرويد ١٢+ تُسلَّم كلها دفعة واحدة
//    (RemoteViews متجاوبة) فيبدّل النظام بينها عند التحجيم أو
//    التدوير بلا إيقاظ التطبيق ولا إعادة رسم — سلاسة بلا بطارية.
// ٣) الدائرتان الصغيرتان صارتا بلاطتين واضحتين (أيقونة+اسم على
//    سطح كامل) قابلتين للتخصيص كما كانتا، والتواريخ سطران
//    منفصلان (هجري/ميلادي) لا سطر مضغوط واحد.
// ٤) تحكم جديد من إعدادات المواقيت: نمط الويدجت (متوازن/عدّاد
//    بارز/مواقيت بارزة) وإظهار/إخفاء الاختصارات والتواريخ
//    والأذكار، عبر SharedPreferences التطبيق نفسه؛ الإخفاء
//    يعيد توزيع الوزن على الباقي فلا يترك حفرة.
// ٥) شريط تقدّم الفترة بين الصلاة السابقة والقادمة، وأيقونات
//    الصلوات الست في الخلايا حيث يتسع المقاس، وخلية القادمة
//    بلون وقتها كما اعتُمد. الثعلب شفاف ولمسه يحدّث، والموقع
//    وحبة أذكار الصباح/المساء الديناميكية والعدّاد الحي
//    Chronometer من النظام بلا مؤقّت في التطبيق.
// اسم الصنف التاريخي باقٍ حرفيًا حتى لا تنكسر النسخ الموجودة على
// الشاشة الرئيسية؛ الاسم الظاهر في المنتقي «الصلاة المجمعة».
// =============================================================================
class ThalabPrayerNightWidgetReceiver : ThalabWidgetBase() {

    /** درجات المقاس الست؛ لكل درجة تخطيطها وخطوطها وأيقوناتها. */
    private enum class Bucket(
        val layout: Int,
        val minWidth: Float,
        val minHeight: Float,
        val cellIcons: Boolean
    ) {
        COMPACT(R.layout.widget_prayer_square, 150f, 150f, false),
        COMPACT_TALL(R.layout.widget_prayer_square_tall, 150f, 220f, true),
        WIDE_SHORT(R.layout.widget_prayer_wide_short, 250f, 110f, false),
        WIDE(R.layout.widget_prayer_wide, 250f, 135f, false),
        WIDE_TALL(R.layout.widget_prayer_wide_tall, 250f, 195f, true),
        WIDE_XL(R.layout.widget_prayer_wide_xl, 250f, 285f, true)
    }

    /** تفضيلات المستخدم من إعدادات المواقيت داخل التطبيق. */
    private class Prefs(
        val style: String,
        val showShortcuts: Boolean,
        val showDates: Boolean,
        val showAdhkar: Boolean,
        val shortcut1: String,
        val shortcut2: String
    )

    /**
     * حالة مرسومة مرة واحدة وتُربط على كل درجات المقاس؛ المواقيت
     * قيم بسيطة (مفتاح/اسم/وقت) حتى لا تعتمد على نوع المخزن.
     */
    private class State(
        val pal: ThalabWidgetTheme.Palette,
        val prefs: Prefs,
        val city: String,
        val hijri: String,
        val gregorian: String,
        val evening: Boolean,
        val nextKey: String?,
        val nextName: String?,
        val nextAtMs: Long,
        val today: List<Triple<String, String, Long>>,
        val progress: Int
    )

    private val colIds = intArrayOf(
        R.id.w_c1, R.id.w_c2, R.id.w_c3, R.id.w_c4, R.id.w_c5, R.id.w_c6
    )
    private val cellIconIds = intArrayOf(
        R.id.w_c1_icon, R.id.w_c2_icon, R.id.w_c3_icon,
        R.id.w_c4_icon, R.id.w_c5_icon, R.id.w_c6_icon
    )
    private val nameIds = intArrayOf(
        R.id.w_c1_name, R.id.w_c2_name, R.id.w_c3_name,
        R.id.w_c4_name, R.id.w_c5_name, R.id.w_c6_name
    )
    private val timeIds = intArrayOf(
        R.id.w_c1_time, R.id.w_c2_time, R.id.w_c3_time,
        R.id.w_c4_time, R.id.w_c5_time, R.id.w_c6_time
    )

    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val state = readState(context)
        // أندرويد ١٢+: كل الدرجات دفعة واحدة والنظام يختار
        // بالمقاس الفعلي عند التحجيم/التدوير بلا إيقاظ التطبيق.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // مدخل إضافي للمدمجة عند أدنى ارتفاع تصغير (١١٠) حتى
            // يجد النظام دائمًا درجة تناسب المقاس الفعلي تمامًا.
            val entries = listOf(SizeF(150f, 110f) to Bucket.COMPACT) +
                Bucket.values().map { bucket ->
                    SizeF(bucket.minWidth, bucket.minHeight) to bucket
                }
            val variants = entries.associate { (size, bucket) ->
                size to bind(context, bucket, state)
            }
            return RemoteViews(variants)
        }
        // أقدم من ذلك: المقاس الفعلي من خيارات اللانشر واتجاه
        // الشاشة الحالي (min للعمودي عرضًا وmax ارتفاعًا، والعكس
        // أفقيًا) — لا minHeight وحده كما في v14.
        val options = manager.getAppWidgetOptions(appWidgetId)
        val portrait = context.resources.configuration.orientation !=
            Configuration.ORIENTATION_LANDSCAPE
        val width = options.getInt(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
            else AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
        )
        val height = options.getInt(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
        )
        return bind(context, bucketFor(width, height), state)
    }

    private fun bucketFor(width: Int, height: Int): Bucket = when {
        // مقاس مجهول (٠) قبل أول تحجيم: القصيرة الممتلئة التي
        // تناسب الأدنى وتتمدد، لا الطويلة التي قد تُقص.
        width <= 0 || height <= 0 -> Bucket.WIDE_SHORT
        width < 250 ->
            if (height >= 220) Bucket.COMPACT_TALL else Bucket.COMPACT
        height < 135 -> Bucket.WIDE_SHORT
        height < 195 -> Bucket.WIDE
        height < 285 -> Bucket.WIDE_TALL
        else -> Bucket.WIDE_XL
    }

    private fun readState(context: Context): State {
        // اللقطة تُقرأ مرة واحدة لكل رسم (كانت تُقرأ مرتين في
        // v14: للموقع ثم للهجري) وتُمرَّر لما يحتاجها.
        val snapshot = ThalabWidgetStore.snapshot(context)
        val today = ThalabWidgetStore.todaySlots(context)
            .map { Triple(it.key, it.name, it.atMs) }
        val next = ThalabWidgetStore.nextSlot(context)
        val city = snapshot?.optString("locationLabel") ?: ""
        return State(
            pal = ThalabWidgetTheme.palette(context),
            prefs = readPrefs(context),
            city = if (city.isEmpty()) {
                ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
            } else "📍 $city",
            hijri = hijriLine(context, snapshot),
            gregorian = gregorianLine(context),
            evening = Calendar.getInstance()
                .get(Calendar.HOUR_OF_DAY) >= 15,
            nextKey = next?.key,
            nextName = next?.name,
            nextAtMs = next?.atMs ?: 0L,
            today = today,
            progress = progressPermille(today, next?.atMs ?: 0L)
        )
    }

    /**
     * تقدّم الفترة الحالية بين الصلاة السابقة والقادمة (٠–١٠٠٠).
     * قبل الفجر لا سابقة في لقطة اليوم، فيُقدَّر بدء الفترة قبل
     * الفجر بعشر ساعات حتى لا يقف الشريط فارغًا أو ممتلئًا كذبًا.
     */
    private fun progressPermille(
        today: List<Triple<String, String, Long>>,
        nextAtMs: Long
    ): Int {
        if (nextAtMs <= 0L) return 0
        val now = System.currentTimeMillis()
        val previous = today.lastOrNull { it.third <= now }?.third
            ?: (nextAtMs - 10L * 60L * 60L * 1000L)
        val span = nextAtMs - previous
        if (span <= 0L) return 0
        return (((now - previous).coerceIn(0L, span)) * 1000L / span)
            .toInt()
    }

    private fun bind(
        context: Context,
        bucket: Bucket,
        state: State
    ): RemoteViews {
        val pal = state.pal
        val prefs = state.prefs
        val views = RemoteViews(context.packageName, bucket.layout)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
        )
        // لمس الثعلب الشفاف يحدّث فورًا بلا زر زائد عن التصميم.
        views.setOnClickPendingIntent(
            R.id.w_fox,
            ThalabWidgetUpdater.action(context, "widget_refresh")
        )
        views.setInt(R.id.w_root, "setBackgroundResource", pal.cardBg)
        views.setTextViewText(R.id.w_city, state.city)
        views.setTextColor(R.id.w_city, muted(pal))
        views.setTextViewText(R.id.w_dates_hijri, state.hijri)
        views.setTextViewText(R.id.w_dates_gregorian, state.gregorian)

        // إظهار/إخفاء من الإعدادات: الوزن ينتقل للباقي تلقائيًا
        // لأن كل قسم بوزن، فلا حفرة مكان المخفي في أي مقاس.
        views.setViewVisibility(
            R.id.w_shortcuts,
            if (prefs.showShortcuts) View.VISIBLE else View.GONE
        )
        views.setViewVisibility(
            R.id.w_dates,
            if (prefs.showDates) View.VISIBLE else View.GONE
        )
        views.setViewVisibility(
            R.id.w_footer,
            if (prefs.showAdhkar) View.VISIBLE else View.GONE
        )

        // حبة الأذكار ديناميكية صباح/مساء وتفتح قسمها مباشرة.
        views.setInt(R.id.w_footer, "setBackgroundResource", pal.chipBg)
        views.setTextViewText(
            R.id.w_footer_text,
            ThalabLocale.pick(
                context,
                if (state.evening) "🌙 أذكار المساء" else "☀️ أذكار الصباح",
                if (state.evening) "🌙 Evening adhkar"
                else "☀️ Morning adhkar"
            )
        )
        views.setOnClickPendingIntent(
            R.id.w_footer,
            ThalabWidgetUpdater.openApp(
                context, if (state.evening) "adhkar:masaa" else "adhkar:sabah"
            )
        )
        bindShortcuts(context, views, state)

        val nextKey = state.nextKey
        val nextName = state.nextName
        if (nextKey == null || nextName == null || state.today.isEmpty()) {
            bindEmpty(context, views, state, bucket)
            return views
        }

        val accent = ticketAccent(nextKey, pal)
        val heroStyle = prefs.style == "hero"
        val timesStyle = prefs.style == "times"
        // النمط: «عدّاد بارز» يلوّن لوحة الهيرو كلها بلون الصلاة
        // القادمة، و«مواقيت بارزة» يهدّئ الهيرو ويرفع أسطح
        // الخلايا وأيقوناتها، و«متوازن» هو الافتراضي المعتمد.
        views.setInt(
            R.id.w_hero, "setBackgroundResource",
            when {
                heroStyle -> accent.first
                timesStyle -> cellBg(pal)
                else -> heroBg(pal)
            }
        )
        views.setTextColor(
            R.id.w_next_label,
            if (heroStyle) pal.onAccent else accent.second
        )
        views.setTextColor(
            R.id.w_chrono, if (heroStyle) pal.onAccent else pal.ink
        )
        views.setTextColor(
            R.id.w_dates_hijri, if (heroStyle) pal.onAccent else muted(pal)
        )
        views.setTextColor(
            R.id.w_dates_gregorian,
            if (heroStyle) pal.onAccent else muted(pal)
        )
        views.setTextColor(R.id.w_footer_text, accent.second)
        views.setProgressBar(
            R.id.w_progress, 1000, state.progress, false
        )

        // «الفجر خلال» فوق العدّاد الكبير، بلا تكرار الاسم ولا وقت
        // الأذان (موجود في خليته المضيئة أسفل).
        views.setTextViewText(
            R.id.w_next_label,
            ThalabLocale.pick(context, "$nextName خلال", "$nextName in")
        )
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        views.setViewVisibility(R.id.w_progress, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(
            views, R.id.w_chrono, state.nextAtMs
        )

        val showIcons = bucket.cellIcons || (timesStyle &&
            bucket != Bucket.WIDE_SHORT && bucket != Bucket.COMPACT)
        for (i in colIds.indices) {
            val slot = state.today.getOrNull(i)
            views.setViewVisibility(colIds[i], View.VISIBLE)
            views.setViewVisibility(
                cellIconIds[i],
                if (showIcons) View.VISIBLE else View.GONE
            )
            views.setOnClickPendingIntent(
                colIds[i], ThalabWidgetUpdater.openApp(context, "prayer")
            )
            if (slot == null) {
                views.setInt(
                    colIds[i], "setBackgroundResource", cellBg(pal)
                )
                views.setInt(cellIconIds[i], "setColorFilter", muted(pal))
                views.setTextViewText(nameIds[i], "—")
                views.setTextViewText(timeIds[i], "—")
                views.setTextColor(nameIds[i], muted(pal))
                views.setTextColor(timeIds[i], pal.ink)
                continue
            }
            // النشطة هي القادمة؛ وبعد العشاء القادمة فجر الغد
            // فيتظلل عمود الفجر نفسه.
            val active = slot.first == nextKey
            views.setInt(
                colIds[i], "setBackgroundResource",
                when {
                    active -> accent.first
                    timesStyle -> heroBg(pal)
                    else -> cellBg(pal)
                }
            )
            views.setInt(
                cellIconIds[i], "setColorFilter",
                if (active) pal.onAccent else pal.accentText
            )
            views.setTextViewText(nameIds[i], slot.second)
            // وقت النشطة بلاحقته، والباقي بلا ص/م حتى لا يضيق.
            val fullTime = ThalabWidgetStore.timeText(context, slot.third)
            views.setTextViewText(
                timeIds[i],
                if (active) fullTime else fullTime.substringBeforeLast(' ')
            )
            views.setTextColor(
                nameIds[i], if (active) pal.onAccent else muted(pal)
            )
            views.setTextColor(
                timeIds[i], if (active) pal.onAccent else pal.ink
            )
        }
        return views
    }

    /** بلا بيانات بعد: رسالة هادئة تفتح التطبيق، بلا عدّاد كاذب. */
    private fun bindEmpty(
        context: Context,
        views: RemoteViews,
        state: State,
        bucket: Bucket
    ) {
        val pal = state.pal
        views.setInt(R.id.w_hero, "setBackgroundResource", heroBg(pal))
        views.setTextColor(R.id.w_next_label, pal.accentText)
        views.setTextColor(R.id.w_dates_hijri, muted(pal))
        views.setTextColor(R.id.w_dates_gregorian, muted(pal))
        views.setTextColor(R.id.w_footer_text, pal.accentText)
        views.setTextViewText(
            R.id.w_next_label,
            ThalabLocale.pick(context, "لا توجد مواقيت", "No prayer times")
        )
        views.setViewVisibility(R.id.w_chrono, View.GONE)
        views.setViewVisibility(R.id.w_progress, View.GONE)
        // تلميح التحديث يظهر حتى لو أخفى المستخدم حبة الأذكار،
        // لأنه الطريق الوحيد لملء الويدجت أول مرة.
        views.setViewVisibility(R.id.w_footer, View.VISIBLE)
        views.setTextViewText(
            R.id.w_footer_text,
            ThalabLocale.pick(
                context,
                "افتح الثعلب لتحديث البيانات",
                "Open Thalab to refresh"
            )
        )
        views.setOnClickPendingIntent(
            R.id.w_footer, ThalabWidgetUpdater.openApp(context, "prayer")
        )
        for (i in colIds.indices) {
            views.setViewVisibility(colIds[i], View.VISIBLE)
            views.setViewVisibility(
                cellIconIds[i],
                if (bucket.cellIcons) View.VISIBLE else View.GONE
            )
            views.setInt(colIds[i], "setBackgroundResource", cellBg(pal))
            views.setInt(cellIconIds[i], "setColorFilter", muted(pal))
            views.setTextViewText(nameIds[i], "—")
            views.setTextViewText(timeIds[i], "—")
            views.setTextColor(nameIds[i], muted(pal))
            views.setTextColor(timeIds[i], pal.ink)
        }
    }

    /**
     * الباهت الخاص بالصلاة: لوحة الثيم العامة (#7D6B55) تباينها
     * على هيرو/خلية فاتحين دون ٤٫٥:١، فتُغمَّق درجة واحدة هنا
     * فقط؛ الداكن من اللوحة كما هو (تباينه فوق ٦:١).
     */
    private fun muted(pal: ThalabWidgetTheme.Palette): Int =
        if (pal.dark) pal.muted else 0xFF66543E.toInt()

    private fun heroBg(pal: ThalabWidgetTheme.Palette): Int =
        if (pal.dark) R.drawable.widget_prayer_hero_dark
        else R.drawable.widget_prayer_hero_light

    private fun cellBg(pal: ThalabWidgetTheme.Palette): Int =
        if (pal.dark) R.drawable.widget_prayer_cell_dark
        else R.drawable.widget_prayer_cell_light

    /**
     * لون القادمة الديناميكي: خليتها المضيئة ولون العنوان
     * والحبة. درجات هادئة من وقت الصلاة، والعنوان أفتح ليليًا
     * حتى يبقى التباين ≥4.5:1 على سطح الويدجت في الوضعين.
     */
    private fun ticketAccent(
        key: String,
        pal: ThalabWidgetTheme.Palette
    ): Pair<Int, Int> = when (key) {
        "fajr" -> R.drawable.widget_ticket_on_fajr to
            if (pal.dark) 0xFFA9B8D8.toInt() else 0xFF5B6B8C.toInt()
        "sunrise" -> R.drawable.widget_ticket_on_sunrise to
            if (pal.dark) 0xFFE3B96B.toInt() else 0xFF8A5F1E.toInt()
        "dhuhr" -> R.drawable.widget_ticket_on_dhuhr to
            if (pal.dark) 0xFF93C2D1.toInt() else 0xFF446E7E.toInt()
        "asr" -> R.drawable.widget_ticket_on_asr to
            if (pal.dark) 0xFFE0AA74.toInt() else 0xFF96592B.toInt()
        "maghrib" -> R.drawable.widget_ticket_on_maghrib to
            if (pal.dark) 0xFFE3A49C.toInt() else 0xFF9C5A54.toInt()
        "isha" -> R.drawable.widget_ticket_on_isha to
            if (pal.dark) 0xFFBDB2E0.toInt() else 0xFF5E5480.toInt()
        else -> pal.cellOnBg to pal.accentText
    }

    /** التاريخ الهجري من لقطة الـ14 يومًا، سطرًا مستقلًا كاملًا. */
    private fun hijriLine(context: Context, snapshot: JSONObject?): String {
        val today = ThalabWidgetStore.dayKey(0)
        val days = snapshot?.optJSONArray("hijriDays")
        if (days != null) {
            for (i in 0 until days.length()) {
                val entry = days.optJSONObject(i) ?: continue
                if (entry.optString("day") == today) {
                    val day = entry.optInt("hijriDay")
                    val monthName = entry.optString("monthName")
                    val year = entry.optInt("year")
                    if (day > 0 && monthName.isNotEmpty()) {
                        return ThalabLocale.pick(
                            context,
                            "${ThalabWidgetStore.digits(context, day)} " +
                                "$monthName " +
                                "${ThalabWidgetStore.digits(context, year)}هـ",
                            "$day $monthName $year AH"
                        )
                    }
                }
            }
        }
        return ThalabWidgetStore.dateLine(context)
    }

    /** التاريخ الميلادي الحالي، سطرًا مستقلًا تحت الهجري. */
    private fun gregorianLine(context: Context): String {
        val cal = Calendar.getInstance()
        val monthsAr =
            java.text.DateFormatSymbols(java.util.Locale("ar")).months
        val monthsEn =
            java.text.DateFormatSymbols(java.util.Locale.ENGLISH).months
        val day = cal.get(Calendar.DAY_OF_MONTH)
        val month = cal.get(Calendar.MONTH)
        val year = cal.get(Calendar.YEAR)
        return ThalabLocale.pick(
            context,
            "${ThalabWidgetStore.digits(context, day)} " +
                "${monthsAr[month]} " +
                "${ThalabWidgetStore.digits(context, year)}م",
            "$day ${monthsEn[month]} $year"
        )
    }

    /**
     * تفضيلات الويدجت من SharedPreferences التطبيق نفسه (بادئة
     * flutter. كما يكتبها shared_preferences): النمط والإظهار
     * والاختصاران. أي قيمة غريبة أو نوع مختلف يعود لافتراضي آمن
     * بلا كسر الويدجت، والافتراضي هو الشكل الكامل المعتمد.
     */
    private fun readPrefs(context: Context): Prefs {
        val prefs = try {
            context.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
        } catch (e: Exception) {
            null
        }
        fun bool(key: String): Boolean = try {
            prefs?.getBoolean(key, true) ?: true
        } catch (e: Exception) {
            true
        }
        fun string(key: String, fallback: String): String = try {
            prefs?.getString(key, fallback) ?: fallback
        } catch (e: Exception) {
            fallback
        }
        val allowed = setOf(
            "mushaf", "tasbih", "qibla", "adhkar", "qr", "calendar"
        )
        var first = string("flutter.prayer_widget_shortcut_1", "mushaf")
        var second = string("flutter.prayer_widget_shortcut_2", "tasbih")
        if (first !in allowed) first = "mushaf"
        if (second !in allowed || second == first) {
            second = if (first == "tasbih") "mushaf" else "tasbih"
        }
        val style = string("flutter.prayer_widget_style", "balanced")
        return Prefs(
            style = if (style in setOf("balanced", "hero", "times")) {
                style
            } else "balanced",
            showShortcuts = bool("flutter.prayer_widget_show_shortcuts"),
            showDates = bool("flutter.prayer_widget_show_dates"),
            showAdhkar = bool("flutter.prayer_widget_show_adhkar"),
            shortcut1 = first,
            shortcut2 = second
        )
    }

    /**
     * بلاطتا الاختصار: أيقونة واسم على سطح كامل واضح (لا دائرة
     * صغيرة ضائعة)، ذهبية وزرقاء هادئتان في الوضعين، والوجهة من
     * القائمة المغلقة نفسها التي يفحصها التطبيق.
     */
    private fun bindShortcuts(
        context: Context,
        views: RemoteViews,
        state: State
    ) {
        val pal = state.pal
        fun spec(key: String): Triple<Int, String, String> = when (key) {
            "tasbih" -> Triple(
                R.drawable.widget_ic_tasbih,
                ThalabLocale.pick(context, "السبحة", "Tasbih"),
                "tasbih"
            )
            "qibla" -> Triple(
                R.drawable.widget_ic_compass,
                ThalabLocale.pick(context, "القبلة", "Qibla"),
                "qibla"
            )
            "adhkar" -> Triple(
                R.drawable.widget_ic_moon,
                ThalabLocale.pick(context, "الأذكار", "Adhkar"),
                if (state.evening) "adhkar:masaa" else "adhkar:sabah"
            )
            "qr" -> Triple(R.drawable.widget_ic_qr, "QR", "qr")
            "calendar" -> Triple(
                R.drawable.widget_ic_cal,
                ThalabLocale.pick(context, "التقويم", "Calendar"),
                "calendar"
            )
            else -> Triple(
                R.drawable.widget_ic_book,
                ThalabLocale.pick(context, "المصحف", "Mushaf"),
                "mushaf"
            )
        }
        val tileBgs = intArrayOf(
            if (pal.dark) R.drawable.widget_prayer_tile_gold_dark
            else R.drawable.widget_prayer_tile_gold_light,
            if (pal.dark) R.drawable.widget_prayer_tile_blue_dark
            else R.drawable.widget_prayer_tile_blue_light
        )
        val roots = intArrayOf(R.id.w_short1, R.id.w_short2)
        val iconIds = intArrayOf(R.id.w_short1_icon, R.id.w_short2_icon)
        val labelIds = intArrayOf(R.id.w_short1_label, R.id.w_short2_label)
        listOf(state.prefs.shortcut1, state.prefs.shortcut2)
            .forEachIndexed { index, key ->
                val (icon, label, payload) = spec(key)
                val tint = if (index == 0) {
                    if (pal.dark) 0xFFE8C48D.toInt() else 0xFF8A6428.toInt()
                } else {
                    if (pal.dark) 0xFFA9BCE0.toInt() else 0xFF4E648F.toInt()
                }
                views.setInt(
                    roots[index], "setBackgroundResource", tileBgs[index]
                )
                views.setImageViewResource(iconIds[index], icon)
                views.setInt(iconIds[index], "setColorFilter", tint)
                views.setTextViewText(labelIds[index], label)
                views.setTextColor(labelIds[index], tint)
                views.setContentDescription(roots[index], label)
                views.setOnClickPendingIntent(
                    roots[index],
                    ThalabWidgetUpdater.openApp(context, payload)
                )
            }
    }
}
