// دفتر الثعلب المعتمد: نموذج الورقة بأنواعها (نص/مهام/صورة/
// رسم/صوت) وترحيل البيانات القديمة والسلة، وواجهة الفهارس
// وشريط الإنشاء وورقة جديدة بقوالبها.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/more/quick_notes_screen.dart';

import 'support/screen_harness.dart';

void main() {
  group('نموذج ورقة الدفتر', () {
    test('البيانات القديمة تُقرأ وتُرحّل بلا فقد', () {
      final notes = quickNotesDecode(
        '[{"id":"a","text":"قديمة","pinned":true,'
        '"createdAtMs":10,"updatedAtMs":20}]',
      );
      expect(notes, hasLength(1));
      expect(notes.single.text, 'قديمة');
      expect(notes.single.pinned, isTrue);
      expect(notes.single.kind, QuickNoteKind.text);
      expect(notes.single.hasMedia, isFalse);
      expect(notes.single.trashed, isFalse);
    });

    test('الصورة والرسم والصوت والكلام والسلة تحفظ وتعود كما هي', () {
      const note = QuickNote(
        id: 'media',
        text: '',
        pinned: false,
        createdAtMs: 10,
        updatedAtMs: 20,
        title: 'ورقة وسائط',
        kind: QuickNoteKind.audio,
        imageNames: ['img_1.jpg', 'img_2.png'],
        strokes: [
          QuickNoteStroke(
            colorValue: 0xFFB5442C,
            width: 3,
            points: [Offset(0.1, 0.2), Offset(0.5, 0.6)],
          ),
        ],
        audioName: 'aud_1.m4a',
        audioDurationMs: 42000,
        audioWave: [0.2, 0.8, 0.4],
        transcript: 'كلام مكتوب قابل للبحث',
        trashedAtMs: 123456,
      );
      final decoded = quickNotesDecode(quickNotesEncode([note])).single;
      expect(decoded.kind, QuickNoteKind.audio);
      expect(decoded.imageNames, ['img_1.jpg', 'img_2.png']);
      expect(decoded.strokes.single.points, hasLength(2));
      expect(decoded.strokes.single.colorValue, 0xFFB5442C);
      expect(decoded.audioName, 'aud_1.m4a');
      expect(decoded.audioDurationMs, 42000);
      expect(decoded.audioWave, [0.2, 0.8, 0.4]);
      expect(decoded.transcript, 'كلام مكتوب قابل للبحث');
      expect(decoded.trashed, isTrue);
      expect(decoded.isEmpty, isFalse);
      expect(decoded.shareText, contains('كلام مكتوب'));
    });

    test('أسماء ملفات بمسارات تُرفض حتى لا تخرج من مجلد الدفتر', () {
      final notes = quickNotesDecode(
        '[{"id":"x","text":"نص","pinned":false,"createdAtMs":1,'
        '"updatedAtMs":2,"images":["../evil.jpg","ok.jpg"],'
        '"audio":"../evil.m4a"}]',
      );
      expect(notes.single.imageNames, ['ok.jpg']);
      expect(notes.single.audioName, isNull);
    });

    test('ورقة وسائط بلا نص ليست فارغة ولا تُحذف عند القراءة', () {
      final notes = quickNotesDecode(
        '[{"id":"img","text":"","pinned":false,"createdAtMs":1,'
        '"updatedAtMs":2,"kind":"image","images":["a.jpg"]}]',
      );
      expect(notes, hasLength(1));
      expect(notes.single.isEmpty, isFalse);
    });
  });

  group('واجهة دفتر الثعلب', () {
    testWidgets('الفهارس وشريط الإنشاء وورقة جديدة بقوالبها', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        quickNotesPrefsKey: quickNotesEncode([
          const QuickNote(
            id: '1',
            text: 'ورقة مثبتة',
            pinned: true,
            createdAtMs: 10,
            updatedAtMs: 10,
            colorIndex: 1,
          ),
          const QuickNote(
            id: '2',
            text: '',
            pinned: false,
            createdAtMs: 20,
            updatedAtMs: 20,
            title: 'مهام الأسبوع',
            isChecklist: true,
            kind: QuickNoteKind.checklist,
            items: [
              QuickNoteItem(text: 'خلصت', done: true),
              QuickNoteItem(text: 'لسه'),
            ],
          ),
          const QuickNote(
            id: '3',
            text: 'في السلة',
            pinned: false,
            createdAtMs: 30,
            updatedAtMs: 30,
            trashedAtMs: 9999999999999,
          ),
        ]),
      });
      await renderScreen(tester, const QuickNotesScreen());
      expect(find.text('دفتر الثعلب'), findsOneWidget);
      expect(find.text('أهم أوراقك فوق'), findsOneWidget);
      expect(find.text('ورقة مثبتة'), findsWidgets);
      expect(find.text('مهام الأسبوع'), findsOneWidget);
      expect(find.text('1 من 2 خلصوا'), findsOneWidget);
      // ورقة السلة لا تظهر في الكل.
      expect(find.text('في السلة'), findsNothing);
      // شريط الإنشاء: صورة ورسم ومهام وصوت.
      expect(find.text('صورة'), findsWidgets);
      expect(find.text('رسم'), findsWidgets);
      expect(find.text('صوت'), findsWidgets);

      // ＋ يفتح ورقة جديدة بأنواعها وقوالبها.
      await tester.tap(find.byIcon(Icons.add_rounded).last);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('ورقة جديدة'), findsOneWidget);
      expect(find.text('قوالب جاهزة'), findsOneWidget);
      expect(find.text('يوميات'), findsOneWidget);
      expect(find.text('قائمة سفر'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });

    testWidgets('حذف الورقة ينقلها للسلة والتراجع يعيدها', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        quickNotesPrefsKey: quickNotesEncode([
          const QuickNote(
            id: '1',
            text: 'ورقة للحذف',
            pinned: false,
            createdAtMs: 10,
            updatedAtMs: 10,
          ),
        ]),
      });
      await renderScreen(tester, const QuickNotesScreen());
      await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('راحت الورقة للسلة'), findsOneWidget);
      var prefs = await SharedPreferences.getInstance();
      var saved = quickNotesDecode(prefs.getString(quickNotesPrefsKey));
      expect(saved.single.trashed, isTrue);

      // اكتمال دخول شريط التراجع قبل ضغطه، وإلا فاتت الضغطة.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.tap(find.text('تراجع'));
      await tester.pump(const Duration(milliseconds: 400));
      prefs = await SharedPreferences.getInstance();
      saved = quickNotesDecode(prefs.getString(quickNotesPrefsKey));
      expect(saved.single.trashed, isFalse);
      await unmountScreen(tester);
    });
  });
}
