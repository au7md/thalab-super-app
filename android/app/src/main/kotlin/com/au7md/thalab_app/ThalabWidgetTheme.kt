package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.util.SizeF
import android.widget.RemoteViews

// =============================================================================
// نظام الويدجت الخمس «اللوح الزجاجي» كما في التصور المعتمد
// بالضبط: سطح شفاف فوق خلفية هاتف المستخدم نفسها بلا بطاقات
// صلبة، حدّ أبيض خفيف وحواف 26dp، حبر #F4EFE4 وباهت #C9C2B2،
// ولمسة برتقالية واحدة #E8A15C/#F0B27A لكل الويدجت، والثعلب
// شفاف بلا خلفية دائمًا. لا نجوم ولا هلال، ولا ويدجت «يومي».
// =============================================================================
object ThalabWidgetTheme {

    // ألوان التصور نفسها؛ الرسومات في res/drawable/widget_glass_*
    const val INK = 0xFFF4EFE4.toInt()
    const val MUTED = 0xFFC9C2B2.toInt()
    const val CREAM = 0xFFF4EFE4.toInt()
    const val ACCENT = 0xFFF0B27A.toInt()
    const val ACCENT_DEEP = 0xFFE8A15C.toInt()
    const val ON_ACCENT = 0xFF2B1A08.toInt()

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
        height < 100 && width >= 200 -> Variant.STRIP
        width >= 250 -> Variant.WIDE
        else -> Variant.SQUARE
    }
}
