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
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../focus/pomodoro_screen.dart';
import '../../../core/design/thalab_design.dart';

part 'academic_goals_tab.dart';
part 'academic_schedule_tab.dart';
part 'academic_gpa_tab.dart';
part 'academic_flashcards_tab.dart';

/// ركن الطلاب: أهداف (مواد + امتحانات بعدّ تقويمي)، جدول أسبوعي،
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

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    ThalabHubService.instance.init();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(l10n.studentsTitle),
        actions: [
          IconButton(
            tooltip: l10n.studentsPomodoroTooltip,
            icon: Icon(Icons.timer_rounded, color: ThalabTheme.foxOrange),
            onPressed: () => AppRoutes.push(context, AppRoute.pomodoro),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: ThalabTheme.foxOrange,
          unselectedLabelColor: ThalabTheme.mutedSlate,
          indicatorColor: ThalabTheme.foxOrange,
          tabs: [
            Tab(
              icon: const Icon(Icons.track_changes_rounded),
              text: l10n.studentsTabGoals,
            ),
            Tab(
              icon: const Icon(Icons.calendar_view_week_rounded),
              text: l10n.studentsTabSchedule,
            ),
            Tab(
              icon: const Icon(Icons.calculate_rounded),
              text: l10n.studentsTabGpa,
            ),
            Tab(
              icon: const Icon(Icons.style_rounded),
              text: l10n.studentsTabCards,
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _StudyGoalsTab(),
          _StudyScheduleTab(),
          _GpaCalculatorTab(),
          _FlashcardsTab(),
        ],
      ),
    );
  }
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
