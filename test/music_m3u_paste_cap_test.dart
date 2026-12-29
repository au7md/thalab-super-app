import 'dart:io';

// AUD-17 (P3): لصق M3U كان بلا سقف (الملف وحده مسقوف 2MB)،
// والمعاينة تحلّل النص كله عند كل حرف، وفشل الاستيراد/اللصق قد
// يترك الحوار محبوسًا بأزرار معطّلة. الإصلاح: سقف للصق، تأجيل
// (debounce) للمعاينة، وfinally يعيد فتح الحوار دائمًا.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/m3u_playlist_sheet.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Future<void> _openImport(WidgetTester t) async {
  await t.pumpWidget(
    MaterialApp(
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showM3uImportDialog(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

Finder get _contentField => find.byType(TextField).last;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('المعاينة مؤجّلة: لا تحليل عند كل حرف، وتظهر بعد الهدوء', (
    t,
  ) async {
    await _openImport(t);
    await t.enterText(_contentField, '/a/one.mp3\n');
    await t.pump();
    // فور الكتابة: لا معاينة بعد (التحليل مؤجّل لا فوري).
    expect(find.textContaining('وجدنا'), findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    await t.enterText(_contentField, '/a/one.mp3\n/a/two.mp3\n');
    await t.pump(const Duration(milliseconds: 200));
    // الكتابة الثانية أعادت ضبط المؤقّت: ما زالت مؤجّلة.
    expect(find.textContaining('وجدنا'), findsNothing);
    await t.pump(const Duration(milliseconds: 200));
    await t.pump();
    expect(find.textContaining('وجدنا 2'), findsOneWidget);
  });

  testWidgets('حقل المحتوى مسقوف بسقف اللصق نفسه', (t) async {
    await _openImport(t);
    final field = t.widget<TextField>(_contentField);
    expect(field.maxLength, m3uMaxPasteChars);
    expect(m3uMaxPasteChars, m3uMaxImportBytes);
  });

  testWidgets('لصق الحافظة فوق السقف يُرفض صراحة ولا يُتبنّى', (t) async {
    final huge = 'a' * (m3uMaxPasteChars + 1);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.getData') return {'text': huge};
          return null;
        });
    await _openImport(t);
    await t.tap(find.text('لصق من الحافظة'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    final field = t.widget<TextField>(_contentField);
    expect(field.controller!.text, isEmpty);
    expect(find.textContaining('أكبر من الحد'), findsOneWidget);
    // الحوار غير محبوس: الإلغاء والاستيراد مفعّلان.
    final cancel = t.widget<TextButton>(
      find.widgetWithText(TextButton, 'إلغاء'),
    );
    expect(cancel.onPressed, isNotNull);
  });

  testWidgets('فشل قراءة الحافظة لا يحبس الحوار', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.getData') {
            throw PlatformException(code: 'denied');
          }
          return null;
        });
    await _openImport(t);
    await t.tap(find.text('لصق من الحافظة'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(t.takeException(), isNull);
    final cancel = t.widget<TextButton>(
      find.widgetWithText(TextButton, 'إلغاء'),
    );
    expect(cancel.onPressed, isNotNull);
    final paste = t.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'لصق من الحافظة'),
    );
    expect(paste.onPressed, isNotNull);
  });

  test(
    'عقد المصدر: finally في الاستيراد واللصق والاختيار، ولا تحليل في build',
    () {
      final src = File('lib/features/music/m3u_playlist_sheet.dart')
          .readAsStringSync();
      // المعاينة لا تُحسب في build عند كل إعادة رسم.
      expect(src.contains('int get _entryCount'), isFalse);
      expect(src.contains('final count = _entryCount'), isFalse);
      // ثلاث عمليات async في الحوار، ولكلٍّ finally يعيد _busy.
      expect('finally {'.allMatches(src).length, greaterThanOrEqualTo(3));
      final importBody = src.substring(src.indexOf('Future<void> _import()'));
      expect(importBody.contains('finally'), isTrue);
      expect(importBody.contains('_busy = false'), isTrue);
      // مؤقّت التأجيل يُلغى عند الإغلاق.
      expect(src.contains('_previewTimer?.cancel()'), isTrue);
    },
  );
}
