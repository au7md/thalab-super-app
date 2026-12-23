// ركنا «صدقة جارية» و«ملاحظات سريعة» الموحّدان: منطق
// الاستمرارية، ترتيب/حفظ الملاحظات، توصيل السجل (وحذف النسبة
// وفرق التواريخ منه)، وتدفقات الشاشتين بحفظ محلي حقيقي
// وبمفاتيح موحّدة واحدة (more_sadaqah_* وmore_quick_notes_v1).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/more/quick_notes_screen.dart';
import 'package:thalab_app/features/more/sadaqah_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  group('استمرارية صدقة جارية', () {
    final now = DateTime(2026, 12, 17, 10);

    test('تبقى إن كان آخر إتمام اليوم أو أمس، وتنقطع بعد يوم فائت', () {
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-17',
          now: now,
        ),
        5,
      );
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-16',
          now: now,
        ),
        5,
      );
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-15',
          now: now,
        ),
        0,
      );
      expect(
        sadaqahEffectiveStreak(storedStreak: 5, lastDoneDate: null, now: now),
        0,
      );
      expect(
        sadaqahEffectiveStreak(storedStreak: 5, lastDoneDate: 'تالف', now: now),
        0,
      );
    });

    test('إتمام اليوم بعد أمس يزيد، وبعد انقطاع يبدأ من واحد', () {
      expect(
        sadaqahNextStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-16',
          now: now,
        ),
        6,
      );
      expect(
        sadaqahNextStreak(
          storedStreak: 5,
          lastDoneDate: '2026-12-10',
          now: now,
        ),
        1,
      );
      expect(
        sadaqahNextStreak(storedStreak: 0, lastDoneDate: null, now: now),
        1,
      );
    });

    test('مفتاح اليوم بصيغة ثابتة عبر حدود الشهر والسنة', () {
      expect(sadaqahDayKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(sadaqahDayKey(DateTime(2026, 12, 31)), '2026-12-31');
    });
  });

  group('ملاحظات سريعة: حفظ وترتيب', () {
    QuickNote note(
      String id, {
      bool pinned = false,
      int updated = 0,
      String text = 'نص',
    }) => QuickNote(
      id: id,
      text: text,
      pinned: pinned,
      createdAtMs: updated,
      updatedAtMs: updated,
    );

    test('المثبّتة أولًا ثم الأحدث تعديلًا', () {
      final sorted = quickNotesSorted([
        note('a', updated: 300),
        note('b', pinned: true, updated: 100),
        note('c', updated: 200),
        note('d', pinned: true, updated: 400),
      ]);
      expect(sorted.map((n) => n.id), ['d', 'b', 'a', 'c']);
    });

    test('ترميز وفكّ يحفظان النص والتثبيت والتواريخ', () {
      final notes = [
        note('1', pinned: true, updated: 123, text: 'ملاحظة\nبسطرين'),
        note('2', updated: 456, text: 'ثانية'),
      ];
      final back = quickNotesDecode(quickNotesEncode(notes));
      expect(back.length, 2);
      expect(back.first.text, 'ملاحظة\nبسطرين');
      expect(back.first.pinned, isTrue);
      expect(back.last.updatedAtMs, 456);
    });

    test('بيانات تالفة لا تُسقط الشاشة', () {
      expect(quickNotesDecode(null), isEmpty);
      expect(quickNotesDecode(''), isEmpty);
      expect(quickNotesDecode('ليس json'), isEmpty);
      expect(quickNotesDecode('{"a":1}'), isEmpty);
      expect(
        quickNotesDecode(
          '[{"id":"1","text":"سليمة"},42,{"id":"","text":"x"},'
          '{"id":"2","text":"  "}]',
        ).map((n) => n.id),
        ['1'],
      );
    });
  });

  group('سجل المزيد', () {
    test(
      'صدقة جارية وملاحظات سريعة موصولتان، والنسبة وفرق التواريخ محذوفان',
      () {
        expect(MoreRegistry.byId('sadaqah'), isNotNull);
        expect(MoreRegistry.byId('notes'), isNotNull);
        expect(MoreRegistry.byId('percent'), isNull);
        expect(MoreRegistry.byId('date_diff'), isNull);
        expect(MoreRegistry.smallTools.map((t) => t.id), ['age', 'password']);
        expect(MoreRegistry.byId('text'), isNull);
      },
    );

    test('عنوانا الركنين ووصفاهما بالعربية والإنجليزية', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(MoreRegistry.byId('sadaqah')!.titleFor(ar), ar.moreSadaqahTitle);
      expect(MoreRegistry.byId('sadaqah')!.titleFor(en), en.moreSadaqahTitle);
      expect(MoreRegistry.byId('notes')!.titleFor(ar), 'ملاحظات سريعة');
      expect(MoreRegistry.byId('notes')!.titleFor(en), 'Quick notes');
      expect(MoreRegistry.byId('sadaqah')!.subtitleFor(en), isNotEmpty);
      expect(MoreRegistry.byId('notes')!.subtitleFor(en), isNotEmpty);
    });
  });

  group('شاشة صدقة جارية', () {
    testWidgets(
      'إتمام اليوم يزيد الاستمرارية والإجمالي ويُحفظ، والتراجع يعيدهما',
      (tester) async {
        final now = DateTime.now();
        final yesterday = DateTime(now.year, now.month, now.day - 1);
        SharedPreferences.setMockInitialValues(<String, Object>{
          SadaqahPrefs.streakDays: 4,
          SadaqahPrefs.totalDays: 10,
          SadaqahPrefs.lastDoneDate: sadaqahDayKey(yesterday),
          SadaqahPrefs.intention: 'عمل محفوظ',
        });
        await renderScreen(tester, const SadaqahScreen());
        expect(find.text('صدقة جارية 🌿'), findsWidgets);
        expect(find.text('4 يوم متتالٍ'), findsOneWidget);
        // فكرة خير اليوم حاضرة بزر إتمامها الوحيد.
        expect(find.text('فكرة خير اليوم'), findsOneWidget);

        await tester.ensureVisible(find.text('فعلت خيرًا اليوم'));
        await tester.pump(const Duration(milliseconds: 700));
        await tester.tap(find.text('فعلت خيرًا اليوم'));
        await tester.pump(const Duration(milliseconds: 300));
        var prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt(SadaqahPrefs.streakDays), 5);
        expect(prefs.getInt(SadaqahPrefs.totalDays), 11);
        expect(prefs.getString(SadaqahPrefs.lastDoneDate), sadaqahDayKey(now));

        await tester.tap(find.text('أتممت عمل اليوم ✓ — اضغط للتراجع'));
        await tester.pump(const Duration(milliseconds: 300));
        prefs = await SharedPreferences.getInstance();
        expect(prefs.getInt(SadaqahPrefs.streakDays), 4);
        expect(prefs.getInt(SadaqahPrefs.totalDays), 10);
        expect(
          prefs.getString(SadaqahPrefs.lastDoneDate),
          sadaqahDayKey(yesterday),
        );
        await unmountScreen(tester);
      },
    );

    testWidgets('حفظ النية من الحقل ومن اقتراح جاهز', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await renderScreen(tester, const SadaqahScreen());

      await tester.enterText(find.byType(TextField).first, 'نية أكتبها بنفسي');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text('حفظ'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text('حفظ'));
      await tester.pump(const Duration(milliseconds: 300));
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SadaqahPrefs.intention), 'نية أكتبها بنفسي');

      await tester.ensureVisible(find.text('كلمة طيبة لشخص'));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text('كلمة طيبة لشخص'));
      await tester.pump(const Duration(milliseconds: 300));
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SadaqahPrefs.intention), 'كلمة طيبة لشخص');
      await unmountScreen(tester);
    });
  });

  group('شاشة ملاحظات سريعة', () {
    testWidgets('إضافة وتثبيت وحذف مع تراجع، وكلها محفوظة محليًا', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await renderScreen(tester, const QuickNotesScreen());
      expect(find.text('لا ملاحظات بعد'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'اشتري خبزًا');
      await tester.tap(find.text('إضافة'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اشتري خبزًا'), findsOneWidget);
      var prefs = await SharedPreferences.getInstance();
      var saved = quickNotesDecode(prefs.getString(quickNotesPrefsKey));
      expect(saved.single.text, 'اشتري خبزًا');
      expect(saved.single.pinned, isFalse);

      await tester.tap(find.byIcon(Icons.push_pin_outlined));
      await tester.pump(const Duration(milliseconds: 300));
      prefs = await SharedPreferences.getInstance();
      saved = quickNotesDecode(prefs.getString(quickNotesPrefsKey));
      expect(saved.single.pinned, isTrue);

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اشتري خبزًا'), findsNothing);
      prefs = await SharedPreferences.getInstance();
      expect(quickNotesDecode(prefs.getString(quickNotesPrefsKey)), isEmpty);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.text('تراجع'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('اشتري خبزًا'), findsOneWidget);
      prefs = await SharedPreferences.getInstance();
      saved = quickNotesDecode(prefs.getString(quickNotesPrefsKey));
      expect(saved.single.pinned, isTrue);
      await unmountScreen(tester);
    });

    testWidgets('الملاحظات المحفوظة تظهر مثبّتتها أولًا عند الفتح', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        quickNotesPrefsKey: quickNotesEncode([
          const QuickNote(
            id: 'old-pinned',
            text: 'مثبتة قديمة',
            pinned: true,
            createdAtMs: 100,
            updatedAtMs: 100,
          ),
          const QuickNote(
            id: 'new',
            text: 'جديدة غير مثبتة',
            pinned: false,
            createdAtMs: 999,
            updatedAtMs: 999,
          ),
        ]),
      });
      await renderScreen(tester, const QuickNotesScreen());
      final pinnedY = tester.getTopLeft(find.text('مثبتة قديمة')).dy;
      final newY = tester.getTopLeft(find.text('جديدة غير مثبتة')).dy;
      expect(pinnedY, lessThan(newY));
      await unmountScreen(tester);
    });

    testWidgets('البحث يصفّي الملاحظات ويُظهر غياب النتائج بصدق', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        quickNotesPrefsKey: quickNotesEncode([
          const QuickNote(
            id: '1',
            text: 'شراء خبز',
            pinned: false,
            createdAtMs: 10,
            updatedAtMs: 10,
          ),
          const QuickNote(
            id: '2',
            text: 'موعد الطبيب',
            pinned: false,
            createdAtMs: 20,
            updatedAtMs: 20,
          ),
        ]),
      });
      await renderScreen(tester, const QuickNotesScreen());
      expect(find.text('شراء خبز'), findsOneWidget);
      expect(find.text('موعد الطبيب'), findsOneWidget);

      // حقل البحث هو الثاني بعد حقل الإضافة.
      await tester.enterText(find.byType(TextField).at(1), 'خبز');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('شراء خبز'), findsOneWidget);
      expect(find.text('موعد الطبيب'), findsNothing);

      await tester.enterText(find.byType(TextField).at(1), 'لا شيء هنا');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('لا نتائج مطابقة لبحثك'), findsOneWidget);
      await unmountScreen(tester);
    });
  });
}
