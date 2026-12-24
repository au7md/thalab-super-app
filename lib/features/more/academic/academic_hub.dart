import 'dart:convert';
import 'dart:math';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/study_habits_logic.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../focus/pomodoro_screen.dart';
import 'academic_logic.dart';
import '../more_corner_design.dart';
import '../../../core/design/thalab_design.dart';
import '../../../core/error_log.dart';
import '../../../core/transitions.dart';

part 'academic_goals_tab.dart';
part 'academic_schedule_tab.dart';
part 'academic_gpa_tab.dart';
part 'academic_flashcards_tab.dart';

/// ركن الطلاب بلغة «لوحة حية» المعتمدة: ترويسة موحدة وتبويبات
/// أربعة كاملة في صف واحد بلا قص ولا تمرير أفقي، وكل تبويب
/// كروت مستقلة مخصصة بلونها الخافت وسهم/أيقونة موحدة.
/// الأهداف (مواد + امتحانات بعدّ تقويمي)، جدول أسبوعي،
/// حاسبة GPA محفوظة، وبطاقات مراجعة. كل قراءة تخزين محصّنة في
/// study_habits_logic، والنصوص كلها من ARB (عربي/إنجليزي).
class StudentHubScreen extends StatefulWidget {
  const StudentHubScreen({super.key});

  @override
  State<StudentHubScreen> createState() => _StudentHubScreenState();
}

class _StudentHubScreenState extends State<StudentHubScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
    ThalabHubService.instance.init();
  }

  void _onTabChanged() {
    if (_tabController.index != _tab && mounted) {
      setState(() => _tab = _tabController.index);
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tabs = <(IconData, String, Color)>[
      (
        Icons.track_changes_rounded,
        l10n.studentsTabGoals,
        MoreCornerColors.students,
      ),
      (
        Icons.calendar_view_week_rounded,
        l10n.studentsTabSchedule,
        ThalabPalette.gold,
      ),
      (
        Icons.calculate_rounded,
        l10n.studentsTabGpa,
        ThalabPalette.accentClay(context),
      ),
      (
        Icons.style_rounded,
        l10n.studentsTabCards,
        ThalabPalette.accentSecondary(context),
      ),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent, // خلفية التطبيق الموحّدة
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(
              title: l10n.studentsTitle,
              action: Material(
                color: ThalabPalette.card(context),
                shape: CircleBorder(
                  side: BorderSide(color: ThalabPalette.border(context)),
                ),
                child: IconButton(
                  tooltip: l10n.studentsPomodoroTooltip,
                  icon: Icon(
                    Icons.timer_rounded,
                    color: ThalabPalette.readable(
                      context,
                      MoreCornerColors.focus,
                    ),
                  ),
                  onPressed: () => AppRoutes.push(context, AppRoute.pomodoro),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 20, 4),
              child: Container(
                decoration: moreCornerCardDecoration(
                  context,
                  accent: MoreCornerColors.students,
                  radius: ThalabRadius.xxl,
                ),
                padding: const EdgeInsets.all(6),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < tabs.length; i++)
                        Expanded(child: _tabButton(context, i, tabs[i])),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: const [
                  _StudyGoalsTab(),
                  _StudyScheduleTab(),
                  _GpaCalculatorTab(),
                  _FlashcardsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// زر تبويب كامل العرض المتاح: أيقونة فوق اسم يلتف على سطرين
  /// عند الحاجة بدل أن يُقص، فتظهر التبويبات الأربعة كلها دائمًا.
  Widget _tabButton(
    BuildContext context,
    int index,
    (IconData, String, Color) tab,
  ) {
    final (icon, label, accent) = tab;
    final selected = index == _tab;
    final dark = ThalabPalette.isDark(context);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.lg),
          onTap: () {
            Haptics.selectionClick();
            _tabController.animateTo(index);
          },
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? accent.withValues(alpha: dark ? 0.26 : 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
              border: Border.all(
                color: selected
                    ? accent.withValues(alpha: dark ? 0.6 : 0.45)
                    : Colors.transparent,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: selected
                      ? ThalabPalette.readable(context, accent)
                      : ThalabPalette.muted(context),
                ),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: ThalabType.bodySm,
                      fontWeight: selected
                          ? ThalabType.heavy
                          : ThalabType.semibold,
                      color: selected
                          ? ThalabPalette.text(context)
                          : ThalabPalette.muted(context),
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// كارت مستقل داخل تبويب بلغة اللوحة الحية: تدرج خافت من لون
/// التبويب/العنصر فوق سطح الكارت، فاتحًا وليليًا.
Widget _cornerPanel(
  BuildContext context, {
  required Color accent,
  required Widget child,
  EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  bool emphasized = false,
  double radius = ThalabRadius.card,
}) {
  return Container(
    decoration: moreCornerCardDecoration(
      context,
      accent: accent,
      radius: radius,
      emphasized: emphasized,
    ),
    padding: padding,
    child: child,
  );
}

/// زر الإضافة العائم الموحد للركن: لون العنصر وحبر فوقه
/// (تباين محسوب في اللوحة) واستدارة الكروت نفسها.
Widget _cornerAddFab({
  required Color accent,
  required String label,
  required VoidCallback onPressed,
}) {
  return FloatingActionButton.extended(
    backgroundColor: accent,
    foregroundColor: ThalabPalette.ink,
    elevation: 2,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ThalabRadius.lg),
    ),
    onPressed: onPressed,
    icon: const Icon(Icons.add_rounded),
    label: Text(label, style: const TextStyle(fontWeight: ThalabType.heavy)),
  );
}

/// حقل إدخال بلغة الركن: سطح كارت وحد خافت وتركيز بلون العنصر.
InputDecoration _cornerFieldDecoration(
  BuildContext context, {
  required Color accent,
  String? labelText,
  String? hintText,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(ThalabRadius.md),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    filled: true,
    fillColor: ThalabPalette.card(context),
    border: border(ThalabPalette.border(context)),
    enabledBorder: border(ThalabPalette.border(context)),
    focusedBorder: border(ThalabPalette.readable(context, accent), 1.6),
  );
}

/// هيكل حوار إضافة موحد: سطح كارت واستدارة اللوحة وعنوان ثقيل.
AlertDialog _cornerDialog(
  BuildContext context, {
  required String title,
  required Widget content,
  required List<Widget> actions,
}) {
  return AlertDialog(
    backgroundColor: ThalabPalette.card(context),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ThalabRadius.card),
      side: BorderSide(color: ThalabPalette.border(context)),
    ),
    title: Text(
      title,
      style: TextStyle(
        fontSize: ThalabType.title,
        fontWeight: ThalabType.heavy,
        color: ThalabPalette.text(context),
      ),
    ),
    content: content,
    actions: actions,
  );
}

Widget _cornerCancelButton(
  BuildContext context, {
  required String label,
  required VoidCallback onPressed,
}) {
  return TextButton(
    style: TextButton.styleFrom(foregroundColor: ThalabPalette.muted(context)),
    onPressed: onPressed,
    child: Text(label),
  );
}

Widget _cornerConfirmButton({
  required Color accent,
  required String label,
  required VoidCallback onPressed,
}) {
  return ElevatedButton(
    style: ElevatedButton.styleFrom(
      backgroundColor: accent,
      foregroundColor: ThalabPalette.ink,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ThalabRadius.md),
      ),
      textStyle: const TextStyle(fontWeight: ThalabType.heavy),
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}

/// زر أيقونة دائري مظلل بلون خافت (حذف/خلط/تنقل) بدل أيقونة عارية.
Widget _cornerIconButton(
  BuildContext context, {
  required IconData icon,
  required Color accent,
  required String tooltip,
  required VoidCallback onPressed,
}) {
  final dark = ThalabPalette.isDark(context);
  return IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(
      backgroundColor: accent.withValues(alpha: dark ? 0.22 : 0.12),
      shape: const CircleBorder(),
    ),
    icon: Icon(icon, size: 20, color: ThalabPalette.readable(context, accent)),
    onPressed: onPressed,
  );
}

String formatStudyMinutes(AppLocalizations l10n, int totalMin) {
  final h = totalMin ~/ 60;
  final m = totalMin % 60;
  if (h == 0) return l10n.studentsMinutesShort('$m');
  if (m == 0) return l10n.studentsHoursShort('$h');
  return l10n.studentsHoursMinutesShort('$h', '$m');
}

// =========================================================================
// 1. الأهداف: المواد + الامتحانات
// =========================================================================

// =========================================================================
// 2. الجدول الأسبوعي (يبدأ بالسبت؛ المفاتيح رمزية ثابتة، والمهام ذات
//    الوقت المكتوب أولًا مرتّبة بوقتها)
// =========================================================================
String scheduleDayLabel(AppLocalizations l10n, String code) => switch (code) {
  'sat' => l10n.studentsDaySat,
  'sun' => l10n.studentsDaySun,
  'mon' => l10n.studentsDayMon,
  'tue' => l10n.studentsDayTue,
  'wed' => l10n.studentsDayWed,
  'thu' => l10n.studentsDayThu,
  _ => l10n.studentsDayFri,
};

// =========================================================================
// 3. حاسبة GPA: محفوظة، مع المعدل السابق (التراكمي الفعلي)
// =========================================================================
const List<MapEntry<String, double>> _gradeScale = [
  MapEntry('A+ (4.0)', 4.0),
  MapEntry('A (3.7)', 3.7),
  MapEntry('B+ (3.3)', 3.3),
  MapEntry('B (3.0)', 3.0),
  MapEntry('C+ (2.7)', 2.7),
  MapEntry('C (2.3)', 2.3),
  MapEntry('D+ (2.0)', 2.0),
  MapEntry('D (1.7)', 1.7),
  MapEntry('F (0.0)', 0.0),
];

// =========================================================================
// 4. بطاقات المراجعة: وجه/ظهر، قلب بالضغط، «أعرفها» محفوظة
// =========================================================================
