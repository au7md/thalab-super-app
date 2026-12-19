// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/design/thalab_design.dart';
import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/core/ui_kit.dart';
import 'package:thalab_app/widgets/floating_nav_bar.dart';

void main() {
  group('ThalabSpacing/Radius/Type', () {
    test('السلالم متزايدة', () {
      const spacing = [
        ThalabSpacing.xxs,
        ThalabSpacing.xs,
        ThalabSpacing.sm,
        ThalabSpacing.md,
        ThalabSpacing.lg,
        ThalabSpacing.xl,
        ThalabSpacing.xxl,
        ThalabSpacing.xxxl,
        ThalabSpacing.huge,
        ThalabSpacing.mega,
        ThalabSpacing.page,
        ThalabSpacing.hero,
      ];
      for (var i = 1; i < spacing.length; i++) {
        expect(spacing[i], greaterThan(spacing[i - 1]));
      }
      const radii = [
        ThalabRadius.sm,
        ThalabRadius.md,
        ThalabRadius.lg,
        ThalabRadius.xl,
        ThalabRadius.xxl,
        ThalabRadius.card,
        ThalabRadius.sheet,
        ThalabRadius.nav,
      ];
      for (var i = 1; i < radii.length; i++) {
        expect(radii[i], greaterThan(radii[i - 1]));
      }
    });

    test('القيم تطابق الحرفيات المستبدَلة في المكونات المشتركة', () {
      // FoxEmptyState: حشوة 32، فجوات 18/6/16، عنوان 17، وصف 13.
      expect(ThalabSpacing.hero, 32);
      expect(ThalabSpacing.huge, 18);
      expect(ThalabSpacing.sm, 6);
      expect(ThalabSpacing.xxxl, 16);
      expect(ThalabType.title, 17);
      expect(ThalabType.body, 13);
      // شريط التنقل: زاوية 30، مؤشر 24، أيقونة 23، نص 11.5.
      expect(ThalabRadius.nav, 30);
      expect(ThalabRadius.card, 24);
      expect(ThalabIconSize.md, 23);
      expect(ThalabType.captionLg, 11.5);
    });

    test('BorderRadius الجاهزة من نفس القيم', () {
      expect(ThalabRadius.navAll, BorderRadius.circular(30));
      expect(ThalabRadius.cardAll, BorderRadius.circular(24));
    });
  });

  group('ThalabElevation', () {
    test('الظلال بنفس blur/offset الأصلية', () {
      final bar = ThalabElevation.floatingBar(Colors.orange);
      expect(bar.length, 2);
      expect(bar[0].blurRadius, 24);
      expect(bar[0].offset, const Offset(0, 8));
      expect(bar[1].blurRadius, 12);
      expect(bar[1].offset, const Offset(0, 3));
      final glow = ThalabElevation.accentGlow(Colors.orange);
      expect(glow.single.blurRadius, 12);
      expect(glow.single.offset, const Offset(0, 4));
    });
  });

  testWidgets('FoxEmptyState وشريط التنقل يرسمان فاتح/داكن وRTL/LTR', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: const FoxEmptyState(
                  mood: FoxMood.sleepy,
                  title: 'لا شيء هنا',
                  subtitle: 'وصف قصير',
                ),
                bottomNavigationBar: ThalabFloatingNavBar(
                  currentIndex: 0,
                  onTap: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('لا شيء هنا'), findsOneWidget);
        expect(find.text('رفيق'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });
}
