package com.au7md.thalab_app

import android.content.Context
import android.content.res.Configuration
import android.widget.RemoteViews

// =============================================================================
// ثيم الويدجت الخمس من التطبيق نفسه لا من نظام الهاتف: الوضع
// (فاتح/داكن/حسب النظام) يُقرأ من تفضيلات Flutter، والشكل ديناميكي
// هادئ بهوية واحدة في الوضعين كما في التصميم المعتمد: فاتح كريمي
// دافئ، وليلي أسطح #12100e–#211c18 بلمسة مشمشي #d9a06b خفيفة
// ونشط بني #8a5a33–#a06a3c، بلا برتقالي صارخ في أي وضع.
// =============================================================================
object ThalabWidgetTheme {

    class Palette(
        val dark: Boolean,
        val onAccent: Int,
        val ink: Int,
        val muted: Int,
        val accentText: Int,
        val cardBg: Int,
        val actionBg: Int,
        val chipBg: Int,
        val cellBg: Int,
        val cellOnBg: Int,
        val tileBg: Int,
        val refreshBg: Int
    )

    /** وضع التطبيق نفسه؛ النظام يُستشار فقط عند «حسب النظام». */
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

    fun palette(context: Context): Palette {
        val dark = appDark(context)
        return Palette(
            dark = dark,
            onAccent = 0xFFFFF6EA.toInt(),
            ink = if (dark) 0xFFF2EBE2.toInt() else 0xFF342114.toInt(),
            // تباين مقاس: الباهت/المميز أغمق فاتحًا وأفتح ليليًا
            // حتى يبقى كل نص ≥4.5:1 على أسطح الخلايا في الوضعين.
            muted = if (dark) 0xFFC9BBA6.toInt() else 0xFF6B5138.toInt(),
            accentText = if (dark) 0xFFE8B57E.toInt() else 0xFF8A5224.toInt(),
            cardBg = if (dark) R.drawable.widget_card_bg_dark
            else R.drawable.widget_card_bg_light,
            actionBg = R.drawable.widget_action_bg,
            chipBg = if (dark) R.drawable.widget_chip_bg_dark
            else R.drawable.widget_chip_bg_light,
            cellBg = if (dark) R.drawable.widget_cell_bg_dark
            else R.drawable.widget_cell_bg_light,
            cellOnBg = R.drawable.widget_cell_on_bg,
            tileBg = if (dark) R.drawable.widget_tile_bg_dark
            else R.drawable.widget_tile_bg_light,
            refreshBg = if (dark) R.drawable.widget_refresh_bg_dark
            else R.drawable.widget_refresh_bg_light
        )
    }

    /**
     * يلوّن بطاقة ويدجت كاملة من لوحة التطبيق. تُمرَّر فقط معرّفات
     * موجودة فعلًا في تخطيط هذه الويدجت: فعل RemoteViews على
     * معرّف غائب يرمي في اللانشر ويحوّلها لبطاقة الخطأ.
     */
    fun apply(
        views: RemoteViews,
        context: Context,
        inkIds: IntArray = intArrayOf(),
        mutedIds: IntArray = intArrayOf(),
        accentIds: IntArray = intArrayOf(),
        chipIds: IntArray = intArrayOf(),
        actionIds: IntArray = intArrayOf(),
        iconIds: IntArray = intArrayOf(),
        topSurface: Boolean = false
    ): Palette {
        val pal = palette(context)
        views.setInt(R.id.w_root, "setBackgroundResource", pal.cardBg)
        // السطح العلوي من لوحة التطبيق لا من نسخة الليل الثابتة:
        // خلطه كان يجعل عدّاد الصلاة داكنًا على داكن عند أحمد.
        if (topSurface) {
            views.setInt(R.id.w_top, "setBackgroundResource", pal.cellBg)
        }
        for (id in inkIds) views.setTextColor(id, pal.ink)
        for (id in mutedIds) views.setTextColor(id, pal.muted)
        for (id in accentIds) views.setTextColor(id, pal.accentText)
        for (id in chipIds) {
            views.setInt(id, "setBackgroundResource", pal.chipBg)
            views.setTextColor(id, pal.accentText)
        }
        for (id in actionIds) {
            views.setInt(id, "setBackgroundResource", pal.actionBg)
            views.setTextColor(id, pal.onAccent)
        }
        for (id in iconIds) views.setInt(id, "setColorFilter", pal.accentText)
        return pal
    }
}
