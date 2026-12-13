import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/study_habits_logic.dart';

void main() {
  group('عدّ الامتحانات التقويمي', () {
    test('اليوم وغدًا والماضي', () {
      final now = DateTime(2026, 12, 13, 23, 30);
      expect(examDaysLeft('2026-12-13T00:00:00', now), 0);
      expect(examDaysLeft('2026-12-14T00:00:00', now), 1);
      expect(examDaysLeft('2026-12-10T00:00:00', now), -3);
    });

    test('تاريخ تالف لا يظهر «اليوم»', () {
      expect(examDaysLeft('مش تاريخ', DateTime(2026, 12, 13)), isNull);
      expect(examDaysLeft(null, DateTime(2026, 12, 13)), isNull);
    });

    test('عبر حدّ توقيت صيفي يبقى الفرق تقويميًا', () {
      // آخر جمعة أبريل في مصر يبدأ التوقيت الصيفي؛ الفرق 2 تقويميًا
      // مهما كانت ساعات اليوم الفعلية 23/25.
      expect(
        calendarDaysBetween(DateTime(2026, 4, 23), DateTime(2026, 4, 25)),
        2,
      );
      expect(
        calendarDaysBetween(DateTime(2026, 10, 29), DateTime(2026, 10, 31)),
        2,
      );
    });
  });

  group('تحصين فكّ JSON', () {
    test('امتحانات: التالف يُسقَط والسليم يبقى مرتّبًا', () {
      final raw = jsonEncode([
        {'name': 'مساحة', 'date': '2027-01-10T00:00:00'},
        {'name': '', 'date': '2027-01-01T00:00:00'},
        {'name': 'تالف', 'date': 'xyz'},
        'نص',
        {'name': 'GIS', 'date': '2027-01-02T00:00:00'},
      ]);
      final exams = parseExams(raw);
      expect(exams.map((e) => e['name']), ['GIS', 'مساحة']);
      expect(parseExams('مش json'), isEmpty);
      expect(parseExams('{"a":1}'), isEmpty);
      expect(parseExams(null), isEmpty);
    });

    test('عادات: route غير معروف يصبح null والعنوان الفارغ يُسقَط', () {
      final raw = jsonEncode([
        {'title': 'أذكار', 'done': true, 'route': 'adhkar'},
        {'title': 'غريبة', 'done': 'نعم', 'route': 'nowhere'},
        {'title': '  ', 'done': false},
        {'title': 42, 'done': false},
      ]);
      final habits = parseHabits(raw);
      expect(habits.length, 2);
      expect(habits[0]['route'], 'adhkar');
      expect(habits[1]['route'], isNull);
      expect(habits[1]['done'], isFalse);
    });

    test('مواد وجدول وسجل وبطاقات تالفة لا توقّع شيئًا', () {
      expect(
        parseSubjects('[{"name":1},{"name":"GIS","target":999}]')
            .single['target'],
        300,
      );
      expect(parseHabitHistory('{"2026-12-12":3,"bad":2,"2026-12-11":"x"}'), {
        '2026-12-12': 3,
      });
      expect(
        parseFlashcards('[{"front":"س","back":"ج"},{"front":"س"}]').length,
        1,
      );
      expect(parseSchedule('مش json'), isEmpty);
    });
  });

  group('GPA', () {
    test('معدل فصل مرجّح بالساعات', () {
      final s = semesterGpa([
        {'credits': 3, 'grade': 4.0},
        {'credits': 2, 'grade': 3.0},
      ]);
      expect(s.credits, 5);
      expect(s.gpa, closeTo(3.6, 1e-9));
    });

    test('بلا مواد: لا رقم مضلل', () {
      expect(semesterGpa([]).gpa, isNull);
    });

    test('تراكمي صحيح ومدخلات مستحيلة مرفوضة', () {
      expect(
        cumulativeGpa(
          prevCredits: 60,
          prevGpa: 3.0,
          semesterCredits: 15,
          semesterGpaValue: 4.0,
        ),
        closeTo(3.2, 1e-9),
      );
      expect(
        cumulativeGpa(
          prevCredits: 60,
          prevGpa: 4.5,
          semesterCredits: 15,
          semesterGpaValue: 4.0,
        ),
        isNull,
      );
      expect(
        cumulativeGpa(
          prevCredits: 0,
          prevGpa: 3.0,
          semesterCredits: 15,
          semesterGpaValue: 4.0,
        ),
        isNull,
      );
      expect(
        cumulativeGpa(
          prevCredits: -10,
          prevGpa: 3.0,
          semesterCredits: 15,
          semesterGpaValue: 4.0,
        ),
        isNull,
      );
    });

    test('مواد محفوظة: ساعات/تقدير خارج النطاق تُضبط لا تكسر القائمة', () {
      final courses = parseGpaCourses(
        '[{"name":"أ","credits":9,"grade":7},{"credits":"3","grade":3}]',
      );
      expect(courses.length, 1);
      expect(courses.single['credits'], 6);
      expect(courses.single['grade'], 4.0);
    });

    test('المعدل السابق التالف يُرفض', () {
      expect(parsePrevGpa('{"credits":60,"gpa":3.5}')?.gpa, 3.5);
      expect(parsePrevGpa('{"credits":60,"gpa":9}'), isNull);
      expect(parsePrevGpa('xyz'), isNull);
    });

    test('أرقام عربية وفاصلة عشرية', () {
      expect(parseLocalizedNumber('٣٫٥'), 3.5);
      expect(parseLocalizedNumber('3,5'), 3.5);
      expect(parseLocalizedNumber('٦٠'), 60);
      expect(parseLocalizedNumber(''), isNull);
      expect(parseLocalizedNumber('abc'), isNull);
    });
  });

  group('الجدول الأسبوعي', () {
    test('مفاتيح عربية قديمة تُرحَّل لرموز ثابتة', () {
      final schedule = parseSchedule(
        jsonEncode({
          'السبت': ['محاضرة'],
          'الإثنين': ['معمل'],
          'يوم وهمي': ['x'],
          'fri': ['مراجعة'],
        }),
      );
      expect(schedule.keys.toSet(), {'sat', 'mon', 'fri'});
      expect(schedule['sat'], ['محاضرة']);
    });

    test('مهام ذات وقت تُرتَّب بوقتها والباقي بعدها بترتيبه', () {
      expect(
        sortScheduleTasks(['مذاكرة', '11:00 معمل', '09:00 محاضرة', 'رياضة']),
        ['09:00 محاضرة', '11:00 معمل', 'مذاكرة', 'رياضة'],
      );
      expect(leadingTaskMinutes('٩:٣٠ محاضرة'), 570);
      expect(leadingTaskMinutes('25:00 وهمي'), isNull);
    });

    test('كود اليوم من weekday', () {
      expect(scheduleDayCodeForWeekday(DateTime.saturday), 'sat');
      expect(scheduleDayCodeForWeekday(DateTime.friday), 'fri');
      expect(scheduleDayCodeForWeekday(DateTime.monday), 'mon');
    });
  });

  group('سلسلة العادات وآخر الأيام', () {
    final now = DateTime(2026, 12, 13, 9);
    final history = {'2026-12-12': 2, '2026-12-11': 1, '2026-12-10': 0};

    test('سلسلة تنتهي باليوم إن أُنجز شيء', () {
      expect(habitStreakDays(history: history, todayDoneCount: 1, now: now), 3);
    });

    test('يوم لم ينتهِ لا يكسر السلسلة', () {
      expect(habitStreakDays(history: history, todayDoneCount: 0, now: now), 2);
    });

    test('لا إنجاز أمس ولا اليوم: لا سلسلة', () {
      expect(
        habitStreakDays(
          history: {'2026-12-11': 3},
          todayDoneCount: 0,
          now: now,
        ),
        0,
      );
    });

    test('آخر 7 أيام بتقويم حائطي عبر نهاية شهر', () {
      final days = habitLastDays(
        history: {'2026-11-30': 4},
        todayDoneCount: 2,
        days: 7,
        now: DateTime(2026, 12, 2),
      );
      expect(days.length, 7);
      expect(studyDayKey(days.first.key), '2026-11-26');
      expect(days[4].value, 4); // 2026-11-30
      expect(days.last.value, 2);
    });
  });

  group('النسخة الاحتياطية', () {
    // قرار موثّق: بيانات الطلاب/العادات/البطاقات بيانات مستخدم عادية
    // (لا أسرار ولا مسارات جهاز) فتدخل النسخة عبر لقطة الإعدادات.
    const keys = [
      'thalab_exams_json',
      'thalab_gpa_courses_v2',
      'thalab_gpa_prev_v1',
      'thalab_flashcards_json',
      'thalab_habits_v2_json',
      'thalab_habit_history_json',
      'student_subjects_json',
      'student_schedule_json',
    ];

    test('مفاتيح الركنين ليست سرّية', () {
      for (final k in keys) {
        expect(isBackupSecretKey(k), isFalse, reason: k);
      }
    });

    test('اللقطة تحملها فعلًا', () async {
      SharedPreferences.setMockInitialValues({for (final k in keys) k: '[]'});
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      for (final k in keys) {
        expect(snap.containsKey(k), isTrue, reason: k);
      }
    });
  });
}
