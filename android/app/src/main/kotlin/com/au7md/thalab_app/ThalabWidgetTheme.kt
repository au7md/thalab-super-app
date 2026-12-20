package com.au7md.thalab_app

import android.content.Context
import android.content.res.Configuration
import android.widget.RemoteViews

// =============================================================================
// ثيم الويدجت الست «زجاج ليلي» كما في التصميم المعتمد: سطح
// داكن ملوّن بتدرّج هادئ ولمسة لونية خاصة بكل ويدجت، خلايا
// زجاجية شفافة قليلًا وحواف كبيرة ونص فاتح، والثعلب شفاف
// بلا خلفية. الهوية ثابتة على الشاشة الرئيسية في وضعي التطبيق.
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
        appDark(context) // يبقى قراءة وضع التطبيق لعقود أخرى
        return Palette(
            dark = true,
            onAccent = 0xFF17202F.toInt(),
            ink = 0xFFF4F7FC.toInt(),
            muted = 0xFFA9BCD4.toInt(),
            accentText = 0xFFE8B57E.toInt(),
            cardBg = R.drawable.widget_card_bg_dark,
            actionBg = R.drawable.widget_glass_action_prayer,
            chipBg = R.drawable.widget_glass_pill,
            cellBg = R.drawable.widget_glass_cell,
            cellOnBg = R.drawable.widget_glass_on,
            tileBg = R.drawable.widget_glass_tile,
            refreshBg = R.drawable.widget_glass_pill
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
        topSurface: Boolean = false,
        cardRes: Int = 0,
        accentColor: Int = 0,
        actionRes: Int = 0
    ): Palette {
        val base = palette(context)
        val pal = Palette(
            dark = true, onAccent = base.onAccent, ink = base.ink,
            muted = base.muted,
            accentText = if (accentColor != 0) accentColor else base.accentText,
            cardBg = if (cardRes != 0) cardRes else base.cardBg,
            actionBg = if (actionRes != 0) actionRes else base.actionBg,
            chipBg = base.chipBg, cellBg = base.cellBg,
            cellOnBg = base.cellOnBg, tileBg = base.tileBg,
            refreshBg = base.refreshBg
        )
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
