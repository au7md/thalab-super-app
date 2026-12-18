package com.au7md.thalab_app

import android.content.Context
import android.content.res.Configuration
import android.widget.RemoteViews
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

// =============================================================================
// ثيم الويدجت من التطبيق نفسه لا من نظام الهاتف: الوضع (فاتح/داكن/
// حسب النظام) ولون التمييز المختار يُقرآن من تفضيلات Flutter،
// والأسطح مشتقة بنفس معادلة «تدرّج سماوي» في Dart
// (ThalabAccentPreset.surfaces): بطاقة فاتحة #FFFDF7، وبطاقة داكنة
// مغموسة بلون الثيم. قبل هذا كانت البطاقات تتبع ليل النظام وحده،
// فتظهر كريمية والتطبيق داكن إن كان النظام فاتحًا، ولا لون ثيم فيها.
// =============================================================================
object ThalabWidgetTheme {

    class Palette(
        val dark: Boolean,
        val primary: Int,
        val onAccent: Int,
        val ink: Int,
        val muted: Int,
        val accentText: Int,
        val cardBg: Int,
        val actionBg: Int,
        val chipBg: Int,
        val cellOnBg: Int
    )

    private class Preset(
        val primary: Int,
        val onAccent: Int,
        val cardDark: Int,
        val action: Int,
        val chipLight: Int,
        val chipDark: Int,
        val cellOn: Int
    )

    private fun preset(name: String?): Preset = when (name) {
        "royalBlue" -> Preset(
            0xFF2563EB.toInt(), 0xFFFFFFFF.toInt(),
            R.drawable.widget_card_bg_dark_blue,
            R.drawable.widget_action_bg_blue,
            R.drawable.widget_chip_bg_light_blue,
            R.drawable.widget_chip_bg_dark_blue,
            R.drawable.widget_cell_on_bg_blue
        )
        "emerald" -> Preset(
            0xFF059669.toInt(), 0xFF121316.toInt(),
            R.drawable.widget_card_bg_dark_emerald,
            R.drawable.widget_action_bg_emerald,
            R.drawable.widget_chip_bg_light_emerald,
            R.drawable.widget_chip_bg_dark_emerald,
            R.drawable.widget_cell_on_bg_emerald
        )
        "amethyst" -> Preset(
            0xFF7C3AED.toInt(), 0xFFFFFFFF.toInt(),
            R.drawable.widget_card_bg_dark_amethyst,
            R.drawable.widget_action_bg_amethyst,
            R.drawable.widget_chip_bg_light_amethyst,
            R.drawable.widget_chip_bg_dark_amethyst,
            R.drawable.widget_cell_on_bg_amethyst
        )
        "crimson" -> Preset(
            0xFFE11D48.toInt(), 0xFFFFFFFF.toInt(),
            R.drawable.widget_card_bg_dark_crimson,
            R.drawable.widget_action_bg_crimson,
            R.drawable.widget_chip_bg_light_crimson,
            R.drawable.widget_chip_bg_dark_crimson,
            R.drawable.widget_cell_on_bg_crimson
        )
        else -> Preset(
            0xFFF36B21.toInt(), 0xFF191714.toInt(),
            R.drawable.widget_card_bg_dark_fox,
            R.drawable.widget_action_bg_fox,
            R.drawable.widget_chip_bg_light_fox,
            R.drawable.widget_chip_bg_dark_fox,
            R.drawable.widget_cell_on_bg_fox
        )
    }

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
        val name = try {
            context.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            ).getString("flutter.app_accent_preset", "foxOrange")
        } catch (e: Exception) {
            "foxOrange"
        }
        val p = preset(name)
        val card = if (dark) blend(p.primary, 0.22, 0xFF1E1B24.toInt())
        else 0xFFFFFDF7.toInt()
        return Palette(
            dark = dark,
            primary = p.primary,
            onAccent = p.onAccent,
            ink = if (dark) 0xFFF2ECDF.toInt() else 0xFF3A2C1B.toInt(),
            muted = if (dark) blend(p.primary, 0.18, 0xFFB8AC9C.toInt())
            else blend(p.primary, 0.16, 0xFF7A6A55.toInt()),
            accentText = readable(p.primary, card, dark),
            cardBg = if (dark) p.cardDark
            else R.drawable.widget_card_bg_sky_light,
            actionBg = p.action,
            chipBg = if (dark) p.chipDark else p.chipLight,
            cellOnBg = p.cellOn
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
        iconIds: IntArray = intArrayOf()
    ): Palette {
        val pal = palette(context)
        views.setInt(R.id.w_root, "setBackgroundResource", pal.cardBg)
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

    private fun blend(color: Int, alpha: Double, base: Int): Int {
        fun ch(c: Int, b: Int): Int =
            (c * alpha + b * (1 - alpha) + 0.5).toInt().coerceIn(0, 255)
        return (0xFF shl 24) or
            (ch((color shr 16) and 0xFF, (base shr 16) and 0xFF) shl 16) or
            (ch((color shr 8) and 0xFF, (base shr 8) and 0xFF) shl 8) or
            ch(color and 0xFF, base and 0xFF)
    }

    /** لون الثيم كنص صغير: يُغمَّق فاتحًا ويُفتَّح داكنًا حتى 4.5:1. */
    private fun readable(color: Int, card: Int, dark: Boolean): Int {
        var adjusted = color
        repeat(40) {
            if (contrast(adjusted, card) >= 4.5) return adjusted
            adjusted = blend(
                if (dark) 0xFFFFFFFF.toInt() else 0xFF000000.toInt(),
                0.08, adjusted
            )
        }
        return adjusted
    }

    private fun luminance(color: Int): Double {
        fun lin(v: Int): Double {
            val s = v / 255.0
            return if (s <= 0.03928) s / 12.92
            else ((s + 0.055) / 1.055).pow(2.4)
        }
        return 0.2126 * lin((color shr 16) and 0xFF) +
            0.7152 * lin((color shr 8) and 0xFF) +
            0.0722 * lin(color and 0xFF)
    }

    private fun contrast(a: Int, b: Int): Double {
        val l1 = luminance(a)
        val l2 = luminance(b)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}
