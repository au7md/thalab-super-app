// بطاقة الآية: قوالب/خلفيات/محاذاة/حفظ صورة/توطين/نسخة احتياطية.
// نص البطاقة هنا نص تجريبي غير قرآني عمدًا — نص الآيات الحقيقي يأتي
// فقط من مصدر التطبيق (حزمة quran) ولا يُكتب في الكود أو الاختبارات.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/verse_card.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

const _verse = 'نص تجريبي لمعاينة البطاقة وتخطيطها';

Widget _app(Widget home, {Locale locale = const Locale('ar', 'EG')}) {
  return MaterialApp(
    theme: ThalabTheme.lightTheme,
    locale: locale,
    supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: home),
  );
}

VerseCardArt _art({
  int layout = 0,
  int align = 0,
  int background = 0,
  bool showSource = true,
  int theme = 0,
}) =>
    VerseCardArt(
      verse: _verse,
      surah: 'تجريبية',
      verseDigits: '٥',
      theme: verseCardThemes[theme],
      fontSize: 24,
      showSurah: true,
      showApp: true,
      showSource: showSource,
      layout: layout,
      align: align,
      background: background,
    );

double _luminance(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('القوالب والتباين', () {
    test('ثمانية ثيمات على الأقل ونصها وتمييزها مقروءان على طرفي التدرّج', () {
      expect(verseCardThemes.length, greaterThanOrEqualTo(8));
      for (final t in verseCardThemes) {
        for (final bg in t.colors) {
          expect(_contrast(t.text, bg), greaterThanOrEqualTo(4.5),
              reason: 'نص ${t.name}');
          expect(_contrast(t.accent, bg), greaterThanOrEqualTo(4.5),
              reason: 'تمييز ${t.name} (سطر المرجع الصغير)');
        }
      }
    });
  });

  group('التفضيلات والنسخة الاحتياطية', () {
    test('افتراضيات وقصّ قيم خارج المدى من نسخة قديمة/معدّلة', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'verse_card_theme': 99,
        'verse_card_font': 99.0,
        'verse_card_layout': 7,
        'verse_card_align': -1,
        'verse_card_background': 42,
      });
      final p = await SharedPreferences.getInstance();
      final prefs = VerseCardPrefs.fromPrefs(p);
      expect(prefs.theme, verseCardThemes.length - 1);
      expect(prefs.font, 32);
      expect(prefs.layout, 2);
      expect(prefs.align, 0);
      expect(prefs.background, 3);
      expect(prefs.showSource, isTrue);
    });

    test('قرار النسخة: كل مفاتيح البطاقة تتصدّر وتُسترجع', () async {
      final prefs = VerseCardPrefs(
        theme: 7,
        font: 28,
        layout: 2,
        ratio: 1,
        align: 2,
        background: 3,
        showRef: false,
        showApp: false,
        showSource: false,
      );
      final store = await SharedPreferences.getInstance();
      await prefs.save(store);
      for (final k in VerseCardPrefs.keys) {
        expect(isBackupSecretKey(k), isFalse, reason: k);
      }
      final snap = backupSnapshotPrefs(store);
      for (final k in VerseCardPrefs.keys) {
        expect(snap.containsKey(k), isTrue, reason: k);
      }
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final fresh = await SharedPreferences.getInstance();
      await restoreBackupPrefs(fresh, snap);
      final restored = VerseCardPrefs.fromPrefs(fresh);
      expect(restored.theme, 7);
      expect(restored.font, 28);
      expect(restored.layout, 2);
      expect(restored.align, 2);
      expect(restored.background, 3);
      expect(restored.showSource, isFalse);
    });
  });

  group('رسم البطاقة', () {
    testWidgets('المحاذاة تسري على نص الآية (وسط/يمين/ضبط)', (t) async {
      for (final (align, expected) in [
        (0, TextAlign.center),
        (1, TextAlign.right),
        (2, TextAlign.justify),
      ]) {
        await t
            .pumpWidget(_app(SingleChildScrollView(child: _art(align: align))));
        final text = t.widget<Text>(find.textContaining(_verse));
        expect(text.textAlign, expected);
        expect(text.textDirection, TextDirection.rtl);
      }
      // مهلة حقيقية تستوعب ردّ خطوط النظام غير المتزامن عند أول رسم.
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)));
      await t.pump(const Duration(milliseconds: 300));
    });

    testWidgets('الخلفيات المنقوشة ترسم والقوس والسادة بلا نقش', (t) async {
      for (final bg in [2, 3]) {
        await t.pumpWidget(
            _app(SingleChildScrollView(child: _art(background: bg))));
        expect(find.byType(CustomPaint), findsWidgets, reason: 'bg=$bg');
      }
      await t
          .pumpWidget(_app(SingleChildScrollView(child: _art(background: 1))));
      expect(find.textContaining('quran 1.3.3'), findsOneWidget);
    });

    testWidgets('سطر المصدر الصادق يظهر ويختفي بمفتاحه', (t) async {
      final sourceLine =
          lookupAppLocalizations(const Locale('ar')).verseCardSourceLine;
      await t.pumpWidget(_app(SingleChildScrollView(child: _art())));
      expect(find.text(sourceLine), findsOneWidget);
      expect(sourceLine, contains('غير موثّق'));
      await t.pumpWidget(
          _app(SingleChildScrollView(child: _art(showSource: false))));
      expect(find.text(sourceLine), findsNothing);
    });

    testWidgets('تخطيط القوس يرسم بلا فيض عند خط كبير', (t) async {
      await t.pumpWidget(_app(SingleChildScrollView(
        child: VerseCardArt(
          verse: _verse * 6,
          surah: 'تجريبية',
          verseDigits: '٥',
          theme: verseCardThemes[7],
          fontSize: 32,
          showSurah: true,
          showApp: true,
          layout: 2,
          ratio: 2,
          align: 2,
          background: 3,
        ),
      )));
      expect(t.takeException(), isNull);
    });
  });

  group('التقاط الصورة', () {
    test('الزوايا الشفافة تُسطّح على لون الخلفية لا الأسود', () {
      final png = img.Image(width: 8, height: 8, numChannels: 4);
      img.fill(png, color: img.ColorRgba8(0, 0, 0, 0));
      final jpg = flattenVerseCardJpeg(
        Uint8List.fromList(img.encodePng(png)),
        0xFFFFEBD2,
      );
      expect(jpg[0], 0xFF);
      expect(jpg[1], 0xD8); // JPEG
      final decoded = img.decodeJpg(jpg)!;
      final px = decoded.getPixel(0, 0);
      expect(px.r, greaterThan(240));
      expect(px.g, greaterThan(215));
      expect(px.b, greaterThan(180));
    });

    testWidgets('captureVerseCard يرجع JPEG بعرض ~1000px', (t) async {
      final key = GlobalKey();
      await t.pumpWidget(_app(SingleChildScrollView(
        child: RepaintBoundary(key: key, child: _art()),
      )));
      await t.pump();
      final bytes = await t.runAsync(
        () =>
            captureVerseCard(key, background: verseCardThemes[0].colors.first),
      );
      expect(bytes, isNotNull);
      final decoded = img.decodeJpg(bytes!)!;
      expect(decoded.width, 1000);
      expect(decoded.height, greaterThan(200));
    });
  });

  group('الورقة', () {
    Future<void> pumpSheet(WidgetTester t,
        {Locale locale = const Locale('ar', 'EG')}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(
        const VerseShareSheet(
          surahNum: 1,
          surahName: 'تجريبية',
          verseNum: 5,
          verseText: _verse,
        ),
        locale: locale,
      ));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    VerseCardArt preview(WidgetTester t) =>
        t.widget<VerseCardArt>(find.byType(VerseCardArt));

    testWidgets('عربي: معاينة حية تتحدث مع القالب والمحاذاة والخلفية',
        (t) async {
      await pumpSheet(t);
      expect(find.text('الألوان'), findsOneWidget);
      expect(find.text('حفظ كصورة'), findsOneWidget);
      expect(find.text('مشاركة كصورة'), findsOneWidget);
      expect(preview(t).layout, 0);

      await t.tap(find.text('قوس'));
      await t.pump();
      expect(preview(t).layout, 2);

      await t.scrollUntilVisible(find.text('ضبط'), 120,
          scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('ضبط'));
      await t.pump();
      expect(preview(t).align, 2);

      await t.scrollUntilVisible(find.text('أقواس'), 120,
          scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('أقواس'));
      await t.pump();
      expect(preview(t).background, 3);

      final store = await SharedPreferences.getInstance();
      expect(store.getInt('verse_card_layout'), 2);
      expect(store.getInt('verse_card_align'), 2);
      expect(store.getInt('verse_card_background'), 3);
    });

    testWidgets('حجم الخط بأزرار وصول وإعادة افتراضي', (t) async {
      await pumpSheet(t);
      await t.scrollUntilVisible(find.byTooltip('تكبير الخط'), 120,
          scrollable: find.byType(Scrollable).first);
      await t.tap(find.byTooltip('تكبير الخط'));
      await t.pump();
      expect(preview(t).fontSize, 25);
      await t.tap(find.byTooltip('إعادة حجم الخط الافتراضي'));
      await t.pump();
      expect(preview(t).fontSize, 24);
    });

    testWidgets('إنجليزي: واجهة الورقة مترجمة والمرجع بأرقام غربية', (t) async {
      await pumpSheet(t, locale: const Locale('en'));
      expect(find.text('Colors'), findsOneWidget);
      expect(find.text('Save as image'), findsOneWidget);
      expect(find.textContaining('Surah'), findsWidgets);
      expect(preview(t).verseDigits, '5');
      expect(preview(t).sourceLabel, contains('undocumented'));
    });

    testWidgets('دلالات وصول: الثيم والقطاعات أزرار مختارة', (t) async {
      final handle = t.ensureSemantics();
      await pumpSheet(t);
      expect(
        t.getSemantics(find.bySemanticsLabel('ورقي')),
        matchesSemantics(
          isButton: true,
          isSelected: true,
          label: 'ورقي',
          hasTapAction: true,
          hasFocusAction: true,
          hasSelectedState: true,
          isFocusable: true,
        ),
      );
      expect(
        t.getSemantics(find.bySemanticsLabel('هادئ')),
        matchesSemantics(
          isButton: true,
          isSelected: true,
          label: 'هادئ',
          hasTapAction: true,
          hasFocusAction: true,
          hasSelectedState: true,
          isFocusable: true,
        ),
      );
      handle.dispose();
    });
  });
}
