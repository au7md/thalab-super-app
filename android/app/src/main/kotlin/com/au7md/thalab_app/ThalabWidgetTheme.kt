package com.au7md.thalab_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.os.Build
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews

// =============================================================================
// نظام الويدجت «الكحلي العملي» رقم ١ كما اعتمده أحمد:
// الصلاة ٤×٢، الاختصارات ٢×٢، واختصارات مفردة في المنتقي،
// والصوتيات ورمضان محذوفتان نهائيًا من المنتقي والتخصيص.
// الافتراضي كحلي #1D2C4D ← #14213D، حواف 26dp، لمسة برتقالية
// #F2A65A، وثعلب شفاف صغير في عدّاد الصلاة. لا سبحة ولا يومي.
// قاعدة التخصيص في إعدادات «المزيد» تغيّر السطح (كحلي/فاتح/داكن)
// والشفافية واللمسة والحواف وحجم الخط وما يظهر والاختصارات؛
// الافتراضي يبقى التصميم المعتمد حرفيًا لمن لم يخصّص شيئًا.
// الخطوط: sans-serif للنص وsans-serif-medium للعناوين والأرقام
// في كل الويدجت، بأحجام وتباعدات واحدة عربيًا وإنجليزيًا حتى لا
// تتفاوت العائلات والأوزان بين سطح وآخر.
// =============================================================================

/** اختيارات قاعدة تخصيص الويدجت كما تصل في لقطة التطبيق. */
data class ThalabWidgetCustom(
    val surface: String = "navy",
    val opacity: String = "solid",
    val accent: String = "orange",
    val radius: String = "balanced",
    val textScale: Float = 1f,
    val showFox: Boolean = true,
    val showLocation: Boolean = true,
    val showHijri: Boolean = true,
    val showPrayerIcons: Boolean = true,
    val countdownSeconds: Boolean = true,
    val showShortcutLabels: Boolean = true,
    val shortcuts: List<String> = listOf("mushaf", "adhkar", "gallery", "more")
) {
    val ink: Int
        get() = when (surface) {
            "light" -> 0xFF14213D.toInt()
            "dark" -> 0xFFF7F3EA.toInt()
            else -> 0xFFFFFFFF.toInt()
        }

    val muted: Int
        get() = when (surface) {
            "light" -> 0xFF5D6B82.toInt()
            "dark" -> 0xFFB9C0CC.toInt()
            else -> 0xFFC7D2E8.toInt()
        }

    // اللمسات المضيئة معتمدة على الكحلي والداكن، لكنها على السطح
    // الفاتح أقل من 3:1 (البرتقالية 1.73:1 على خلية النشط) وهي
    // لون نص الصلاة القادمة وأيقونات الاختصارات وشريط التقدم؛
    // فعلى الفاتح وحده درجات داكنة من نفس اللمسات بتباين لا يقل
    // عن 4.5:1 على خلية النشط، مطابقة لمعاينة Dart حرفيًا.
    val accentColor: Int
        get() = if (surface == "light") {
            when (accent) {
                "gold" -> 0xFF8A6414.toInt()
                "teal" -> 0xFF0E7A63.toInt()
                "blue" -> 0xFF2B62C4.toInt()
                "rose" -> 0xFFB93A63.toInt()
                "purple" -> 0xFF6D4BD8.toInt()
                else -> 0xFFA6530E.toInt()
            }
        } else {
            when (accent) {
                "gold" -> 0xFFE7B958.toInt()
                "teal" -> 0xFF39C2A5.toInt()
                "blue" -> 0xFF6EA8FE.toInt()
                "rose" -> 0xFFF28BA8.toInt()
                "purple" -> 0xFFB79CFF.toInt()
                else -> 0xFFF2A65A.toInt()
            }
        }

    val onAccent: Int get() = 0xFF231303.toInt()
}

object ThalabWidgetTheme {
    const val INK = 0xFFFFFFFF.toInt()
    const val MUTED = 0xFFC7D2E8.toInt()
    const val ACCENT = 0xFFF2A65A.toInt()
    const val ON_ACCENT = 0xFF231303.toInt()

    /** درجات المقاس الثلاث لكل ويدجت عند التحجيم: واسع ومربع وشريط. */
    enum class Variant { WIDE, SQUARE, STRIP }

    private val shortcutOptions = setOf(
        "mushaf", "adhkar", "recitations", "qibla", "calendar",
        "gallery", "sadaqah", "alarm", "more", "music"
    )
    private val defaultShortcuts =
        listOf("mushaf", "adhkar", "gallery", "more")

    /** قراءة التخصيص من اللقطة؛ أي قيمة غريبة تعود للافتراضي المعتمد. */
    fun custom(context: Context): ThalabWidgetCustom {
        val json = ThalabWidgetStore.snapshot(context)
            ?.optJSONObject("custom") ?: return ThalabWidgetCustom()
        fun choice(key: String, allowed: Set<String>, fallback: String): String {
            val value = json.optString(key)
            return if (value in allowed) value else fallback
        }
        val shortcuts = ArrayList<String>()
        val raw = json.optJSONArray("shortcuts")
        if (raw != null) {
            for (i in 0 until raw.length()) {
                val value = raw.optString(i)
                if (value in shortcutOptions && value !in shortcuts) {
                    shortcuts.add(value)
                }
            }
        }
        for (fallback in defaultShortcuts) {
            if (shortcuts.size >= 4) break
            if (fallback !in shortcuts) shortcuts.add(fallback)
        }
        return ThalabWidgetCustom(
            surface = choice(
                "surface", setOf("navy", "light", "dark"), "navy"
            ),
            opacity = choice(
                "opacity", setOf("solid", "soft", "translucent"), "solid"
            ),
            accent = choice(
                "accent",
                setOf("orange", "gold", "teal", "blue", "rose", "purple"),
                "orange"
            ),
            radius = choice(
                "radius", setOf("compact", "balanced", "round"), "balanced"
            ),
            textScale = when (json.optString("textSize")) {
                "compact" -> 0.94f
                "large" -> 1.08f
                else -> 1f
            },
            showFox = json.optBoolean("showFox", true),
            showLocation = json.optBoolean("showLocation", true),
            showHijri = json.optBoolean("showHijri", true),
            showPrayerIcons = json.optBoolean("showPrayerIcons", true),
            countdownSeconds = json.optBoolean("countdownSeconds", true),
            showShortcutLabels = json.optBoolean("showShortcutLabels", true),
            shortcuts = shortcuts.take(4)
        )
    }

    fun applyRoot(views: RemoteViews, custom: ThalabWidgetCustom) {
        views.setInt(
            R.id.w_root, "setBackgroundResource", backgroundResource(custom)
        )
    }

    fun backgroundResource(custom: ThalabWidgetCustom): Int =
        when (custom.surface) {
            "light" -> when (custom.opacity) {
                "soft" -> when (custom.radius) {
                    "compact" -> R.drawable.widget_navy_surface_light_soft_compact
                    "round" -> R.drawable.widget_navy_surface_light_soft_round
                    else -> R.drawable.widget_navy_surface_light_soft_balanced
                }
                "translucent" -> when (custom.radius) {
                    "compact" ->
                        R.drawable.widget_navy_surface_light_translucent_compact
                    "round" ->
                        R.drawable.widget_navy_surface_light_translucent_round
                    else ->
                        R.drawable.widget_navy_surface_light_translucent_balanced
                }
                else -> when (custom.radius) {
                    "compact" -> R.drawable.widget_navy_surface_light_solid_compact
                    "round" -> R.drawable.widget_navy_surface_light_solid_round
                    else -> R.drawable.widget_navy_surface_light_solid_balanced
                }
            }
            "dark" -> when (custom.opacity) {
                "soft" -> when (custom.radius) {
                    "compact" -> R.drawable.widget_navy_surface_dark_soft_compact
                    "round" -> R.drawable.widget_navy_surface_dark_soft_round
                    else -> R.drawable.widget_navy_surface_dark_soft_balanced
                }
                "translucent" -> when (custom.radius) {
                    "compact" ->
                        R.drawable.widget_navy_surface_dark_translucent_compact
                    "round" ->
                        R.drawable.widget_navy_surface_dark_translucent_round
                    else ->
                        R.drawable.widget_navy_surface_dark_translucent_balanced
                }
                else -> when (custom.radius) {
                    "compact" -> R.drawable.widget_navy_surface_dark_solid_compact
                    "round" -> R.drawable.widget_navy_surface_dark_solid_round
                    else -> R.drawable.widget_navy_surface_dark_solid_balanced
                }
            }
            else -> when (custom.opacity) {
                "soft" -> when (custom.radius) {
                    "compact" -> R.drawable.widget_navy_surface_navy_soft_compact
                    "round" -> R.drawable.widget_navy_surface_navy_soft_round
                    else -> R.drawable.widget_navy_surface_navy_soft_balanced
                }
                "translucent" -> when (custom.radius) {
                    "compact" ->
                        R.drawable.widget_navy_surface_navy_translucent_compact
                    "round" ->
                        R.drawable.widget_navy_surface_navy_translucent_round
                    else ->
                        R.drawable.widget_navy_surface_navy_translucent_balanced
                }
                else -> when (custom.radius) {
                    "compact" -> R.drawable.widget_navy_surface_navy_solid_compact
                    "round" -> R.drawable.widget_navy_surface_navy_solid_round
                    else -> R.drawable.widget_navy_surface_navy_solid_balanced
                }
            }
        }

    fun cellResource(custom: ThalabWidgetCustom, active: Boolean): Int =
        when (custom.surface) {
            "light" -> if (active) R.drawable.widget_navy_cell_on_light
            else R.drawable.widget_navy_cell_light
            "dark" -> if (active) R.drawable.widget_navy_cell_on_dark
            else R.drawable.widget_navy_cell_dark
            else -> if (active) R.drawable.widget_navy_cell_on_navy
            else R.drawable.widget_navy_cell_navy
        }

    fun toolResource(custom: ThalabWidgetCustom): Int =
        when (custom.surface) {
            "light" -> R.drawable.widget_navy_tool_light
            "dark" -> R.drawable.widget_navy_tool_dark
            else -> R.drawable.widget_navy_tool_navy
        }

    fun circleResource(custom: ThalabWidgetCustom): Int =
        when (custom.surface) {
            "light" -> R.drawable.widget_navy_circle_light
            "dark" -> R.drawable.widget_navy_circle_dark
            else -> R.drawable.widget_navy_circle_navy
        }

    /**
     * لون شريط التقدم يتبع السطح واللمسة. RemoteViews لا يقبل
     * تبديل ProgressDrawable برقم مورد؛ الطريق الصحيح على
     * أندرويد ١٢+ هو setColorStateList لصبغتي التقدم والخلفية.
     * قبل ذلك يبقى رسم التخطيط الكحلي البرتقالي المعتمد.
     */
    fun applyProgress(
        views: RemoteViews,
        id: Int,
        custom: ThalabWidgetCustom
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        val track = if (custom.surface == "light") {
            0x2414213D
        } else {
            0x29FFFFFF
        }
        views.setColorStateList(
            id,
            "setProgressTintList",
            ColorStateList.valueOf(custom.accentColor)
        )
        views.setColorStateList(
            id,
            "setProgressBackgroundTintList",
            ColorStateList.valueOf(track)
        )
    }

    fun text(
        views: RemoteViews,
        id: Int,
        color: Int,
        baseSp: Float,
        custom: ThalabWidgetCustom
    ) {
        views.setTextColor(id, color)
        views.setTextViewTextSize(
            id, TypedValue.COMPLEX_UNIT_SP, baseSp * custom.textScale
        )
    }

    fun tint(views: RemoteViews, id: Int, color: Int) {
        views.setInt(id, "setColorFilter", color)
    }

    fun visible(views: RemoteViews, id: Int, show: Boolean) {
        views.setViewVisibility(id, if (show) View.VISIBLE else View.GONE)
    }

    /**
     * يبني الويدجت بدرجاتها الثلاث: على أندرويد ١٢+ تُسلَّم كلها
     * دفعة واحدة فيختار النظام بالمقاس الفعلي عند التحجيم؛ وقبل
     * ذلك يُختار بالمقاس الفعلي من خيارات اللانشر واتجاه الشاشة.
     * [wideMinHeight] أدنى ارتفاع تتسع له الدرجة الواسعة فعلًا:
     * واسعة الصلاة ~١٧٠dp، فعتبة ١٠٠ القديمة رسمت
     * الواسعة مضغوطة مقصوصة الأزرار في صف واحد طويل الخلية؛
     * تحت العتبة يُرسم الشريط المتكامل بدل القص.
     */
    fun responsive(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        wideMinHeight: Int = 100,
        bind: (Variant) -> RemoteViews
    ): RemoteViews {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // GEN-05: الشريط بمقاسين نفس الدرجة والمحتوى، فيُبنى
            // مرة واحدة ويُسلَّم للمقاسين بدل بناء مكرر كل نبضة.
            val strip = bind(Variant.STRIP)
            val variants = mapOf(
                SizeF(110f, 70f) to strip,
                SizeF(140f, 150f) to bind(Variant.SQUARE),
                SizeF(250f, 70f) to strip,
                SizeF(250f, wideMinHeight.toFloat()) to bind(Variant.WIDE)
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
        return bind(variantFor(width, height, wideMinHeight))
    }

    fun variantFor(
        width: Int,
        height: Int,
        wideMinHeight: Int = 100
    ): Variant = when {
        width <= 0 || height <= 0 -> Variant.WIDE
        width >= 250 && height >= wideMinHeight -> Variant.WIDE
        width >= 200 && height < wideMinHeight -> Variant.STRIP
        else -> Variant.SQUARE
    }
}
