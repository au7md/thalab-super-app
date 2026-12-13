import 'dart:math' as math;

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/more/utilities/quick_utilities.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/features/more/utilities/geo_math.dart';
import 'package:thalab_app/features/more/utilities/quick_tools_math.dart';

void main() {
  group('parseNum', () {
    test('أرقام عربية وفاصلة عشرية عربية', () {
      expect(parseNum('١٢٫٥'), 12.5);
      expect(parseNum('1,5'), 1.5);
    });
    test('فاصل آلاف لا يُقرأ فاصلة عشرية', () {
      expect(parseNum('1,000'), 1000);
      expect(parseNum('1,234,567.5'), 1234567.5);
      expect(parseNum('1٬000'), 1000);
    });
    test('NaN وInfinity مرفوضة', () {
      expect(parseNum('NaN'), isNull);
      expect(parseNum('Infinity'), isNull);
      expect(parseNum('abc'), isNull);
      expect(parseNum(''), isNull);
    });
  });

  group('محول الوحدات', () {
    test('فدان وقيراط وسهم', () {
      expect(convertUnit('المساحة', 'فدان', 'متر مربع', 1),
          closeTo(4200.8333, 1e-6));
      expect(convertUnit('المساحة', 'فدان', 'قيراط', 1), closeTo(24, 1e-9));
      expect(convertUnit('المساحة', 'قيراط', 'سهم', 1), closeTo(24, 1e-9));
    });
    test('سرعة ووقت وبيانات (فئات جديدة)', () {
      expect(convertUnit('السرعة', 'متر/ثانية', 'كيلومتر/ساعة', 10),
          closeTo(36, 1e-9));
      expect(convertUnit('السرعة', 'عقدة (ميل بحري/ساعة)', 'كيلومتر/ساعة', 1),
          1.852);
      expect(convertUnit('الوقت', 'يوم', 'ساعة', 2), 48);
      expect(
          convertUnit('البيانات', 'جيجابايت (GB)', 'ميجابايت (MB)', 1), 1000);
      expect(convertUnit('البيانات', 'جيبي بايت (GiB)', 'ميبي بايت (MiB)', 1),
          1024);
    });
    test('حرارة ونقاط معروفة', () {
      expect(convertUnit('الحرارة', 'سيلزيوس', 'فهرنهايت', 100), 212);
      expect(convertUnit('الحرارة', 'فهرنهايت', 'سيلزيوس', 32), 0);
      expect(convertUnit('الحرارة', 'كلفن', 'سيلزيوس', 0), -273.15);
    });
    test('قيم مستحيلة مرفوضة', () {
      expect(convertUnit('المساحة', 'فدان', 'متر مربع', -1), isNull);
      expect(convertUnit('الوزن', 'كيلوجرام', 'جرام', -5), isNull);
      expect(convertUnit('الحرارة', 'سيلزيوس', 'كلفن', -300), isNull);
      expect(convertUnit('الحرارة', 'كلفن', 'سيلزيوس', -1), isNull);
      // الزوايا السالبة مشروعة.
      expect(convertUnit('الزوايا', 'درجة', 'راديان', -180),
          closeTo(-math.pi, 1e-12));
    });
    test('ذهاب وعودة يرجع للأصل', () {
      for (final cat in unitFactors.keys) {
        final units = unitFactors[cat]!.keys.toList();
        final there = convertUnit(cat, units.first, units.last, 3.25)!;
        final back = convertUnit(cat, units.last, units.first, there)!;
        expect(back, closeTo(3.25, 1e-9), reason: cat);
      }
    });
  });

  group('العمر', () {
    test('مولود 31 يناير في 1 مارس: لا أيام سالبة', () {
      final age = ageParts(DateTime(2000, 1, 31), DateTime(2023, 3, 1));
      expect(age.years, 23);
      expect(age.months, 1);
      expect(age.days, 1);
    });
    test('يوم الميلاد نفسه عمر كامل', () {
      final age = ageParts(DateTime(1990, 6, 15), DateTime(2026, 6, 15));
      expect((age.years, age.months, age.days), (36, 0, 0));
    });
    test('29 فبراير في سنة غير كبيسة', () {
      final age = ageParts(DateTime(2000, 2, 29), DateTime(2023, 3, 1));
      expect((age.years, age.months, age.days), (23, 0, 0));
      expect(nextBirthday(DateTime(2000, 2, 29), DateTime(2023, 2, 1)),
          DateTime(2023, 3, 1));
    });
    test('لا مكوّن سالب عبر مدى واسع', () {
      for (var m = 1; m <= 12; m++) {
        for (final d in [28, 29, 30, 31]) {
          final birth = DateTime(1999, m, math.min(d, 28));
          for (var add = 0; add < 800; add += 37) {
            final age = ageParts(birth, addCalendarDays(birth, add));
            expect(age.years, greaterThanOrEqualTo(0));
            expect(age.months, inInclusiveRange(0, 11));
            expect(age.days, inInclusiveRange(0, 31));
          }
        }
      }
    });
    test('فرق الأيام التقويمية يعبر الكبيسة', () {
      expect(
          calendarDaysBetween(DateTime(2024, 2, 28), DateTime(2024, 3, 1)), 2);
      expect(
          calendarDaysBetween(DateTime(2023, 2, 28), DateTime(2023, 3, 1)), 1);
      expect(addCalendarDays(DateTime(2024, 12, 31), 1), DateTime(2025, 1, 1));
      expect(addCalendarDays(DateTime(2025, 1, 1), -1), DateTime(2024, 12, 31));
    });
  });

  group('كلمة المرور', () {
    test('الطول وحرف من كل مجموعة، مرات كثيرة', () {
      final sets = passwordSets(
        upper: true,
        lower: true,
        numbers: true,
        symbols: true,
        noAmbiguous: false,
      );
      for (var i = 0; i < 200; i++) {
        final pw = generatePassword(length: 16, sets: sets);
        expect(pw.length, 16);
        for (final s in sets) {
          expect(pw.split('').any(s.contains), isTrue, reason: s);
        }
      }
    });
    test('استبعاد المتشابهة فعلي', () {
      final sets = passwordSets(
        upper: true,
        lower: true,
        numbers: true,
        symbols: false,
        noAmbiguous: true,
      );
      for (var i = 0; i < 200; i++) {
        final pw = generatePassword(length: 24, sets: sets);
        expect(RegExp(r'[IOlo01]').hasMatch(pw), isFalse, reason: pw);
      }
    });
    test('إنتروبيا صادقة: أقل من الساذجة وأكبر مع الطول', () {
      final sizes = [26, 26, 10, 19];
      final pool = sizes.fold<int>(0, (a, b) => a + b);
      final naive = 16 * (math.log(pool) / math.ln2);
      final honest = passwordEntropyBits(16, sizes);
      expect(honest, lessThan(naive));
      expect(honest, greaterThan(naive - 2));
      expect(passwordEntropyBits(24, sizes), greaterThan(honest));
      // مجموعة واحدة: لا قيد فعليًا، الإنتروبيا = الطول × log2(الحجم).
      expect(passwordEntropyBits(10, [26]),
          closeTo(10 * (math.log(26) / math.ln2), 1e-9));
    });
  });

  group('النص', () {
    test('رموز تعبيرية لا تتضاعف وعلامات الترقيم ليست كلمات', () {
      final st = analyzeText('مرحبًا 👋 بالعالم !');
      expect(st.words, 2);
      expect(st.chars, 'مرحبًا 👋 بالعالم !'.runes.length);
    });
    test('فقرات بسطر فارغ وأسطر منفصلة', () {
      final st = analyzeText('سطر أول\nسطر ثانٍ\n\nفقرة جديدة.');
      expect(st.paragraphs, 2);
      expect(st.lines, 3);
      expect(st.sentences, 3);
    });
    test('فارغ كله أصفار', () {
      final st = analyzeText('   ');
      expect((st.words, st.chars, st.paragraphs), (0, 0, 0));
    });
  });

  group('الزكاة والنسبة', () {
    test('نصاب ومستحق', () {
      // سعر 1000: النصاب 85000.
      final below = computeZakat(
        goldPrice24: 1000,
        cash: 80000,
        goldGrams: 0,
        karat: 21,
        trade: 0,
        debt: 0,
      );
      expect(below.due, isFalse);
      expect(below.zakat, 0);
      final at = computeZakat(
        goldPrice24: 1000,
        cash: 85000,
        goldGrams: 0,
        karat: 21,
        trade: 0,
        debt: 0,
      );
      expect(at.due, isTrue);
      expect(at.zakat, 2125);
      // ذهب عيار 21: 96 جم = 84 جم خالصًا، دون النصاب وحده.
      final gold = computeZakat(
        goldPrice24: 1000,
        cash: 0,
        goldGrams: 96,
        karat: 21,
        trade: 0,
        debt: 0,
      );
      expect(gold.goldValue, 84000);
      expect(gold.due, isFalse);
      // دين حالّ ينقص الصافي.
      final debt = computeZakat(
        goldPrice24: 1000,
        cash: 90000,
        goldGrams: 0,
        karat: 21,
        trade: 0,
        debt: 10000,
      );
      expect(debt.net, 80000);
      expect(debt.due, isFalse);
    });
    test('نسبة مئوية وقسمة على صفر', () {
      expect(percentOf(15, 200), 30);
      expect(percentRatio(30, 200), 15);
      expect(percentChange(200, 250), 25);
      expect(percentChange(200, 150), -25);
      expect(percentRatio(1, 0), isNull);
      expect(percentChange(0, 5), isNull);
    });
  });

  testWidgets('أداة النسبة تعمل وكلمة المرور بلا زر مشاركة', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                ElevatedButton(
                  onPressed: () =>
                      QuickUtilitiesSheet.showPercentCalculator(context),
                  child: const Text('percent'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      QuickUtilitiesSheet.showPasswordGenerator(context),
                  child: const Text('password'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('percent'));
    await tester.pumpAndSettle();
    expect(find.text('حاسبة النسبة المئوية'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '15');
    await tester.enterText(fields.last, '200');
    await tester.pumpAndSettle();
    expect(find.text('30'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('password'));
    await tester.pumpAndSettle();
    expect(find.text('مولد كلمات المرور'), findsOneWidget);
    // كلمة المرور نسخ فقط: لا مشاركة أبدًا، وتنبيه عدم الحفظ ظاهر.
    expect(find.byIcon(Icons.share_rounded), findsNothing);
    expect(find.textContaining('لا تُحفظ'), findsOneWidget);
  });
}
