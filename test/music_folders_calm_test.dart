// مجلدات الصوتيات بهدوء رفيق: صفوف فاتحة بلمسة لون لكل مجلد،
// اسم كامل بلا قصّ، عدد ومدة واضحان — فاتح/داكن، أكبر خط، عربي/إنجليزي.
// يُختبر الصف مباشرة؛ الشاشة كاملة فيها بطاقة علوية (خارج المجلدات)
// ترمي في debug عند تحميل المكتبة (Spacer بارتفاع غير محدود).
// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/music/audio_folder_row.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

const _longArabic =
    'قرآن كريم — تلاوات كاملة بترتيب المصحف الشريف من الفاتحة إلى الناس';

// نفس مجلدات لقطة أحمد تقريبًا: أعداد ومدد حقيقية الشكل.
const _specs = <(String, int, int)>[
  ('تسجيلات القرآن', 84, 7 * 3600 + 37 * 60),
  (_longArabic, 37, 12 * 3600 + 13 * 60),
  ('أصوات الثعلب', 21, 3600 + 60),
  ('Thalab Recordings', 5, 45), // أقل من دقيقة: 00:45 لا «0 د»
  ('Standard Recordings', 3, 55 * 60),
  ('خطب ومحاضرات دينية', 2, 57 * 60),
];

Future<void> _renderRows(
  WidgetTester tester, {
  required Locale locale,
  required bool dark,
  required List<String> tapped,
  required List<String> played,
}) async {
  seedPreferences();
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  final base = dark ? ThalabTheme.darkTheme : ThalabTheme.lightTheme;
  final hues = audioFolderHues([for (final s in _specs) s.$1]);
  await tester.pumpWidget(
    MaterialApp(
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: 'ReadexPro'),
      ),
      locale: locale,
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // أكبر خط في التطبيق (1.3).
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            for (var i = 0; i < _specs.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AudioFolderRow(
                  name: _specs[i].$1,
                  trackCount: _specs[i].$2,
                  totalSeconds: _specs[i].$3,
                  hue: hues[i],
                  onTap: () => tapped.add(_specs[i].$1),
                  onPlay: () => played.add(_specs[i].$1),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// زخارف صفوف المجلدات (تدرّج + حدّ + زاوية 20) بترتيب ظهورها.
List<BoxDecoration> _folderDecorations(WidgetTester tester) {
  final result = <BoxDecoration>[];
  for (final w in tester.widgetList<Container>(find.byType(Container))) {
    final d = w.decoration;
    if (d is BoxDecoration &&
        d.gradient != null &&
        d.border != null &&
        d.borderRadius == BorderRadius.circular(20)) {
      result.add(d);
    }
  }
  return result;
}

void _expectAdjacentDistinct(List<BoxDecoration> decorations) {
  expect(decorations.length, greaterThanOrEqualTo(3));
  final borders = [
    for (final d in decorations) (d.border! as Border).top.color,
  ];
  for (var i = 1; i < borders.length; i++) {
    expect(
      borders[i],
      isNot(borders[i - 1]),
      reason: 'جاران بنفس اللون عند $i',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  test('ألوان المجلدات: ثابتة من الاسم والجاران لا يتشابهان أبدًا', () {
    final names = [for (final s in _specs) s.$1];
    expect(audioFolderHues(names), audioFolderHues(names));
    final hues = audioFolderHues(names);
    for (var i = 1; i < hues.length; i++) {
      expect(hues[i], isNot(hues[i - 1]));
    }
    // حتى أسماء تتكتل بمجموع الحروف تتوزع على أكثر من لونين.
    final many = audioFolderHues([
      for (var i = 0; i < 24; i++) 'مجلد صوتيات رقم $i',
    ]);
    expect(many.toSet().length, greaterThan(2));
    for (var i = 1; i < many.length; i++) {
      expect(many[i], isNot(many[i - 1]));
    }
  });

  test('تبويب المجلدات يستعمل الصف الهادئ لا شبكة البطاقات', () {
    final lists = File('lib/features/music/music_studio_lists.dart')
        .readAsStringSync();
    final folders = lists.substring(
      lists.indexOf('Widget _buildFolders'),
      lists.indexOf('Future<void> _confirmDeletePlaylist'),
    );
    expect(folders, contains('AudioFolderRow'));
    expect(folders, contains('audioFolderHues(names)'));
    expect(folders, isNot(contains('GridView')));
    expect(folders, isNot(contains('audioCoverColors')));
  });

  testWidgets('عربي فاتح أكبر خط: اسم كامل وعدد ومدة بلا قصّ أو فيض', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tapped = <String>[];
    final played = <String>[];
    await _renderRows(
      tester,
      locale: const Locale('ar', 'EG'),
      dark: false,
      tapped: tapped,
      played: played,
    );

    expect(find.text('تسجيلات القرآن'), findsOneWidget);
    expect(find.text('84 مقطعاً'), findsOneWidget);
    expect(find.text('7 س 37 د'), findsOneWidget);
    // الاسم الطويل كاملًا كما هو، بلا maxLines/ellipsis.
    final longName = find.text(_longArabic);
    expect(longName, findsOneWidget);
    final nameWidget = tester.widget<Text>(longName);
    expect(nameWidget.maxLines, isNull);
    expect(nameWidget.overflow, isNull);
    expect(find.text('37 مقطعاً'), findsOneWidget);
    expect(find.text('12 س 13 د'), findsOneWidget);
    expect(find.text('أصوات الثعلب'), findsOneWidget);
    expect(find.text('21 مقطعاً'), findsOneWidget);
    expect(find.text('1 س 1 د'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // أسطح فاتحة هادئة لا بطاقات داكنة، وجاران بلونين مختلفين.
    final decorations = _folderDecorations(tester);
    _expectAdjacentDistinct(decorations);
    for (final d in decorations) {
      final gradient = d.gradient! as LinearGradient;
      for (final color in gradient.colors) {
        expect(color.computeLuminance(), greaterThan(0.65));
      }
    }

    await tester.scrollUntilVisible(
      find.text('Thalab Recordings'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    // الإنجليزي كامل، وأقل من دقيقة ساعةً لا «0 د».
    expect(find.text('Thalab Recordings'), findsOneWidget);
    expect(find.text('5 مقاطع'), findsOneWidget);
    expect(find.text('00:45'), findsOneWidget);
    expect(find.text('0 د'), findsNothing);
    expect(find.text('Standard Recordings'), findsOneWidget);
    expect(find.text('3 مقاطع'), findsOneWidget);
    expect(find.text('55 د'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('خطب ومحاضرات دينية'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('خطب ومحاضرات دينية'), findsOneWidget);
    expect(find.text('مقطعان'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // ضغط الصف يفتحه، وزر التشغيل مسمّى باسم مجلده ويشغّله وحده.
    await tester.scrollUntilVisible(
      find.text('Standard Recordings'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Standard Recordings'));
    await tester.pump();
    expect(tapped, ['Standard Recordings']);
    expect(played, isEmpty);
    expect(find.bySemanticsLabel('تشغيل: Thalab Recordings'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('تشغيل: Thalab Recordings'));
    await tester.pump();
    expect(played, ['Thalab Recordings']);
    expect(tapped, ['Standard Recordings']);
    expect(tester.takeException(), isNull);

    semantics.dispose();
    await unmountScreen(tester);
  });

  testWidgets('English dark largest font: full names, clear count/duration', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tapped = <String>[];
    final played = <String>[];
    await _renderRows(
      tester,
      locale: const Locale('en'),
      dark: true,
      tapped: tapped,
      played: played,
    );

    expect(find.text('84 tracks'), findsOneWidget);
    expect(find.text('7h 37m'), findsOneWidget);
    expect(find.text(_longArabic), findsOneWidget);
    expect(find.text('37 tracks'), findsOneWidget);
    expect(find.text('12h 13m'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // أسطح ليلية هادئة لا بطاقات بنية صارخة، وجاران مختلفان.
    final decorations = _folderDecorations(tester);
    _expectAdjacentDistinct(decorations);
    for (final d in decorations) {
      final gradient = d.gradient! as LinearGradient;
      for (final color in gradient.colors) {
        expect(color.computeLuminance(), lessThan(0.12));
      }
    }

    await tester.scrollUntilVisible(
      find.text('Thalab Recordings'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Thalab Recordings'), findsOneWidget);
    expect(find.text('5 tracks'), findsOneWidget);
    expect(find.text('00:45'), findsOneWidget);
    expect(find.text('Standard Recordings'), findsOneWidget);
    expect(find.text('3 tracks'), findsOneWidget);
    expect(find.text('55m'), findsOneWidget);
    expect(find.bySemanticsLabel('Play: Standard Recordings'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Play: Standard Recordings'));
    await tester.pump();
    expect(played, ['Standard Recordings']);
    expect(tapped, isEmpty);
    expect(tester.takeException(), isNull);

    semantics.dispose();
    await unmountScreen(tester);
  });
}
