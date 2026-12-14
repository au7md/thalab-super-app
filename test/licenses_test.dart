// شاشة التراخيص والإسناد: الإدخالات اليدوية (خطوط OFL، صور المصحف،
// تسجيلات الأذان، أصوات الأجواء، الأذكار) مسجّلة مرة واحدة وتظهر
// في LicensePage جنب تراخيص الحزم التلقائية.

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/features/more/licenses_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الإسناد اليدوي مسجّل مرة واحدة وبنصوصه الموثقة', () async {
    registerThalabLicenses();
    registerThalabLicenses(); // التسجيل المكرر ما يضاعفش الإدخالات
    final entries = await LicenseRegistry.licenses.toList();
    final packages = entries.expand((e) => e.packages).toList();

    for (final name in [
      'خط Amiri',
      'خط Amiri Quran',
      'خط Readex Pro',
      'نص القرآن الكريم',
      'صور صفحات المصحف',
      'تسجيلات الأذان',
      'أصوات الأجواء',
      'الأذكار والأدعية',
    ]) {
      expect(packages.where((p) => p == name), hasLength(1), reason: name);
    }

    String textOf(String package) => entries
        .firstWhere((e) => e.packages.contains(package))
        .paragraphs
        .map((p) => p.text)
        .join('\n');

    expect(textOf('خط Amiri'), contains('SIL Open Font License'));
    expect(textOf('نص القرآن الكريم'), contains('quran'));
    expect(textOf('نص القرآن الكريم'), contains('1.3.3'));
    // الصدق في الإسناد: لا نسبة لطبعة غير موثقة في الحزمة.
    expect(textOf('نص القرآن الكريم'), contains('لا توثّق مصدر'));
    expect(textOf('صور صفحات المصحف'), contains('CC BY 4.0'));
    expect(textOf('صور صفحات المصحف'), contains('quran.ws'));
    expect(textOf('أصوات الأجواء'), contains('Pixabay'));
    // الأذان مرخّص موثق: الرخص والمصدر وتاريخ التحقق معلنة،
    // وإدخال نسب لكل تسجيل من بيانات الكتالوج نفسها.
    expect(textOf('تسجيلات الأذان'), contains('مرخّصة وموثقة'));
    expect(textOf('تسجيلات الأذان'), contains('CC0 1.0'));
    expect(textOf('تسجيلات الأذان'), contains('CC BY 3.0'));
    expect(textOf('تسجيلات الأذان'), contains('2026-12-14'));
    expect(textOf('تسجيلات الأذان'), contains('NOTICE'));
    expect(textOf('تسجيلات الأذان'), contains('مسؤوليتك وحدك'));
    expect(textOf('تسجيلات الأذان'), contains('لا يدخل النسخة الاحتياطية'));
    expect(textOf('عاقب عزيز'), contains('Aaqib Azeez'));
    expect(textOf('عاقب عزيز'), contains('commons.wikimedia.org'));
    expect(textOf('أذان المسجد النبوي — المدينة'), contains('ejaz215'));
    expect(textOf('أذان فجر عيد الفطر — بسيم عزيمي (مالمو)'),
        contains('Islamic Center Malmö'));
    // أصوات الأجواء ما زالت غير موثقة بصدق ومرجعها NOTICE.
    expect(textOf('أصوات الأجواء'), contains('غير موثّقة'));
    expect(textOf('أصوات الأجواء'), contains('NOTICE'));
  });

  testWidgets('الزر يفتح LicensePage باسم التطبيق', (t) async {
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showThalabLicenses(context),
              child: const Text('التراخيص والإسناد'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('التراخيص والإسناد'));
    // مش pumpAndSettle: مؤشر تحميل التراخيص بيحرّك الإطارات لحد ما
    // بث التراخيص يخلص، وهو برة زمن الاختبار الوهمي.
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(LicensePage), findsOneWidget);
    expect(find.text('الثعلب'), findsWidgets);
  });
}
