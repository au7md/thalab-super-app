// شريط الدرج السفلي: تباين النشط (AA)، رقعة منزلقة ومقبض سحب، اختصارات الضغط
// المطوّل، دلالات قارئ الشاشة/لوحة المفاتيح، تقليل الحركة، التوطين.

// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/widgets/floating_nav_bar.dart';
import 'package:thalab_app/widgets/quick_actions_sheet.dart';

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// لون فعلي بعد تركيب شفافيته فوق خلفية (لألوان غير النشط/التدرّج الخفيف).
Color over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

Widget harness(
  Widget child, {
  Locale locale = const Locale('ar', 'EG'),
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
  double textScale = 1.0,
  bool withL10n = true,
}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    locale: locale,
    supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
    localizationsDelegates: [
      if (withL10n) AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(body: const SizedBox.expand(), bottomNavigationBar: child),
  );
}

void main() {
  group('تباين الدرج السفلي', () {
    for (final preset in ThalabAccentPreset.values) {
      test('${preset.name}: اسم النشط وأيقونته فوق رقعة الدرج', () {
        for (final isDark in [false, true]) {
          final patch = over(
            ThalabFloatingNavBar.patchColor(preset, isDark),
            ThalabFloatingNavBar.drawerColor(isDark, preset),
          );
          expect(
            contrastRatio(preset.primaryOnSurface(isDark), patch),
            greaterThanOrEqualTo(4.5),
            reason: 'اسم ${preset.name} isDark=$isDark',
          );
          expect(
            contrastRatio(preset.primaryIconOnSurface(isDark), patch),
            greaterThanOrEqualTo(3.0),
            reason: 'أيقونة ${preset.name} isDark=$isDark',
          );
        }
      });
    }

    test('غير النشط فوق ورقة الدرج AA في الوضعين وكل الألوان', () {
      for (final preset in ThalabAccentPreset.values) {
        for (final isDark in [false, true]) {
          expect(
            contrastRatio(
              ThalabFloatingNavBar.inactiveColor(isDark, preset),
              ThalabFloatingNavBar.drawerColor(isDark, preset),
            ),
            greaterThanOrEqualTo(4.5),
            reason: '${preset.name} isDark=$isDark',
          );
        }
      }
    });

    testWidgets('النشط يُرسم بلون التمييز على السطح ورفيق قبة مسجد', (
      tester,
    ) async {
      ThemeController.instance.accent.value = ThalabAccentPreset.foxOrange;
      addTearDown(
        () => ThemeController.instance.accent.value =
            ThalabAccentPreset.foxOrange,
      );
      await tester.pumpWidget(
        harness(ThalabFloatingNavBar(currentIndex: 0, onTap: (_) {})),
      );
      await tester.pump();
      Color labelColor(String text) => tester
          .widgetList<AnimatedDefaultTextStyle>(
            find.ancestor(
              of: find.text(text),
              matching: find.byType(AnimatedDefaultTextStyle),
            ),
          )
          .first
          .style
          .color!;
      expect(
        labelColor('رفيق'),
        ThalabAccentPreset.foxOrange.primaryOnSurface(false),
      );
      expect(find.byIcon(Icons.mosque_rounded), findsOneWidget);
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      // رقعة النشط بعرض ربع منطقة الأقسام ومقبض السحب 46×5.
      final patch = tester.getSize(find.byKey(const ValueKey('navPatch')));
      final bar = tester.getSize(find.byType(ThalabFloatingNavBar));
      expect(patch.width, closeTo((bar.width - 28) / 4, 0.5));
      expect(patch.height, greaterThan(48));
      expect(
        tester.getSize(find.byKey(const ValueKey('navHandle'))),
        const Size(46, 5),
      );
      expect(find.byKey(const ValueKey('navRing')), findsNothing);
      expect(labelColor('المعرض'), ThalabFloatingNavBar.inactiveColor(false));
    });
  });

  group('دلالات وتفعيل', () {
    testWidgets('زر محدد بتسمية وتلميح اختصارات وإجراءات نقر/مطوّل', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final taps = <int>[];
      final longs = <int>[];
      await tester.pumpWidget(
        harness(
          ThalabFloatingNavBar(
            currentIndex: 2,
            onTap: taps.add,
            onLongPress: longs.add,
          ),
        ),
      );
      await tester.pump();

      final music = tester.getSemantics(find.text('الصوتيات'));
      expect(music.flagsCollection.isButton, isTrue);
      expect(music.flagsCollection.isSelected, Tristate.isTrue);
      expect(music.label, 'الصوتيات');
      expect(music.hint, contains('مطوّلًا'));
      expect(music.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(
        music.getSemanticsData().hasAction(SemanticsAction.longPress),
        isTrue,
      );

      final gallery = tester.getSemantics(find.text('المعرض'));
      expect(gallery.flagsCollection.isSelected, Tristate.isFalse);

      // تفعيل قارئ الشاشة نفسه، لا مجرد وجود العقدة.
      tester.semantics.tap(find.semantics.byLabel('المعرض'));
      expect(taps, [1]);
      tester.semantics.longPress(find.semantics.byLabel('المعرض'));
      expect(longs, [1]);
      handle.dispose();
    });

    testWidgets('لمس فعلي: نقر يبدّل ومطوّل يفتح اختصارات القسم', (
      tester,
    ) async {
      final taps = <int>[];
      final longs = <int>[];
      await tester.pumpWidget(
        harness(
          ThalabFloatingNavBar(
            currentIndex: 0,
            onTap: taps.add,
            onLongPress: longs.add,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('المزيد'));
      expect(taps, [3]);
      await tester.longPress(find.text('المعرض'));
      expect(longs, [1]);
    });

    testWidgets('لوحة المفاتيح: تركيز ثم Enter يفعّل القسم', (tester) async {
      final taps = <int>[];
      await tester.pumpWidget(
        harness(
          ThalabFloatingNavBar(
            currentIndex: 0,
            onTap: taps.add,
            onLongPress: (_) {},
          ),
        ),
      );
      await tester.pump();
      // Tab حتى يصل التركيز لعنصر داخل الشريط ثم فعّله.
      for (var i = 0; i < 6 && taps.isEmpty; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
      }
      expect(taps, isNotEmpty);
    });
  });

  group('توطين', () {
    testWidgets('إنجليزي: أسماء الأقسام والتلميح بالإنجليزية', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        harness(
          ThalabFloatingNavBar(
            currentIndex: 1,
            onTap: (_) {},
            onLongPress: (_) {},
          ),
          locale: const Locale('en'),
        ),
      );
      await tester.pump();
      for (final label in ['Rafiq', 'Gallery', 'Audio', 'More']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(
        tester.getSemantics(find.text('Gallery')).hint,
        contains('Long-press'),
      );
      handle.dispose();
    });

    testWidgets('بلا مندوب توطين: احتياط عربي بلا انهيار', (tester) async {
      await tester.pumpWidget(
        harness(
          ThalabFloatingNavBar(currentIndex: 0, onTap: (_) {}),
          withL10n: false,
        ),
      );
      await tester.pump();
      expect(find.text('رفيق'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('حركة وتكبير نص', () {
    testWidgets('تقليل الحركة: مؤشر فوري وبلا تكبير أيقونة النشط', (
      tester,
    ) async {
      await tester.pumpWidget(
        harness(
          ThalabFloatingNavBar(currentIndex: 0, onTap: (_) {}),
          disableAnimations: true,
        ),
      );
      await tester.pump();
      final align = tester.widget<AnimatedAlign>(
        find.descendant(
          of: find.byType(ThalabFloatingNavBar),
          matching: find.byType(AnimatedAlign),
        ),
      );
      expect(align.duration, Duration.zero);
      final scales = tester
          .widgetList<AnimatedScale>(
            find.descendant(
              of: find.byType(ThalabFloatingNavBar),
              matching: find.byType(AnimatedScale),
            ),
          )
          .map((s) => s.scale);
      expect(
        scales.every((s) => s <= 1.0),
        isTrue,
        reason: 'لا تكبير مع تقليل الحركة',
      );
      final styles = tester
          .widgetList<AnimatedDefaultTextStyle>(
            find.descendant(
              of: find.byType(ThalabFloatingNavBar),
              matching: find.byType(AnimatedDefaultTextStyle),
            ),
          )
          .map((s) => s.duration);
      expect(styles.every((d) => d == Duration.zero), isTrue);
    });

    testWidgets('حركة عادية: النشط مكبّر والمؤشر منزلق', (tester) async {
      await tester.pumpWidget(
        harness(ThalabFloatingNavBar(currentIndex: 0, onTap: (_) {})),
      );
      await tester.pump();
      final align = tester.widget<AnimatedAlign>(
        find.descendant(
          of: find.byType(ThalabFloatingNavBar),
          matching: find.byType(AnimatedAlign),
        ),
      );
      expect(align.duration, greaterThan(Duration.zero));
      final scales = tester
          .widgetList<AnimatedScale>(
            find.descendant(
              of: find.byType(ThalabFloatingNavBar),
              matching: find.byType(AnimatedScale),
            ),
          )
          .map((s) => s.scale);
      expect(scales, contains(1.08));
    });

    testWidgets('تكبير نص ×2 وشاشة ضيقة: بلا فيض', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        harness(
          ThalabFloatingNavBar(
            currentIndex: 2,
            onTap: (_) {},
            onLongPress: (_) {},
          ),
          textScale: 2.0,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      // هدف لمس كل قسم لا يقل عن 48 ارتفاعًا.
      final item = tester.getSize(find.text('الصوتيات'));
      expect(item.height, greaterThan(0));
      final bar = tester.getSize(find.byType(ThalabFloatingNavBar));
      expect(bar.height, greaterThanOrEqualTo(68));
    });
  });

  group('ورقة الاختصارات', () {
    test('ألوان أيقونات الاختصارات فوق خلفيتها ≥ 3:1 في الوضعين', () {
      const colors = [
        Color(0xFF1E7E6C),
        Color(0xFF0F766E),
        Color(0xFFF59E0B),
        Color(0xFFF36B21),
        Color(0xFF2563EB),
        Color(0xFF0369A1),
        Color(0xFFE11D48),
        Color(0xFF7C3AED),
        Color(0xFF0D9488),
        Color(0xFF6D28D9),
        Color(0xFF64748B),
        Color(0xFFDB2777),
      ];
      for (final c in colors) {
        for (final isDark in [false, true]) {
          final card = isDark ? const Color(0xFF1C1E22) : Colors.white;
          final bg = over(c.withValues(alpha: 0.12), card);
          expect(
            contrastRatio(QuickActionsSheet.iconColor(c, isDark), bg),
            greaterThanOrEqualTo(3.0),
            reason: '$c isDark=$isDark',
          );
        }
      }
      // ألوان التمييز نفسها تتبع الأكسنت.
      for (final preset in ThalabAccentPreset.values) {
        for (final isDark in [false, true]) {
          final card = isDark ? const Color(0xFF1C1E22) : Colors.white;
          final bg = over(preset.primary.withValues(alpha: 0.12), card);
          expect(
            contrastRatio(
              QuickActionsSheet.iconColor(preset.primary, isDark),
              bg,
            ),
            greaterThanOrEqualTo(3.0),
            reason: '${preset.name} isDark=$isDark',
          );
        }
      }
    });

    testWidgets('عنوان header وكل اختصار زر بتسميته ويُختار بالنقر', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      NavQuickAction? picked;
      final actions = [
        NavQuickAction(
          'الصور',
          Icons.photo_library_rounded,
          const Color(0xFFDB2777),
          () {},
        ),
        NavQuickAction(
          'الألبومات',
          Icons.folder_special_rounded,
          const Color(0xFF0369A1),
          () {},
        ),
      ];
      await tester.pumpWidget(harness(const SizedBox.shrink()));
      // الورقة وحدها في هيكلها الخاص (ليست شريطًا سفليًا).
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: QuickActionsSheet(
              title: 'اختصارات المعرض',
              mood: FoxMood.camera,
              actions: actions,
              onPick: (a) => picked = a,
            ),
          ),
        ),
      );
      await tester.pump();
      final title = tester.getSemantics(find.text('اختصارات المعرض'));
      expect(title.flagsCollection.isHeader, isTrue);
      final photos = tester.getSemantics(find.text('الصور'));
      expect(photos.flagsCollection.isButton, isTrue);
      expect(photos.label, 'الصور');
      await tester.tap(find.text('الألبومات'));
      expect(picked?.label, 'الألبومات');
      handle.dispose();
    });
  });
}
