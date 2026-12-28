// نظام انتقالات الثعلب الموحّد: SharedAxis للتنقّل،
// OpenContainer للبطاقة، Hero للعنصر المشترك، وتقليل
// الحركة يوقف الثلاثة.
// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/transitions.dart';

Widget _app(Widget home, {bool reduced = false}) {
  return MaterialApp(
    theme: ThemeData(pageTransitionsTheme: ThalabTransitions.theme),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: child ?? const SizedBox.shrink(),
    ),
    home: home,
  );
}

void main() {
  testWidgets('مسار الثعلب SharedAxis أفقي ويصل للشاشة', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                ThalabPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('الثانية')),
                ),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SharedAxisTransition), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('الثانية'), findsOneWidget);
  });

  testWidgets('تقليل الحركة: لا SharedAxis والوصول فوري', (tester) async {
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                ThalabPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('الثانية')),
                ),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
        reduced: true,
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SharedAxisTransition), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('الثانية'), findsOneWidget);
  });

  testWidgets('بطاقة OpenContainer تتمدد لشاشة وتغلق بتنبيه', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: ThalabOpenCard(
            onClosed: () => closed++,
            openBuilder: (_) => const Scaffold(body: Text('الشاشة الكاملة')),
            closedBuilder: (context, open) =>
                TextButton(onPressed: open, child: const Text('البطاقة')),
          ),
        ),
      ),
    );
    expect(find.byType(OpenContainer<void>), findsOneWidget);
    await tester.tap(find.text('البطاقة'));
    await tester.pumpAndSettle();
    expect(find.text('الشاشة الكاملة'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('البطاقة'), findsOneWidget);
    expect(closed, 1);
  });

  testWidgets('تقليل الحركة: البطاقة تفتح بلا OpenContainer', (tester) async {
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: ThalabOpenCard(
            openBuilder: (_) => const Scaffold(body: Text('الشاشة الكاملة')),
            closedBuilder: (context, open) =>
                TextButton(onPressed: open, child: const Text('البطاقة')),
          ),
        ),
        reduced: true,
      ),
    );
    expect(find.byType(OpenContainer<void>), findsNothing);
    await tester.tap(find.text('البطاقة'));
    await tester.pumpAndSettle();
    expect(find.text('الشاشة الكاملة'), findsOneWidget);
  });

  testWidgets('Hero حاضر عاديًا وغائب مع تقليل الحركة', (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: ThalabHero(tag: 'fox', child: Icon(Icons.pets)),
        ),
      ),
    );
    expect(find.byType(Hero), findsOneWidget);
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: ThalabHero(tag: 'fox', child: Icon(Icons.pets)),
        ),
        reduced: true,
      ),
    );
    expect(find.byType(Hero), findsNothing);
    expect(find.byIcon(Icons.pets), findsOneWidget);
  });

  test('لا دفع مادي مباشر خارج تعريف الانتقال الموحّد', () {
    // أي MaterialPageRoute مباشر يأخذ مدد المنصة لا مدد الثعلب،
    // فتختلف حركة الشاشة نفسها بحسب مدخلها. الاستثناء الوحيد
    // تعريف ThalabPageRoute نفسه (يرثه حفاظًا على دلالاته).
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith('core/transitions.dart')) continue;
      if (entity.readAsStringSync().contains('MaterialPageRoute')) {
        offenders.add(entity.path);
      }
    }
    expect(offenders, isEmpty);
  });

  test('مسار الثعلب مادي الدلالات بمدد النظام الموحّدة', () {
    final route = ThalabPageRoute<void>(
      builder: (_) => const SizedBox.shrink(),
    );
    expect(route, isA<MaterialPageRoute<void>>());
    expect(route.transitionDuration, ThalabTransitions.page);
    expect(route.reverseTransitionDuration, ThalabTransitions.pageReverse);
    expect(route.maintainState, isTrue);
  });

  test('مدد النظام قصيرة وثابتة', () {
    expect(ThalabTransitions.page.inMilliseconds, lessThanOrEqualTo(350));
    expect(ThalabTransitions.container.inMilliseconds, lessThanOrEqualTo(400));
    expect(ThalabTransitions.pageReverse, lessThan(ThalabTransitions.page));
  });
}
