// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/tasbih_stats.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/tasbih_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  group('هدف السبحة والتقدّم', () {
    test('ضغطة عادية تزيد العدّاد دون إتمام حلقة', () {
      final step = TasbihStats.step(10, 33);
      expect(step.count, 11);
      expect(step.roundCompleted, isFalse);
    });

    test('الضغطة الأخيرة تتم الحلقة وتصفّر العدّاد', () {
      final step = TasbihStats.step(32, 33);
      expect(step.count, 0);
      expect(step.roundCompleted, isTrue);
    });

    test('هدف فاسد لا يكسر الحساب', () {
      expect(TasbihStats.step(0, 0).count, 1);
      expect(TasbihStats.progress(5, 0), 0);
      expect(TasbihStats.remaining(5, 0), 0);
    });

    test('النسبة والمتبقي داخل الحدود', () {
      expect(TasbihStats.progressPercent(1, 4), 25);
      expect(TasbihStats.progressPercent(50, 33), 100);
      expect(TasbihStats.remaining(10, 33), 23);
      expect(TasbihStats.remaining(40, 33), 0);
    });
  });

  group('إحصاء الأيام', () {
    test('مفتاح اليوم بنفس صيغة الحفظ القديمة', () {
      expect(
        TasbihStats.dayKey(DateTime(2026, 12, 5)),
        'tasbih_daily_2026_12_5',
      );
    });

    test('آخر سبعة أيام عبر حد الشهر، الأقدم أولًا واليوم أخيرًا', () {
      final store = <String, int>{
        'tasbih_daily_2026_11_30': 10,
        'tasbih_daily_2026_12_6': 33,
        'tasbih_daily_2026_12_5': -4,
      };
      final week = TasbihStats.lastDays(
        (k) => store[k],
        now: DateTime(2026, 12, 6, 23),
      );
      expect(week, [10, 0, 0, 0, 0, 0, 33]);
      expect(TasbihStats.sum(week), 43);
      expect(TasbihStats.bestDay(week), 33);
      expect(TasbihStats.bestDay(const []), 0);
    });
  });

  group('الأذكار المخصصة', () {
    test('ترميز JSON ينجو من نص يحوي ::', () {
      const phrase = TasbihPhrase(text: 'ذكر :: خاص', target: 70);
      expect(TasbihPhrase.decodeCustom(phrase.encodeCustom()), phrase);
    });

    test('الصيغة القديمة النص::الهدف ما زالت تُقرأ', () {
      expect(
        TasbihPhrase.decodeCustom('ذكر قديم::100'),
        const TasbihPhrase(text: 'ذكر قديم', target: 100),
      );
    });

    test('الفاسد يُرفض والهدف العبثي يُقصّ', () {
      expect(TasbihPhrase.decodeCustom(''), isNull);
      expect(TasbihPhrase.decodeCustom('{ليس json'), isNull);
      expect(TasbihPhrase.decodeCustom('::33'), isNull);
      expect(
        TasbihPhrase.decodeCustom('ذكر::999999999')!.target,
        TasbihPhrase.maxTarget,
      );
      expect(TasbihPhrase.decodeCustom('ذكر::0')!.target, 33);
    });

    test('القائمة تتخطى الفاسد وتبقي السليم', () {
      final list = TasbihPhrase.decodeCustomList([
        'سليم::33',
        'فاسد بلا فاصل',
        '{"text":"جديد","target":99}',
      ]);
      expect(list.map((e) => e.text), ['سليم', 'جديد']);
      expect(list.map((e) => e.target), [33, 99]);
    });
  });

  testWidgets('إتمام حلقة يزيد الدورات تراكميًا ويحفظ اليوم والإجمالي', (
    t,
  ) async {
    await loadFonts();
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'tasbih_current': 32,
      'tasbih_custom_target': 33,
      'tasbih_rounds': 2,
      'tasbih_lifetime': 100,
      TasbihStats.dayKey(now): 5,
      'tasbih_custom_phrases': ['ذكر خاص بي::70'],
    });
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: ThalabTheme.lightTheme,
        locale: const Locale('ar', 'EG'),
        supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const TasbihScreen(),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('السبحة'), findsWidgets);
    // المواصفة المعتمدة: بلا خط تقدّم وبلا إحصاءات على الشاشة.
    expect(find.textContaining('مجموع الأسبوع'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await t.tap(find.bySemanticsLabel(RegExp('العدّاد 32 من 33')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    // اكتمال الجولة يعرض خيارات: الذكر التالي/جولة جديدة/الرئيسية.
    expect(find.text('اكتملت جولتك'), findsOneWidget);
    await t.tap(find.textContaining('الذكر التالي:'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('tasbih_rounds'), 3);
    expect(prefs.getInt('tasbih_lifetime'), 101);
    expect(prefs.getInt(TasbihStats.dayKey(now)), 6);
    expect(prefs.getInt('tasbih_phrase_idx'), 1);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
