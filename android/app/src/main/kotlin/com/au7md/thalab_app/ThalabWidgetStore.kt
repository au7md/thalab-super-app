package com.au7md.thalab_app

import android.content.Context
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone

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

    private val AR_DIGITS = charArrayOf(
        '\u0660', '\u0661', '\u0662', '\u0663', '\u0664',
        '\u0665', '\u0666', '\u0667', '\u0668', '\u0669'
    )

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun saveSlots(context: Context, json: String?) {
        if (json == null) return
        // ختم وقت حائط كل موضع والمنطقة لحظة الدفع: مرجع إعادة
        // التفسير لو تغيّرت المنطقة قبل فتح التطبيق (ADH-02).
        val stamped = try {
            val root = org.json.JSONObject(json)
            val arr = root.optJSONArray("slots")
            if (arr != null) {
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val at = o.optLong("at", 0L)
                    if (at > 0L) o.put("wall", wallOf(at))
                }
            }
            root.put("tz", TimeZone.getDefault().id)
            root.toString()
        } catch (e: Exception) {
            json
        }
        prefs(context).edit().putString(KEY_SLOTS, stamped).apply()
    }

    /** وقت الحائط المحلي للحظة مطلقة بصيغة yyyy-MM-ddTHH:mm:ss. */
    private fun wallOf(atMs: Long): String {
        val c = Calendar.getInstance().apply { timeInMillis = atMs }
        return String.format(
            Locale.US, "%04d-%02d-%02dT%02d:%02d:%02d",
            c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1,
            c.get(Calendar.DAY_OF_MONTH), c.get(Calendar.HOUR_OF_DAY),
            c.get(Calendar.MINUTE), c.get(Calendar.SECOND)
        )
    }

    /** لحظة وقت الحائط في المنطقة الحالية؛ الفشل يبقي الأصل. */
    private fun wallEpoch(wall: String, fallbackMs: Long): Long {
        if (wall.isEmpty()) return fallbackMs
        return try {
            val (date, time) = wall.substringBefore('.').split('T')
            val (y, mo, d) = date.split('-').map { it.toInt() }
            val parts = time.split(':').map { it.toInt() }
            Calendar.getInstance().apply {
                clear()
                set(y, mo - 1, d, parts[0], parts[1], parts.getOrElse(2) { 0 })
            }.timeInMillis
        } catch (e: Exception) {
            fallbackMs
        }
    }

    /**
     * تغيير المنطقة الزمنية: مواضع الصلاة المحفوظة لحظات مطلقة
     * لبلد سابق، والرسم بها يعرض مواقيت وعدّادًا بتوقيته حتى
     * يُفتح التطبيق. تُعاد قراءة حائط كل موضع في المنطقة
     * الجديدة مرة واحدة عند اختلاف الختم، بنفس آلية الأذان.
     * مواضع إصدار أقدم بلا ختم تُختم وتُشتق حيطانها الحالية
     * فتعمل من التغيير التالي.
     */
    fun reinterpretSlotsForTimezone(context: Context) {
        val raw = prefs(context).getString(KEY_SLOTS, null) ?: return
        try {
            val root = org.json.JSONObject(raw)
            val currentTz = TimeZone.getDefault().id
            val stampedTz = root.optString("tz", "")
            if (stampedTz == currentTz) return
            val arr = root.optJSONArray("slots") ?: return
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val at = o.optLong("at", 0L)
                if (at <= 0L) continue
                if (stampedTz.isEmpty()) {
                    if (o.optString("wall").isEmpty()) o.put("wall", wallOf(at))
                } else {
                    o.put("at", wallEpoch(o.optString("wall"), at))
                }
            }
            root.put("tz", currentTz)
            prefs(context).edit().putString(KEY_SLOTS, root.toString()).apply()
        } catch (e: Exception) {
            // مواضع تالفة: الرسم الحالي يتعامل معها كفارغة أصلًا.
        }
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
    // لقطة الويدجت الأربع وأفعال قديمة راجعة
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


    // كتم أذان مرة واحدة سابق من ويدجت الصلاة المصغرة المحذوفة:
    // يبقى مفحوصًا في مستقبل الأذان حتى ينقضي يومه، ولا كاتب
    // جديد له بعد حذف الويدجت.
    fun mutedOnce(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_MUTED, emptySet()) ?: emptySet()

    fun isPrayerMutedOnce(context: Context, prayerKey: String): Boolean =
        mutedOnce(context).contains(prayerKey + "|" + dayKey(0))

    // أفعال راجعة قديمة من ويدجت محذوفة: تُسلَّم لـDart عند
    // فتح التطبيق فيطبقها على تخزينه نفسه، ثم تُمسح مرة واحدة.
    fun tasbihDelta(context: Context): Int =
        prefs(context).getInt(KEY_TASBIH_DELTA, 0)

    fun adhkarPending(context: Context): Triple<String, Int, String>? {
        val raw = prefs(context).getString(KEY_ADHKAR_PENDING, null) ?: return null
        val parts = raw.split("|")
        if (parts.size != 3) return null
        val done = parts[1].toIntOrNull() ?: return null
        return Triple(parts[0], done, parts[2])
    }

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
        prefs(context).edit()
            .remove(KEY_TASBIH_DELTA)
            .remove(KEY_ADHKAR_PENDING)
            .apply()
        return out
    }

    /** أرقام بلغة الواجهة: مشرقية بالعربية، غربية بالإنجليزية. */
    fun digits(context: Context, value: Any): String {
        val raw = value.toString()
        return if (ThalabLocale.isEnglish(context)) raw else arabic(raw)
    }
}
