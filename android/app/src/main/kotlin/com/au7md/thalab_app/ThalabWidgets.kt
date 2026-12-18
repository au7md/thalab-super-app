package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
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
import java.util.Calendar
import kotlin.math.cos
import kotlin.math.sin

// =============================================================================
// ويدجت الثعلب بعد إعادة التعيين (10 فقط): المعلّمة — مواقيت ليلية
// (في ThalabNightWidgets)، رفيقي اليوم، ذكر وقتك وسبحة مدمجة،
// قبلة وتقويم مدمجة، صوتيات، صدقة جارية، اختصارات صوتيات/معرض/مصحف —
// والباقية كما هي بلا توسع: صلاة قادمة مصغرة، رمضان، اختصارات عامة.
// كلها RemoteViews، بياناتها لقطة حقيقية يدفعها التطبيق
// (WidgetSnapshotService) ومواقيت الصلاة المحفوظة، وتتحدث كل دقيقة
// وعند الصلاة القادمة. حدود بصدق: لا بوصلة حية (إبرة القبلة اتجاه
// من الشمال لا حساس)، ولا صور معرض ولا محتوى جيب في أي ويدجت.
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
        ThalabWidgetTheme.apply(
            views, context,
            inkIds = intArrayOf(R.id.w_title, R.id.w_body),
            mutedIds = intArrayOf(R.id.w_sub),
            chipIds = intArrayOf(R.id.w_action),
            iconIds = intArrayOf(R.id.w_icon)
        )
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

    fun dhikrTheme(context: Context, views: RemoteViews) {
        ThalabWidgetTheme.apply(
            views, context,
            inkIds = intArrayOf(R.id.w_body, R.id.w_tasbih_phrase),
            mutedIds = intArrayOf(
                R.id.w_title, R.id.w_sub, R.id.w_tasbih_sub
            ),
            accentIds = intArrayOf(R.id.w_big),
            chipIds = intArrayOf(R.id.w_action, R.id.w_action2),
            iconIds = intArrayOf(R.id.w_icon)
        )
    }

    fun rafiqiTheme(context: Context, views: RemoteViews) {
        ThalabWidgetTheme.apply(
            views, context,
            inkIds = intArrayOf(R.id.w_body),
            mutedIds = intArrayOf(R.id.w_title, R.id.w_sub),
            accentIds = intArrayOf(R.id.w_dots),
            chipIds = intArrayOf(R.id.w_chip_wird, R.id.w_chip_verse),
            iconIds = intArrayOf(R.id.w_icon)
        )
    }

    fun adhkarDayKey(): String {
        val c = Calendar.getInstance()
        return "${c.get(Calendar.YEAR)}-${c.get(Calendar.MONTH) + 1}-" +
            "${c.get(Calendar.DAY_OF_MONTH)}"
    }
}

// -----------------------------------------------------------------------------
// ذكر وقتك وسبحة 2×2 مدمجة: ذكر الوقت بـ«التالي» فوق، وسبحة سريعة
// تعدّ باللمس تحت — ويدجت واحدة تعمل بالكامل بلا فتح التطبيق.
// -----------------------------------------------------------------------------
class ThalabDhikrTasbihWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val key = W.adhkarKeyNow()
        val views = RemoteViews(context.packageName, R.layout.widget_dhikr_tasbih)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "adhkar:$key")
        )
        // --- ذكر الوقت ---
        val section = W.section(context, "adhkar")?.optJSONObject(key)
        if (section == null) {
            views.setTextViewText(
                R.id.w_title,
                ThalabLocale.pick(context, "ذكر وقتك", "Dhikr of your time")
            )
            views.setTextViewText(R.id.w_body, W.openAppText(context))
            views.setTextViewText(R.id.w_sub, "")
            views.setViewVisibility(R.id.w_action, View.GONE)
            views.setViewVisibility(R.id.w_progress, View.GONE)
        } else {
            val items: JSONArray = section.optJSONArray("items") ?: JSONArray()
            val total = section.optInt("total", items.length())
            val done = W.adhkarDone(context, key, section.optInt("done"))
                .coerceIn(0, total)
            val finished = total == 0 || done >= total
            val item = if (finished) null else items.optJSONObject(done)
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
        }
        // --- سبحة سريعة: لمس الشريط يعدّ، والزر يفتح السبحة الكاملة ---
        views.setOnClickPendingIntent(
            R.id.w_tasbih_tap,
            ThalabWidgetUpdater.action(context, "tasbih_count")
        )
        views.setTextViewText(
            R.id.w_action2, ThalabLocale.pick(context, "السبحة", "Tasbih")
        )
        views.setOnClickPendingIntent(
            R.id.w_action2, ThalabWidgetUpdater.openApp(context, "tasbih")
        )
        val tasbih = W.section(context, "tasbih")
        if (tasbih == null) {
            views.setTextViewText(
                R.id.w_tasbih_phrase,
                ThalabLocale.pick(context, "سبحة سريعة", "Quick tasbih")
            )
            views.setTextViewText(R.id.w_tasbih_sub, W.openAppText(context))
            views.setTextViewText(R.id.w_big, W.digits(context, 0))
            W.dhikrTheme(context, views)
            return views
        }
        val target = tasbih.optInt("target", 33).coerceAtLeast(1)
        val open = tasbih.optBoolean("open")
        val delta = ThalabWidgetStore.tasbihDelta(context)
        val rawCount = tasbih.optInt("count") + delta
        val count = if (open) rawCount else rawCount % target
        val today = (if (W.stale(context)) 0 else tasbih.optInt("today")) + delta
        views.setTextViewText(R.id.w_tasbih_phrase, tasbih.optString("phrase"))
        views.setTextViewText(
            R.id.w_tasbih_sub,
            ThalabLocale.pick(
                context,
                "المس للعدّ · الهدف ${W.digits(context, target)} · " +
                    "اليوم ${W.digits(context, today)}",
                "Tap to count · Goal $target · Today $today"
            )
        )
        views.setTextViewText(R.id.w_big, W.digits(context, count))
        W.dhikrTheme(context, views)
        return views
    }
}

// -----------------------------------------------------------------------------
// قبلة وتقويم 2×2 مدمجة: إبرة اتجاه من الشمال (لا حساس حي في
// RemoteViews) بجانب التاريخ الهجري وأقرب مناسبة، وزرا فتح للركنين.
// -----------------------------------------------------------------------------
class ThalabQiblaHijriWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_qibla_hijri)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "qibla")
        )
        views.setTextViewText(
            R.id.w_title, ThalabLocale.pick(context, "قبلة وتقويم", "Qibla & calendar")
        )
        views.setTextViewText(
            R.id.w_action2, ThalabLocale.pick(context, "افتح التقويم", "Open calendar")
        )
        views.setOnClickPendingIntent(
            R.id.w_action2, ThalabWidgetUpdater.openApp(context, "calendar")
        )

        // --- التقويم الهجري: مدخل اليوم من أيام اللقطة الـ14 ---
        val days = W.snapshot(context)?.optJSONArray("hijriDays")
        val todayKey = ThalabWidgetStore.dayKey(0)
        var entry: JSONObject? = null
        if (days != null) {
            for (i in 0 until days.length()) {
                val candidate = days.optJSONObject(i) ?: continue
                if (candidate.optString("day") == todayKey) {
                    entry = candidate
                    break
                }
            }
        }
        entry = entry ?: W.section(context, "hijri")
        if (entry == null) {
            views.setTextViewText(R.id.w_body, W.openAppText(context))
            views.setTextViewText(R.id.w_sub, "")
        } else {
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
            views.setTextViewText(
                R.id.w_body,
                ThalabLocale.pick(
                    context,
                    "${W.digits(context, day)} $monthName ${W.digits(context, year)}هـ",
                    "$day $monthName $year AH"
                )
            )
            views.setTextViewText(
                R.id.w_sub,
                listOf(entry.optString("gregorianLine"), eventLine)
                    .filter { it.isNotEmpty() }.joinToString("\n")
            )
        }

        // --- القبلة من موقع الصلاة المحفوظ؛ بلا موقع لا نخترع اتجاهًا ---
        val qibla = W.section(context, "qibla")
        if (qibla == null || !qibla.optBoolean("hasLocation")) {
            views.setImageViewResource(R.id.w_image, R.drawable.widget_ic_compass)
            views.setTextViewText(
                R.id.w_action,
                ThalabLocale.pick(context, "حدّد موقعك للقبلة", "Set location for Qibla")
            )
        } else {
            val bearing = qibla.optDouble("bearing", 0.0)
            val rounded = Math.round(bearing).toInt() % 360
            views.setImageViewBitmap(R.id.w_image, needleBitmap(context, bearing))
            val direction = directionName(context, bearing)
            val place = qibla.optString("locationLabel")
            val distance = qibla.optInt("distanceKm")
            views.setTextViewText(
                R.id.w_action,
                ThalabLocale.pick(
                    context,
                    "القبلة ${W.digits(context, rounded)}° $direction · " +
                        "${W.digits(context, distance)} كم",
                    "Qibla $rounded° $direction · $distance km"
                ) + if (place.isEmpty()) "" else " · $place"
            )
        }
        views.setOnClickPendingIntent(
            R.id.w_action, ThalabWidgetUpdater.openApp(context, "qibla")
        )
        ThalabWidgetTheme.apply(
            views, context,
            inkIds = intArrayOf(R.id.w_body),
            mutedIds = intArrayOf(R.id.w_title, R.id.w_sub),
            chipIds = intArrayOf(R.id.w_action, R.id.w_action2),
            iconIds = intArrayOf(R.id.w_icon)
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
    private fun needleBitmap(context: Context, bearingDeg: Double): Bitmap {
        val pal = ThalabWidgetTheme.palette(context)
        val size = 260
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val center = size / 2f
        val radius = size / 2f - 14f
        val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 5f
            color = pal.muted
        }
        canvas.drawCircle(center, center, radius, ring)
        val north = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = pal.muted
        }
        canvas.drawCircle(center, center - radius, 8f, north)
        val rad = Math.toRadians(bearingDeg - 90.0)
        val tipX = center + (radius - 16f) * cos(rad).toFloat()
        val tipY = center + (radius - 16f) * sin(rad).toFloat()
        val arrow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 11f
            strokeCap = Paint.Cap.ROUND
            color = pal.accentText
        }
        canvas.drawLine(center, center, tipX, tipY, arrow)
        val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = pal.accentText
        }
        canvas.drawCircle(tipX, tipY, 13f, dot)
        canvas.drawCircle(center, center, 9f, north)
        return bitmap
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
        ThalabWidgetTheme.apply(
            views, context,
            inkIds = intArrayOf(
                R.id.w_s1_label, R.id.w_s2_label,
                R.id.w_s3_label, R.id.w_s4_label
            ),
            iconIds = intArrayOf(
                R.id.w_s1_icon, R.id.w_s2_icon,
                R.id.w_s3_icon, R.id.w_s4_icon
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
// رفيقي اليوم 4×1: خطوتك الجاية ونقاط خطوات اليوم، وبجانبها شارتا
// الورد/الختمة وآية اليوم مدمجتين هنا بدل ويدجتين منفصلتين.
// -----------------------------------------------------------------------------
class ThalabRafiqiWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_rafiqi)
        views.setOnClickPendingIntent(
            R.id.w_root, ThalabWidgetUpdater.openApp(context, "rafiqi")
        )
        views.setTextViewText(
            R.id.w_title, ThalabLocale.pick(context, "رفيقي اليوم", "My companion today")
        )
        val rafiqi = W.section(context, "rafiqi")
        if (rafiqi == null || W.stale(context)) {
            views.setTextViewText(R.id.w_dots, "")
            views.setTextViewText(
                R.id.w_body, ThalabLocale.pick(context, "خطوتك الجاية", "Your next step")
            )
            views.setTextViewText(R.id.w_sub, W.openAppText(context))
            views.setViewVisibility(R.id.w_chip_wird, View.GONE)
            views.setViewVisibility(R.id.w_chip_verse, View.GONE)
            views.setViewVisibility(R.id.w_progress, View.GONE)
            W.rafiqiTheme(context, views)
            return views
        }
        val nextTitle = rafiqi.optString("nextStepTitle")
        val done = rafiqi.optInt("doneSteps")
        val total = rafiqi.optInt("totalSteps", 5).coerceAtLeast(1)
        views.setTextViewText(
            R.id.w_dots,
            "●".repeat(done.coerceIn(0, total)) +
                "○".repeat((total - done).coerceIn(0, total))
        )
        views.setTextViewText(
            R.id.w_body,
            nextTitle.ifEmpty {
                ThalabLocale.pick(
                    context,
                    "أتممت خطوات يومك، تقبل الله منك",
                    "You finished today's steps"
                )
            }
        )
        views.setTextViewText(
            R.id.w_sub,
            listOf(
                rafiqi.optString("nextStepSub"),
                ThalabLocale.pick(
                    context,
                    "${W.digits(context, done)} من ${W.digits(context, total)} خطوات",
                    "$done of $total steps"
                )
            ).filter { it.isNotEmpty() }.joinToString(" · ")
        )
        views.setViewVisibility(R.id.w_progress, View.VISIBLE)
        views.setProgressBar(R.id.w_progress, 100, done * 100 / total, false)

        // شارة الورد/الختمة: تقدّم ورد اليوم وصفحة الإكمال.
        val wird = W.section(context, "wird")
        if (wird == null) {
            views.setViewVisibility(R.id.w_chip_wird, View.GONE)
        } else {
            val wirdDone = wird.optInt("done")
            val wirdTotal = wird.optInt("total", 20).coerceAtLeast(1)
            val page = wird.optInt("currentPage", 1)
            views.setViewVisibility(R.id.w_chip_wird, View.VISIBLE)
            views.setTextViewText(
                R.id.w_chip_wird,
                if (wird.optBoolean("hasKhatma")) {
                    ThalabLocale.pick(
                        context,
                        "الورد ${W.digits(context, wirdDone)}/${W.digits(context, wirdTotal)}" +
                            " · ص ${W.digits(context, page)}",
                        "Wird $wirdDone/$wirdTotal · p. $page"
                    )
                } else {
                    ThalabLocale.pick(
                        context,
                        "ابدأ ختمة · ص ${W.digits(context, page)}",
                        "Start khatma · p. $page"
                    )
                }
            )
            views.setOnClickPendingIntent(
                R.id.w_chip_wird, ThalabWidgetUpdater.openApp(context, "wird")
            )
        }

        // شارة آية اليوم بمصدرها؛ لمسها يفتح الآية في المصحف.
        val verses = W.snapshot(context)?.optJSONArray("verses")
        val todayKey = ThalabWidgetStore.dayKey(0)
        var verse: JSONObject? = null
        if (verses != null) {
            for (i in 0 until verses.length()) {
                val candidate = verses.optJSONObject(i) ?: continue
                if (candidate.optString("day") == todayKey) {
                    verse = candidate
                    break
                }
            }
        }
        if (verse == null) {
            views.setViewVisibility(R.id.w_chip_verse, View.GONE)
        } else {
            views.setViewVisibility(R.id.w_chip_verse, View.VISIBLE)
            views.setTextViewText(
                R.id.w_chip_verse,
                ThalabLocale.pick(context, "آية اليوم", "Verse") +
                    " · " + verse.optString("source")
            )
            views.setOnClickPendingIntent(
                R.id.w_chip_verse,
                ThalabWidgetUpdater.openApp(
                    context,
                    "verse:${verse.optInt("surah")}:${verse.optInt("verse")}"
                )
            )
        }
        W.rafiqiTheme(context, views)
        return views
    }
}

// -----------------------------------------------------------------------------
// الصوتيات 4×1: شريط عريض بمقطعك الحالي وتشغيل/إيقاف وتقديم ١٠ ثوانٍ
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
        val playing = music?.optBoolean("playing") ?: false
        views.setTextViewText(
            R.id.w_title,
            ThalabLocale.pick(context, "الصوتيات", "Audio") +
                if (playing) {
                    " · " + ThalabLocale.pick(context, "يُشغَّل الآن", "Playing now")
                } else {
                    ""
                }
        )
        val title = music?.optString("title") ?: ""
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
                if (playing) ThalabLocale.pick(context, "المس للإيقاف", "Tap to pause")
                else ThalabLocale.pick(context, "متوقف · المس للتشغيل", "Paused · tap to play")
            ).filter { it.isNotEmpty() }.joinToString(" · ")
        )
        views.setTextViewText(
            R.id.w_action,
            if (playing) ThalabLocale.pick(context, "❚❚ إيقاف", "❚❚ Pause")
            else ThalabLocale.pick(context, "▶ تشغيل", "▶ Play")
        )
        // زر التشغيل ممتلئ بلون الثيم وهو متوقف، وهادئ وهو يعمل.
        val pal = ThalabWidgetTheme.apply(
            views, context,
            inkIds = intArrayOf(R.id.w_body),
            mutedIds = intArrayOf(R.id.w_title, R.id.w_sub),
            chipIds = intArrayOf(R.id.w_action2),
            iconIds = intArrayOf(R.id.w_icon)
        )
        views.setInt(
            R.id.w_action, "setBackgroundResource",
            if (playing) pal.chipBg else pal.actionBg
        )
        views.setTextColor(
            R.id.w_action,
            if (playing) pal.accentText else pal.onAccent
        )
        views.setInt(R.id.w_icon, "setBackgroundResource", pal.chipBg)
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
// اختصارات صوتيات/معرض/مصحف 4×1: ثلاث بلاطات كبيرة لهذه الأقسام
// تحديدًا، بلا أي صورة معرض أو محتوى — مداخل فقط.
// -----------------------------------------------------------------------------
class ThalabSectionShortcutsWidgetReceiver : ThalabWidgetBase() {
    override fun build(
        context: Context,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): RemoteViews {
        val views = RemoteViews(
            context.packageName, R.layout.widget_section_shortcuts
        )
        val items = listOf(
            listOf(
                R.id.w_s1, R.id.w_s1_label, R.id.w_s1_sub,
                ThalabLocale.pick(context, "الصوتيات", "Audio"),
                ThalabLocale.pick(context, "مقطعك وتشغيلك", "Your audio"),
                "music"
            ),
            listOf(
                R.id.w_s2, R.id.w_s2_label, R.id.w_s2_sub,
                ThalabLocale.pick(context, "المعرض", "Gallery"),
                ThalabLocale.pick(context, "صورك وفيديو", "Photos & video"),
                "gallery"
            ),
            listOf(
                R.id.w_s3, R.id.w_s3_label, R.id.w_s3_sub,
                ThalabLocale.pick(context, "المصحف", "Mushaf"),
                ThalabLocale.pick(context, "أكمل وردك", "Continue wird"),
                "mushaf"
            )
        )
        val pal = ThalabWidgetTheme.apply(
            views, context,
            chipIds = intArrayOf(R.id.w_s1, R.id.w_s2, R.id.w_s3),
            iconIds = intArrayOf(
                R.id.w_s1_icon, R.id.w_s2_icon, R.id.w_s3_icon
            )
        )
        for (id in intArrayOf(R.id.w_s1_label, R.id.w_s2_label, R.id.w_s3_label)) {
            views.setTextColor(id, pal.ink)
        }
        for (id in intArrayOf(R.id.w_s1_sub, R.id.w_s2_sub, R.id.w_s3_sub)) {
            views.setTextColor(id, pal.muted)
        }
        for (item in items) {
            views.setTextViewText(item[1] as Int, item[3] as String)
            views.setTextViewText(item[2] as Int, item[4] as String)
            views.setOnClickPendingIntent(
                item[0] as Int,
                ThalabWidgetUpdater.openApp(context, item[5] as String)
            )
        }
        return views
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
            // تحديث يدوي فوري: إعادة رسم كل الويدجت من أحدث بيانات
            // محفوظة وإعادة ربط العدّادات الآن، بلا انتظار نبضة الدقيقة.
            "widget_refresh" -> Unit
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
            "sadaqah_ameen" -> ThalabWidgetStore.addAmeenDelta(context, 1)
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
