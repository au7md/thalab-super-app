// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/app_routes.dart';
import '../../core/design/thalab_design.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import 'utilities/qr_corner_screen.dart';
import 'utilities/quick_utilities.dart';

/// عنصر واحد باقٍ في قسم «المزيد» بعد إعادة البناء.
///
/// السجل لم يعد سجل بحث: المحاكاة المعتمدة بلا بحث أدوات ولا مفضلة
/// ولا أخيرة ولا شرائح تصنيفات، فحُذفت كلمات البحث والتصنيف
/// والمضيف (parentId) وchildrenOf معها. ما بقي هنا هو مداخل
/// «المزيد» نفسها فقط: ركن الطلاب، واحة التركيز، جيب الثعلب
/// السري، ركن QR، الأدوات الصغيرة الخمس، والنسخ الاحتياطي.
/// الأركان الباقية داخل أقسامها (محطة مكتبتي ورف الصوتيات
/// الطويلة واستوديو التدريب ومكتب التفريغ ولوحاتي في الموسيقى/
/// المعرض، وسجل الأخطاء في الإعدادات) مدخلها اليومي في قسمها،
/// فلا مدخل مكرر لها هنا ولا حذف لميزاتها.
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
        'student_hub' => l10n.moreToolStudentHubTitle,
        'focus' => l10n.moreToolFocusTitle,
        'vault' => l10n.moreToolVaultTitle,
        'qr' => l10n.moreToolQrTitle,
        'age' => l10n.moreToolAgeTitle,
        'password' => l10n.moreToolPasswordTitle,
        'text' => l10n.moreToolTextTitle,
        'percent' => l10n.moreToolPercentTitle,
        'date_diff' => l10n.moreToolDateDiffTitle,
        'backup' => l10n.moreToolBackupTitle,
        _ => id,
      };

  String subtitleFor(AppLocalizations l10n) => switch (id) {
        'student_hub' => l10n.moreToolStudentHubSubtitle,
        'focus' => l10n.moreToolFocusSubtitle,
        'vault' => l10n.moreToolVaultSubtitle,
        'qr' => l10n.moreToolQrSubtitle,
        'age' => l10n.moreToolAgeSubtitle,
        'password' => l10n.moreToolPasswordSubtitle,
        'text' => l10n.moreToolTextSubtitle,
        'percent' => l10n.moreToolPercentSubtitle,
        'date_diff' => l10n.moreToolDateDiffSubtitle,
        'backup' => l10n.moreToolBackupSubtitle,
        _ => '',
      };
}

Future<void> _push(BuildContext context, Widget page) async {
  await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

/// مداخل «المزيد» الباقية فقط، بترتيب ظهورها في المحاكاة.
class MoreRegistry {
  MoreRegistry._();

  static final List<MoreTool> all = [
    // ---------- الأركان ----------
    MoreTool(
      id: 'student_hub',
      icon: Icons.school_rounded,
      color: ThalabTheme.foxOrange,
      open: (c) => AppRoutes.push(c, AppRoute.studentHub),
    ),
    MoreTool(
      id: 'focus',
      icon: Icons.timer_rounded,
      color: MoreSunny.sage,
      open: (c) => AppRoutes.push(c, AppRoute.pomodoro),
    ),
    // جيب واحد مقفول يسكن «المزيد» كبطاقة داكنة عريضة؛ لا نسخة
    // ثانية مخفية ولا بلاطات متناثرة.
    MoreTool(
      id: 'vault',
      icon: Icons.enhanced_encryption_rounded,
      color: MoreSunny.emberDeep,
      open: (c) => AppRoutes.push(c, AppRoute.vault2),
    ),

    // ---------- الأدوات ----------
    // ركن QR واحد (إنشاء وقراءة بتبويبين داخل شاشته).
    MoreTool(
      id: 'qr',
      icon: Icons.qr_code_2_rounded,
      color: MoreSunny.ink,
      open: (c) => _push(c, const QrCornerScreen()),
    ),
    // الأدوات الصغيرة الخمس.
    MoreTool(
      id: 'age',
      icon: Icons.cake_rounded,
      color: MoreSunny.goldDeep,
      open: (c) async => QuickUtilitiesSheet.showAgeCalculator(c),
    ),
    MoreTool(
      id: 'password',
      icon: Icons.password_rounded,
      color: MoreSunny.ember,
      open: (c) async => QuickUtilitiesSheet.showPasswordGenerator(c),
    ),
    MoreTool(
      id: 'text',
      icon: Icons.text_fields_rounded,
      color: MoreSunny.ember,
      open: (c) async => QuickUtilitiesSheet.showTextAnalyzer(c),
    ),
    MoreTool(
      id: 'percent',
      icon: Icons.percent_rounded,
      color: MoreSunny.goldDeep,
      open: (c) async => QuickUtilitiesSheet.showPercentCalculator(c),
    ),
    MoreTool(
      id: 'date_diff',
      icon: Icons.date_range_rounded,
      color: MoreSunny.sage,
      open: (c) async => QuickUtilitiesSheet.showDateDiffCalculator(c),
    ),
    MoreTool(
      id: 'backup',
      icon: Icons.cloud_sync_rounded,
      color: MoreSunny.clay,
      open: (c) => AppRoutes.push(c, AppRoute.backup),
    ),
  ];

  static MoreTool? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// الأركان الثلاثة بترتيب المحاكاة: طلاب، تركيز، جيب.
  static List<MoreTool> get corners => [
        byId('student_hub')!,
        byId('focus')!,
        byId('vault')!,
      ];

  /// الأدوات الصغيرة الخمس وحدها.
  static List<MoreTool> get smallTools => [
        byId('age')!,
        byId('password')!,
        byId('text')!,
        byId('percent')!,
        byId('date_diff')!,
      ];
}
