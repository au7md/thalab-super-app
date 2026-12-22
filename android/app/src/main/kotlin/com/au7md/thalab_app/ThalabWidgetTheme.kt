package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.util.SizeF
import android.widget.RemoteViews

// =============================================================================
// نظام الويدجت الست الموحّد كما في محاكاة widgets-adhan-v2.html
// حرفيًا: سطح داكن هادئ متدرّج (#242C29 ← #1A211E ← #161C1A)
// بحدّ خفيف وحواف 26dp (المربع 28 والشريط 24)، حبر #F6ECDB
// وباهت #B9AC97، ولمسة لونية واحدة لكل ويدجت (صلاة برتقالي،
// رمضان أخضر مائي، صوتيات بنفسجي، رفيقي أخضر، سبحة وردي)،
// والثعلب شفاف بلا خلفية دائمًا. لا نجوم ولا هلال في أي ويدجت.
// الهوية ثابتة على الشاشة الرئيسية بصرف النظر عن وضع التطبيق
// كما في المحاكاة المعتمدة.
// =============================================================================
object ThalabWidgetTheme {

    // ألوان المحاكاة نفسها؛ الرسومات في res/drawable/widget_v2_*
    fun isNight(context: Context): Boolean =
        (context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES

    fun ink(context: Context): Int =
        if (isNight(context)) 0xFFF6ECDB.toInt() else 0xFF2B2118.toInt()

    fun muted(context: Context): Int =
        if (isNight(context)) 0xFFB9AC97.toInt() else 0xFF7A6753.toInt()

    fun accent(context: Context): Int =
        if (isNight(context)) 0xFFF0B27A.toInt() else 0xFFB85C1E.toInt()
    const val CREAM = 0xFFE9DCC4.toInt()
    const val ACCENT = 0xFFF0B27A.toInt() // برتقالي الصلاة
    const val ACCENT_DEEP = 0xFFE08A3C.toInt()
    const val TEAL = 0xFF8FD0BD.toInt() // رمضان
    const val TEAL_DEEP = 0xFF5CA896.toInt()
    const val PURPLE = 0xFFC3B2E8.toInt() // الصوتيات
    const val PURPLE_DEEP = 0xFF9682C8.toInt()
    const val GREEN = 0xFFA8D69C.toInt() // رفيقي
    const val GREEN_DEEP = 0xFF78B46E.toInt()
    const val PINK = 0xFFE8A8B8.toInt() // السبحة
    const val PINK_DEEP = 0xFFD696AA.toInt()

    /** درجات المقاس الثلاث لكل ويدجت: واسع ومربع وشريط. */
    enum class Variant { WIDE, SQUARE, STRIP }

    /**
     * يبني الويدجت بدرجاتها الثلاث: على أندرويد ١٢+ تُسلَّم كلها
     * دفعة واحدة (RemoteViews متجاوبة) فيختار النظام بالمقاس
     * الفعلي عند التحجيم/التدوير بلا إيقاظ التطبيق؛ وقبل ذلك
     * يُختار بالمقاس الفعلي من خيارات اللانشر واتجاه الشاشة
     * (min للعمودي عرضًا وmax ارتفاعًا، والعكس أفقيًا).
     * حدود الدرجات من المحاكاة: الواسع ~343×184، المربع
     * 172×172، الشريط ~343×84.
     */
    fun responsive(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        bind: (Variant) -> RemoteViews
    ): RemoteViews {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val variants = mapOf(
                SizeF(110f, 70f) to bind(Variant.STRIP),
                SizeF(110f, 110f) to bind(Variant.SQUARE),
                SizeF(140f, 150f) to bind(Variant.SQUARE),
                SizeF(250f, 70f) to bind(Variant.STRIP),
                SizeF(250f, 100f) to bind(Variant.WIDE)
            )
            return RemoteViews(variants)
        }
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
        return bind(variantFor(width, height))
    }

    fun variantFor(width: Int, height: Int): Variant = when {
        // مقاس مجهول قبل أول تحجيم: الواسع الافتراضي ٤×٢.
        width <= 0 || height <= 0 -> Variant.WIDE
        // الشريط ٤×١ فقط؛ الافتراضي ٤×٢ (ارتفاع ~110) واسع.
        height < 95 && width >= 180 -> Variant.STRIP
        width >= 250 -> Variant.WIDE
        else -> Variant.SQUARE
    }
}
