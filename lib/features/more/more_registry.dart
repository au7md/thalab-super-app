// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/app_routes.dart';
import '../../l10n/app_localizations.dart';
import 'alarm/alarm_screen.dart';
import 'developer_sheet.dart';
import 'more_corner_design.dart';
import 'quick_notes_screen.dart';
import 'utilities/quick_utilities.dart';
import '../../core/transitions.dart';

/// عنصر واحد باقٍ في قسم «المزيد» بعد إعادة التنظيم
/// (تصور 2026-12-25): منبّه الثعلب، ملاحظات سريعة، خزنة
/// الثعلب السرية، حاسبة العمر، كلمات المرور، النسخ
/// الاحتياطي، عن المطوّر. ركن الطلاب وواحة التركيز ومنشئ
/// QR خرجوا من «المزيد» نهائيًا فلا مدخل لهم هنا.
///
/// لون كل عنصر هو لون هويته من [MoreCornerColors] نفسه:
/// بطاقته في الرئيسية وترويسة قسمه من الداخل بلون واحد.
class MoreTool {
  final String id;
  final IconData icon;
  final Color color;
  final Future<void> Function(BuildContext context) open;

  const MoreTool({
    required this.id,
    required this.icon,
    required this.color,
    required this.open,
  });

  String titleFor(AppLocalizations l10n) => switch (id) {
    'alarm' => l10n.moreToolAlarmTitle,
    'notes' => l10n.moreNotesTitle,
    'vault' => l10n.moreToolVaultTitle,
    'age' => l10n.moreToolAgeTitle,
    'password' => l10n.moreToolPasswordTitle,
    'backup' => l10n.moreToolBackupTitle,
    'developer' => l10n.settingsAboutDeveloperTitle,
    _ => id,
  };

  String subtitleFor(AppLocalizations l10n) => switch (id) {
    'alarm' => l10n.moreToolAlarmSubtitle,
    'notes' => l10n.moreNotesSubtitle,
    'vault' => l10n.moreToolVaultSubtitle,
    'age' => l10n.moreToolAgeSubtitle,
    'password' => l10n.moreToolPasswordSubtitle,
    'backup' => l10n.moreToolBackupSubtitle,
    'developer' => l10n.settingsAboutDeveloperSub,
    _ => '',
  };
}

Future<void> _push(BuildContext context, Widget page) async {
  await Navigator.push(context, ThalabPageRoute(builder: (_) => page));
}

/// مداخل «المزيد» الباقية فقط، بترتيب ظهورها في التصور
/// المعتمد: منبّه عريض، ملاحظات عريضة، خزنة عريضة،
/// عمر/كلمات مرور صفًا، نسخ/مطوّر صفًا أسفل.
class MoreRegistry {
  MoreRegistry._();

  static final List<MoreTool> all = [
    MoreTool(
      id: 'alarm',
      icon: Icons.alarm_rounded,
      color: MoreCornerColors.alarm,
      open: (c) => _push(c, const AlarmScreen()),
    ),
    MoreTool(
      id: 'notes',
      icon: Icons.sticky_note_2_rounded,
      color: MoreCornerColors.notes,
      open: (c) => _push(c, const QuickNotesScreen()),
    ),
    MoreTool(
      id: 'vault',
      icon: Icons.lock_rounded,
      color: MoreCornerColors.vault,
      open: (c) => AppRoutes.push(c, AppRoute.vault2),
    ),
    MoreTool(
      id: 'age',
      icon: QuickUtilitiesSheet.ageIcon,
      color: MoreCornerColors.age,
      open: (c) async => QuickUtilitiesSheet.showAgeCalculator(c),
    ),
    MoreTool(
      id: 'password',
      icon: QuickUtilitiesSheet.passwordIcon,
      color: MoreCornerColors.password,
      open: (c) async => QuickUtilitiesSheet.showPasswordGenerator(c),
    ),
    MoreTool(
      id: 'backup',
      icon: Icons.cloud_sync_rounded,
      color: MoreCornerColors.backup,
      open: (c) => AppRoutes.push(c, AppRoute.backup),
    ),
    MoreTool(
      id: 'developer',
      icon: Icons.eco_rounded,
      color: MoreCornerColors.developer,
      open: (c) async => showDeveloperSheet(c),
    ),
  ];

  static MoreTool? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// الأداتان الصغيرتان وحدهما.
  static List<MoreTool> get smallTools => [byId('age')!, byId('password')!];
}
