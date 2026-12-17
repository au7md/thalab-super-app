import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/haptics.dart';
import '../../../core/locale_format.dart';
import '../../../core/motion.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import 'quick_tools_math.dart';
import 'tool_kit.dart';
import '../../../core/design/thalab_design.dart';

part 'quick_tool_bodies.dart';
part 'quick_tool_bodies_text.dart';
part 'quick_tool_bodies_math.dart';

/// الأدوات الصغيرة الخمس فقط: عمر، كلمات مرور، محلل نصوص،
/// نسبة، فرق تواريخ. كل أداة تُفتح كـ Bottom Sheet فوق الشاشة.
class QuickUtilitiesSheet {
  static void showAgeCalculator(BuildContext context) => present(
        context,
        AppLocalizations.of(context).quickAgeTitle,
        const _AgeCalculatorBody(),
      );

  static void showPasswordGenerator(BuildContext context) => present(
        context,
        AppLocalizations.of(context).quickPasswordTitle,
        const _PasswordGeneratorBody(),
      );

  static void showTextAnalyzer(BuildContext context) => present(
        context,
        AppLocalizations.of(context).quickTextTitle,
        const _TextAnalyzerBody(),
      );

  static void showPercentCalculator(BuildContext context) => present(
        context,
        AppLocalizations.of(context).quickPercentTitle,
        const _PercentCalculatorBody(),
      );

  static void showDateDiffCalculator(BuildContext context) => present(
        context,
        AppLocalizations.of(context).quickDateDiffTitle,
        const _DateDiffBody(),
      );

  /// يعرض أي أداة داخل ورقة سفلية موحّدة (العنوان ثابت والمحتوى قابل للتمرير).
  static void present(BuildContext context, String title, Widget child) {
    Haptics.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(ctx).dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: AppLocalizations.of(ctx).commonClose,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 8),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: FadeSlideIn(child: child),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------------
// 1. محول الوحدات (مساحات مصرية + طول/وزن/حجم/سرعة/وقت/بيانات/زوايا/حرارة)
// -------------------------------------------------------------------------

/// شاشة «أدوات صغيرة» واحدة بقائمة الخمس — مدخل واحد في المزيد
/// بدل خمس بلاطات متناثرة.
class SmallToolsScreen extends StatelessWidget {
  const SmallToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tools = <(IconData, String, void Function(BuildContext))>[
      (
        Icons.cake_rounded,
        l10n.quickAgeTitle,
        QuickUtilitiesSheet.showAgeCalculator,
      ),
      (
        Icons.password_rounded,
        l10n.quickPasswordTitle,
        QuickUtilitiesSheet.showPasswordGenerator,
      ),
      (
        Icons.text_fields_rounded,
        l10n.quickTextTitle,
        QuickUtilitiesSheet.showTextAnalyzer,
      ),
      (
        Icons.percent_rounded,
        l10n.quickPercentTitle,
        QuickUtilitiesSheet.showPercentCalculator,
      ),
      (
        Icons.date_range_rounded,
        l10n.quickDateDiffTitle,
        QuickUtilitiesSheet.showDateDiffCalculator,
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.smallToolsTitle),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: tools.length,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final (icon, title, open) = tools[i];
          return Card(
            child: ListTile(
              leading: Icon(icon),
              title: Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => open(context),
            ),
          );
        },
      ),
    );
  }
}
