package com.au7md.thalab_app

import android.content.Context
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

// =============================================================================
// مخزن بيانات الودجات: التطبيق (Dart) يدفع مواقيت الصلاة عبر قناة
// method channel، وتُحفظ هنا في SharedPreferences ليقرأها أي ودجة في أي وقت
// حتى لو التطبيق مقفول. لا شبكة ولا حساب — كل شيء على الجهاز.
// =============================================================================

data class ThalabPrayerSlot(
    val key: String,
    val name: String,
    val atMs: Long,
    val day: String
)

object ThalabWidgetStore {
    private const val PREFS = "thalab_widgets"
    private const val KEY_SLOTS = "slots_json"
    private const val KEY_SNAPSHOT = "snapshot_json"
    private const val KEY_MUTED = "muted_once"
    private const val KEY_TASBIH_DELTA = "pending_tasbih_delta"
    private const val KEY_ADHKAR_PENDING = "pending_adhkar"
    private const val KEY_STUDENT_PENDING = "pending_student_toggles"
    private const val KEY_MEDIA_ALIVE = "media_alive"

    private val AR_DIGITS = charArrayOf(
        '\u0660', '\u0661', '\u0662', '\u0663', '\u0664',
        '\u0665', '\u0666', '\u0667', '\u0668', '\u0669'
    )

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun saveSlots(context: Context, json: String?) {
        if (json == null) return
        prefs(context).edit().putString(KEY_SLOTS, json).apply()
    }

    fun slots(context: Context): List<ThalabPrayerSlot> {
        val raw = prefs(context).getString(KEY_SLOTS, null) ?: return emptyList()
        val out = ArrayList<ThalabPrayerSlot>()
        try {
            val arr = JSONObject(raw).optJSONArray("slots") ?: return emptyList()
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val at = o.optLong("at", 0L)
                if (at <= 0L) continue
                out.add(
                    ThalabPrayerSlot(
                        key = o.optString("key"),
                        name = o.optString("name"),
                        atMs = at,
                        day = o.optString("day")
                    )
                )
            }
        } catch (e: Exception) {
            return emptyList()
        }
        out.sortBy { it.atMs }
        return out
    }

    /** مفتاح اليوم بصيغة yyyy-MM-dd (نفس الصيغة اللي يرسلها التطبيق). */
    fun dayKey(offsetDays: Int = 0): String {
        val c = Calendar.getInstance()
        c.add(Calendar.DAY_OF_YEAR, offsetDays)
        return String.format(
            Locale.US, "%04d-%02d-%02d",
            c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH)
        )
    }

    /** صلوات اليوم الحالي (تشمل الشروق للعرض في ودجة الجدول). */
    fun todaySlots(context: Context): List<ThalabPrayerSlot> {
        val all = slots(context)
        if (all.isEmpty()) return emptyList()
        val key = dayKey(0)
        val today = all.filter { it.day == key }
        if (today.isNotEmpty()) return today
        // لو مفيش بيانات لليوم (مثلاً بعد منتصف الليل قبل ما التطبيق يفتح)
        // نعرض أقرب يوم متاح بدل ما تبقى الودجة فاضية.
        val days = all.map { it.day }.distinct().sorted()
        val fallback = days.firstOrNull { it >= key } ?: days.lastOrNull() ?: return emptyList()
        return all.filter { it.day == fallback }
    }

    fun nextSlot(context: Context, nowMs: Long = System.currentTimeMillis()): ThalabPrayerSlot? =
        slots(context).firstOrNull { it.atMs > nowMs }

    /** لون كل صلاة: الفجر قبل الشروق أزرق داكن، وبعد كده كل صلاة لونها. */
    fun colorFor(key: String): Int = when (key) {
        "fajr" -> 0xFF2A3F6B.toInt()
        "sunrise" -> 0xFFB4671F.toInt()
        "dhuhr" -> 0xFFC2710A.toInt()
        "asr" -> 0xFF0E7490.toInt()
        "maghrib" -> 0xFF7C3AED.toInt()
        "isha" -> 0xFF232F45.toInt()
        else -> 0xFF2A3F6B.toInt()
    }

    fun bgFor(key: String): Int = when (key) {
        "fajr" -> R.drawable.widget_bg_fajr
        "sunrise" -> R.drawable.widget_bg_sunrise
        "dhuhr" -> R.drawable.widget_bg_dhuhr
        "asr" -> R.drawable.widget_bg_asr
        "maghrib" -> R.drawable.widget_bg_maghrib
        "isha" -> R.drawable.widget_bg_isha
        else -> R.drawable.widget_bg_default
    }

    /** ٠١٢٣ بدل 0123 — الأرقام العربية في كل نصوص الودجات. */
    fun arabic(input: String): String {
        val sb = StringBuilder(input.length)
        for (ch in input) {
            if (ch in '0'..'9') sb.append(AR_DIGITS[ch - '0']) else sb.append(ch)
        }
        return sb.toString()
    }

    /** "٥:١٢ م" بالعربية، "5:12 PM" بالإنجليزية — حسب لغة التطبيق. */
    fun timeText(context: Context, ms: Long): String {
        if (ms <= 0L) return "—"
        val d = Date(ms)
        if (ThalabLocale.isEnglish(context)) {
            return SimpleDateFormat("h:mm a", Locale.US).format(d)
        }
        val hm = SimpleDateFormat("h:mm", Locale.US).format(d)
        val hour = SimpleDateFormat("H", Locale.US).format(d).toIntOrNull() ?: 0
        return arabic(hm) + " " + if (hour < 12) "ص" else "م"
    }

    /** "الجمعة ٦ ديسمبر" بالعربية، "Friday 6 December" بالإنجليزية. */
    fun dateLine(context: Context): String {
        val now = Date()
        if (ThalabLocale.isEnglish(context)) {
            return SimpleDateFormat("EEEE d MMMM", Locale.ENGLISH).format(now)
        }
        val day = SimpleDateFormat("EEEE d MMMM", Locale("ar")).format(now)
        return arabic(day)
    }

    // ---------------------------------------------------------------------
    // لقطة الويدجت الـ17 وأفعالها الراجعة
    // ---------------------------------------------------------------------

    fun saveSnapshot(context: Context, json: String?) {
        if (json.isNullOrEmpty()) return
        prefs(context).edit().putString(KEY_SNAPSHOT, json).apply()
    }

    fun snapshot(context: Context): JSONObject? {
        val raw = prefs(context).getString(KEY_SNAPSHOT, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (e: Exception) {
            null
        }
    }

    /** تحديث حالة الصوتيات وحدها داخل اللقطة عند تغير المقطع. */
    fun saveMusic(context: Context, title: String, subtitle: String,
                  playing: Boolean, hasTrack: Boolean) {
        val root = snapshot(context) ?: JSONObject()
        val music = JSONObject()
            .put("title", title)
            .put("subtitle", subtitle)
            .put("playing", playing)
            .put("hasTrack", hasTrack)
        root.put("music", music)
        prefs(context).edit()
            .putString(KEY_SNAPSHOT, root.toString())
            .putBoolean(KEY_MEDIA_ALIVE, hasTrack)
            .apply()
    }

    fun mediaAlive(context: Context): Boolean =
        prefs(context).getBoolean(KEY_MEDIA_ALIVE, false)

    fun setMediaAlive(context: Context, alive: Boolean) {
        prefs(context).edit().putBoolean(KEY_MEDIA_ALIVE, alive).apply()
    }

    // كتم أذان مرة واحدة: "fajr|2026-12-18" — يفحصه مستقبل الأذان
    // نفسه، ولا يمس إعداد التنبيه الدائم في التطبيق.
    fun mutedOnce(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_MUTED, emptySet()) ?: emptySet()

    fun isPrayerMutedOnce(context: Context, prayerKey: String): Boolean =
        mutedOnce(context).contains(prayerKey + "|" + dayKey(0))

    fun togglePrayerMutedOnce(context: Context, prayerKey: String, day: String) {
        val entry = prayerKey + "|" + day
        val next = mutedOnce(context).toMutableSet()
        if (!next.remove(entry)) next.add(entry)
        // تنظيف أيام مضت حتى لا تتراكم المجموعة.
        val today = dayKey(0)
        next.removeAll { it.substringAfter('|', "") < today }
        prefs(context).edit().putStringSet(KEY_MUTED, next).apply()
    }

    // أفعال راجعة تُسلَّم لـDart عند فتح التطبيق فيطبقها على
    // تخزينه نفسه، ثم تُمسح هنا مرة واحدة.
    fun addTasbihDelta(context: Context, delta: Int) {
        val p = prefs(context)
        p.edit().putInt(KEY_TASBIH_DELTA, p.getInt(KEY_TASBIH_DELTA, 0) + delta)
            .apply()
    }

    fun tasbihDelta(context: Context): Int =
        prefs(context).getInt(KEY_TASBIH_DELTA, 0)

    fun setAdhkarPending(context: Context, key: String, done: Int, day: String) {
        prefs(context).edit()
            .putString(KEY_ADHKAR_PENDING, key + "|" + done + "|" + day)
            .apply()
    }

    fun adhkarPending(context: Context): Triple<String, Int, String>? {
        val raw = prefs(context).getString(KEY_ADHKAR_PENDING, null) ?: return null
        val parts = raw.split("|")
        if (parts.size != 3) return null
        val done = parts[1].toIntOrNull() ?: return null
        return Triple(parts[0], done, parts[2])
    }

    fun addStudentToggle(context: Context, task: String) {
        val p = prefs(context)
        val current = p.getStringSet(KEY_STUDENT_PENDING, emptySet())
            ?: emptySet()
        // تبديلان لنفس المهمة قبل فتح التطبيق يلغي أحدهما الآخر.
        val next = current.toMutableSet()
        if (!next.remove(task)) next.add(task)
        p.edit().putStringSet(KEY_STUDENT_PENDING, next).apply()
    }

    fun studentPending(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_STUDENT_PENDING, emptySet())
            ?: emptySet()

    /** يسحب كل الأفعال الراجعة ويمسحها (تسليم مرة واحدة لـDart). */
    fun takeActions(context: Context): Map<String, Any> {
        val out = HashMap<String, Any>()
        val delta = tasbihDelta(context)
        if (delta > 0) out["tasbihDelta"] = delta
        adhkarPending(context)?.let {
            out["adhkarKey"] = it.first
            out["adhkarDone"] = it.second
            out["adhkarDay"] = it.third
        }
        val students = studentPending(context)
        if (students.isNotEmpty()) out["studentToggles"] = ArrayList(students)
        prefs(context).edit()
            .remove(KEY_TASBIH_DELTA)
            .remove(KEY_ADHKAR_PENDING)
            .remove(KEY_STUDENT_PENDING)
            .apply()
        return out
    }

    /** أرقام بلغة الواجهة: مشرقية بالعربية، غربية بالإنجليزية. */
    fun digits(context: Context, value: Any): String {
        val raw = value.toString()
        return if (ThalabLocale.isEnglish(context)) raw else arabic(raw)
    }
}
