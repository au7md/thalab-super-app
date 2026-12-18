package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

// =============================================================================
// الويدجت الليلية الداكنة (كحلي وذهبي) بعد إعادة التعيين: مواقيت
// اليوم الليلية 4×2 (ويدجت الصلاة الأول، بزر تحديث يدوي فوري) وصدقة
// جارية باستمراريتها اليومية. البيانات حقيقية من مواقيت الصلاة
// المحفوظة ولقطة الويدجت نفسها، والتحديث نبضة الدقيقة القائمة +
// Chronometer من النظام، فلا مؤقّت ثانية ولا استنزاف بطارية إضافي.
// =============================================================================

private object N {
    fun snapshot(context: Context): JSONObject? =
        ThalabWidgetStore.snapshot(context)

    fun section(context: Context, name: String): JSONObject? =
        snapshot(context)?.optJSONObject(name)

    fun digits(context: Context, value: Any): String =
        ThalabWidgetStore.digits(context, value)

    fun openAppText(context: Context): String =
        ThalabLocale.pick(context, "افتح الثعلب لتحديث البيانات", "Open Thalab to refresh")

    /** سطر هجري اليوم من أيام اللقطة الـ14، أو قسم الهجري، أو التاريخ. */
    fun hijriLine(context: Context): String {
        val today = ThalabWidgetStore.dayKey(0)
        val days = snapshot(context)?.optJSONArray("hijriDays")
        if (days != null) {
            for (i in 0 until days.length()) {
                val entry = days.optJSONObject(i) ?: continue
                if (entry.optString("day") == today) {
                    return hijriText(
                        context,
                        entry.optInt("hijriDay"),
                        entry.optString("monthName"),
                        entry.optInt("year")
                    )
                }
            }
        }
        val hijri = section(context, "hijri")
        val stale = snapshot(context)?.optString("day")
            ?.let { it.isNotEmpty() && it != today } ?: true
        if (hijri != null && !stale) {
            return hijriText(
                context,
                hijri.optInt("day"),
                hijri.optString("monthName"),
                hijri.optInt("year")
            )
        }
        return ThalabWidgetStore.dateLine(context)
    }

    private fun hijriText(
        context: Context,
        day: Int,
        monthName: String,
        year: Int
    ): String {
        if (day <= 0 || monthName.isEmpty()) {
            return ThalabWidgetStore.dateLine(context)
        }
        return ThalabLocale.pick(
            context,
            "${digits(context, day)} $monthName ${digits(context, year)}هـ",
            "$day $monthName $year AH"
        )
    }

    /**
     * وضع التطبيق الليلي/النهاري نفسه (app_theme_mode في تفضيلات
     * Flutter)، لا وضع النظام وحده: النظام يُستشار فقط إن اختار
     * المستخدم «حسب النظام» داخل التطبيق.
     */
    fun appDark(context: Context): Boolean {
        val mode = try {
            context.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            ).getString("flutter.app_theme_mode", "light")
        } catch (e: Exception) {
            "light"
        }
        return when (mode) {
            "dark" -> true
            "system" -> (context.resources.configuration.uiMode and
                Configuration.UI_MODE_NIGHT_MASK) ==
                Configuration.UI_MODE_NIGHT_YES
            else -> false
        }
    }

    /**
     * عائلة ألوان ويدجت الصلاة المعتمدة حسب الفرض القادم ووضع
     * التطبيق: فجر ليلي، شروق/مغرب غروب، ظهر/عصر نهاري (وليلي
     * ثانٍ إن كان وضع التطبيق داكنًا)، عشاء ليلي ثانٍ.
     * تعيد (الخلفية، هل هي النهارية الفاتحة؟).
     */
    fun prayerPalette(dark: Boolean, nextKey: String): Pair<Int, Boolean> =
        when (nextKey) {
            "fajr" -> R.drawable.widget_prayer_bg_night to false
            "sunrise", "maghrib" ->
                R.drawable.widget_prayer_bg_sunset to false
            "dhuhr", "asr" -> if (dark) {
                R.drawable.widget_prayer_bg_night2 to false
            } else {
                R.drawable.widget_prayer_bg_day to true
            }
            else -> R.drawable.widget_prayer_bg_night2 to false
        }

    /**
     * استمرارية صدقة جارية الفعلية اليوم بنفس منطق الشاشة: تبقى إن
     * كان آخر إتمام اليوم أو أمس، وتنقطع إن مرّ يوم كامل بلا إتمام —
     * تُحسب هنا من تاريخ آخر إتمام فتبقى صحيحة بعد منتصف الليل.
     * تعيد (الاستمرارية، أُتم اليوم؟).
     */
    fun sadaqahStreak(sadaqah: JSONObject?): Pair<Int, Boolean> {
        if (sadaqah == null) return 0 to false
        val stored = sadaqah.optInt("streak")
        val last = sadaqah.optString("lastDoneDate")
        val parts = last.split("-")
        if (stored <= 0 || parts.size != 3) return 0 to false
        val y = parts[0].toIntOrNull() ?: return 0 to false
        val m = parts[1].toIntOrNull() ?: return 0 to false
        val d = parts[2].toIntOrNull() ?: return 0 to false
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
        val gap = ((now.timeInMillis - then.timeInMillis) / 86400000L).toInt()
        return when (gap) {
            0 -> stored to true
            1 -> stored to false
            else -> 0 to false
        }
    }
}

// -----------------------------------------------------------------------------
// ويدجت الصلاة المجمعة الأولى 4×2 بالمقاس المعتمد 340×170 حرفيًا:
// عمود جانبي (ثعلب شفاف بلا أي خلفية فوق، تحديث دائري ↻ تحت)،
// مدينة وهجري، «الصلاة القادمة · الفرض وقته» وعدّاد، وست خلايا
// مواقيت والنشطة برتقالية. الألوان ديناميكية حسب الفرض القادم
// ووضع التطبيق الليلي/النهاري، وبعد العشاء يتظلل فجر الغد.
// -----------------------------------------------------------------------------
class ThalabPrayerNightWidgetReceiver : ThalabWidgetBase() {

    private val colIds = intArrayOf(
        R.id.w_c1, R.id.w_c2, R.id.w_c3, R.id.w_c4, R.id.w_c5, R.id.w_c6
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
        // المقاس المعتمد كاملًا؛ ارتفاع أصغر = نسخة مضغوطة بنفس
        // البنية والمسافات النسبية بلا تداخل ولا ضغط.
        val minHeight = manager.getAppWidgetOptions(appWidgetId)
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
        val views = RemoteViews(
            context.packageName,
            if (minHeight in 1 until 150) {
                R.layout.widget_prayer_night_compact
            } else {
                R.layout.widget_prayer_night
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
        )

        // اختصار تحديث يدوي دائري: تحديث فوري للبيانات والعدّاد
        // الآن بدل انتظار نبضة الدقيقة، فلا يظهر تأخير على الشاشة.
        // الثعلب فوقه شفاف بلا أي خلفية، ولمسه يحدّث كالزر.
        views.setTextViewText(R.id.w_refresh, "↻")
        val refreshAction =
            ThalabWidgetUpdater.action(context, "widget_refresh")
        views.setOnClickPendingIntent(R.id.w_refresh, refreshAction)
        views.setOnClickPendingIntent(R.id.w_fox, refreshAction)

        val city = N.snapshot(context)?.optString("locationLabel") ?: ""
        views.setTextViewText(
            R.id.w_city,
            "📍 " + city.ifEmpty {
                ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
            }
        )
        views.setTextViewText(R.id.w_hijri, N.hijriLine(context))

        val today = ThalabWidgetStore.todaySlots(context)
        val next = ThalabWidgetStore.nextSlot(context)

        // ألوان ديناميكية معتمدة: العائلة من الفرض القادم ووضع
        // التطبيق نفسه (لا النظام وحده إن اختلف عنه).
        val dark = N.appDark(context)
        val pal = ThalabWidgetTheme.palette(context)
        val (bg, isDay) = N.prayerPalette(dark, next?.key ?: "isha")
        val ink = if (isDay) 0xFF3A2A18.toInt() else 0xFFFFFFFF.toInt()
        val soft = if (isDay) 0xE63A2A18.toInt() else 0xEBFFFFFF.toInt()
        val cellInk = if (isDay) 0xD93A2A18.toInt() else 0xD9FFFFFF.toInt()
        views.setInt(R.id.w_root, "setBackgroundResource", bg)
        views.setTextColor(R.id.w_city, soft)
        views.setTextColor(R.id.w_hijri, soft)
        views.setTextColor(R.id.w_next_label, ink)
        views.setTextColor(R.id.w_chrono, ink)
        views.setTextColor(R.id.w_refresh, ink)
        views.setInt(
            R.id.w_refresh, "setBackgroundResource",
            if (isDay) R.drawable.widget_prayer_refresh_day_bg
            else R.drawable.widget_prayer_refresh_bg
        )

        if (next == null || today.isEmpty()) {
            views.setTextViewText(
                R.id.w_next_label,
                ThalabLocale.pick(context, "لا توجد مواقيت", "No prayer times")
            )
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            for (i in colIds.indices) {
                views.setViewVisibility(colIds[i], View.INVISIBLE)
            }
            return views
        }

        views.setTextViewText(
            R.id.w_next_label,
            ThalabLocale.pick(
                context,
                "الصلاة القادمة · ${next.name} " +
                    ThalabWidgetStore.timeText(context, next.atMs),
                "Next prayer · ${next.name} " +
                    ThalabWidgetStore.timeText(context, next.atMs)
            )
        )
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(views, R.id.w_chrono, next.atMs)

        for (i in colIds.indices) {
            val slot = today.getOrNull(i)
            if (slot == null) {
                views.setViewVisibility(colIds[i], View.INVISIBLE)
                continue
            }
            views.setViewVisibility(colIds[i], View.VISIBLE)
            // النشطة هي القادمة؛ وبعد العشاء القادمة فجر الغد
            // فيتظلل عمود الفجر نفسه.
            val active = slot.key == next.key
            views.setInt(
                colIds[i], "setBackgroundResource",
                when {
                    active -> pal.cellOnBg
                    isDay -> R.drawable.widget_prayer_cell_day_bg
                    else -> R.drawable.widget_prayer_cell_bg
                }
            )
            views.setTextViewText(nameIds[i], slot.name)
            // وقت الخلية بلا ص/م كما في التصور المعتمد.
            views.setTextViewText(
                timeIds[i],
                ThalabWidgetStore.timeText(context, slot.atMs)
                    .substringBeforeLast(' ')
            )
            views.setTextColor(
                nameIds[i],
                if (active) pal.onAccent else cellInk
            )
            views.setTextColor(
                timeIds[i],
                if (active) pal.onAccent else ink
            )
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// صدقة جارية 4×1: استمرارية يوم متتالٍ حقيقية من شاشة الصدقة نفسها،
// ودعوة بظهر الغيب، و«آمين» من الويدجت تُزامَن لعدّاد الجهاز المحلي
// فقط — لا جمع تبرعات ولا ادعاءات.
// -----------------------------------------------------------------------------
class ThalabSadaqahWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_sadaqah)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "sadaqah")
        )
        val sadaqah = N.section(context, "sadaqah")
        views.setTextViewText(
            R.id.w_title,
            sadaqah?.optString("title")?.ifEmpty { null }
                ?: ThalabLocale.pick(
                    context,
                    "صدقة جارية ودعوة بظهر الغيب",
                    "Ongoing charity & a prayer in absence"
                )
        )
        // شارة الاستمرارية: يوم متتالٍ أو دعوة لبدئها اليوم.
        val (streak, doneToday) = N.sadaqahStreak(sadaqah)
        views.setTextViewText(
            R.id.w_streak,
            when {
                streak > 0 && doneToday -> ThalabLocale.pick(
                    context,
                    "🌿 ${N.digits(context, streak)} يوم متتالٍ ✓",
                    "🌿 $streak-day streak ✓"
                )
                streak > 0 -> ThalabLocale.pick(
                    context,
                    "🌿 ${N.digits(context, streak)} يوم متتالٍ · أكمل اليوم",
                    "🌿 $streak-day streak · keep it today"
                )
                else -> ThalabLocale.pick(
                    context,
                    "🌿 ابدأ استمراريتك اليوم",
                    "🌿 Start your streak today"
                )
            }
        )
        views.setTextViewText(
            R.id.w_body,
            sadaqah?.optString("body")?.ifEmpty { null }
                ?: N.openAppText(context)
        )
        val count = (sadaqah?.optInt("count") ?: 0) +
            ThalabWidgetStore.ameenDelta(context)
        val total = sadaqah?.optInt("total") ?: 0
        views.setTextViewText(
            R.id.w_sub,
            listOf(
                if (total > 0) {
                    ThalabLocale.pick(
                        context,
                        "إجمالي ${N.digits(context, total)} يوم خير",
                        "$total days of good in total"
                    )
                } else {
                    ""
                },
                if (count > 0) {
                    ThalabLocale.pick(
                        context,
                        "قلت «آمين» ${N.digits(context, count)} مرة على هذا الجهاز",
                        "You said Ameen $count times on this device"
                    )
                } else {
                    ThalabLocale.pick(
                        context,
                        "اضغط آمين هنا أو افتح الصدقة",
                        "Tap Ameen here or open charity"
                    )
                }
            ).filter { it.isNotEmpty() }.joinToString(" · ")
        )
        views.setTextViewText(
            R.id.w_action,
            ThalabLocale.pick(context, "آمين", "Ameen")
        )
        views.setOnClickPendingIntent(
            R.id.w_action,
            ThalabWidgetUpdater.action(context, "sadaqah_ameen")
        )
        return views
    }
}
