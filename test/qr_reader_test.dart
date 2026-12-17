// قارئ رمز QR: تصنيف المحتوى الملصوق، قواعد الأمان (لا فتح
// للمخططات المحظورة، كلمة سر الواي فاي لا تتسرب للعنوان/المشاركة)،
// سجل القراءة المستثنى من النسخة الاحتياطية، والتسجيل في المزيد.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/more/utilities/qr_payload.dart';
import 'package:thalab_app/features/more/utilities/qr_reader_payload.dart';
import 'package:thalab_app/features/more/utilities/qr_corner_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  group('تصنيف الروابط', () {
    test('https نظيف بلا تنبيهات وقابل للفتح بعد تأكيد', () {
      final r = classifyQrContent('https://example.com/path?q=1')!;
      expect(r.kind, QrReadKind.url);
      expect(r.host, 'example.com');
      expect(r.openUri, 'https://example.com/path?q=1');
      expect(r.warnings, isEmpty);
    });

    test('http وIP وpunycode وبيانات دخول ومختصر تُنبَّه', () {
      expect(
        classifyQrContent('http://example.com')!.warnings,
        contains(QrReadWarning.insecureHttp),
      );
      expect(
        classifyQrContent('https://192.168.1.1/admin')!.warnings,
        contains(QrReadWarning.ipHost),
      );
      expect(
        classifyQrContent('https://xn--exmple-cua.com')!.warnings,
        contains(QrReadWarning.punycodeHost),
      );
      expect(
        classifyQrContent('https://bank.example@evil.example.com')!.warnings,
        contains(QrReadWarning.urlCredentials),
      );
      expect(
        classifyQrContent('https://bit.ly/abc')!.warnings,
        contains(QrReadWarning.urlShortener),
      );
    });

    test('نطاق مجرد يصبح https مع تنبيه الإضافة', () {
      final r = classifyQrContent('example.com/page')!;
      expect(r.kind, QrReadKind.url);
      expect(r.openUri, 'https://example.com/page');
      expect(r.warnings, contains(QrReadWarning.assumedHttps));
    });

    test('رابط بلا نقطة في المضيف ليس رابطًا قابلًا للفتح', () {
      final r = classifyQrContent('https://localhost/admin')!;
      expect(r.kind, QrReadKind.text);
      expect(r.openUri, isNull);
    });
  });

  group('المخططات المحظورة', () {
    for (final raw in [
      'javascript:alert(1)',
      'data:text/html;base64,PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==',
      'file:///etc/passwd',
      'intent://scan/#Intent;scheme=zxing;end',
      'otpauth://totp/Example:user?secret=JBSWY3DPEHPK3PXP',
      'bitcoin:bc1qexampleaddress',
    ]) {
      test('$raw محظور بلا فتح وعنوانه لا يسرّب المحتوى', () {
        final r = classifyQrContent(raw)!;
        expect(r.kind, QrReadKind.blocked);
        expect(r.openUri, isNull);
        expect(r.safeTitle, isNot(contains('JBSWY3DPEHPK3PXP')));
        expect(r.safeTitle, endsWith(':…'));
      });
    }

    test('نص عادي فيه نقطتان ومسافات يبقى نصًا', () {
      final r = classifyQrContent('ملاحظة: الاجتماع الساعة 12:30')!;
      expect(r.kind, QrReadKind.text);
    });
  });

  group('الواي فاي', () {
    test('WPA مع هروب: الحقول تُفكّ والعنوان بلا كلمة سر', () {
      final r =
          classifyQrContent(r'WIFI:T:WPA;S:Home\;Net;P:p@ss\;word;H:true;;')!;
      expect(r.kind, QrReadKind.wifi);
      expect(r.ssid, 'Home;Net');
      expect(r.wifiPassword, 'p@ss;word');
      expect(r.wifiSecurity, QrWifiSecurity.wpa);
      expect(r.wifiHidden, isTrue);
      expect(r.openUri, isNull, reason: 'لا انضمام تلقائي للشبكة');
      expect(r.safeTitle, 'Home;Net');
      expect(r.safeTitle, isNot(contains('p@ss')));
    });

    test('المفتوحة وWEP تُنبَّهان', () {
      expect(
        classifyQrContent('WIFI:T:nopass;S:Cafe;;')!.warnings,
        contains(QrReadWarning.wifiOpen),
      );
      expect(
        classifyQrContent('WIFI:T:WEP;S:Old;P:12345;;')!.warnings,
        contains(QrReadWarning.wifiWep),
      );
    });

    test('WIFI بلا اسم شبكة يرجع نصًا', () {
      expect(classifyQrContent('WIFI:T:WPA;P:x;;')!.kind, QrReadKind.text);
    });
  });

  group('جهات الاتصال والبريد والهاتف والرسائل والموقع', () {
    test('vCard من منشئنا تُقرأ رجوعًا', () {
      final payload = buildContactPayload(
        name: 'أحمد',
        phone: '+201012345678',
        email: 'a@example.com',
        org: 'شركة',
      ).payload!;
      final r = classifyQrContent(payload)!;
      expect(r.kind, QrReadKind.contact);
      expect(r.name, 'أحمد');
      expect(r.phone, '+201012345678');
      expect(r.email, 'a@example.com');
      expect(r.org, 'شركة');
    });

    test('MECARD تُقرأ', () {
      final r = classifyQrContent(
        'MECARD:N:Sara;TEL:+201099988877;EMAIL:s@example.com;;',
      )!;
      expect(r.kind, QrReadKind.contact);
      expect(r.name, 'Sara');
      expect(r.phone, '+201099988877');
    });

    test('mailto وMATMSG وبريد مجرد', () {
      final a = classifyQrContent('mailto:a@example.com?subject=Hi')!;
      expect(a.kind, QrReadKind.email);
      expect(a.subject, 'Hi');
      expect(a.openUri, 'mailto:a@example.com?subject=Hi');
      final b =
          classifyQrContent('MATMSG:TO:b@example.com;SUB:Hello;BODY:Text;;')!;
      expect(b.kind, QrReadKind.email);
      expect(b.body, 'Text');
      expect(b.openUri, 'mailto:b@example.com?subject=Hello&body=Text');
      expect(classifyQrContent('c@example.com')!.kind, QrReadKind.email);
    });

    test('tel يُنظَّف ويفتح لوحة الاتصال فقط', () {
      final r = classifyQrContent('tel:+20 (101) 234-5678')!;
      expect(r.kind, QrReadKind.phone);
      expect(r.phone, '+201012345678');
      expect(r.openUri, 'tel:+201012345678');
      expect(classifyQrContent('tel:abc')!.kind, QrReadKind.text);
    });

    test('USSD محظور صراحة ولا يصل للوحة الاتصال', () {
      for (final raw in ['tel:*123#', 'tel:%2A100%23', 'smsto:*123#:hi']) {
        final r = classifyQrContent(raw)!;
        expect(r.kind, QrReadKind.blocked, reason: raw);
        expect(r.openUri, isNull, reason: raw);
      }
    });

    test('vCard: هاتف USSD وبريد/رابط فاسد يسقطون من الأزرار', () {
      final r = classifyQrContent(
        'BEGIN:VCARD\nVERSION:3.0\nFN:Test\nTEL:*123#\n'
        'EMAIL:not-an-email\nURL:javascript:alert(1)\nEND:VCARD',
      )!;
      expect(r.kind, QrReadKind.contact);
      expect(r.phone, isNull);
      expect(r.email, isNull);
      expect(r.url, isNull);
    });

    test('sms وsmsto مع نص الرسالة', () {
      final a = classifyQrContent('smsto:+201012345678:مرحبًا')!;
      expect(a.kind, QrReadKind.sms);
      expect(a.body, 'مرحبًا');
      expect(a.openUri, 'sms:+201012345678?body=%D9%85%D8%B1%D8%AD%D8%A8%D9%8B%D8%A7');
      final b = classifyQrContent('sms:+201012345678?body=Hello%20there')!;
      expect(b.body, 'Hello there');
    });

    test('geo داخل النطاق فقط', () {
      final r = classifyQrContent('geo:30.0444,31.2357?q=Cairo')!;
      expect(r.kind, QrReadKind.geo);
      expect(r.latitude, closeTo(30.0444, 0.0001));
      expect(r.geoLabel, 'Cairo');
      expect(classifyQrContent('geo:999,999')!.kind, QrReadKind.text);
    });

    test('فارغ يعيد null ونص حر يبقى نصًا', () {
      expect(classifyQrContent('   '), isNull);
      expect(classifyQrContent('مرحبًا بالعالم')!.kind, QrReadKind.text);
    });
  });

  group('سجل القراءة', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('إدخال بلا تكرار وسقف يطرد الأقدم', () {
      var entries = <QrReaderHistoryEntry>[];
      for (var i = 0; i < 55; i++) {
        entries = upsertQrReaderHistory(
          entries,
          QrReaderHistoryEntry.fromResult(
            classifyQrContent('نص $i')!,
            i,
          ),
        );
      }
      expect(entries.length, qrReaderHistoryCap);
      expect(entries.first.raw, 'نص 54');
      entries = upsertQrReaderHistory(
        entries,
        QrReaderHistoryEntry.fromResult(classifyQrContent('نص 54')!, 99),
      );
      expect(entries.where((e) => e.raw == 'نص 54').length, 1);
    });

    test('حفظ وتحميل، والعنوان المحفوظ بلا كلمة سر', () async {
      await QrReaderHistoryStore.record(
        QrReaderHistoryEntry.fromResult(
          classifyQrContent('WIFI:T:WPA;S:Home;P:secret123;;')!,
          1,
        ),
      );
      final loaded = await QrReaderHistoryStore.load();
      expect(loaded.single.kind, QrReadKind.wifi);
      expect(loaded.single.title, 'Home');
      expect(QrReaderHistoryStore.decode('not json'), isEmpty);
      await QrReaderHistoryStore.clear();
      expect(await QrReaderHistoryStore.load(), isEmpty);
    });

    test('سجل القراءة لا يدخل النسخة الاحتياطية', () {
      expect(isBackupSecretKey(qrReaderHistoryPrefsKey), isTrue);
    });
  });

  test('مسجل في المزيد كركن QR واحد', () {
    final tool = MoreRegistry.byId('qr');
    expect(tool, isNotNull);
    expect(tool!.titleFor(lookupAppLocalizations(const Locale('ar'))), contains('QR'));
    expect(MoreRegistry.byId('qr-reader'), isNull);
  });

  group('الشاشة', () {
    setUpAll(loadFonts);
    setUp(() {
      seedPreferences();
      SharedPreferences.setMockInitialValues({});
    });

    Future<void> pump(WidgetTester t, {Locale? locale}) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: locale ?? LocaleController.arabic,
          supportedLocales: LocaleController.supported,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const QrCornerScreen(initialTab: 1),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('عربي: واي فاي تُحلَّل وكلمة السر مخفية افتراضيًا', (t) async {
      await pump(t);
      expect(find.textContaining('QR'), findsWidgets);
      await t.enterText(
        find.descendant(of: find.byType(QrAnalyzeTab), matching: find.byType(TextField)).first,
        'WIFI:T:WPA;S:Home;P:secret123;;',
      );
      await t.tap(find.descendant(of: find.byType(QrAnalyzeTab), matching: find.text('تحليل المحتوى')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('شبكة واي فاي'), findsWidgets);
      expect(find.text('Home'), findsWidgets);
      expect(find.text('كلمة السر مخفية'), findsOneWidget);
      expect(find.text('secret123'), findsNothing);
      // دخلت السجل بعنوان آمن.
      final loaded = await QrReaderHistoryStore.load();
      expect(loaded.single.title, 'Home');
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('إنجليزي: محظور بلا زر فتح ولا يدخل السجل', (t) async {
      await pump(t, locale: const Locale('en'));
      expect(find.textContaining('QR'), findsWidgets);
      await t.enterText(find.descendant(of: find.byType(QrAnalyzeTab), matching: find.byType(TextField)).first, 'javascript:alert(1)');
      await t.tap(find.descendant(of: find.byType(QrAnalyzeTab), matching: find.text('Analyze content')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Blocked content'), findsWidgets);
      expect(find.text('Open…'), findsNothing);
      expect(find.text('Share'), findsNothing);
      expect(await QrReaderHistoryStore.load(), isEmpty);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('رابط: الفتح يطلب تأكيدًا يعرض العنوان كاملًا', (t) async {
      await pump(t);
      await t.enterText(
        find.descendant(of: find.byType(QrAnalyzeTab), matching: find.byType(TextField)).first,
        'https://example.com/very/long/path',
      );
      await t.tap(find.descendant(of: find.byType(QrAnalyzeTab), matching: find.text('تحليل المحتوى')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('النطاق: example.com'), findsOneWidget);
      await t.ensureVisible(find.text('فتح…'));
      await t.pump();
      await t.tap(find.text('فتح…'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('فتح هذا المحتوى؟'), findsOneWidget);
      // العنوان الكامل ظاهر في الحوار (والبطاقة) قبل أي فتح.
      expect(
        find.text('https://example.com/very/long/path'),
        findsWidgets,
      );
      await t.tap(find.text('إلغاء'));
      await t.pump();
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
