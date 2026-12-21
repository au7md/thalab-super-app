// تدقيق QA مرحلة 5 (دليل تصميم الواجهات): تباين، لمس، حالات،
// شاشة صغيرة، RTL/LTR، تقليل حركة، تغطية سجل/بحث.
// كل اختبار هنا يحرس إصلاحًا مؤكدًا بالقياس قبل الإصلاح.
import 'dart:io';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:thalab_app/core/fox_mascot.dart';
import 'package:thalab_app/core/page_transitions.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/ui_kit.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

double ratio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

List<Color> surfaces(bool isDark, Color tintOf) {
  final bg = isDark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
  final card = isDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;
  return [bg, card, Color.alphaBlend(tintOf.withValues(alpha: 0.14), card)];
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  setUpAll(loadFonts);

  group('تباين', () {
    test('لون التمييز كنص ≥4.5 فوق الخلفية والبطاقة والصبغة، الوضعان', () {
      for (final preset in ThalabAccentPreset.values) {
        for (final isDark in [false, true]) {
          final fg = preset.primaryOnSurface(isDark);
          for (final bg in surfaces(isDark, preset.primary)) {
            expect(
              ratio(fg, bg),
              greaterThanOrEqualTo(4.5),
              reason: '${preset.name} dark=$isDark',
            );
          }
          final icon = preset.primaryIconOnSurface(isDark);
          for (final bg in surfaces(isDark, preset.primary)) {
            expect(
              ratio(icon, bg),
              greaterThanOrEqualTo(3.0),
              reason: 'icon ${preset.name} dark=$isDark',
            );
          }
        }
      }
    });

    test('أيقونات كل أدوات المزيد ≥3 بعد الضبط، الوضعان (27 كانت تفشل)', () {
      for (final tool in MoreRegistry.all) {
        for (final isDark in [false, true]) {
          final fg = thalabColorOnSurface(tool.color, isDark, 3.2);
          for (final bg in surfaces(isDark, tool.color)) {
            expect(
              ratio(fg, bg),
              greaterThanOrEqualTo(3.0),
              reason: '${tool.id} dark=$isDark',
            );
          }
        }
      }
    });

    test('ألوان أقسام الأذكار: أيقونة ≥3 ونص ≥4.5 بعد الضبط', () {
      for (final cat in adhkarCategories()) {
        for (final isDark in [false, true]) {
          final icon = thalabColorOnSurface(cat.color, isDark, 3.2);
          final text = thalabColorOnSurface(cat.color, isDark, 4.5);
          for (final bg in surfaces(isDark, cat.color)) {
            expect(
              ratio(icon, bg),
              greaterThanOrEqualTo(3.0),
              reason: '${cat.key} icon dark=$isDark',
            );
            expect(
              ratio(text, bg),
              greaterThanOrEqualTo(4.5),
              reason: '${cat.key} text dark=$isDark',
            );
          }
        }
        // بطاقة الإنهاء: أبيض فوق التدرّج المُغمَّق ≥4.5 عند الطرفين.
        final start = thalabColorOnSurface(cat.color, false, 4.5);
        final end = Color.lerp(start, Colors.black, 0.25)!;
        expect(
          ratio(Colors.white, start),
          greaterThanOrEqualTo(4.5),
          reason: cat.key,
        );
        expect(
          ratio(Colors.white, end),
          greaterThanOrEqualTo(4.5),
          reason: cat.key,
        );
      }
    });

    test('نص الجسم والخافت والتنبيه AA فاتحًا وداكنًا', () {
      expect(
        ratio(ThalabTheme.mutedSlate, ThalabTheme.creamBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        ratio(ThalabTheme.mutedSlate, ThalabTheme.cardSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        ratio(ThalabTheme.darkTextMuted, ThalabTheme.darkCardSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        ratio(Colors.white, ThalabTheme.darkSlate),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('أهداف لمس', () {
    testWidgets('مكونات الثيم كلها ≥48 فعليًا بالقياس', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  OutlinedButton(onPressed: () {}, child: const Text('o')),
                  ElevatedButton(onPressed: () {}, child: const Text('e')),
                  TextButton(onPressed: () {}, child: const Text('t')),
                  IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
                  ChoiceChip(
                    label: const Text('c'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: const Text('f'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  Switch(value: true, onChanged: (_) {}),
                  Checkbox(value: true, onChanged: (_) {}),
                ],
              ),
            ),
          ),
        ),
      );
      for (final type in [
        OutlinedButton,
        ElevatedButton,
        TextButton,
        IconButton,
        ChoiceChip,
        FilterChip,
        Switch,
        Checkbox,
      ]) {
        final size = tester.getSize(find.byType(type));
        expect(size.height, greaterThanOrEqualTo(48), reason: '$type');
        expect(size.width, greaterThanOrEqualTo(44), reason: '$type');
      }
      await unmountScreen(tester);
    });

    test('لا compact على عنصر تفاعلي ولا minimumSize تحت 48 في lib', () {
      // compact على IconButton/ActionChip/TextButton يقيس 40×40 فعليًا
      // رغم minimumSize الثيم — كان 20 موضعًا. الرقائق العرضية مستثناة.
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains('visualDensity: VisualDensity.compact')) {
            final ctx = lines.sublist(math.max(0, i - 14), i).join('\n');
            final widgets = RegExp(
              r'\b(IconButton|ActionChip|TextButton|ChoiceChip|FilterChip|Chip)\s*\(',
            ).allMatches(ctx).map((m) => m.group(1)).toList();
            if (widgets.isNotEmpty &&
                [
                  'IconButton',
                  'ActionChip',
                  'TextButton',
                ].contains(widgets.last)) {
              offenders.add('${f.path}:${i + 1} ${widgets.last}');
            }
          }
          final m = RegExp(r'minimumSize: const Size\(0, (\d+)\)')
              .firstMatch(lines[i]);
          if (m != null && int.parse(m.group(1)!) < 48) {
            offenders.add('${f.path}:${i + 1} minimumSize ${m.group(1)}');
          }
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });
  });

  group('حالات وشاشة صغيرة', () {
    testWidgets('حالة فارغة 320×480 بخط 2× بلا فيض وقابلة للتمرير', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.buildLightTheme(ThalabAccentPreset.foxOrange),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const Scaffold(
            body: FoxEmptyState(
              mood: FoxMood.sleepy,
              title: 'عنوان طويل جدًا لحالة فارغة',
              subtitle: 'وصف طويل يشرح الحالة الفارغة ويحتاج مساحة كبيرة عند تكبير الخط على شاشة صغيرة جدًا',
              action: ElevatedButton(onPressed: null, child: Text('إجراء')),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });

    testWidgets('تحميل معلن دلاليًا بنصه كمنطقة حية', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ThalabLoading(label: 'جارٍ التحميل')),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final node = tester.getSemantics(find.byType(ThalabLoading));
      expect(node.label, contains('جارٍ التحميل'));
      expect(node.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });

    testWidgets('حالة خطأ بزر إعادة محاولة ≥48', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FoxErrorState(subtitle: 'تعذر', onRetry: _noop),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.getSize(find.byType(ElevatedButton)).height,
        greaterThanOrEqualTo(48),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('حركة واتجاه', () {
    testWidgets('انتقال الصفحات فوري عند تقليل الحركة', (tester) async {
      late Widget built;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                built = const ThalabPageTransitionsBuilder().buildTransitions(
                  _FakeRoute(),
                  context,
                  const AlwaysStoppedAnimation(0.5),
                  const AlwaysStoppedAnimation(0),
                  const Text('صفحة'),
                );
                return built;
              },
            ),
          ),
        ),
      );
      expect(built, isA<Text>());
      expect(find.text('صفحة'), findsOneWidget);
    });

    testWidgets('fadeScaleRoute فوري عند تقليل الحركة', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () =>
                  Navigator.of(context)
                      .push(fadeScaleRoute((_) => const Text('هدف'))),
              child: const Text('افتح'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('افتح'));
      await tester.pump();
      await tester.pump();
      expect(find.text('هدف'), findsOneWidget);
      expect(find.byType(ScaleTransition), findsNothing);
    });

    test('لا حشوة فيزيائية left/right متبقية في lib', () {
      final offenders = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final src = f.readAsStringSync();
        for (final m in RegExp(
          r'EdgeInsets\.only\([^)]*\b(left|right):',
        ).allMatches(src)) {
          offenders.add('${f.path} ${m.group(0)}');
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });
  });

  group('تغطية متطلبات ↔ صفحات', () {
    test('سجل المزيد: معرّفات فريدة وعنوان/وصف حقيقيان عربيًا وإنجليزيًا', () {
      final ids = MoreRegistry.all.map((t) => t.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'معرّفات مكررة');
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      for (final tool in MoreRegistry.all) {
        // غياب حالة switch يعيد المعرّف عنوانًا ووصفًا فارغًا.
        expect(tool.titleFor(ar), isNot(tool.id), reason: tool.id);
        expect(tool.titleFor(en), isNot(tool.id), reason: tool.id);
        expect(tool.subtitleFor(ar), isNotEmpty, reason: tool.id);
        expect(tool.subtitleFor(en), isNotEmpty, reason: tool.id);
      }
    });
  });
}

void _noop() {}

class _FakeRoute extends PageRoute<void> {
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => const SizedBox();
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);
}
