import 'dart:async';
import 'dart:math' as math;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/birthday_reminder.dart';
import '../../../core/haptics.dart';
import '../../../core/rafiq_notifications_service.dart';
import '../../../core/locale_format.dart';
import '../../../core/motion.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'quick_tools_math.dart';
import 'tool_kit.dart';
import '../../../core/error_log.dart';
import '../../../core/transitions.dart';

part 'quick_tool_bodies.dart';
part 'quick_tool_bodies_password.dart';

/// الأداتان المفردتان فقط: حاسبة العمر وكلمات المرور. كل أداة
/// شاشة مستقلة مخصصة بلغة «لوحة حية» (كروت مستقلة وأيقونة
/// موحدة وسهم فتح)، لا ورقة سفلية. حاسبة النسبة المئوية وفرق
/// التواريخ ومحلل النصوص حُذفت نهائيًا من هنا، وملاحظات سريعة
/// أخذت مكان المحلل في صندوق أدوات «المزيد».
///
/// أيقونتا الأداتين من عائلة واحدة (rounded ممتلئة بوزن
/// بصري متقارب) وتُعرَّف هنا مرة واحدة حتى يعرضها سجل «المزيد»
/// ومدخل الأدوات الصغيرة بالأسلوب نفسه تمامًا.
class QuickUtilitiesSheet {
  static const IconData ageIcon = Icons.cake_rounded;
  static const IconData passwordIcon = Icons.lock_rounded;

  static void showAgeCalculator(BuildContext context) =>
      _open(context, const AgeCalculatorScreen());

  static void showPasswordGenerator(BuildContext context) =>
      _open(context, const PasswordGeneratorScreen());

  static void _open(BuildContext context, Widget screen) {
    Haptics.selectionClick();
    Navigator.push(context, ThalabPageRoute(builder: (_) => screen));
  }
}

/// شاشة حاسبة العمر المستقلة.
class AgeCalculatorScreen extends StatelessWidget {
  const AgeCalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.quickAgeTitle,
      subtitle: l10n.moreToolAgeSubtitle,
      // ذهبي هوية حاسبة العمر، والثعلب يحتفل في الترويسة.
      accent: MoreCornerColors.age,
      foxAsset: 'assets/images/onboarding/fox_celebrate.webp',
      children: const [_AgeCalculatorBody()],
    );
  }
}

/// شاشة مولّد كلمات المرور المستقلة.
class PasswordGeneratorScreen extends StatelessWidget {
  const PasswordGeneratorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.quickPasswordTitle,
      subtitle: l10n.moreToolPasswordSubtitle,
      // فيروزي هوية كلمات المرور، والثعلب بالمفتاح يحرسها.
      accent: MoreCornerColors.password,
      foxAsset: 'assets/images/onboarding/fox_key.webp',
      children: const [_PasswordGeneratorBody()],
    );
  }
}

/// مدخل الأداتين: كارت مستقل مخصص لكل أداة بسهم فتح
/// وأيقونة موحدة ولونها من لوحة الأركان.
class SmallToolsScreen extends StatelessWidget {
  const SmallToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.moreSmallToolsTitle,
      children: [
        MoreCornerCard(
          icon: QuickUtilitiesSheet.ageIcon,
          accent: MoreCornerColors.age,
          title: l10n.moreToolAgeTitle,
          subtitle: l10n.moreToolAgeSubtitle,
          onTap: () => QuickUtilitiesSheet.showAgeCalculator(context),
        ),
        moreCornerGap,
        MoreCornerCard(
          icon: QuickUtilitiesSheet.passwordIcon,
          accent: MoreCornerColors.password,
          title: l10n.moreToolPasswordTitle,
          subtitle: l10n.moreToolPasswordSubtitle,
          onTap: () => QuickUtilitiesSheet.showPasswordGenerator(context),
        ),
      ],
    );
  }
}
