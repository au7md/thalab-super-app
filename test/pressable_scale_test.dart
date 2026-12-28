// دلالات PressableScale: زر معلن لقارئ الشاشة، قابل للتفعيل دلاليًا
// وبلوحة المفاتيح، ومعطّل معلن عند غياب أي إجراء — من غير تغيير بصري.

// ignore_for_file: deprecated_member_use
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/ui_kit.dart';

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('زر مفعّل: نصوص البطاقة تسميته، وإجراء النقر الدلالي يعمل', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(
      _host(
        PressableScale(
          haptic: false,
          onTap: () => taps++,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [Text('الأذكار'), Text('أذكار الصباح والمساء')],
          ),
        ),
      ),
    );

    final node = t.getSemantics(find.bySemanticsLabel(RegExp('الأذكار')));
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled, Tristate.isTrue);
    expect(node.label, contains('الأذكار'));
    expect(node.label, contains('أذكار الصباح والمساء'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.longPress),
      isFalse,
    );

    t.semantics.performAction(
      find.semantics.byLabel(RegExp('الأذكار')),
      SemanticsAction.tap,
    );
    await t.pump();
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('semanticLabel الصريحة تحل محل نصوص المحتوى', (t) async {
    final handle = t.ensureSemantics();
    var taps = 0;
    await t.pumpWidget(
      _host(
        PressableScale(
          haptic: false,
          semanticLabel: 'الإشعارات',
          onTap: () => taps++,
          child: const Icon(Icons.notifications_active_rounded),
        ),
      ),
    );

    final node = t.getSemantics(find.bySemanticsLabel('الإشعارات'));
    expect(node.label, 'الإشعارات');
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

    t.semantics.performAction(
      find.semantics.byLabel('الإشعارات'),
      SemanticsAction.tap,
    );
    await t.pump();
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('بلا onTap ولا onLongPress: زر معطّل بلا إجراءات', (t) async {
    final handle = t.ensureSemantics();
    await t.pumpWidget(
      _host(const PressableScale(haptic: false, child: Text('غير متاح'))),
    );

    final node = t.getSemantics(find.bySemanticsLabel('غير متاح'));
    expect(node.flagsCollection.isButton, isTrue);
    expect(node.flagsCollection.isEnabled, Tristate.isFalse);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.longPress),
      isFalse,
    );
    handle.dispose();
  });

  testWidgets('الضغط المطوّل وحده: مفعّل وإجراؤه الدلالي مكشوف', (t) async {
    final handle = t.ensureSemantics();
    var longPresses = 0;
    await t.pumpWidget(
      _host(
        PressableScale(
          haptic: false,
          onLongPress: () => longPresses++,
          child: const Text('صورة'),
        ),
      ),
    );

    final node = t.getSemantics(find.bySemanticsLabel('صورة'));
    expect(node.flagsCollection.isEnabled, Tristate.isTrue);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.longPress),
      isTrue,
    );

    t.semantics.performAction(
      find.semantics.byLabel('صورة'),
      SemanticsAction.longPress,
    );
    await t.pump();
    expect(longPresses, 1);
    handle.dispose();
  });

  testWidgets('لوحة المفاتيح: Tab يصل إليه وEnter يفعّله', (t) async {
    var taps = 0;
    await t.pumpWidget(
      _host(
        PressableScale(
          haptic: false,
          onTap: () => taps++,
          child: const Text('افتح'),
        ),
      ),
    );

    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('اللمس كما هو: نقر يعمل وارتداد التصغير عند الضغط', (t) async {
    var taps = 0;
    await t.pumpWidget(
      _host(
        PressableScale(
          haptic: false,
          onTap: () => taps++,
          child: const SizedBox(width: 120, height: 48, child: Text('بطاقة')),
        ),
      ),
    );

    final gesture = await t.startGesture(
      t.getCenter(find.byType(PressableScale)),
    );
    // تجاوز مهلة الضغط حتى يُعلن onTapDown ونحن ما زلنا ضاغطين.
    await t.pump(const Duration(milliseconds: 150));
    final scale = t.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(scale.scale, 0.95);
    await gesture.up();
    await t.pumpAndSettle();
    expect(taps, 1);
    final restored = t.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(restored.scale, 1.0);
  });
}
