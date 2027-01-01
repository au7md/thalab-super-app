package com.au7md.thalab_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.Log
import android.widget.RemoteViews
import java.security.MessageDigest
import java.util.Calendar
import java.util.TimeZone
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

// =============================================================================
// معمارية واحدة للويدجت الأربع المعتمدة: قاعدة مشتركة + مُحدِّث مركزي.
// التحديث (GEN-05): بصمة محتوى لكل ويدجت موضوعة، فلا إعادة بناء
// RemoteViews إن لم يتغير الظاهر. نبضة الدقيقة لويدجت الصلاة
// وحدها (عدّاد الدقيقة ونص «بعد كذا» وشريط التقدم)، وعند وقت
// الصلاة القادمة بالضبط منبّه دقيق كما كان؛ والثابتة (اختصارات
// ومفردات وtombstones ترسمها) لا نبضة لها إلا عند حدود قسم
// الأذكار المرتبط بالوقت. العدّاد الحي Chronometer من النظام
// نفسه، ومنتصف الليل يدخل في بصمة اليوم ونبضة الدقيقة.
// =============================================================================

/**
 * GEN-07: goAsync محدود لعمل الويدجت وحده. بناء RemoteViews
 * لكل الموضوعة وقراءة prefs/JSON وجدولة المنبهات عمل ثقيل
 * كان يجري متزامنًا على الخيط الرئيسي داخل onReceive، فيعرّض
 * البث لمهلة النظام ويجمّد الواجهة إن كانت العملية حية.
 * هنا خيط واحد مسلسل (لا سباق رسم/بصمات بين بثّين) وطابور
 * محدود: امتلاؤه يعني عملًا عالقًا، فيُسقط الجديد ويُنهى
 * بثه فورًا وتلحقه النبضة التالية، بدل تعليق pending حتى
 * مهلة النظام. لا قفل يقظة ولا محرك: الرسم والجدولة وحدهما،
 * وpending.finish() في finally مهما رمى العمل.
 */
object ThalabWidgetAsync {
    private const val TAG = "ThalabWidgetAsync"
    private const val QUEUE_CAPACITY = 16

    private val executor = ThreadPoolExecutor(
        1, 1, 0L, TimeUnit.MILLISECONDS,
        ArrayBlockingQueue(QUEUE_CAPACITY)
    ) { runnable ->
        Thread(runnable, "thalab-widget-async").apply { isDaemon = true }
    }

    /** ينفّذ [work] خارج الخيط الرئيسي تحت goAsync للمستقبل. */
    fun run(receiver: BroadcastReceiver, work: () -> Unit) {
        val pending = receiver.goAsync()
        try {
            executor.execute {
                try {
                    work()
                } catch (e: Exception) {
                    Log.w(TAG, "widget async work failed", e)
                } finally {
                    pending.finish()
                }
            }
        } catch (e: RejectedExecutionException) {
            Log.w(TAG, "widget async queue full; dropping refresh", e)
            pending.finish()
        }
    }
}

/** القاعدة: أي ويدجت ترسم RemoteViews وخلاص؛ التحديث والجدولة هنا. */
abstract class ThalabWidgetBase : AppWidgetProvider() {
    abstract fun build(context: Context, appWidgetId: Int, manager: AppWidgetManager): RemoteViews

    /**
     * GEN-07: توزيع النظام (onUpdate/onEnabled/...) يرسم ويجدول،
     * فلا يجري على الخيط الرئيسي داخل onReceive؛ يُفوَّض كما هو
     * إلى goAsync المحدود بسياق التطبيق حتى لا يُمسك سياق بث.
     */
    override fun onReceive(context: Context, intent: Intent) {
        val appContext = context.applicationContext
        ThalabWidgetAsync.run(this) { dispatch(appContext, intent) }
    }

    private fun dispatch(context: Context, intent: Intent) {
        super.onReceive(context, intent)
    }

    /**
     * بناء محمي: أي استثناء أثناء الرسم لا يصل للنظام فيعرض
     * «An error occurred when loading widget»، بل بطاقة سقوط
     * هادئة تفتح التطبيق، والنبضة التالية تعيد المحاولة.
     */
    fun safeBuild(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): RemoteViews = safeBuildResult(context, appWidgetId, manager).first

    /**
     * مثل [safeBuild] مع علم نجاح: البصمة لا تُختم على بطاقة
     * السقوط، فتعيد النبضة التالية المحاولة بدل تجميدها.
     */
    fun safeBuildResult(
        context: Context, appWidgetId: Int, manager: AppWidgetManager
    ): Pair<RemoteViews, Boolean> = try {
        build(context, appWidgetId, manager) to true
    } catch (e: Exception) {
        RemoteViews(context.packageName, R.layout.widget_fallback).apply {
            setOnClickPendingIntent(
                R.id.w_root, ThalabWidgetUpdater.openApp(context, "prayer")
            )
            setInt(
                R.id.w_root, "setBackgroundResource",
                ThalabWidgetTheme.backgroundResource(
                    ThalabWidgetTheme.custom(context)
                )
            )
            setTextColor(
                R.id.w_fallback_text,
                ThalabWidgetTheme.custom(context).ink
            )
            setTextViewText(
                R.id.w_fallback_text,
                ThalabLocale.pick(
                    context,
                    "افتح الثعلب لتحديث البيانات",
                    "Open Thalab to refresh"
                )
            )
        } to false
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            // طلب النظام نفسه (وضع/إقلاع/تحديث): بناء دائمًا،
            // والبصمة تُحسب قبل البناء وتُختم بعده حتى لا تتخطى
            // نبضة لاحقة محتوى لم يُرسم بعد.
            val fingerprint = ThalabWidgetUpdater.fingerprintFor(
                context, javaClass, id, appWidgetManager
            )
            val (views, ok) = safeBuildResult(context, id, appWidgetManager)
            appWidgetManager.updateAppWidget(id, views)
            ThalabWidgetUpdater.recordFingerprint(context, id, fingerprint, ok)
        }
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        val fingerprint = ThalabWidgetUpdater.fingerprintFor(
            context, javaClass, appWidgetId, appWidgetManager
        )
        val (views, ok) = safeBuildResult(context, appWidgetId, appWidgetManager)
        appWidgetManager.updateAppWidget(appWidgetId, views)
        ThalabWidgetUpdater.recordFingerprint(
            context, appWidgetId, fingerprint, ok
        )
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        ThalabWidgetUpdater.clearFingerprints(context, appWidgetIds)
    }

    override fun onEnabled(context: Context) {
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }

    override fun onDisabled(context: Context) {
        // آخر ويدجت من هذا النوع حُذفت: إن لم يبقَ أي ويدجت أصلًا
        // تُلغى المنبهات بدل نبضة دقيقة تعيش بلا شاشة.
        ThalabWidgetUpdater.scheduleNextRefresh(context)
    }
}

object ThalabWidgetUpdater {
    const val ACTION_REFRESH = "com.au7md.thalab_app.WIDGET_REFRESH"
    const val ACTION_WIDGET = "com.au7md.thalab_app.WIDGET_ACTION"
    private const val REQ_REFRESH = 4242
    private const val REQ_MINUTE = 4243

    /** الويدجت المعتمدة + انتقالية لنسخ قديمة على الشاشة. */
    val providers: List<Class<out ThalabWidgetBase>> = listOf(
        ThalabPrayerNightWidgetReceiver::class.java,
        ThalabRamadanWidgetReceiver::class.java,
        ThalabMusicWidgetReceiver::class.java,
        ThalabShortcutsWidgetReceiver::class.java,
        ThalabQuranWidgetReceiver::class.java,
        ThalabAdhkarSingleWidgetReceiver::class.java,
        ThalabRecitationsWidgetReceiver::class.java,
        ThalabQiblaSingleWidgetReceiver::class.java,
        ThalabCalendarWidgetReceiver::class.java,
        ThalabGalleryWidgetReceiver::class.java,
        ThalabAlarmWidgetReceiver::class.java,
        ThalabFocusSingleWidgetReceiver::class.java,
        ThalabNotesWidgetReceiver::class.java,
        ThalabStudentsSingleWidgetReceiver::class.java,
        ThalabQrWidgetReceiver::class.java,
        // بلاطة صدقة مفردة محذوفة: tombstone يرسم الاختصارات.
        ThalabSadaqahSingleWidgetReceiver::class.java,
        // سبحة محذوفة: tombstone يرسم الاختصارات للنسخ القديمة.
        ThalabTasbihRingWidgetReceiver::class.java,
        // tombstones: مزوّدات محذوفة نهائيًا، تُحدَّث مع النبضة
        // وترسم أقرب ويدجت باقية، ولا تظهر في المنتقي (keyguard).
        ThalabPrayerWidgetReceiver::class.java,
        ThalabDhikrTasbihWidgetReceiver::class.java,
        ThalabQiblaHijriWidgetReceiver::class.java,
        ThalabSadaqahWidgetReceiver::class.java,
        ThalabSectionShortcutsWidgetReceiver::class.java,
        ThalabPrayerDayWidgetReceiver::class.java,
        ThalabAdhkarWidgetReceiver::class.java,
        ThalabWirdWidgetReceiver::class.java,
        ThalabTasbihWidgetReceiver::class.java,
        ThalabDhikrNightWidgetReceiver::class.java,
        ThalabQiblaWidgetReceiver::class.java,
        ThalabHijriWidgetReceiver::class.java,
        ThalabRamadanNightWidgetReceiver::class.java,
        ThalabVerseWidgetReceiver::class.java,
        ThalabMemoryWidgetReceiver::class.java,
        ThalabFocusWidgetReceiver::class.java,
        ThalabPocketWidgetReceiver::class.java,
        ThalabStudentsWidgetReceiver::class.java,
        ThalabBackupWidgetReceiver::class.java,
        ThalabRafiqiWidgetReceiver::class.java
    )

    /**
     * فتح التطبيق على وجهة بعينها. الحمولة من قائمة مغلقة يفحصها
     * MainActivity وDart معًا، فلا وجهة غريبة من خارج الثعلب.
     */
    fun openApp(context: Context, payload: String = "prayer"): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("thalab_payload", payload)
            // نية مختلفة لكل وجهة حتى لا يدمج النظام PendingIntents.
            data = android.net.Uri.parse("thalab://widget/" + payload)
        }
        return PendingIntent.getActivity(
            context, 4100 + payload.hashCode().mod(500), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /** فعل داخل الويدجت (تحديث، تشغيل...) لمستقبل الأفعال. */
    fun action(context: Context, name: String, extra: String = ""): PendingIntent {
        val intent = Intent(context, ThalabWidgetActionReceiver::class.java).apply {
            action = ACTION_WIDGET
            putExtra("widget_action", name)
            putExtra("widget_extra", extra)
            data = android.net.Uri.parse("thalab://widget-action/$name/$extra")
        }
        return PendingIntent.getBroadcast(
            context, 4300 + (name + extra).hashCode().mod(500), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /**
     * GEN-05: المزوّدات التي ترسم ويدجت الصلاة فعلًا (المعتمدة
     * وثلاثة tombstones تفوّضها حرفيًا في ThalabWidgetTombstones).
     * هذه وحدها محتواها الظاهر يتغير كل دقيقة: عدّاد بلا ثوانٍ،
     * ونص «بعد كذا دقيقة»، وشريط تقدم المربع. الباقي اختصارات
     * ثابتة لا يتغير فيها إلا وجهة الأذكار عند حدود قسمها.
     */
    private val minuteSensitive: Set<Class<out ThalabWidgetBase>> = setOf(
        ThalabPrayerNightWidgetReceiver::class.java,
        ThalabPrayerWidgetReceiver::class.java,
        ThalabPrayerDayWidgetReceiver::class.java,
        ThalabHijriWidgetReceiver::class.java
    )

    // بصمات المحتوى الظاهر لكل ويدجت موضوعة، في ملف مستقل حتى
    // لا تتلوث بيانات المتجر؛ تُمسح عند حذف الويدجت.
    private const val FP_PREFS = "thalab_widget_fingerprints"
    private const val FP_VERSION = 1

    private fun fpPrefs(context: Context) =
        context.getSharedPreferences(FP_PREFS, Context.MODE_PRIVATE)

    /**
     * قسم الأذكار المرتبط بالوقت، بنفس حدود W.adhkarKeyNow في
     * ThalabWidgets حرفيًا: وجهة اختصار الأذكار وحدها تتغير به.
     */
    private fun adhkarBucket(hour: Int): String = when {
        hour in 4..6 -> "istiqaz"
        hour in 7..14 -> "sabah"
        hour in 15..19 -> "masaa"
        else -> "nawm"
    }

    /** مادة بصمة مشتركة تُحسب مرة واحدة في كل مرور تحديث. */
    private class FingerprintBase(
        // null عند فشل قراءة المدخلات: بصمة فارغة وإعادة بناء.
        val material: String?,
        val nowMs: Long,
        val nextAtMs: Long,
        val adhkar: String
    )

    private fun fingerprintBase(context: Context): FingerprintBase = try {
        // الخام كما خزّنه ThalabWidgetStore حرفيًا (نفس الملف
        // والمفاتيح): المواقيت واللقطة (فيها التخصيص والموقع
        // والهجري) بلا تحليل JSON من جديد في كل نبضة.
        val store = context.getSharedPreferences(
            "thalab_widgets", Context.MODE_PRIVATE
        )
        val flutter = context.getSharedPreferences(
            "FlutterSharedPreferences", Context.MODE_PRIVATE
        )
        val hijriOffset =
            (flutter.all["flutter.hijri_day_offset"] as? Number)
                ?.toInt() ?: 0
        val now = System.currentTimeMillis()
        val material = listOf(
            FP_VERSION.toString(),
            store.getString("slots_json", "") ?: "",
            store.getString("snapshot_json", "") ?: "",
            ThalabLocale.isEnglish(context).toString(),
            TimeZone.getDefault().id,
            ThalabWidgetStore.dayKey(0),
            hijriOffset.toString(),
            context.resources.configuration.orientation.toString()
        ).joinToString("|")
        FingerprintBase(
            material = material,
            nowMs = now,
            nextAtMs = ThalabWidgetStore.nextSlot(context, now)?.atMs ?: 0L,
            adhkar = adhkarBucket(
                Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
            )
        )
    } catch (e: Exception) {
        FingerprintBase(null, System.currentTimeMillis(), 0L, "")
    }

    private fun fingerprint(
        manager: AppWidgetManager,
        cls: Class<out ThalabWidgetBase>,
        appWidgetId: Int,
        base: FingerprintBase
    ): String = try {
        if (base.material == null) return ""
        val options = manager.getAppWidgetOptions(appWidgetId)
        // الصلاة: دقيقة العدّاد الظاهر + لحظة القادمة نفسها،
        // فمنبّه وقت الصلاة داخل الدقيقة نفسها لا يُتخطى.
        // الثابتة: قسم الأذكار فقط، فلا إعادة بناء كل دقيقة.
        val bucket = if (cls in minuteSensitive) {
            "m${base.nowMs / 60000L}|next${base.nextAtMs}"
        } else {
            "a${base.adhkar}"
        }
        val material = listOf(
            base.material,
            cls.name,
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
                .toString(),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
                .toString(),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH)
                .toString(),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
                .toString(),
            bucket
        ).joinToString("|")
        MessageDigest.getInstance("SHA-256")
            .digest(material.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
    } catch (e: Exception) {
        // بصمة فارغة لا تُختم ولا تُتخطى: إعادة بناء آمنة.
        ""
    }

    /** بصمة ويدجت بعينها لطلبات النظام في القاعدة. */
    fun fingerprintFor(
        context: Context,
        cls: Class<out ThalabWidgetBase>,
        appWidgetId: Int,
        manager: AppWidgetManager
    ): String = fingerprint(manager, cls, appWidgetId, fingerprintBase(context))

    /** ختم بصمة مرسومة بنجاح، ومسحها عند سقوط البناء لإعادة المحاولة. */
    fun recordFingerprint(
        context: Context,
        appWidgetId: Int,
        fingerprint: String,
        success: Boolean
    ) {
        try {
            val editor = fpPrefs(context).edit()
            if (success && fingerprint.isNotEmpty()) {
                editor.putString("fp_$appWidgetId", fingerprint)
            } else {
                editor.remove("fp_$appWidgetId")
            }
            editor.apply()
        } catch (e: Exception) {
            // فشل الختم يعني إعادة بناء في النبضة التالية فقط.
        }
    }

    fun clearFingerprints(context: Context, appWidgetIds: IntArray) {
        try {
            val editor = fpPrefs(context).edit()
            for (id in appWidgetIds) editor.remove("fp_$id")
            editor.apply()
        } catch (e: Exception) {
        }
    }

    /** الموضوع فعلًا على الشاشة وحده، بلا بناء أي مزوّد غائب. */
    private fun placedWidgets(
        context: Context,
        manager: AppWidgetManager
    ): List<Pair<Class<out ThalabWidgetBase>, IntArray>> =
        providers.mapNotNull { cls ->
            val ids = manager.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isEmpty()) null else cls to ids
        }

    /**
     * تحديث صريح من التطبيق (بيانات جديدة/تحديث يدوي): الكل
     * يُبنى كما كان، والبصمات تُختم حتى لا تعيد النبضة رسمه.
     */
    fun updateAll(context: Context) = updateAll(context, force = true)

    /**
     * مرور نبضة: لا يُبنى إلا من تغيرت بصمة محتواه الظاهر،
     * فالثابتة لا تُلمس كل دقيقة والصلاة تتجدد بدقيقتها.
     */
    fun updateAll(context: Context, force: Boolean) {
        val manager = AppWidgetManager.getInstance(context)
        val placed = placedWidgets(context, manager)
        val base = fingerprintBase(context)
        val prefs = fpPrefs(context)
        for ((cls, ids) in placed) {
            var provider: ThalabWidgetBase? = null
            for (id in ids) {
                val fingerprint = fingerprint(manager, cls, id, base)
                if (!force && fingerprint.isNotEmpty() &&
                    prefs.getString("fp_$id", null) == fingerprint
                ) {
                    continue
                }
                val current = provider ?: try {
                    cls.getDeclaredConstructor().newInstance()
                } catch (e: Exception) {
                    null
                } ?: break
                provider = current
                try {
                    val (views, ok) =
                        current.safeBuildResult(context, id, manager)
                    manager.updateAppWidget(id, views)
                    recordFingerprint(context, id, fingerprint, ok)
                } catch (e: Exception) {
                    // ويدجت واحدة بايظة ما توقفش الباقي، وبصمتها
                    // تُمسح فتعيد النبضة التالية المحاولة.
                    recordFingerprint(context, id, fingerprint, false)
                }
            }
        }
        scheduleNextRefresh(context, placed)
    }

    private fun refreshPending(context: Context, request: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context, request,
            Intent(context, ThalabWidgetRefreshReceiver::class.java)
                .setAction(ACTION_REFRESH),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    /** أقرب حد قسم أذكار قادم (٤/٧/١٥/٢٠) لويدجت ثابتة وحدها. */
    private fun nextAdhkarBoundaryMs(nowMs: Long): Long {
        for (dayOffset in 0..1) {
            for (hour in intArrayOf(4, 7, 15, 20)) {
                val cal = Calendar.getInstance().apply {
                    timeInMillis = nowMs
                    add(Calendar.DAY_OF_MONTH, dayOffset)
                    set(Calendar.HOUR_OF_DAY, hour)
                    set(Calendar.MINUTE, 0)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                if (cal.timeInMillis > nowMs) return cal.timeInMillis + 2000L
            }
        }
        return nowMs + 60L * 60L * 1000L
    }

    fun scheduleNextRefresh(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        scheduleNextRefresh(context, placedWidgets(context, manager))
    }

    /**
     * نبضة دقيقة غير دقيقة لويدجت صلاة موضوعة (أو بناء ساقط
     * ينتظر إعادة محاولة)، وحد قسم أذكار للثابتة وحدها، ومنبّه
     * دقيق عند الصلاة القادمة لويدجت صلاة موضوعة فقط.
     */
    private fun scheduleNextRefresh(
        context: Context,
        placed: List<Pair<Class<out ThalabWidgetBase>, IntArray>>
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return
        if (placed.isEmpty()) {
            try {
                am.cancel(refreshPending(context, REQ_MINUTE))
                am.cancel(refreshPending(context, REQ_REFRESH))
            } catch (e: Exception) {
                // إلغاء منبّه غائب أصلًا لا يحتاج فعلًا.
            }
            return
        }
        val hasPrayer = placed.any { it.first in minuteSensitive }
        val prefs = fpPrefs(context)
        val needsRetry = placed.any { (_, ids) ->
            ids.any { prefs.getString("fp_$it", null) == null }
        }
        try {
            val at = if (hasPrayer || needsRetry) {
                // أقرب بداية دقيقة قادمة، غير موقظة من النوم
                // العميق (الشاشة الرئيسية ظاهرة أصلًا).
                Calendar.getInstance().apply {
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                    add(Calendar.MINUTE, 1)
                }.timeInMillis
            } else {
                nextAdhkarBoundaryMs(System.currentTimeMillis())
            }
            am.setAndAllowWhileIdle(
                AlarmManager.RTC, at,
                refreshPending(context, REQ_MINUTE)
            )
        } catch (e: Exception) {
            // نبضة فائتة تلحقها التالية أو فتح التطبيق
        }
        if (!hasPrayer) {
            // أُزيلت آخر ويدجت صلاة: لا منبّه دقيق يعيش بعدها.
            try {
                am.cancel(refreshPending(context, REQ_REFRESH))
            } catch (e: Exception) {
                // إلغاء منبّه غائب أصلًا لا يحتاج فعلًا.
            }
            return
        }
        val next = ThalabWidgetStore.nextSlot(context) ?: return
        val at = next.atMs + 2000L
        if (at <= System.currentTimeMillis()) return
        val pi = refreshPending(context, REQ_REFRESH)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (e: Exception) {
            try {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } catch (ignored: Exception) {
            }
        }
    }

    /** العدّاد التنازلي حي بدون أي مؤقّت في التطبيق: Chronometer بيعدّ في النظام. */
    fun bindCountdown(views: RemoteViews, viewId: Int, targetMs: Long) {
        val remain = (targetMs - System.currentTimeMillis()).coerceAtLeast(0L)
        views.setChronometerCountDown(viewId, true)
        views.setChronometer(viewId, SystemClock.elapsedRealtime() + remain, null, true)
    }
}
