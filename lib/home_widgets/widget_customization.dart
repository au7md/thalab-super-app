// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// قاعدة تخصيص الويدجت «الكحلي العملي» رقم ١.
///
/// الافتراضي هو التصميم المعتمد حرفيًا: سطح كحلي صلب، لمسة
/// برتقالية، حواف 26، خط متوازن، وكل العناصر العملية ظاهرة،
/// والاختصارات المصحف/الأذكار/المعرض/المزيد. كل اختيار هنا
/// وظيفي: يُحفظ، يدخل لقطة الويدجت، ويطبّقه Kotlin فورًا على
/// النسخ الموجودة على الشاشة الرئيسية، بلا سبحة في أي قائمة.
class WidgetCustomization {
  const WidgetCustomization({
    this.surface = 'navy',
    this.opacity = 'solid',
    this.accent = 'orange',
    this.radius = 'balanced',
    this.textSize = 'balanced',
    this.showFox = true,
    this.showLocation = true,
    this.showHijri = true,
    this.showPrayerIcons = true,
    this.countdownSeconds = true,
    this.showShortcutLabels = true,
    this.shortcuts = defaultShortcuts,
  });

  final String surface;
  final String opacity;
  final String accent;
  final String radius;
  final String textSize;
  final bool showFox;
  final bool showLocation;
  final bool showHijri;
  final bool showPrayerIcons;
  final bool countdownSeconds;
  final bool showShortcutLabels;
  final List<String> shortcuts;

  static const List<String> surfaceOptions = ['navy', 'light', 'dark'];
  static const List<String> opacityOptions = ['solid', 'soft', 'translucent'];
  static const List<String> accentOptions = [
    'orange',
    'gold',
    'teal',
    'blue',
    'rose',
    'purple',
  ];
  static const List<String> radiusOptions = ['compact', 'balanced', 'round'];
  static const List<String> textSizeOptions = ['compact', 'balanced', 'large'];
  static const List<String> shortcutOptions = [
    'mushaf',
    'adhkar',
    'recitations',
    'qibla',
    'calendar',
    'gallery',
    'sadaqah',
    'alarm',
    'more',
    'music',
  ];
  static const List<String> defaultShortcuts = [
    'mushaf',
    'adhkar',
    'gallery',
    'more',
  ];

  static const String _prefix = 'widget_custom_';

  double get radiusDp => switch (radius) {
    'compact' => 18,
    'round' => 34,
    _ => 26,
  };

  double get surfaceAlpha => switch (opacity) {
    'soft' => 0.92,
    'translucent' => 0.84,
    _ => 1,
  };

  double get textScale => switch (textSize) {
    'compact' => 0.94,
    'large' => 1.08,
    _ => 1,
  };

  /// اللمسات المضيئة معتمدة على الكحلي والداكن، لكنها على السطح
  /// الفاتح أقل من 3:1 (البرتقالية 1.73:1 على خلية النشط) وهي
  /// لون نص وأيقونة وشريط تقدم؛ فعلى الفاتح وحده درجات داكنة من
  /// نفس اللمسات بتباين لا يقل عن 4.5:1 على خلية النشط. يطابق
  /// Kotlin في ThalabWidgetTheme حرفيًا حتى تصدق المعاينة.
  Color get accentColor => surface == 'light'
      ? switch (accent) {
          'gold' => const Color(0xFF8A6414),
          'teal' => const Color(0xFF0E7A63),
          'blue' => const Color(0xFF2B62C4),
          'rose' => const Color(0xFFB93A63),
          'purple' => const Color(0xFF6D4BD8),
          _ => const Color(0xFFA6530E),
        }
      : switch (accent) {
          'gold' => const Color(0xFFE7B958),
          'teal' => const Color(0xFF39C2A5),
          'blue' => const Color(0xFF6EA8FE),
          'rose' => const Color(0xFFF28BA8),
          'purple' => const Color(0xFFB79CFF),
          _ => const Color(0xFFF2A65A),
        };

  Color get onAccent => const Color(0xFF231303);

  WidgetSurfacePalette get palette => switch (surface) {
    'light' => const WidgetSurfacePalette(
      start: Color(0xFFFFFFFF),
      end: Color(0xFFEEF3FA),
      ink: Color(0xFF14213D),
      muted: Color(0xFF5D6B82),
      cell: Color(0x0F14213D),
      tool: Color(0x1214213D),
      circle: Color(0x1414213D),
      highlight: Color(0xFFE7EEF9),
      border: Color(0x1F14213D),
      track: Color(0x2414213D),
    ),
    'dark' => const WidgetSurfacePalette(
      start: Color(0xFF151A24),
      end: Color(0xFF0B0F16),
      ink: Color(0xFFF7F3EA),
      muted: Color(0xFFB9C0CC),
      cell: Color(0x0FFFFFFF),
      tool: Color(0x17FFFFFF),
      circle: Color(0x1AFFFFFF),
      highlight: Color(0xFF05080D),
      border: Color(0x14FFFFFF),
      track: Color(0x29FFFFFF),
    ),
    _ => const WidgetSurfacePalette(
      start: Color(0xFF1D2C4D),
      end: Color(0xFF14213D),
      ink: Color(0xFFFFFFFF),
      muted: Color(0xFFC7D2E8),
      cell: Color(0x0FFFFFFF),
      tool: Color(0x17FFFFFF),
      circle: Color(0x1AFFFFFF),
      highlight: Color(0xFF0E1830),
      border: Color(0x14FFFFFF),
      track: Color(0x29FFFFFF),
    ),
  };

  WidgetCustomization copyWith({
    String? surface,
    String? opacity,
    String? accent,
    String? radius,
    String? textSize,
    bool? showFox,
    bool? showLocation,
    bool? showHijri,
    bool? showPrayerIcons,
    bool? countdownSeconds,
    bool? showShortcutLabels,
    List<String>? shortcuts,
  }) {
    return WidgetCustomization(
      surface: surface ?? this.surface,
      opacity: opacity ?? this.opacity,
      accent: accent ?? this.accent,
      radius: radius ?? this.radius,
      textSize: textSize ?? this.textSize,
      showFox: showFox ?? this.showFox,
      showLocation: showLocation ?? this.showLocation,
      showHijri: showHijri ?? this.showHijri,
      showPrayerIcons: showPrayerIcons ?? this.showPrayerIcons,
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      showShortcutLabels: showShortcutLabels ?? this.showShortcutLabels,
      shortcuts: shortcuts ?? this.shortcuts,
    );
  }

  Map<String, Object?> toSnapshot() => {
    'surface': surface,
    'opacity': opacity,
    'accent': accent,
    'radius': radius,
    'textSize': textSize,
    'showFox': showFox,
    'showLocation': showLocation,
    'showHijri': showHijri,
    'showPrayerIcons': showPrayerIcons,
    'countdownSeconds': countdownSeconds,
    'showShortcutLabels': showShortcutLabels,
    'shortcuts': shortcuts,
  };

  static List<String> normalizeShortcuts(Iterable<String?> values) {
    final out = <String>[];
    for (final value in values) {
      if (value != null &&
          shortcutOptions.contains(value) &&
          !out.contains(value)) {
        out.add(value);
      }
    }
    for (final fallback in defaultShortcuts) {
      if (out.length >= 4) break;
      if (!out.contains(fallback)) out.add(fallback);
    }
    return out.take(4).toList(growable: false);
  }

  static String _choice(String? value, List<String> options, String fallback) =>
      options.contains(value) ? value! : fallback;

  static Future<WidgetCustomization> load() async {
    final prefs = await SharedPreferences.getInstance();
    return WidgetCustomization(
      surface: _choice(
        prefs.getString('${_prefix}surface'),
        surfaceOptions,
        'navy',
      ),
      opacity: _choice(
        prefs.getString('${_prefix}opacity'),
        opacityOptions,
        'solid',
      ),
      accent: _choice(
        prefs.getString('${_prefix}accent'),
        accentOptions,
        'orange',
      ),
      radius: _choice(
        prefs.getString('${_prefix}radius'),
        radiusOptions,
        'balanced',
      ),
      textSize: _choice(
        prefs.getString('${_prefix}text_size'),
        textSizeOptions,
        'balanced',
      ),
      showFox: prefs.getBool('${_prefix}show_fox') ?? true,
      showLocation: prefs.getBool('${_prefix}show_location') ?? true,
      showHijri: prefs.getBool('${_prefix}show_hijri') ?? true,
      showPrayerIcons: prefs.getBool('${_prefix}show_prayer_icons') ?? true,
      countdownSeconds: prefs.getBool('${_prefix}countdown_seconds') ?? true,
      showShortcutLabels:
          prefs.getBool('${_prefix}show_shortcut_labels') ?? true,
      shortcuts: normalizeShortcuts(
        prefs.getStringList('${_prefix}shortcuts') ?? defaultShortcuts,
      ),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${_prefix}surface', surface);
    await prefs.setString('${_prefix}opacity', opacity);
    await prefs.setString('${_prefix}accent', accent);
    await prefs.setString('${_prefix}radius', radius);
    await prefs.setString('${_prefix}text_size', textSize);
    await prefs.setBool('${_prefix}show_fox', showFox);
    await prefs.setBool('${_prefix}show_location', showLocation);
    await prefs.setBool('${_prefix}show_hijri', showHijri);
    await prefs.setBool('${_prefix}show_prayer_icons', showPrayerIcons);
    await prefs.setBool('${_prefix}countdown_seconds', countdownSeconds);
    await prefs.setBool('${_prefix}show_shortcut_labels', showShortcutLabels);
    await prefs.setStringList('${_prefix}shortcuts', shortcuts);
  }

  /// لمسة الويدجت المقابلة للون ثيم التطبيق المختار: تأكيد
  /// الأخضر في الإعدادات يلوّن الويدجت أخضر مائيًا فورًا،
  /// والأزرق أزرق والبنفسجي بنفسجيًا والياقوتي ورديًا،
  /// وبرتقالي الثعلب يرجع بلمسة الكحلي المعتمدة. تخصيص
  /// الويدجت اليدوي بعدها يبقى حتى تأكيد لون تطبيق جديد.
  static String accentForAppPreset(String presetName) => switch (presetName) {
    'emerald' => 'teal',
    'royalBlue' => 'blue',
    'amethyst' => 'purple',
    'crimson' => 'rose',
    _ => 'orange',
  };

  static const String _accentSyncFlag = 'widget_custom_accent_synced_v1';

  /// مزامنة لمسة الويدجت مع لون التطبيق. [force] عند تأكيد
  /// لون جديد في الإعدادات؛ وبلا قوة مرة واحدة فقط لمن اختار
  /// لونه قبل هذه المزامنة فبقيت ويدجته برتقالية.
  static Future<void> syncAccentFromAppPreset(
    String presetName, {
    bool force = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (!force && (prefs.getBool(_accentSyncFlag) ?? false)) return;
    final current = await load();
    final next = accentForAppPreset(presetName);
    if (current.accent != next) {
      await current.copyWith(accent: next).save();
    }
    await prefs.setBool(_accentSyncFlag, true);
  }

  static Future<WidgetCustomization> reset() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().where((key) => key.startsWith(_prefix))) {
      await prefs.remove(key);
    }
    // الرجوع للكحلي المعتمد قرار صريح بلمسته البرتقالية:
    // علم المزامنة يبقى حتى لا يعيد دفع اللقطة تلوينها.
    await prefs.setBool(_accentSyncFlag, true);
    return const WidgetCustomization();
  }
}

/// ألوان سطح الويدجت في المعاينة، مطابقة لرسومات Kotlin.
class WidgetSurfacePalette {
  const WidgetSurfacePalette({
    required this.start,
    required this.end,
    required this.ink,
    required this.muted,
    required this.cell,
    required this.tool,
    required this.circle,
    required this.highlight,
    required this.border,
    required this.track,
  });

  final Color start;
  final Color end;
  final Color ink;
  final Color muted;
  final Color cell;
  final Color tool;
  final Color circle;
  final Color highlight;
  final Color border;
  final Color track;
}
