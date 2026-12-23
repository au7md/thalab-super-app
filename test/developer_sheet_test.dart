// شاشة «عن المطور»: قائمة سماح مغلقة للروابط (ما تفتحش ولا تنسخ أي
// سر أو رابط حر)، ونصوص عربي/إنجليزي، وتسميات قارئ شاشة للتواصل والنسخ.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/app_info.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/developer_link_policy.dart';
import 'package:thalab_app/features/more/developer_sheet.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

const MethodChannel _urlChannel = MethodChannel(
  'com.au7md.thalab_app/audio_studio',
);

void main() {
  group('سياسة روابط المطور', () {
    test('الروابط الأربعة المعلنة بس هي المسموحة', () {
      for (final contact in DeveloperContact.values) {
        expect(isAllowedDeveloperUrl(contact.url), isTrue, reason: contact.url);
        expect(allowedDeveloperUri(contact.url).toString(), contact.url);
        expect(Uri.parse(contact.url).scheme, 'https');
        expect(Uri.parse(contact.url).query, isEmpty);
        expect(Uri.parse(contact.url).fragment, isEmpty);
        expect(Uri.parse(contact.url).userInfo, isEmpty);
      }
      expect(DeveloperContact.values, hasLength(4));
    });

    test('أي رابط شايل سر أو معامل أو مخطط خطر بيترفض', () {
      const rejected = <String>[
        '',
        'https://wa.me/201124539443?text=secret',
        'https://wa.me/201124539443#token',
        'https://www.facebook.com/au7md?access_token=secret',
        'https://t.me/au7md?start=secret',
        'https://wa.me/201000000000',
        'https://wa.me.evil.example/201124539443',
        'https://wa.me@evil.example/201124539443',
        'http://t.me/au7md',
        'https://t.me/au7md/',
        ' https://t.me/au7md',
        'intent://scan/#Intent;scheme=zxing;end',
        'file:///data/data/com.au7md.thalab_app/vault',
        'content://com.au7md.thalab_app/vault',
        'tel:+201124539443',
        'sms:+201124539443',
        'javascript:alert(1)',
        'data:text/plain,secret',
      ];
      for (final raw in rejected) {
        expect(isAllowedDeveloperUrl(raw), isFalse, reason: raw);
        expect(allowedDeveloperUri(raw), isNull, reason: raw);
      }
    });

    test('المنسوخ من الشاشة معرّف عام بس', () {
      expect(developerHandle, '@au7md');
    });
  });

  group('شاشة عن المطور', () {
    final openedUrls = <String>[];
    final clipboardTexts = <String>[];
    var openSucceeds = true;

    setUpAll(loadFonts);
    setUp(() {
      seedPreferences();
      openedUrls.clear();
      clipboardTexts.clear();
      openSucceeds = true;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_urlChannel, (call) async {
        if (call.method == 'openExternalUrl') {
          openedUrls.add((call.arguments as Map)['url'] as String);
          return openSucceeds;
        }
        return null;
      });
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardTexts.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
    });
    tearDown(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(_urlChannel, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    Future<void> pumpSheet(
      WidgetTester t, {
      Locale locale = LocaleController.arabic,
      bool reduceMotion = false,
    }) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: locale,
          supportedLocales: LocaleController.supported,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: reduceMotion
              ? (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                )
              : null,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showDeveloperSheet(context),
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

    testWidgets('بالعربية: تعريف عام بس، بلا أي بيانات مستخدم', (t) async {
      final semantics = t.ensureSemantics();
      await pumpSheet(t);
      expect(find.text('أحمد محمد أحمد'), findsOneWidget);
      expect(find.text('التواصل المباشر مع المطور:'), findsOneWidget);
      expect(find.text('واتساب'), findsOneWidget);
      expect(find.text('التراخيص والإسناد'), findsNothing);
      expect(find.textContaining('آمين • دعوة صادقة'), findsNothing);
      expect(find.textContaining('بالعربية والإنجليزية'), findsOneWidget);
      expect(find.text('إصدار التطبيق ${AppInfo.display}'), findsOneWidget);
      expect(find.bySemanticsLabel('نسخ معرّف المطور @au7md'), findsOneWidget);
      expect(
        find.bySemanticsLabel('تليجرام — يفتح تطبيقًا خارجيًا'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      semantics.dispose();
      await unmountScreen(t);
    });

    testWidgets('بالإنجليزية: النصوص مترجمة والدعاء يبقى عربيًا', (t) async {
      await pumpSheet(t, locale: LocaleController.english);
      expect(find.text('Ahmed Mohamed Ahmed'), findsOneWidget);
      expect(find.text('Contact the developer directly:'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Licenses & attribution'), findsNothing);
      expect(find.textContaining('Ameen • A sincere prayer'), findsNothing);
      expect(find.textContaining('in Arabic and English'), findsOneWidget);
      expect(find.textContaining('اللهم اغفر لي'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });

    testWidgets('الضغط على وسيلة تواصل يفتح رابطها المعلن حرفيًا', (t) async {
      await pumpSheet(t);
      await t.tap(find.text('تليجرام'));
      await t.pumpAndSettle();
      expect(openedUrls, ['https://t.me/au7md']);
      expect(clipboardTexts, isEmpty);
      await unmountScreen(t);
    });

    testWidgets('تعذّر الفتح ينسخ الرابط العام المعلن بس', (t) async {
      openSucceeds = false;
      await pumpSheet(t);
      await t.tap(find.text('واتساب'));
      await t.pumpAndSettle();
      expect(openedUrls, [DeveloperContact.whatsapp.url]);
      expect(clipboardTexts, [DeveloperContact.whatsapp.url]);
      expect(find.text('تعذر فتح الرابط، تم نسخه للحافظة'), findsOneWidget);
      await unmountScreen(t);
    });

    testWidgets('نسخ المعرّف ينسخ المعرّف العام بس', (t) async {
      await pumpSheet(t);
      await t.tap(find.textContaining('@au7md'));
      await t.pumpAndSettle();
      expect(clipboardTexts, ['@au7md']);
      expect(find.text('تم نسخ المعرّف'), findsOneWidget);
      await unmountScreen(t);
    });

    testWidgets('تقليل الحركة: الشاشة تظهر بلا انتظار انزلاق', (t) async {
      await pumpSheet(t, reduceMotion: true);
      expect(find.text('أحمد محمد أحمد'), findsOneWidget);
      expect(t.takeException(), isNull);
      await unmountScreen(t);
    });
  });
}
