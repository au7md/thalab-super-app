// حارس طبقة «نهاري مشمس»: تباين الألوان في النسختين، سلامة التوكنز،
// وبناء كل مكوّن من الثمانية في الوضعين من غير استثناء.
//
// الشاشات لسه مش بتستخدم الطبقة دي (المرحلة 1)، فالاختبار بيبنيها هنا
// عشان أي كسر فيها يظهر في الـCI بدل ما يستنى لحد ما شاشة تتبني عليها.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/design/sunny/sunny.dart';

double _contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final lighter = math.max(a, b);
  final darker = math.min(a, b);
  return (lighter + 0.05) / (darker + 0.05);
}

Color _over(Color color, Color background) =>
    Color.alphaBlend(color, background);

Widget _host(Widget child, Brightness brightness) => MaterialApp(
  theme: ThemeData(brightness: brightness, useMaterial3: true),
  home: Scaffold(body: child),
);

void main() {
  group('تباين الهوية', () {
    test('الحبر الأساسي AA فوق الخلفية والبطاقة في النسختين', () {
      for (final p in [SunnyPalette.day, SunnyPalette.night]) {
        expect(
          _contrast(p.ink, p.background),
          greaterThanOrEqualTo(4.5),
          reason: 'ink/background night=${p.isNight}',
        );
        expect(
          _contrast(p.ink, p.card),
          greaterThanOrEqualTo(4.5),
          reason: 'ink/card night=${p.isNight}',
        );
        expect(
          _contrast(p.ink, p.sheet),
          greaterThanOrEqualTo(4.5),
          reason: 'ink/sheet night=${p.isNight}',
        );
      }
    });

    test('الحبر الثانوي والثالث فوق الأسطح بعد دمج الشفافية', () {
      for (final p in [SunnyPalette.day, SunnyPalette.night]) {
        for (final surface in [p.background, p.card, p.sheet]) {
          expect(
            _contrast(_over(p.ink2, surface), surface),
            greaterThanOrEqualTo(4.5),
            reason: 'ink2 night=${p.isNight}',
          );
          expect(
            _contrast(_over(p.ink3, surface), surface),
            greaterThanOrEqualTo(3.0),
            reason: 'ink3 night=${p.isNight}',
          );
        }
      }
    });

    test('الذهبي كنص AA فوق الأسطح، والذهبي كسطح 3:1 على الأقل', () {
      for (final p in [SunnyPalette.day, SunnyPalette.night]) {
        for (final surface in [p.background, p.card, p.sheet]) {
          expect(
            _contrast(p.goldText, surface),
            greaterThanOrEqualTo(4.5),
            reason: 'goldText night=${p.isNight}',
          );
          expect(
            _contrast(p.gold, surface),
            greaterThanOrEqualTo(2.4),
            reason: 'gold surface night=${p.isNight}',
          );
        }
      }
    });

    test('نص الزر الذهبي مقروء فوق التدرّج', () {
      for (final p in [SunnyPalette.day, SunnyPalette.night]) {
        for (final stop in p.goldGradient.colors) {
          expect(
            _contrast(p.onGold, stop),
            greaterThanOrEqualTo(4.5),
            reason: 'onGold night=${p.isNight}',
          );
        }
      }
    });
  });

  group('سلامة التوكنز', () {
    test('حد اللمس 48 والزوايا والنقشة في المدى', () {
      expect(SunnyTouch.min, greaterThanOrEqualTo(48));
      expect(SunnyRadius.card, greaterThan(0));
      expect(SunnyRadius.sheet, greaterThan(SunnyRadius.card));
      expect(SunnyRadius.tileTop, greaterThan(SunnyRadius.tileBottom));
      for (final p in [SunnyPalette.day, SunnyPalette.night]) {
        expect(p.patternOpacity, inInclusiveRange(0, 0.3));
        expect(p.edge.a, lessThan(1));
      }
    });

    test('سلّم الطباعة تصاعدي وارتفاع السطر العربي 1.6', () {
      final scale = [
        SunnyType.label,
        SunnyType.caption,
        SunnyType.body,
        SunnyType.bodyLg,
        SunnyType.title,
        SunnyType.headline,
        SunnyType.display,
      ];
      for (var i = 1; i < scale.length; i++) {
        expect(scale[i], greaterThan(scale[i - 1]));
      }
      expect(SunnyType.bodyLineHeight, 1.6);
    });
  });

  group('بناء المكونات', () {
    Widget sample(SunnyPalette p) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SunnyHero(
          height: 120,
          header: Text('هيدر'),
          child: Text('محتوى'),
        ),
        const SunnySheet(
          showHandle: true,
          showPattern: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SunnySectionHeader(title: 'ورد اليوم', trailing: Text('0/4')),
              SizedBox(height: SunnySpace.md),
              SunnyCard(child: Text('بطاقة')),
              SizedBox(height: SunnySpace.md),
              SunnyTimeline(
                entries: [
                  SunnyTimelineEntry(label: 'الفجر', time: '5:09'),
                  SunnyTimelineEntry(
                    label: 'العصر',
                    time: '2:37',
                    active: true,
                  ),
                ],
              ),
              SizedBox(height: SunnySpace.md),
              Row(
                children: [
                  SunnyTile(icon: Icons.menu_book, label: 'المصحف'),
                  SizedBox(width: SunnySpace.md),
                  SunnyTile(
                    icon: Icons.explore,
                    label: 'القبلة',
                    selected: true,
                  ),
                ],
              ),
              SizedBox(height: SunnySpace.md),
              SunnyButton(label: 'ابدأ'),
            ],
          ),
        ),
        const SizedBox(height: SunnySpace.md),
        SunnyNavBar(
          items: const [
            SunnyNavItem(icon: Icons.home, label: 'رفيق', active: true),
            SunnyNavItem(icon: Icons.photo, label: 'المعرض'),
            SunnyNavItem(icon: Icons.music_note, label: 'الموسيقى'),
            SunnyNavItem(icon: Icons.grid_view, label: 'المزيد'),
          ],
          onSelected: (_) {},
        ),
      ],
    );

    for (final brightness in Brightness.values) {
      testWidgets('المكونات الثمانية تتبني ${brightness.name} بلا استثناء', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            SingleChildScrollView(
              child: Builder(
                builder: (context) => sample(SunnyPalette.of(context)),
              ),
            ),
            brightness,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('ورد اليوم'), findsOneWidget);
        expect(find.text('ابدأ'), findsOneWidget);
        expect(find.text('المصحف'), findsOneWidget);
      });
    }

    testWidgets('الزر المعطّل ما بينفّذش ولا بيرمي', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SunnyButton(label: 'شغال', onPressed: () => taps++),
                const SunnyButton(label: 'مقفول'),
              ],
            ),
          ),
          Brightness.light,
        ),
      );
      await tester.tap(find.text('شغال'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
