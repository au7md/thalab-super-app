// GEN-14 (P3): أهداف لمس لا تقل عن 48 دون أي تغيير بصري —
// حبة ص/م في منبّه الوقت (بصريًا 52x34) ومقابض قص إطار الفيديو
// (نقطة بصريًا 15 وكانت منطقة لمسها 40).

import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/more/alarm/alarm_editor.dart';

import 'support/screen_harness.dart';

void main() {
  group('GEN-14: حبة ص/م', () {
    Future<List<int>> pumpWheel(WidgetTester tester, int hour) async {
      final emitted = <int>[];
      await tester.pumpWidget(
        appFor(
          Scaffold(
            body: Center(
              child: AlarmTimeWheel(
                hour: hour,
                minute: 30,
                onChanged: (h, m) => emitted.add(h),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      return emitted;
    }

    testWidgets('البصري ثابت: حبة 52x34 ومسافة مركزيهما 42', (tester) async {
      await pumpWheel(tester, 6);
      for (final label in ['ص', 'م']) {
        final pill = find
            .ancestor(of: find.text(label), matching: find.byType(Container))
            .first;
        expect(tester.getSize(pill), const Size(52, 34), reason: label);
      }
      final amCenter = tester.getCenter(find.text('ص'));
      final pmCenter = tester.getCenter(find.text('م'));
      expect(pmCenter.dy - amCenter.dy, 42);
      expect(pmCenter.dx, amCenter.dx);
      await unmountScreen(tester);
    });

    testWidgets('لمس فوق حبة ص وخارج بصريها يختار ص', (tester) async {
      final emitted = await pumpWheel(tester, 18); // م مختارة
      final amCenter = tester.getCenter(find.text('ص'));
      // 24 فوق المركز: خارج البصري (نصف ارتفاعه 17) وداخل لمس 48.
      await tester.tapAt(amCenter - const Offset(0, 24));
      await tester.pump();
      expect(emitted, [6]);
      await unmountScreen(tester);
    });

    testWidgets('لمس تحت حبة م وخارج بصريها يختار م', (tester) async {
      final emitted = await pumpWheel(tester, 6); // ص مختارة
      final pmCenter = tester.getCenter(find.text('م'));
      await tester.tapAt(pmCenter + const Offset(0, 24));
      await tester.pump();
      expect(emitted, [18]);
      await unmountScreen(tester);
    });

    testWidgets('مستطيل دلالات الحبة لا يقل عن 48 ارتفاعًا', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpWheel(tester, 6);
      for (final label in ['ص', 'م']) {
        final node = tester.getSemantics(find.text(label));
        expect(node.rect.height, greaterThanOrEqualTo(48), reason: label);
        expect(node.rect.width, greaterThanOrEqualTo(48), reason: label);
      }
      handle.dispose();
      await unmountScreen(tester);
    });
  });

  group('GEN-14: مقابض قص إطار الفيديو', () {
    // المقبض داخل ويدجت خاصة بجزء من شاشة العارض، فالعقد على المصدر
    // كما في وحدات سابقة: منطقة لمس 48 متمركزة على النقطة، سلوك
    // opaque حتى تستجيب المنطقة كلها لا النقطة وحدها، والنقطة
    // البصرية 15 كما هي.
    final source = File('lib/features/media/media_viewer_crop_frame.dart')
        .readAsStringSync();

    test('منطقة لمس المقبض 48 متمركزة وتستجيب كلها', () {
      expect(source, contains('_handleTouchSize = 48'));
      expect(source, contains('left: x - _handleTouchSize / 2'));
      expect(source, contains('top: y - _handleTouchSize / 2'));
      expect(source, contains('width: _handleTouchSize'));
      expect(source, contains('height: _handleTouchSize'));
      expect(source, contains('behavior: HitTestBehavior.opaque'));
      expect(source, isNot(contains('width: 40')));
    });

    test('النقطة البصرية للمقبض ثابتة 15', () {
      expect(source, contains('width: 15'));
      expect(source, contains('height: 15'));
    });
  });
}
