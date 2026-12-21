import 'dart:math' as math;

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/more/utilities/quick_utilities.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/features/more/utilities/quick_tools_math.dart';

void main() {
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
      expect(
        nextBirthday(DateTime(2000, 2, 29), DateTime(2023, 2, 1)),
        DateTime(2023, 3, 1),
      );
    });
    test('لا مكوّن سالب عبر مدى واسع', () {
      for (var m = 1; m <= 12; m++) {
        for (final d in [28, 29, 30, 31]) {
          final birth = DateTime(1999, m, math.min(d, 28));
          for (var add = 0; add < 800; add += 37) {
            final age = ageParts(
              birth,
              DateTime(birth.year, birth.month, birth.day + add),
            );
            expect(age.years, greaterThanOrEqualTo(0));
            expect(age.months, inInclusiveRange(0, 11));
            expect(age.days, inInclusiveRange(0, 31));
          }
        }
      }
    });
    test('ميلاد في المستقبل عمر صفري لا سالب', () {
      final age = ageParts(DateTime(2030, 5, 1), DateTime(2026, 5, 1));
      expect((age.years, age.months, age.days), (0, 0, 0));
    });
    test('فرق الأيام التقويمية يعبر الكبيسة', () {
      expect(
        calendarDaysBetween(DateTime(2024, 2, 28), DateTime(2024, 3, 1)),
        2,
      );
      expect(
        calendarDaysBetween(DateTime(2023, 2, 28), DateTime(2023, 3, 1)),
        1,
      );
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
    test('طول لا يغطي المجموعات خطأ صريح لا كلمة ناقصة', () {
      expect(
        () => generatePassword(length: 2, sets: ['ab', '12', 'AB']),
        throwsArgumentError,
      );
      expect(
        () => generatePassword(length: 16, sets: const []),
        throwsArgumentError,
      );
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
      expect(
        passwordEntropyBits(10, [26]),
        closeTo(10 * (math.log(26) / math.ln2), 1e-9),
      );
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

  testWidgets('الأدوات الثلاث كروت مستقلة وبلا نسبة أو فرق تواريخ', (
    tester,
  ) async {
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
        home: const SmallToolsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('حاسبة العمر'), findsOneWidget);
    expect(find.text('كلمات المرور'), findsOneWidget);
    expect(find.text('محلل النصوص'), findsOneWidget);
    expect(find.textContaining('النسبة المئوية'), findsNothing);
    expect(find.textContaining('فرق التواريخ'), findsNothing);
    // سهم فتح لكل كارت، وأيقونة موحّدة الأسلوب لكل أداة.
    expect(find.byIcon(Icons.chevron_left_rounded), findsNWidgets(3));
    expect(find.byIcon(QuickUtilitiesSheet.ageIcon), findsOneWidget);
    expect(find.byIcon(QuickUtilitiesSheet.passwordIcon), findsOneWidget);
    expect(find.byIcon(QuickUtilitiesSheet.textIcon), findsOneWidget);

    // كل أداة تفتح شاشتها المستقلة.
    await tester.tap(find.text('حاسبة العمر'));
    await tester.pumpAndSettle();
    expect(find.text('حاسبة العمر الدقيق'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('محلل النصوص'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pumpAndSettle();
  });

  testWidgets('كلمة المرور شاشة مستقلة وبلا زر مشاركة', (tester) async {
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
            body: ElevatedButton(
              onPressed: () =>
                  QuickUtilitiesSheet.showPasswordGenerator(context),
              child: const Text('password'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('password'));
    await tester.pumpAndSettle();
    expect(find.text('مولد كلمات المرور'), findsOneWidget);
    // كلمة المرور نسخ فقط: لا مشاركة أبدًا، وتنبيه عدم الحفظ ظاهر.
    expect(find.byIcon(Icons.share_rounded), findsNothing);
    expect(find.textContaining('لا تُحفظ'), findsOneWidget);
  });
}
