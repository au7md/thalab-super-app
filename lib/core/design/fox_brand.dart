// الهوية البصرية الجديدة للثعلب: ألوان دافئة مستوحاة من الشعار نفسه.
// هذه طبقة مستقلة قابلة للاختبار؛ لا تستبدل الثيم الحالي ولا تغيّر الشاشات
// تلقائيًا. تُستخدم تدريجيًا عند تحويل كل قسم واعتماد تصميمه.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

enum FoxSection { rafiq, gallery, music, more }

@immutable
class FoxSectionPalette {
  const FoxSectionPalette({
    required this.accent,
    required this.accentDeep,
    required this.tint,
    required this.surface,
    required this.surfaceNight,
    required this.ink,
    required this.inkNight,
  });

  final Color accent;
  final Color accentDeep;
  final Color tint;
  final Color surface;
  final Color surfaceNight;
  final Color ink;
  final Color inkNight;

  Color get onAccent => const Color(0xFF17120E);
  Color backgroundFor(Brightness brightness) =>
      brightness == Brightness.dark ? const Color(0xFF151311) : tint;
  Color cardFor(Brightness brightness) =>
      brightness == Brightness.dark ? surfaceNight : surface;
  Color inkFor(Brightness brightness) =>
      brightness == Brightness.dark ? inkNight : ink;
}

abstract final class FoxBrand {
  static const Color orange = Color(0xFFF36B21);
  static const Color ember = Color(0xFFB83A18);
  static const Color ivory = Color(0xFFFFF7ED);
  static const Color charcoal = Color(0xFF191714);
  static const Color ink = Color(0xFF2B211B);
  static const Color muted = Color(0xFF76685D);

  static const Color nightBackground = Color(0xFF151311);
  static const Color nightSurface = Color(0xFF211D19);
  static const Color nightInk = Color(0xFFF7EEE5);

  static const Map<FoxSection, FoxSectionPalette> sections = {
    FoxSection.rafiq: FoxSectionPalette(
      accent: Color(0xFFE96A25), accentDeep: Color(0xFF9E3D13),
      tint: Color(0xFFFFF2E7), surface: Color(0xFFFFFCF8),
      surfaceNight: Color(0xFF292019), ink: Color(0xFF39251A),
      inkNight: Color(0xFFFFE9D8),
    ),
    FoxSection.gallery: FoxSectionPalette(
      accent: Color(0xFFC65B3C), accentDeep: Color(0xFF873923),
      tint: Color(0xFFFFF0EB), surface: Color(0xFFFFFCFA),
      surfaceNight: Color(0xFF2A1F1C), ink: Color(0xFF3B241F),
      inkNight: Color(0xFFFFE8E1),
    ),
    FoxSection.music: FoxSectionPalette(
      accent: Color(0xFFD59A2A), accentDeep: Color(0xFF80520B),
      tint: Color(0xFFFFF7E5), surface: Color(0xFFFFFDF7),
      surfaceNight: Color(0xFF292416), ink: Color(0xFF382B13),
      inkNight: Color(0xFFFFEFC8),
    ),
    FoxSection.more: FoxSectionPalette(
      accent: Color(0xFF78865A), accentDeep: Color(0xFF45502F),
      tint: Color(0xFFF2F4EA), surface: Color(0xFFFCFDF9),
      surfaceNight: Color(0xFF22271C), ink: Color(0xFF29321F),
      inkNight: Color(0xFFEDF3DF),
    ),
  };

  static FoxSectionPalette forSection(FoxSection section) => sections[section]!;
}
