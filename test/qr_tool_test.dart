// أداة منشئ رمز QR: بناة الحمولات، السجل/المفضلة، استثناء النسخة
// الاحتياطية، التسجيل في المزيد/البحث، وتصدير PNG.

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/arabic_text.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/more/utilities/qr_payload.dart';
import 'package:thalab_app/features/more/utilities/qr_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

QrHistoryEntry _entry(
  String payload, {
  QrKind kind = QrKind.text,
  bool favorite = false,
  int at = 0,
}) =>
    QrHistoryEntry(
      id: 'id-$payload-$at',
      kind: kind,
      title: qrDefaultTitle(kind, payload),
      payload: payload,
      favorite: favorite,
      createdAtMs: at,
    );

void main() {
  group('بناة الحمولات', () {
    test('النص يُقصّ من الأطراف ويبقى داخله حرفيًا', () {
      expect(
          buildTextPayload('  مرحبًا\nبالعالم  ').payload, 'مرحبًا\nبالعالم');
      expect(buildTextPayload('   ').error, QrPayloadError.empty);
      expect(
        buildTextPayload('x' * (qrMaxPayloadChars + 1)).error,
        QrPayloadError.tooLong,
      );
    });

    test('الرابط يُكمل https ويرفض المخططات الخطرة والناقصة', () {
      expect(
        buildUrlPayload('example.com/path').payload,
        'https://example.com/path',
      );
      expect(
        buildUrlPayload('http://sub.example.co.uk').payload,
        'http://sub.example.co.uk',
      );
      expect(
        buildUrlPayload('example.com:8080/a').payload,
        'https://example.com:8080/a',
      );
      expect(
        buildUrlPayload('javascript:alert(1)').error,
        QrPayloadError.invalidUrl,
      );
      expect(
        buildUrlPayload('data:text/html,hi').error,
        QrPayloadError.invalidUrl,
      );
      expect(buildUrlPayload('not a url').error, QrPayloadError.invalidUrl);
      expect(buildUrlPayload('localhost').error, QrPayloadError.invalidUrl);
      expect(buildUrlPayload('').error, QrPayloadError.empty);
    });

    test('الواي فاي: صيغة WIFI مع هروب الأحرف البنيوية', () {
      expect(
        buildWifiPayload(ssid: 'Home;Net', password: 'p:a,s"s\\x').payload,
        r'WIFI:T:WPA;S:Home\;Net;P:p\:a\,s\"s\\x;;',
      );
      expect(
        buildWifiPayload(
          ssid: 'Cafe',
          security: QrWifiSecurity.none,
          hidden: true,
        ).payload,
        'WIFI:T:nopass;S:Cafe;H:true;;',
      );
      expect(
        buildWifiPayload(
                ssid: 'Old', password: '12345', security: QrWifiSecurity.wep)
            .payload,
        'WIFI:T:WEP;S:Old;P:12345;;',
      );
      expect(buildWifiPayload(ssid: ' ').error, QrPayloadError.missingSsid);
      expect(
        buildWifiPayload(ssid: 'Home').error,
        QrPayloadError.missingWifiPassword,
      );
    });

    test('جهة الاتصال: vCard 3.0 بالحقول الموجودة فقط مع الهروب', () {
      final built = buildContactPayload(
        name: 'أحمد; علي',
        phone: '+20 100 000 0000',
        email: 'a@example.com',
        org: 'شركة, ما',
        url: 'example.com',
      );
      expect(
        built.payload,
        'BEGIN:VCARD\r\n'
        'VERSION:3.0\r\n'
        'FN:أحمد\\; علي\r\n'
        'ORG:شركة\\, ما\r\n'
        'TEL;TYPE=CELL:+20 100 000 0000\r\n'
        'EMAIL:a@example.com\r\n'
        'URL:https://example.com\r\n'
        'END:VCARD',
      );
      expect(
        buildContactPayload(name: 'سارة').payload,
        'BEGIN:VCARD\r\nVERSION:3.0\r\nFN:سارة\r\nEND:VCARD',
      );
      expect(
        buildContactPayload(name: '').error,
        QrPayloadError.missingContactName,
      );
      expect(
        buildContactPayload(name: 'سارة', email: 'not-an-email').error,
        QrPayloadError.invalidEmail,
      );
    });

    test('تحليل الحمولة رجوعًا للحقول (إعادة فتح عنصر سجل)', () {
      final wifi = buildWifiPayload(
        ssid: 'Home;Net',
        password: 'p:a',
        hidden: true,
      ).payload!;
      final parsedWifi = parseWifiPayload(wifi)!;
      expect(parsedWifi.ssid, 'Home;Net');
      expect(parsedWifi.password, 'p:a');
      expect(parsedWifi.security, QrWifiSecurity.wpa);
      expect(parsedWifi.hidden, isTrue);
      expect(parseWifiPayload('نص عادي'), isNull);

      final card = buildContactPayload(
        name: 'أحمد; علي',
        phone: '0100',
        org: 'شركة, ما',
      ).payload!;
      final parsedCard = parseContactPayload(card)!;
      expect(parsedCard.name, 'أحمد; علي');
      expect(parsedCard.phone, '0100');
      expect(parsedCard.org, 'شركة, ما');
      expect(parseContactPayload('نص عادي'), isNull);
    });

    test('العناوين الافتراضية من الحمولة نفسها', () {
      expect(qrDefaultTitle(QrKind.text, 'سطر أول\nثانٍ'), 'سطر أول');
      expect(
        qrDefaultTitle(QrKind.wifi, r'WIFI:T:WPA;S:Home\;Net;P:x;;'),
        'Home;Net',
      );
      expect(
        qrDefaultTitle(
          QrKind.contact,
          buildContactPayload(name: 'سارة').payload!,
        ),
        'سارة',
      );
    });
  });

  group('بناء الرمز وتصديره', () {
    test('مصفوفة وحدات صالحة، والطويل جدًا يرجع null بلا استثناء', () {
      final image = tryBuildQrImage('https://example.com', QrErrorLevel.medium);
      expect(image, isNotNull);
      expect(image!.moduleCount, greaterThanOrEqualTo(21));
      expect(image.isDark(0, 0), isTrue); // علامة الركن
      expect(tryBuildQrImage('', QrErrorLevel.medium), isNull);
      expect(
        tryBuildQrImage('x' * 4000, QrErrorLevel.high),
        isNull,
      );
      // تصحيح أعلى = سعة أقل لنفس النص.
      final payload = 'x' * 2000;
      expect(tryBuildQrImage(payload, QrErrorLevel.low), isNotNull);
      expect(tryBuildQrImage(payload, QrErrorLevel.high), isNull);
    });

    test('PNG مُصدّر بتوقيع PNG وحجم معقول', () async {
      final bytes = await renderQrPng(
        payload: 'WIFI:T:WPA;S:Home;P:secret;;',
        level: QrErrorLevel.medium,
        foreground: qrForegroundColors.first,
        rounded: true,
        sizePx: 512,
      );
      expect(bytes, isNotNull);
      expect(bytes!.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(bytes.length, greaterThan(1000));
    });
  });

  group('السجل والمفضلة', () {
    test('لا تكرار لنفس الحمولة، والمفضلة تنجو من إعادة الحفظ', () {
      var history = upsertQrHistory(const [], _entry('أ', at: 1));
      history = upsertQrHistory(history, _entry('ب', favorite: true, at: 2));
      history = upsertQrHistory(history, _entry('أ', at: 3));
      expect(history.map((e) => e.payload), ['أ', 'ب']);
      history = upsertQrHistory(history, _entry('ب', at: 4));
      expect(history.first.payload, 'ب');
      expect(history.first.favorite, isTrue);
      expect(history.length, 2);
    });

    test('السقف يطرد الأقدم غير المفضّل أولًا ولا يطرد مفضلة', () {
      var history = <QrHistoryEntry>[];
      history = upsertQrHistory(history, _entry('fav', favorite: true), cap: 3);
      for (final p in ['1', '2', '3', '4']) {
        history = upsertQrHistory(history, _entry(p), cap: 3);
      }
      expect(history.length, 3);
      expect(history.any((e) => e.payload == 'fav'), isTrue);
      expect(history.any((e) => e.payload == '1'), isFalse);
    });

    test('التخزين والقراءة، والبيانات التالفة ترجع قائمة فارغة', () async {
      SharedPreferences.setMockInitialValues({});
      await QrHistoryStore.record(
        _entry('WIFI:T:WPA;S:Home;P:secret;;', kind: QrKind.wifi),
      );
      final loaded = await QrHistoryStore.load();
      expect(loaded.single.kind, QrKind.wifi);
      expect(loaded.single.title, 'Home');
      expect(QrHistoryStore.decode('not json'), isEmpty);
      expect(QrHistoryStore.decode('[{"payload":""}]'), isEmpty);
      await QrHistoryStore.clear();
      expect(await QrHistoryStore.load(), isEmpty);
    });

    test('سجل QR لا يدخل النسخة الاحتياطية (قد يحمل كلمات سر)', () {
      expect(isBackupSecretKey(qrHistoryPrefsKey), isTrue);
    });
  });

  test('مسجلة في المزيد وقابلة للبحث بالعربية والإنجليزية', () {
    final tool = MoreRegistry.byId('qr');
    expect(tool, isNotNull);
    expect(tool!.titleFor(lookupAppLocalizations(const Locale('ar'))),
        contains('QR'));
    expect(tool.category, MoreCategory.tools);
    expect(
      MoreRegistry.all.any((t) => t.matches('منشئ')),
      isTrue,
    );
    expect(tool.keywords.any((k) => arabicContains(k, 'واي فاي')), isTrue);
    expect(tool.matches('qr'), isTrue);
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
          home: const QrToolScreen(),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('عربي: كتابة نص تُظهر المعاينة وتفعّل المشاركة', (t) async {
      await pump(t);
      expect(find.text('منشئ رمز QR'), findsOneWidget);
      expect(find.text('اكتب المحتوى وسيظهر الرمز هنا فورًا'), findsOneWidget);
      await t.enterText(find.byType(TextField).first, 'مرحبًا بالعالم');
      await t.pump();
      expect(find.byType(CustomPaint), findsWidgets);
      final share = t.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'مشاركة الصورة'),
      );
      expect(share.onPressed, isNotNull);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('قالب الواي فاي يطلب كلمة السر ويحفظ في السجل', (t) async {
      await pump(t);
      await t.ensureVisible(find.text('واي فاي'));
      await t.pump();
      await t.tap(find.text('واي فاي'));
      await t.pump();
      await t.enterText(find.byType(TextField).first, 'شبكة البيت');
      await t.pump();
      expect(
        find.text('اكتب كلمة سر الشبكة أو اختر «بدون كلمة سر»'),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextField).at(1), 'secret123');
      await t.pump();
      expect(
        find.text('اكتب كلمة سر الشبكة أو اختر «بدون كلمة سر»'),
        findsNothing,
      );
      await t.ensureVisible(find.byTooltip('حفظ في السجل'));
      await t.pump();
      await t.tap(find.byTooltip('حفظ في السجل'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      final loaded = await QrHistoryStore.load();
      expect(loaded.single.payload, contains('WIFI:T:WPA'));
      expect(loaded.single.title, 'شبكة البيت');
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('إنجليزي: العنوان والقوالب مترجمة', (t) async {
      await pump(t, locale: const Locale('en'));
      expect(find.text('QR code maker'), findsOneWidget);
      expect(find.text('Wi-Fi'), findsOneWidget);
      expect(find.text('Contact'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
