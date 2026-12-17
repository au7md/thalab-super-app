package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar
import kotlin.math.cos
import kotlin.math.sin

// =============================================================================
// ويدجت الثعلب الـ15 الجديدة (مع ويدجتي الصلاة القائمتين = 17).
// كلها RemoteViews هادئة عاجية/ليلية، بياناتها لقطة حقيقية يدفعها
// التطبيق (WidgetSnapshotService) ومواقيت الصلاة المحفوظة،
// وتتحدث كل دقيقة وعند الصلاة القادمة. حدود بصدق: لا حركة معقدة،
// لا بوصلة حية (إبرة القبلة اتجاه من الشمال لا حساس)، صورة الذكرى
// مصغّرة اختارها التطبيق بإذن قائم وبلا صور مخفية/جيب أبدًا،
// والجيب مدخل مقفل لا يكشف أي محتوى أو عدّاد.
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

    fun card(
        context: Context,
        layout: Int,
        icon: Int,
        title: String,
        body: String,
        sub: String,
        payload: String,
        actionText: String? = null,
        actionPayload: String? = null,
        progress: Int = -1
    ): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, payload)
        )
        views.setImageViewResource(R.id.w_icon, icon)
        views.setTextViewText(R.id.w_title, title)
        views.setTextViewText(R.id.w_body, body)
        views.setTextViewText(R.id.w_sub, sub)
        views.setViewVisibility(
            R.id.w_sub, if (sub.isEmpty()) View.GONE else View.VISIBLE
        )
        if (progress >= 0) {
            views.setViewVisibility(R.id.w_progress, View.VISIBLE)
            views.setProgressBar(R.id.w_progress, 100, progress.coerceIn(0, 100), false)
        } else {
            views.setViewVisibility(R.id.w_progress, View.GONE)
        }
        if (actionText != null) {
            views.setViewVisibility(R.id.w_action, View.VISIBLE)
            views.setTextViewText(R.id.w_action, actionText)
            views.setOnClickPendingIntent(
                R.id.w_action,
                ThalabWidgetUpdater.openApp(context, actionPayload ?: payload)
            )
        } else {
            views.setViewVisibility(R.id.w_action, View.GONE)
        }
        return views
    }

    fun empty(
        context: Context,
        layout: Int,
        icon: Int,
        title: String,
        payload: String
    ): RemoteViews = card(
        context, layout, icon, title, openAppText(context), "", payload
    )

    fun adhkarKeyNow(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when {
            hour in 4..6 -> "istiqaz"
            hour in 7..14 -> "sabah"
            hour in 15..19 -> "masaa"
            else -> "nawm"
        }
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

    fun adhkarDayKey(): String {
        val c = Calendar.getInstance()
        return "${c.get(Calendar.YEAR)}-${c.get(Calendar.MONTH) + 1}-" +
            "${c.get(Calendar.DAY_OF_MONTH)}"
    }
}

// -----------------------------------------------------------------------------
// ذكر وقتك 2×2
// -----------------------------------------------------------------------------
class ThalabAdhkarWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val key = W.adhkarKeyNow()
        val section = W.section(context, "adhkar")?.optJSONObject(key)
            ?: return W.empty(
                context, R.layout.widget_card_tall, R.drawable.widget_ic_leaf,
                ThalabLocale.pick(context, "ذكر وقتك", "Dhikr of your time"), "adhkar:$key"
            )
        val title = section.optString("title")
        val items: JSONArray = section.optJSONArray("items") ?: JSONArray()
        val total = section.optInt("total", items.length())
        val done = W.adhkarDone(context, key, section.optInt("done"))
            .coerceIn(0, total)
        val finished = total == 0 || done >= total
        val item = if (finished) null else items.optJSONObject(done)
        val body = item?.optString("text")
            ?: ThalabLocale.pick(
                context,
                "أتممت أذكار هذا الوقت، تقبل الله منك",
                "You finished this time's adhkar"
            )
        val repeat = item?.optInt("count", 1) ?: 1
        val source = item?.optString("source") ?: ""
        val sub = buildString {
            append(
                ThalabLocale.pick(
                    context,
                    "${W.digits(context, done)} من ${W.digits(context, total)}",
                    "$done of $total"
                )
            )
            if (repeat > 1) {
                append(
                    ThalabLocale.pick(
                        context,
                        " · يُكرر ${W.digits(context, repeat)}",
                        " · repeat $repeat"
                    )
                )
            }
            if (source.isNotEmpty()) append(" · ").append(source)
        }
        val views = W.card(
            context, R.layout.widget_card_tall, R.drawable.widget_ic_leaf,
            title, body, sub, "adhkar:$key",
            actionText = if (finished) {
                ThalabLocale.pick(context, "افتح الأذكار", "Open adhkar")
            } else {
                ThalabLocale.pick(context, "التالي ←", "Next →")
            },
            progress = if (total > 0) done * 100 / total else 0
        )
        if (!finished) {
            views.setOnClickPendingIntent(
                R.id.w_action,
                ThalabWidgetUpdater.action(context, "adhkar_next", key)
            )
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// ورد اليوم والختمة 2×1
// -----------------------------------------------------------------------------
class ThalabWirdWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val wird = W.section(context, "wird")
            ?: return W.empty(
                context, R.layout.widget_card_wide, R.drawable.widget_ic_book,
                ThalabLocale.pick(context, "ورد اليوم", "Daily wird"), "wird"
            )
        val hasKhatma = wird.optBoolean("hasKhatma")
        val done = if (W.stale(context)) 0 else wird.optInt("done")
        val total = wird.optInt("total", 20).coerceAtLeast(1)
        val page = wird.optInt("currentPage", 1)
        val percent = wird.optInt("percent")
        val juz = wird.optInt("juz", 1)
        val body = if (hasKhatma) {
            ThalabLocale.pick(
                context,
                "${W.digits(context, done)} من ${W.digits(context, total)} صفحة · " +
                    "باقي ${W.digits(context, (total - done).coerceAtLeast(0))}",
                "$done of $total pages · ${(total - done).coerceAtLeast(0)} left"
            )
        } else {
            ThalabLocale.pick(
                context,
                "آخر صفحة ${W.digits(context, page)} — ابدأ ختمة",
                "Last page $page — start a khatma"
            )
        }
        val sub = ThalabLocale.pick(
            context,
            "الختمة ${W.digits(context, percent)}٪ · الجزء ${W.digits(context, juz)} · " +
                "صفحة ${W.digits(context, page)}",
            "Khatma $percent% · Juz $juz · Page $page"
        )
        return W.card(
            context, R.layout.widget_card_wide, R.drawable.widget_ic_book,
            ThalabLocale.pick(context, "ورد اليوم", "Daily wird"), body, sub, "wird",
            actionText = ThalabLocale.pick(context, "أكمل", "Continue"),
            progress = if (hasKhatma) done * 100 / total else percent
        )
    }
}

// -----------------------------------------------------------------------------
// سبحة سريعة 2×1: لمس البطاقة يعدّ، وزر الفتح للسبحة الكاملة
// -----------------------------------------------------------------------------
class ThalabTasbihWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val tasbih = W.section(context, "tasbih")
        val views = RemoteViews(context.packageName, R.layout.widget_tasbih)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.action(context, "tasbih_count")
        )
        views.setTextViewText(
            R.id.w_action, ThalabLocale.pick(context, "افتح السبحة", "Open tasbih")
        )
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.openApp(context, "tasbih")
        )
        if (tasbih == null) {
            views.setTextViewText(
                R.id.w_title, ThalabLocale.pick(context, "سبحة سريعة", "Quick tasbih")
            )
            views.setTextViewText(R.id.w_sub, W.openAppText(context))
            views.setTextViewText(R.id.w_big, W.digits(context, 0))
            return views
        }
        val target = tasbih.optInt("target", 33).coerceAtLeast(1)
        val open = tasbih.optBoolean("open")
        val delta = ThalabWidgetStore.tasbihDelta(context)
        val rawCount = tasbih.optInt("count") + delta
        val count = if (open) rawCount else rawCount % target
        val today = (if (W.stale(context)) 0 else tasbih.optInt("today")) + delta
        views.setTextViewText(R.id.w_title, tasbih.optString("phrase"))
        views.setTextViewText(
            R.id.w_sub,
            ThalabLocale.pick(
                context,
                "المس للعدّ · الهدف ${W.digits(context, target)} · " +
                    "اليوم ${W.digits(context, today)}",
                "Tap to count · Goal $target · Today $today"
            )
        )
        views.setTextViewText(R.id.w_big, W.digits(context, count))
        return views
    }
}

// -----------------------------------------------------------------------------
// القبلة 2×2: إبرة اتجاه من الشمال (لا حساس حي في RemoteViews)
// -----------------------------------------------------------------------------
class ThalabQiblaWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val qibla = W.section(context, "qibla")
        val views = RemoteViews(context.packageName, R.layout.widget_qibla)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "qibla")
        )
        if (qibla == null || !qibla.optBoolean("hasLocation")) {
            views.setTextViewText(
                R.id.w_title, ThalabLocale.pick(context, "القبلة", "Qibla")
            )
            views.setImageViewResource(R.id.w_image, R.drawable.widget_ic_compass)
            views.setTextViewText(
                R.id.w_sub,
                ThalabLocale.pick(
                    context,
                    "افتح القبلة لتحديد موقعك أولًا",
                    "Open Qibla to set your location first"
                )
            )
            return views
        }
        val bearing = qibla.optDouble("bearing", 0.0)
        val rounded = Math.round(bearing).toInt() % 360
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(
                context,
                "القبلة ${W.digits(context, rounded)}°",
                "Qibla $rounded°"
            )
        )
        views.setImageViewBitmap(R.id.w_image, needleBitmap(bearing))
        val direction = directionName(context, bearing)
        val place = qibla.optString("locationLabel")
        val distance = qibla.optInt("distanceKm")
        views.setTextViewText(
            R.id.w_sub,
            ThalabLocale.pick(
                context,
                "$direction من الشمال · $place · ${W.digits(context, distance)} كم للكعبة",
                "$direction from north · $place · $distance km to the Kaaba"
            )
        )
        return views
    }

    private fun directionName(context: Context, bearing: Double): String {
        val names = arrayOf(
            ThalabLocale.pick(context, "شمال", "North"),
            ThalabLocale.pick(context, "شمال شرق", "Northeast"),
            ThalabLocale.pick(context, "شرق", "East"),
            ThalabLocale.pick(context, "جنوب شرق", "Southeast"),
            ThalabLocale.pick(context, "جنوب", "South"),
            ThalabLocale.pick(context, "جنوب غرب", "Southwest"),
            ThalabLocale.pick(context, "غرب", "West"),
            ThalabLocale.pick(context, "شمال غرب", "Northwest")
        )
        val index = (((bearing + 22.5) % 360) / 45).toInt().coerceIn(0, 7)
        return names[index]
    }

    /** إبرة مرسومة بزاوية القبلة: حلقة هادئة، شمال معلّم، سهم برتقالي. */
    private fun needleBitmap(bearingDeg: Double): Bitmap {
        val size = 260
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val center = size / 2f
        val radius = size / 2f - 14f
        val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 5f
            color = 0xFFB8A88F.toInt()
        }
        canvas.drawCircle(center, center, radius, ring)
        // علامة الشمال أعلى الحلقة
        val north = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = 0xFF7A6A58.toInt()
        }
        canvas.drawCircle(center, center - radius, 8f, north)
        // سهم القبلة
        val rad = Math.toRadians(bearingDeg - 90.0)
        val tipX = center + (radius - 16f) * cos(rad).toFloat()
        val tipY = center + (radius - 16f) * sin(rad).toFloat()
        val arrow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 11f
            strokeCap = Paint.Cap.ROUND
            color = 0xFFC65B3C.toInt()
        }
        canvas.drawLine(center, center, tipX, tipY, arrow)
        val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = 0xFFC65B3C.toInt()
        }
        canvas.drawCircle(tipX, tipY, 13f, dot)
        canvas.drawCircle(center, center, 9f, north)
        return bitmap
    }
}

// -----------------------------------------------------------------------------
// التقويم الهجري 2×2
// -----------------------------------------------------------------------------
class ThalabHijriWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val days = W.snapshot(context)?.optJSONArray("hijriDays")
        val today = ThalabWidgetStore.dayKey(0)
        var entry: JSONObject? = null
        if (days != null) {
            for (i in 0 until days.length()) {
                val candidate = days.optJSONObject(i) ?: continue
                if (candidate.optString("day") == today) {
                    entry = candidate
                    break
                }
            }
        }
        entry = entry ?: W.section(context, "hijri")
        if (entry == null) {
            return W.empty(
                context, R.layout.widget_card_tall, R.drawable.widget_ic_calendar,
                ThalabLocale.pick(context, "التقويم الهجري", "Hijri calendar"), "calendar"
            )
        }
        val day = entry.optInt("hijriDay", entry.optInt("day"))
        val monthName = entry.optString("monthName")
        val year = entry.optInt("year")
        val eventTitle = entry.optString("nextEventTitle")
        val eventDays = entry.optInt("nextEventDays")
        val eventLine = when {
            eventTitle.isEmpty() -> ""
            eventDays <= 0 -> ThalabLocale.pick(
                context, "اليوم: $eventTitle", "Today: $eventTitle"
            )
            eventDays == 1 -> ThalabLocale.pick(
                context, "غدًا: $eventTitle", "Tomorrow: $eventTitle"
            )
            else -> ThalabLocale.pick(
                context,
                "الأقرب: $eventTitle بعد ${W.digits(context, eventDays)} يومًا",
                "Next: $eventTitle in $eventDays days"
            )
        }
        return W.card(
            context, R.layout.widget_card_tall, R.drawable.widget_ic_calendar,
            ThalabLocale.pick(context, "التقويم الهجري", "Hijri calendar"),
            ThalabLocale.pick(
                context,
                "${W.digits(context, day)} $monthName ${W.digits(context, year)}هـ",
                "$day $monthName $year AH"
            ),
            listOf(entry.optString("gregorianLine"), eventLine)
                .filter { it.isNotEmpty() }.joinToString("\n"),
            "calendar",
            actionText = ThalabLocale.pick(context, "افتح التقويم", "Open calendar")
        )
    }
}

// -----------------------------------------------------------------------------
// عدّاد رمضان 4×1: قبل الشهر عدّاد، وفيه إفطار/سحور من المواقيت
// -----------------------------------------------------------------------------
class ThalabRamadanWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val ramadan = W.section(context, "ramadan")
            ?: return W.empty(
                context, R.layout.widget_card_wide, R.drawable.widget_ic_moon,
                ThalabLocale.pick(context, "عدّاد رمضان", "Ramadan countdown"), "ramadan"
            )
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
            return W.card(
                context, R.layout.widget_card_wide, R.drawable.widget_ic_moon,
                ThalabLocale.pick(context, "عدّاد رمضان", "Ramadan countdown"),
                ThalabLocale.pick(
                    context,
                    "باقي على رمضان ${W.digits(context, daysUntil.coerceAtLeast(0))} يومًا",
                    "${daysUntil.coerceAtLeast(0)} days until Ramadan"
                ),
                ThalabLocale.pick(
                    context,
                    "اللهم بلّغنا رمضان · اضغط لفتح ركن رمضان",
                    "Tap to open the Ramadan corner"
                ),
                "ramadan",
                actionText = ThalabLocale.pick(context, "ركن رمضان", "Ramadan")
            )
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
        return W.card(
            context, R.layout.widget_card_wide, R.drawable.widget_ic_moon,
            ThalabLocale.pick(
                context,
                "رمضان ${W.digits(context, hijriDay)}",
                "Ramadan $hijriDay"
            ),
            body,
            ThalabLocale.pick(
                context,
                "تقبل الله صيامك · اضغط لفتح ركن رمضان",
                "Tap to open the Ramadan corner"
            ),
            "ramadan",
            actionText = ThalabLocale.pick(context, "ركن رمضان", "Ramadan")
        )
    }
}

// -----------------------------------------------------------------------------
// ذكرى من المعرض 2×2: صورة مصغّرة اختارها التطبيق، بلا مخفية/جيب
// -----------------------------------------------------------------------------
class ThalabMemoryWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_memory)
        views.setOnClickPendingIntent(
            R.id.w_root,
            ThalabWidgetUpdater.openApp(context, "gallery:memories")
        )
        views.setTextViewText(
            R.id.w_title, ThalabLocale.pick(context, "ذكرى اليوم", "Memory of the day")
        )
        val memory = W.section(context, "memory")
        val imagePath = memory?.optString("imagePath") ?: ""
        val count = memory?.optInt("count") ?: 0
        val yearsAgo = memory?.optInt("yearsAgo") ?: 0
        val bitmap = if (!W.stale(context) && imagePath.isNotEmpty()) {
            decodeScaled(File(imagePath), 600)
        } else {
            null
        }
        if (bitmap != null && count > 0) {
            views.setImageViewBitmap(R.id.w_image, bitmap)
            val years = when (yearsAgo) {
                1 -> ThalabLocale.pick(context, "منذ سنة", "1 year ago")
                2 -> ThalabLocale.pick(context, "منذ سنتين", "2 years ago")
                else -> ThalabLocale.pick(
                    context,
                    "منذ ${W.digits(context, yearsAgo)} سنوات",
                    "$yearsAgo years ago"
                )
            }
            views.setTextViewText(
                R.id.w_sub,
                ThalabLocale.pick(
                    context,
                    "$years · ${W.digits(context, count)} صورة في مثل هذا اليوم",
                    "$years · $count photos on this day"
                )
            )
        } else {
            views.setImageViewResource(R.id.w_image, R.drawable.widget_ic_image)
            views.setTextViewText(
                R.id.w_sub,
                when {
                    memory == null || W.stale(context) -> W.openAppText(context)
                    !memory.optBoolean("hasPermission") -> ThalabLocale.pick(
                        context,
                        "افتح المعرض واسمح بالصور لتظهر ذكرياتك",
                        "Open Gallery and allow photos to see memories"
                    )
                    else -> ThalabLocale.pick(
                        context,
                        "لا ذكريات في مثل هذا اليوم من سنوات سابقة",
                        "No memories on this day in past years"
                    )
                }
            )
        }
        return views
    }

    private fun decodeScaled(file: File, maxSide: Int): Bitmap? {
        if (!file.exists()) return null
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            var sample = 1
            while (bounds.outWidth / (sample * 2) >= maxSide ||
                bounds.outHeight / (sample * 2) >= maxSide
            ) {
                sample *= 2
            }
            BitmapFactory.decodeFile(
                file.absolutePath,
                BitmapFactory.Options().apply { inSampleSize = sample }
            )
        } catch (e: Exception) {
            null
        }
    }
}

// -----------------------------------------------------------------------------
// الصوتيات 2×2: تشغيل/إيقاف وتقديم ١٠ ثوانٍ
// -----------------------------------------------------------------------------
class ThalabMusicWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val music = W.section(context, "music")
        val views = RemoteViews(context.packageName, R.layout.widget_music)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "music")
        )
        views.setTextViewText(
            R.id.w_title, ThalabLocale.pick(context, "الصوتيات", "Audio")
        )
        val title = music?.optString("title") ?: ""
        val playing = music?.optBoolean("playing") ?: false
        views.setTextViewText(
            R.id.w_body,
            title.ifEmpty {
                ThalabLocale.pick(context, "لا مقطع بعد", "No track yet")
            }
        )
        val subtitle = music?.optString("subtitle") ?: ""
        views.setTextViewText(
            R.id.w_sub,
            listOf(
                subtitle,
                if (playing) ThalabLocale.pick(context, "يُشغَّل الآن", "Playing now")
                else ThalabLocale.pick(context, "متوقف", "Paused")
            ).filter { it.isNotEmpty() }.joinToString(" · ")
        )
        views.setTextViewText(
            R.id.w_action,
            if (playing) ThalabLocale.pick(context, "❚❚ إيقاف", "❚❚ Pause")
            else ThalabLocale.pick(context, "▶ تشغيل", "▶ Play")
        )
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.action(context, "music_toggle")
        )
        views.setTextViewText(
            R.id.w_action2,
            ThalabLocale.pick(context, "+${W.digits(context, 10)}ث", "+10s")
        )
        views.setOnClickPendingIntent(
            R.id.w_action2, ThalabWidgetUpdater.action(context, "music_ff")
        )
        return views
    }
}

// -----------------------------------------------------------------------------
// واحة التركيز 2×1
// -----------------------------------------------------------------------------
class ThalabFocusWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val focus = W.section(context, "focus")
            ?: return W.empty(
                context, R.layout.widget_card_wide, R.drawable.widget_ic_target,
                ThalabLocale.pick(context, "واحة التركيز", "Focus oasis"), "pomodoro"
            )
        val deadline = focus.optLong("deadlineMs")
        val running = focus.optBoolean("running") &&
            deadline > System.currentTimeMillis()
        val minutes = if (W.stale(context)) 0 else focus.optInt("todayMinutes")
        val sessions = if (W.stale(context)) 0 else focus.optInt("todaySessions")
        val goal = focus.optInt("goalMinutes", 60).coerceAtLeast(1)
        val workMin = focus.optInt("workMin", 25)
        val body: String
        val sub: String
        if (running) {
            val remainMin =
                ((deadline - System.currentTimeMillis()) / 60000L).coerceAtLeast(0)
            body = ThalabLocale.pick(
                context,
                "جلسة جارية · باقي ${W.digits(context, remainMin)} دقيقة",
                "Session running · $remainMin min left"
            )
            sub = ThalabLocale.pick(
                context,
                "اليوم ${W.digits(context, minutes)} دقيقة تركيز",
                "$minutes focus minutes today"
            )
        } else {
            body = ThalabLocale.pick(
                context,
                "${W.digits(context, sessions)} جلسة · ${W.digits(context, minutes)} دقيقة اليوم",
                "$sessions sessions · $minutes minutes today"
            )
            sub = ThalabLocale.pick(
                context,
                "هدف اليوم ${W.digits(context, goal)} دقيقة",
                "Today's goal $goal minutes"
            )
        }
        return W.card(
            context, R.layout.widget_card_wide, R.drawable.widget_ic_target,
            ThalabLocale.pick(context, "واحة التركيز", "Focus oasis"), body, sub,
            "pomodoro",
            actionText = if (running) {
                ThalabLocale.pick(context, "افتح الواحة", "Open oasis")
            } else {
                ThalabLocale.pick(
                    context,
                    "ابدأ ${W.digits(context, workMin)} دقيقة",
                    "Start $workMin min"
                )
            },
            actionPayload = if (running) "pomodoro" else "pomodoro:start",
            progress = minutes * 100 / goal
        )
    }
}

// -----------------------------------------------------------------------------
// جيب الثعلب السري 2×1: مدخل مقفل فقط، لا محتوى ولا عدّادات
// -----------------------------------------------------------------------------
class ThalabPocketWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews = W.card(
        context, R.layout.widget_card_wide, R.drawable.widget_ic_lock,
        ThalabLocale.pick(context, "جيب الثعلب السري", "Fox secret pocket"),
        ThalabLocale.pick(context, "مقفل", "Locked"),
        ThalabLocale.pick(
            context,
            "المس للفتح بالبصمة أو الرقم السري",
            "Tap to open with fingerprint or PIN"
        ),
        "pocket",
        actionText = ThalabLocale.pick(context, "افتح الجيب", "Open pocket")
    )
}

// -----------------------------------------------------------------------------
// اختصارات سريعة 4×1
// -----------------------------------------------------------------------------
class ThalabShortcutsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_shortcuts)
        val items = listOf(
            Triple(
                R.id.w_s1, R.id.w_s1_label,
                ThalabLocale.pick(context, "المصحف", "Mushaf") to "mushaf"
            ),
            Triple(
                R.id.w_s2, R.id.w_s2_label,
                ThalabLocale.pick(context, "الأذكار", "Adhkar") to "adhkar:${W.adhkarKeyNow()}"
            ),
            Triple(
                R.id.w_s3, R.id.w_s3_label,
                ThalabLocale.pick(context, "القبلة", "Qibla") to "qibla"
            ),
            Triple(
                R.id.w_s4, R.id.w_s4_label,
                "QR" to "qr"
            )
        )
        for ((rootId, labelId, labelPayload) in items) {
            views.setTextViewText(labelId, labelPayload.first)
            views.setOnClickPendingIntent(
                rootId,
                ThalabWidgetUpdater.openApp(context, labelPayload.second)
            )
        }
        return views
    }
}

// -----------------------------------------------------------------------------
// ركن الطلاب 2×2: أقرب امتحان ومهام اليوم بإنجاز من الويدجت
// -----------------------------------------------------------------------------
class ThalabStudentsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val students = W.section(context, "students")
        val views = RemoteViews(context.packageName, R.layout.widget_students)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "students")
        )
        views.setTextViewText(
            R.id.w_title, ThalabLocale.pick(context, "ركن الطلاب", "Student hub")
        )
        if (students == null) {
            views.setTextViewText(R.id.w_body, W.openAppText(context))
            views.setViewVisibility(R.id.w_task1_row, View.GONE)
            views.setViewVisibility(R.id.w_task2_row, View.GONE)
            views.setTextViewText(R.id.w_sub, "")
            return views
        }
        val examName = students.optString("examName")
        val examDays = students.optInt("examDays", -1)
        views.setTextViewText(
            R.id.w_body,
            when {
                examName.isEmpty() -> ThalabLocale.pick(
                    context, "لا امتحان قادم", "No upcoming exam"
                )
                examDays <= 0 -> ThalabLocale.pick(
                    context, "$examName · اليوم", "$examName · today"
                )
                examDays == 1 -> ThalabLocale.pick(
                    context, "$examName · غدًا", "$examName · tomorrow"
                )
                else -> ThalabLocale.pick(
                    context,
                    "$examName · بعد ${W.digits(context, examDays)} أيام",
                    "$examName · in $examDays days"
                )
            }
        )
        val tasks = if (W.stale(context)) JSONArray()
        else students.optJSONArray("tasks") ?: JSONArray()
        val pending = ThalabWidgetStore.studentPending(context)
        var doneCount = 0
        val rows = listOf(
            Triple(R.id.w_task1_row, R.id.w_task1, R.id.w_task1_check),
            Triple(R.id.w_task2_row, R.id.w_task2, R.id.w_task2_check)
        )
        for ((index, row) in rows.withIndex()) {
            val task = tasks.optJSONObject(index)
            if (task == null) {
                views.setViewVisibility(row.first, View.GONE)
                continue
            }
            val text = task.optString("text")
            val done = task.optBoolean("done") xor pending.contains(text)
            if (done) doneCount++
            views.setViewVisibility(row.first, View.VISIBLE)
            views.setTextViewText(row.second, text)
            views.setTextViewText(row.third, if (done) "✓" else "○")
            views.setOnClickPendingIntent(
                row.third,
                ThalabWidgetUpdater.action(context, "student_toggle", text)
            )
        }
        // إنجاز باقي المهام بعد أول مهمتين يدخل العدد أيضًا.
        for (i in 2 until tasks.length()) {
            val task = tasks.optJSONObject(i) ?: continue
            val done = task.optBoolean("done") xor
                pending.contains(task.optString("text"))
            if (done) doneCount++
        }
        views.setTextViewText(
            R.id.w_sub,
            if (tasks.length() == 0) {
                ThalabLocale.pick(context, "لا مهام اليوم", "No tasks today")
            } else {
                ThalabLocale.pick(
                    context,
                    "أنجزت ${W.digits(context, doneCount)} من " +
                        "${W.digits(context, tasks.length())} مهام اليوم",
                    "$doneCount of ${tasks.length()} tasks done today"
                )
            }
        )
        return views
    }
}

// -----------------------------------------------------------------------------
// آية اليوم 2×2 بمصدرها
// -----------------------------------------------------------------------------
class ThalabVerseWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val verses = W.snapshot(context)?.optJSONArray("verses")
        val today = ThalabWidgetStore.dayKey(0)
        var entry: JSONObject? = null
        if (verses != null) {
            for (i in 0 until verses.length()) {
                val candidate = verses.optJSONObject(i) ?: continue
                if (candidate.optString("day") == today) {
                    entry = candidate
                    break
                }
            }
            entry = entry ?: verses.optJSONObject(0)
        }
        if (entry == null) {
            return W.empty(
                context, R.layout.widget_card_tall, R.drawable.widget_ic_sparkle,
                ThalabLocale.pick(context, "آية اليوم", "Verse of the day"), "mushaf"
            )
        }
        val payload = "verse:${entry.optInt("surah")}:${entry.optInt("verse")}"
        return W.card(
            context, R.layout.widget_card_tall, R.drawable.widget_ic_sparkle,
            ThalabLocale.pick(context, "آية اليوم", "Verse of the day"),
            "﴿" + entry.optString("text") + "﴾",
            entry.optString("source"),
            payload,
            actionText = ThalabLocale.pick(context, "افتح في المصحف", "Open in Mushaf")
        )
    }
}

// -----------------------------------------------------------------------------
// النسخ الاحتياطي 2×1
// -----------------------------------------------------------------------------
class ThalabBackupWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val backup = W.section(context, "backup")
        val atMs = backup?.optLong("atMs") ?: 0L
        val encrypted = backup?.optBoolean("encrypted") ?: false
        val body: String
        val sub: String
        if (atMs <= 0L) {
            body = ThalabLocale.pick(context, "لا نسخة بعد", "No backup yet")
            sub = ThalabLocale.pick(
                context,
                "اصنع أول نسخة احتياطية من هنا",
                "Make your first backup"
            )
        } else {
            val days = ((System.currentTimeMillis() - atMs) / 86400000L)
                .coerceAtLeast(0)
            body = when {
                days == 0L -> ThalabLocale.pick(
                    context, "آخر نسخة اليوم", "Last backup today"
                )
                days == 1L -> ThalabLocale.pick(
                    context, "آخر نسخة منذ يوم", "Last backup 1 day ago"
                )
                days == 2L -> ThalabLocale.pick(
                    context, "آخر نسخة منذ يومين", "Last backup 2 days ago"
                )
                else -> ThalabLocale.pick(
                    context,
                    "آخر نسخة منذ ${W.digits(context, days)} أيام",
                    "Last backup $days days ago"
                )
            }
            sub = if (encrypted) {
                ThalabLocale.pick(context, "مشفرة ✓", "Encrypted ✓")
            } else {
                ThalabLocale.pick(context, "غير مشفرة", "Not encrypted")
            }
        }
        return W.card(
            context, R.layout.widget_card_wide, R.drawable.widget_ic_backup,
            ThalabLocale.pick(context, "النسخ الاحتياطي", "Backup"), body, sub, "backup",
            actionText = ThalabLocale.pick(context, "افتح", "Open")
        )
    }
}

// -----------------------------------------------------------------------------
// رفيقي اليوم 2×1: خطوتك الجاية
// -----------------------------------------------------------------------------
class ThalabRafiqiWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val rafiqi = W.section(context, "rafiqi")
        if (rafiqi == null || W.stale(context)) {
            return W.empty(
                context, R.layout.widget_card_wide, R.drawable.widget_ic_mosque,
                ThalabLocale.pick(context, "خطوتك الجاية", "Your next step"), "rafiqi"
            )
        }
        val nextTitle = rafiqi.optString("nextStepTitle")
        val done = rafiqi.optInt("doneSteps")
        val total = rafiqi.optInt("totalSteps", 5)
        val body = nextTitle.ifEmpty {
            ThalabLocale.pick(
                context,
                "أتممت خطوات يومك، تقبل الله منك",
                "You finished today's steps"
            )
        }
        val sub = listOf(
            rafiqi.optString("nextStepSub"),
            ThalabLocale.pick(
                context,
                "${W.digits(context, done)} من ${W.digits(context, total)} خطوات",
                "$done of $total steps"
            )
        ).filter { it.isNotEmpty() }.joinToString(" · ")
        return W.card(
            context, R.layout.widget_card_wide, R.drawable.widget_ic_mosque,
            ThalabLocale.pick(context, "خطوتك الجاية", "Your next step"), body, sub,
            "rafiqi",
            actionText = ThalabLocale.pick(context, "افتح رفيقي", "Open companion"),
            progress = if (total > 0) done * 100 / total else 0
        )
    }
}

// -----------------------------------------------------------------------------
// أفعال داخل الويدجت
// -----------------------------------------------------------------------------
class ThalabWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("widget_action") ?: return
        val extra = intent.getStringExtra("widget_extra") ?: ""
        when (name) {
            "tasbih_count" -> {
                ThalabWidgetStore.addTasbihDelta(context, 1)
                vibrateUnlessSilent(context)
            }
            "adhkar_next" -> {
                val key = extra.ifEmpty { W.adhkarKeyNow() }
                val section = W.section(context, "adhkar")
                    ?.optJSONObject(key)
                val total = section?.optInt("total") ?: 0
                val done = W.adhkarDone(
                    context, key, section?.optInt("done") ?: 0
                )
                if (total > 0 && done < total) {
                    ThalabWidgetStore.setAdhkarPending(
                        context, key, done + 1, W.adhkarDayKey()
                    )
                }
            }
            "prayer_mute" -> {
                val parts = extra.split("|")
                if (parts.size == 2) {
                    ThalabWidgetStore.togglePrayerMutedOnce(
                        context, parts[0], parts[1]
                    )
                }
            }
            "music_toggle" -> musicAction(
                context, "THALAB_MEDIA_PLAY_PAUSE", "music:play"
            )
            "music_ff" -> musicAction(
                context, "THALAB_MEDIA_FAST_FORWARD", "music:ff"
            )
            "student_toggle" -> {
                if (extra.isNotEmpty()) {
                    ThalabWidgetStore.addStudentToggle(context, extra)
                }
            }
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

    /** اهتزاز عدّة خفيف إلا لو وضع السبحة صامتًا في التطبيق. */
    private fun vibrateUnlessSilent(context: Context) {
        try {
            val feel = context
                .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getLong("flutter.tasbih_feel_mode", 1L)
            if (feel == 2L) return
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE)
                    as? VibratorManager)?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            } ?: return
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(
                    VibrationEffect.createOneShot(25, VibrationEffect.DEFAULT_AMPLITUDE)
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(25)
            }
        } catch (e: Exception) {
            // اهتزاز فاشل لا يوقف العدّ
        }
    }
}
