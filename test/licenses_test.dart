// شاشة التراخيص والإسناد: الإدخالات اليدوية (خطوط OFL، صور المصحف،
// تسجيلات الأذان، الأذكار) مسجّلة مرة واحدة وتظهر
// في صفحة التراخيص المنظمة جنب تراخيص الحزم التلقائية.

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
      'تطبيق «الثعلب» وكوده',
      'رسوم الثعلب وأيقونته',
      'خط Amiri',
      'خط Amiri Quran',
      'خط Readex Pro',
      'خط Cairo',
      'خط Alexandria',
      'نص القرآن الكريم',
      'صور صفحات المصحف',
      'تسجيلات الأذان',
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
    expect(textOf('خط Cairo'), contains('SIL Open Font License'));
    expect(textOf('خط Alexandria'), contains('SIL Open Font License'));
    expect(textOf('نص القرآن الكريم'), contains('quran'));
    expect(textOf('نص القرآن الكريم'), contains('1.3.3'));
    // الصدق في الإسناد: لا نسبة لطبعة غير موثقة في الحزمة.
    expect(textOf('نص القرآن الكريم'), contains('لا توثّق مصدر'));
    expect(textOf('صور صفحات المصحف'), contains('CC BY 4.0'));
    expect(textOf('صور صفحات المصحف'), contains('quran.ws'));
    // أصوات التركيز والأجواء حُذفت نهائيًا فلا إدخال ترخيص لها.
    expect(packages, isNot(contains('أصوات الأجواء')));
    // 14 مؤذنًا مدمجًا باعتماد المالك، والمستورد
    // مسؤولية المستخدم ولا يدخل النسخة الاحتياطية.
    expect(textOf('تسجيلات الأذان'), contains('17 صوتًا مدمجًا'));
    expect(textOf('تسجيلات الأذان'), contains('تنبيه النظام القياسي'));
    expect(textOf('تسجيلات الأذان'), contains('NOTICE'));
    expect(textOf('تسجيلات الأذان'), contains('مسؤوليتك وحدك'));
    expect(textOf('تسجيلات الأذان'), contains('لا يدخل النسخة الاحتياطية'));
  });

  testWidgets('الزر يفتح صفحة التراخيص المنظمة باسم التطبيق', (t) async {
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
    // بث LicenseRegistry وقراءة ملفات OFL حقيقيان: ننتظرهما خارج
    // الزمن الوهمي حتى تظهر المجموعات.
    await t.runAsync(() async {
      for (var i = 0; i < 50; i++) {
        if (find.text('المحتوى والأصول').evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await t.pump();
      }
    });
    expect(find.byType(ThalabLicensesScreen), findsOneWidget);
    expect(find.textContaining('الثعلب'), findsWidgets);
    expect(find.text('المحتوى والأصول'), findsOneWidget);
  });
}
