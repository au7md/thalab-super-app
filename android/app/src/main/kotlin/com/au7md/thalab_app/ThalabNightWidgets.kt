package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

// =============================================================================
// حزمة «ليلي» العريضة الداكنة (كحلي وذهبي) فوق الـ17 القائمة = 21:
// مواقيت عريضة بعدّاد كبير وستة مواقيت بأيقونات والنشطة مميزة،
// عدّاد رمضان عريض، ذكر عريض، وصدقة جارية (دعوة بظهر الغيب فقط —
// لا جمع تبرعات ولا ادعاءات، والعدّاد عدّات «آمين» على هذا الجهاز).
// البيانات حقيقية من مواقيت الصلاة المحفوظة ولقطة الويدجت نفسها،
// والتحديث نبضة الدقيقة القائمة + Chronometer من النظام، فلا
// مؤقّت ثانية ولا استنزاف بطارية إضافي.
// =============================================================================

private object N {
    fun snapshot(context: Context): JSONObject? =
        ThalabWidgetStore.snapshot(context)

    fun section(context: Context, name: String): JSONObject? =
        snapshot(context)?.optJSONObject(name)

    fun stale(context: Context): Boolean {
        val day = snapshot(context)?.optString("day") ?: return true
        return day.isNotEmpty() && day != ThalabWidgetStore.dayKey(0)
    }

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
        if (hijri != null && !stale(context)) {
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

    fun adhkarKeyNow(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when {
            hour in 4..6 -> "istiqaz"
            hour in 7..14 -> "sabah"
            hour in 15..19 -> "masaa"
            else -> "nawm"
        }
    }

    fun adhkarDayKey(): String {
        val c = Calendar.getInstance()
        return "${c.get(Calendar.YEAR)}-${c.get(Calendar.MONTH) + 1}-" +
            "${c.get(Calendar.DAY_OF_MONTH)}"
    }

    /** تقدّم قسم أذكار: لقطة اليوم أو فعل «التالي» الراجع الأحدث. */
    fun adhkarDone(context: Context, key: String, snapshotDone: Int): Int {
        var done = if (stale(context)) 0 else snapshotDone
        val pending = ThalabWidgetStore.adhkarPending(context)
        if (pending != null && pending.first == key &&
            pending.third == adhkarDayKey()
        ) {
            done = maxOf(done, pending.second)
        }
        return done
    }

    /** إزاحة أيام من يوم حساب اللقطة، لعدّاد رمضان بعد منتصف الليل. */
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
}

// -----------------------------------------------------------------------------
// مواقيت ليلية عريضة 4×2: «الفجر خلال ٨:٥٨:٤٨» وستة مواقيت بأيقونات
// -----------------------------------------------------------------------------
class ThalabPrayerNightWidgetReceiver : ThalabWidgetBase() {

    private val colIds = intArrayOf(
        R.id.w_c1, R.id.w_c2, R.id.w_c3, R.id.w_c4, R.id.w_c5, R.id.w_c6
    )
    private val iconIds = intArrayOf(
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

    private fun iconFor(key: String): Int = when (key) {
        "fajr" -> R.drawable.widget_ic_prayer_fajr
        "sunrise" -> R.drawable.widget_ic_prayer_sunrise
        "dhuhr" -> R.drawable.widget_ic_prayer_dhuhr
        "asr" -> R.drawable.widget_ic_prayer_asr
        "maghrib" -> R.drawable.widget_ic_prayer_maghrib
        "isha" -> R.drawable.widget_ic_prayer_isha
        else -> R.drawable.widget_ic_mosque
    }

    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        // تحجيم حقيقي: ارتفاع صغير = نسخة مضغوطة بنفس المعرفات.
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

        val city = N.snapshot(context)?.optString("locationLabel") ?: ""
        views.setTextViewText(
            R.id.w_city,
            city.ifEmpty {
                ThalabLocale.pick(context, "مواقيت الصلاة", "Prayer times")
            }
        )
        views.setTextViewText(R.id.w_hijri, N.hijriLine(context))

        val today = ThalabWidgetStore.todaySlots(context)
        val next = ThalabWidgetStore.nextSlot(context)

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
            ThalabLocale.pick(context, "${next.name} خلال", "${next.name} in")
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
            // فيُميَّز عمود الفجر نفسه.
            val active = slot.key == next.key
            views.setInt(
                colIds[i], "setBackgroundResource",
                if (active) R.drawable.widget_night_chip_bg else 0
            )
            views.setImageViewResource(iconIds[i], iconFor(slot.key))
            views.setInt(iconIds[i], "setImageAlpha", if (active) 255 else 165)
            views.setTextViewText(nameIds[i], slot.name)
            views.setTextViewText(
                timeIds[i], ThalabWidgetStore.timeText(context, slot.atMs)
            )
            views.setTextColor(
                nameIds[i],
                if (active) 0xFFFFD48A.toInt() else 0xD9FFFFFF.toInt()
            )
            views.setTextColor(
                timeIds[i],
                if (active) 0xFFFFD48A.toInt() else 0xFFFFFFFF.toInt()
            )
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// عدّاد رمضان ليلي عريض 4×1: أيام كبيرة، وفي الشهر عدّاد إفطار/سحور
// -----------------------------------------------------------------------------
class ThalabRamadanNightWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_ramadan_night)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "ramadan")
        )
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(context, "عدّاد رمضان", "Ramadan countdown")
        )
        val ramadan = N.section(context, "ramadan")
        if (ramadan == null) {
            views.setTextViewText(R.id.w_body, N.openAppText(context))
            views.setTextViewText(R.id.w_sub, "")
            views.setTextViewText(R.id.w_big, "—")
            views.setViewVisibility(R.id.w_big, View.VISIBLE)
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            return views
        }
        val diff = N.dayDiffFromSnapshot(context)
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
            views.setTextViewText(
                R.id.w_body,
                ThalabLocale.pick(
                    context, "يومًا على رمضان", "days until Ramadan"
                )
            )
            views.setTextViewText(
                R.id.w_sub,
                ThalabLocale.pick(
                    context,
                    "اللهم بلّغنا رمضان · اضغط لفتح ركن رمضان",
                    "Tap to open the Ramadan corner"
                )
            )
            views.setTextViewText(
                R.id.w_big, N.digits(context, daysUntil.coerceAtLeast(0))
            )
            views.setViewVisibility(R.id.w_big, View.VISIBLE)
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            return views
        }
        // داخل الشهر: الإفطار مغرب اليوم والسحور فجر الغد من
        // المواقيت المحفوظة، والعدّاد Chronometer من النظام.
        val slots = ThalabWidgetStore.slots(context)
        val now = System.currentTimeMillis()
        val maghrib = slots.firstOrNull { it.key == "maghrib" && it.atMs > now }
        val fajr = slots.firstOrNull { it.key == "fajr" && it.atMs > now }
        val nextIsIftar = maghrib != null &&
            (fajr == null || maghrib.atMs < fajr.atMs)
        val target = if (nextIsIftar) maghrib else fajr
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(
                context,
                "رمضان ${N.digits(context, hijriDay)}",
                "Ramadan $hijriDay"
            )
        )
        if (target == null) {
            views.setTextViewText(R.id.w_body, N.openAppText(context))
            views.setTextViewText(R.id.w_sub, "")
            views.setTextViewText(R.id.w_big, "—")
            views.setViewVisibility(R.id.w_big, View.VISIBLE)
            views.setViewVisibility(R.id.w_chrono, View.GONE)
            return views
        }
        val label = if (nextIsIftar) {
            ThalabLocale.pick(context, "الإفطار", "Iftar")
        } else {
            ThalabLocale.pick(context, "السحور", "Suhoor")
        }
        views.setTextViewText(
            R.id.w_body,
            ThalabLocale.pick(
                context, "$label خلال", "$label in"
            )
        )
        views.setTextViewText(
            R.id.w_sub,
            ThalabLocale.pick(
                context,
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)} · " +
                    "تقبل الله صيامك",
                "$label ${ThalabWidgetStore.timeText(context, target.atMs)}"
            )
        )
        views.setViewVisibility(R.id.w_big, View.GONE)
        views.setViewVisibility(R.id.w_chrono, View.VISIBLE)
        ThalabWidgetUpdater.bindCountdown(views, R.id.w_chrono, target.atMs)
        return views
    }
}

// -----------------------------------------------------------------------------
// ذكر ليلي عريض 4×2: ذكر وقتك بخط كبير و«التالي» من الويدجت
// -----------------------------------------------------------------------------
class ThalabDhikrNightWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val key = N.adhkarKeyNow()
        val views = RemoteViews(context.packageName, R.layout.widget_dhikr_night)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "adhkar:$key")
        )
        val section = N.section(context, "adhkar")?.optJSONObject(key)
        if (section == null) {
            views.setTextViewText(
                R.id.w_title,
                ThalabLocale.pick(context, "ذكر وقتك", "Dhikr of your time")
            )
            views.setTextViewText(R.id.w_body, N.openAppText(context))
            views.setTextViewText(R.id.w_sub, "")
            views.setViewVisibility(R.id.w_action, View.GONE)
            views.setViewVisibility(R.id.w_progress, View.GONE)
            return views
        }
        val items = section.optJSONArray("items")
        val total = section.optInt("total", items?.length() ?: 0)
        val done = N.adhkarDone(context, key, section.optInt("done"))
            .coerceIn(0, total)
        val finished = total == 0 || done >= total
        val item = if (finished) null else items?.optJSONObject(done)
        views.setTextViewText(R.id.w_title, section.optString("title"))
        views.setTextViewText(
            R.id.w_body,
            item?.optString("text") ?: ThalabLocale.pick(
                context,
                "أتممت أذكار هذا الوقت، تقبل الله منك",
                "You finished this time's adhkar"
            )
        )
        val repeat = item?.optInt("count", 1) ?: 1
        val source = item?.optString("source") ?: ""
        views.setTextViewText(
            R.id.w_sub,
            buildString {
                append(
                    ThalabLocale.pick(
                        context,
                        "${N.digits(context, done)} من ${N.digits(context, total)}",
                        "$done of $total"
                    )
                )
                if (repeat > 1) {
                    append(
                        ThalabLocale.pick(
                            context,
                            " · يُكرر ${N.digits(context, repeat)}",
                            " · repeat $repeat"
                        )
                    )
                }
                if (source.isNotEmpty()) append(" · ").append(source)
            }
        )
        views.setViewVisibility(R.id.w_progress, View.VISIBLE)
        views.setProgressBar(
            R.id.w_progress, 100,
            if (total > 0) done * 100 / total else 0, false
        )
        views.setViewVisibility(R.id.w_action, View.VISIBLE)
        views.setTextViewText(
            R.id.w_action,
            if (finished) {
                ThalabLocale.pick(context, "افتح الأذكار", "Open adhkar")
            } else {
                ThalabLocale.pick(context, "التالي ←", "Next →")
            }
        )
        views.setOnClickPendingIntent(
            R.id.w_action,
            if (finished) {
                ThalabWidgetUpdater.openApp(context, "adhkar:$key")
            } else {
                ThalabWidgetUpdater.action(context, "adhkar_next", key)
            }
        )
        return views
    }
}

// -----------------------------------------------------------------------------
// صدقة جارية 4×1: دعوة بظهر الغيب وعدّات «آمين» على هذا الجهاز فقط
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
        views.setTextViewText(
            R.id.w_body,
            sadaqah?.optString("body")?.ifEmpty { null }
                ?: N.openAppText(context)
        )
        val count = sadaqah?.optInt("count") ?: 0
        views.setTextViewText(
            R.id.w_sub,
            if (count > 0) {
                ThalabLocale.pick(
                    context,
                    "قلت «آمين» ${N.digits(context, count)} مرة على هذا الجهاز",
                    "You said Ameen $count times on this device"
                )
            } else {
                ThalabLocale.pick(
                    context,
                    "اضغط وقل آمين",
                    "Tap and say Ameen"
                )
            }
        )
        views.setTextViewText(
            R.id.w_action,
            ThalabLocale.pick(context, "آمين", "Ameen")
        )
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.openApp(context, "sadaqah")
        )
        return views
    }
}
