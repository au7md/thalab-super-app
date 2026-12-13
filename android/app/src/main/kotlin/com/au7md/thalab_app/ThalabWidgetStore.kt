package com.au7md.thalab_app

import android.content.Context
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

// =============================================================================
// مخزن بيانات الودجات: التطبيق (Dart) يدفع مواقيت الصلاة وآية اليوم عبر قناة
// method channel، وتُحفظ هنا في SharedPreferences ليقرأها أي ودجة في أي وقت
// حتى لو التطبيق مقفول. لا شبكة ولا حساب — كل شيء على الجهاز.
// =============================================================================

data class ThalabPrayerSlot(
    val key: String,
    val name: String,
    val atMs: Long,
    val day: String
)

data class ThalabVerse(
    val text: String,
    val reference: String
)

object ThalabWidgetStore {
    private const val PREFS = "thalab_widgets"
    private const val KEY_SLOTS = "slots_json"
    private const val KEY_VERSE = "verse_json"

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

    fun saveVerse(context: Context, json: String?) {
        if (json == null) return
        prefs(context).edit().putString(KEY_VERSE, json).apply()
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

    fun verse(context: Context): ThalabVerse? {
        val raw = prefs(context).getString(KEY_VERSE, null) ?: return null
        return try {
            val o = JSONObject(raw)
            val text = o.optString("text")
            if (text.isEmpty()) null
            else ThalabVerse(text = text, reference = o.optString("reference"))
        } catch (e: Exception) {
            null
        }
    }
}
