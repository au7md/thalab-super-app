import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/hifz.dart';
import 'package:thalab_app/features/rafiq/hifz_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('تكرار متباعد', () {
    const item = HifzItem(surah: 2, fromVerse: 255, toVerse: 255, dueDay: 100);

    test('جيد يقدّم صندوقًا وسهل صندوقين وأعد يصفّر', () {
      expect(item.graded(HifzGrade.good, 100).box, 1);
      expect(item.graded(HifzGrade.good, 100).dueDay, 103);
      expect(item.graded(HifzGrade.easy, 100).box, 2);
      expect(item.graded(HifzGrade.easy, 100).dueDay, 107);
      final lapsed =
          item.graded(HifzGrade.easy, 100).graded(HifzGrade.again, 107);
      expect(lapsed.box, 0);
      expect(lapsed.dueDay, 108);
      expect(lapsed.lapses, 1);
      expect(lapsed.reviews, 2);
    });

    test('السقف صندوق 5 وفاصل 60 يومًا', () {
      const top = HifzItem(
        surah: 1,
        fromVerse: 1,
        toVerse: 7,
        box: 5,
        dueDay: 100,
      );
      final next = top.graded(HifzGrade.easy, 100);
      expect(next.box, 5);
      expect(next.dueDay, 160);
      expect(next.isMastered, isTrue);
    });

    test('رقم اليوم ثابت عبر التوقيت الصيفي', () {
      final a = hifzDayNumber(DateTime(2026, 3, 28, 23, 30));
      final b = hifzDayNumber(DateTime(2026, 3, 29, 0, 30));
      expect(b - a, 1);
    });
  });

  group('إخفاء تدريجي', () {
    const text = 'الحمد لله رب العالمين';

    test('المستويات الأربعة', () {
      expect(maskVerseWords(text, 0), text);
      final alternate = maskVerseWords(text, 1);
      expect(alternate.startsWith('الحمد '), isTrue);
      expect(alternate.contains('لله'), isFalse);
      expect(alternate.contains('العالمين'), isFalse);
      final first = maskVerseWords(text, 2);
      expect(first.startsWith('الحمد '), isTrue);
      expect(first.contains('رب'), isFalse);
      expect(maskVerseWords(text, 3).contains('الحمد'), isFalse);
    });

    test('لا حرف مكشوف في المخفي كله', () {
      final hidden = maskVerseWords(text, 3);
      expect(RegExp(r'[؀-ۿ]').hasMatch(hidden), isFalse);
    });
  });

  group('مخزن محصّن', () {
    test('قيم مشوّهة تُرفض ولا توقّع الركن', () {
      expect(HifzStore.decode('ليس json'), isEmpty);
      expect(HifzStore.decode('{"a":1}'), isEmpty);
      final items = HifzStore.decode(
        '[{"s":999,"f":1,"t":2,"d":5},{"s":2,"f":5,"t":3,"d":5},'
        '{"s":2,"f":255,"t":255,"d":5,"b":99}]',
      );
      expect(items, hasLength(1));
      expect(items.single.box, HifzItem.maxBox);
    });

    test('إضافة مكررة لا تصفّر التقدم', () async {
      SharedPreferences.setMockInitialValues({});
      expect(
        await HifzStore.add(2, 255, 255, now: DateTime(2026, 1, 1)),
        isTrue,
      );
      final items = await HifzStore.load();
      await HifzStore.replace(
        items.single.graded(HifzGrade.easy, items.single.dueDay),
      );
      expect(await HifzStore.add(2, 255, 255), isFalse);
      expect((await HifzStore.load()).single.box, 2);
    });

    test('قرار النسخة: الخطة تدخل، بلا نص آيات مخزّن', () {
      expect(isBackupSecretKey(HifzStore.prefsKey), isFalse);
      const item = HifzItem(surah: 2, fromVerse: 255, toVerse: 255, dueDay: 5);
      expect(HifzStore.encode([item]).contains('الله'), isFalse);
    });
  });

  test('السجل: بحث عربي وإنجليزي ومفضلة بالمعرّف الثابت', () {
    final tool = MoreRegistry.byId('hifz');
    expect(tool, isNotNull);
    expect(tool!.matches('حفظي'), isTrue);
    expect(tool.matches('تسميع'), isTrue);
    expect(tool.matches('memorize'), isTrue);
    expect(tool.matches('hifz'), isTrue);
  });

  testWidgets('الشاشة: فارغة بصدق ثم مقطع مستحق وجلسة تقييم', (tester) async {
    SharedPreferences.setMockInitialValues({});
    Widget app() => const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HifzScreen(),
        );
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('لا مقاطع حفظ بعد'), findsOneWidget);

    await HifzStore.add(1, 1, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('مستحق الآن'), findsOneWidget);
    await tester.tap(find.textContaining('الفاتحة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    // الإخفاء الافتراضي كلمة وكلمة: أول كلمة ظاهرة وباقيها نقاط.
    expect(find.text('جيد'), findsOneWidget);
    await tester.tap(find.text('جيد'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final items = await HifzStore.load();
    expect(items.single.box, 1);
    expect(items.single.reviews, 1);
  });
}
