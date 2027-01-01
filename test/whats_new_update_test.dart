// «الجديد في النسخة» وشريط التحديث: عرض مرة واحدة لكل ترقية،
// نصوص صادقة للإصدار الجاري فقط، وحالات فحص صريحة لا تتظاهر بغيرها.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/app_info.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/release_notes.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/update_checker.dart';
import 'package:thalab_app/features/more/system/update_banner.dart';
import 'package:thalab_app/features/more/system/whats_new.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

Widget _app(Widget home, {Locale locale = LocaleController.arabic}) =>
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
      home: Scaffold(body: home),
    );

void main() {
  setUpAll(loadFonts);
  group('مقارنة الإصدارات', () {
    test('ترتيب أساسي ومتعدد الخانات', () {
      expect(compareVersions('1.1.0', '1.1.1'), lessThan(0));
      expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
      expect(compareVersions('2.0', '2.0.0'), 0);
    });

    test('بادئة v ورقم البناء لا يغيّران الترتيب', () {
      expect(compareVersions('v1.1.1', '1.1.1'), 0);
      expect(compareVersions('1.1.1+9300', '1.1.1'), 0);
      expect(compareVersions('v1.2.0+1', '1.1.9+9999'), greaterThan(0));
    });

    test('ما قبل الإصدار أقدم من إصداره', () {
      expect(compareVersions('1.2.0-beta', '1.2.0'), lessThan(0));
      expect(compareVersions('1.2.0', '1.2.0-beta'), greaterThan(0));
    });

    test('مدخلات غريبة لا تكسر المقارنة', () {
      expect(compareVersions('', '0.0.0'), 0);
      expect(compareVersions(' 1.1.1 ', '1.1.1'), 0);
    });
  });

  group('قرار عرض «الجديد»', () {
    const notes = ['سطر'];
    WhatsNewDecision decide(String? last, {List<String>? n = notes}) =>
        whatsNewDecision(lastSeen: last, current: '1.1.1', notes: n);

    test('أول تشغيل: لا عرض', () {
      expect(decide(null), WhatsNewDecision.firstRun);
      expect(decide(''), WhatsNewDecision.firstRun);
    });

    test('نفس الإصدار: شوهد قبل كده', () {
      expect(decide('1.1.1'), WhatsNewDecision.alreadySeen);
      expect(decide('v1.1.1'), WhatsNewDecision.alreadySeen);
    });

    test('ترقية مع نصوص: اعرض', () {
      expect(decide('1.1.0'), WhatsNewDecision.show);
    });

    test('ترقية بلا نصوص: صمت صادق لا ادعاء', () {
      expect(decide('1.1.0', n: null), WhatsNewDecision.noNotes);
      expect(decide('1.1.0', n: const []), WhatsNewDecision.noNotes);
    });

    test('رجوع لإصدار أقدم: لا «جديد» يُدّعى', () {
      expect(decide('9.9.9'), WhatsNewDecision.downgrade);
    });
  });

  group('نصوص الإصدارات', () {
    test('الإصدار الجاري له نصوص عربية وإنجليزية', () {
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(releaseNotesFor(AppInfo.version, ar), isNotEmpty);
      expect(releaseNotesFor(AppInfo.version, en), isNotEmpty);
      expect(
        releaseNotesFor(AppInfo.version, en)!.first,
        isNot(releaseNotesFor(AppInfo.version, ar)!.first),
      );
    });

    test('إصدار غير مسجل: null لا نصوص مخترعة', () {
      expect(
        releaseNotesFor('99.0.0', lookupAppLocalizations(const Locale('ar'))),
        isNull,
      );
      expect(
        releaseNotesFor('', lookupAppLocalizations(const Locale('ar'))),
        isNull,
      );
    });

    test('لا نصوص لإصدارات مستقبلية لم تُبنَ بعد', () {
      // 27.1.2 منشور بالفعل رغم أن رقم هذا الإصدار أقل.
      const alreadyPublishedHigherVersions = {'27.1.2'};
      for (final v in kWhatIsNew(
        lookupAppLocalizations(const Locale('ar')),
      ).keys) {
        if (compareVersions(v, AppInfo.version) > 0) {
          expect(
            alreadyPublishedHigherVersions,
            contains(v),
            reason: 'نصوص $v سابقة لأوانها: الإصدار الجاري ${AppInfo.version}',
          );
        }
      }
    });
  });

  group('حالات فحص التحديث', () {
    UpdateCheckResult resolve({
      bool enabled = true,
      String? latest = '1.1.1',
      bool failed = false,
      String? dismissed,
    }) => resolveUpdateState(
      enabled: enabled,
      latest: latest,
      fetchFailed: failed,
      current: '1.1.1',
      dismissedVersion: dismissed,
    );

    test('الإيقاف يلغي كل شيء', () {
      final r = resolve(enabled: false, latest: '99.0.0');
      expect(r.state, UpdateCheckState.disabled);
      expect(r.showBanner, isFalse);
    });

    test('الفشل خطأ صريح لا «أحدث نسخة»', () {
      expect(resolve(failed: true).state, UpdateCheckState.error);
      expect(resolve(latest: null).state, UpdateCheckState.error);
      expect(resolve(latest: '').state, UpdateCheckState.error);
    });

    test('نفس النسخة أو أقدم: محدّث', () {
      expect(resolve(latest: '1.1.1').state, UpdateCheckState.upToDate);
      expect(resolve(latest: '1.1.0').state, UpdateCheckState.upToDate);
    });

    test('أحدث: متاح ويظهر، والإخفاء لنسخته فقط', () {
      final r = resolve(latest: '1.2.0');
      expect(r.state, UpdateCheckState.available);
      expect(r.showBanner, isTrue);
      final hidden = resolve(latest: '1.2.0', dismissed: '1.2.0');
      expect(hidden.state, UpdateCheckState.available);
      expect(hidden.showBanner, isFalse);
      expect(resolve(latest: '1.3.0', dismissed: '1.2.0').showBanner, isTrue);
    });

    test('check التلقائي مع الإيقاف: disabled بلا شبكة', () async {
      SharedPreferences.setMockInitialValues({
        'update_check_enabled_v1': false,
        'update_latest_v1': '99.0.0',
        'update_last_check_v1': '${DateTime.now().millisecondsSinceEpoch}',
      });
      final r = await UpdateChecker.check();
      expect(r.state, UpdateCheckState.disabled);
      expect(await UpdateChecker.newerVersion(), isNull);
    });

    test('فشل محفوظ في الكاش يظهر error لا upToDate', () async {
      SharedPreferences.setMockInitialValues({
        'update_latest_v1': '',
        'update_last_check_v1': '${DateTime.now().millisecondsSinceEpoch}',
      });
      expect((await UpdateChecker.check()).state, UpdateCheckState.error);
    });

    test('كاش بنسخة أحدث مخفية: available بلا شريط', () async {
      SharedPreferences.setMockInitialValues({
        'update_latest_v1': '99.0.0',
        'update_dismissed_v1': '99.0.0',
        'update_last_check_v1': '${DateTime.now().millisecondsSinceEpoch}',
      });
      final r = await UpdateChecker.check();
      expect(r.state, UpdateCheckState.available);
      expect(r.showBanner, isFalse);
    });
  });

  group('شريط التحديث', () {
    testWidgets('حالة المتاح بالعربية مع نسخ وإخفاء', (t) async {
      var dismissed = false;
      await t.pumpWidget(
        _app(UpdateBanner(version: '1.2.0', onDismiss: () => dismissed = true)),
      );
      // إشعار خطوط النظام بعد loadFonts يصل بزمن حقيقي؛ نفرّغه
      // والشجرة حية حتى لا يبقى transient callback بعد الإغلاق.
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
      expect(find.text('نسخة 1.2.0 متاحة'), findsOneWidget);
      expect(find.byTooltip('انسخ رابط التحميل'), findsOneWidget);
      await t.tap(find.byTooltip('إخفاء'));
      expect(dismissed, isTrue);
      await t.pump(const Duration(milliseconds: 500));
    });

    testWidgets('حالات الفحص/المحدّث/الخطأ/الإيقاف بالإنجليزية', (t) async {
      Future<void> pumpState(UpdateCheckState s, String text) async {
        await t.pumpWidget(
          _app(
            UpdateBanner.status(state: s, onRetry: () {}, onDismiss: () {}),
            locale: LocaleController.english,
          ),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(find.textContaining(text), findsOneWidget, reason: '$s');
      }

      await pumpState(UpdateCheckState.checking, 'Checking for updates');
      await pumpState(
        UpdateCheckState.upToDate,
        "You're on the latest version",
      );
      await pumpState(UpdateCheckState.error, "Couldn't check");
      expect(find.text('Try again'), findsOneWidget);
      await pumpState(UpdateCheckState.disabled, 'Automatic update checks');
    });

    testWidgets('تقليل الحركة: لا مؤشر دوّار أثناء الفحص', (t) async {
      await t.pumpWidget(
        _app(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: const UpdateBanner.status(state: UpdateCheckState.checking),
          ),
        ),
      );
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('بندور على تحديث…'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 500));
    });
  });

  group('حوار «الجديد» مرة واحدة', () {
    Future<BuildContext> pumpHost(
      WidgetTester t, {
      Locale locale = LocaleController.arabic,
    }) async {
      late BuildContext ctx;
      await t.pumpWidget(
        _app(
          Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox.expand();
            },
          ),
          locale: locale,
        ),
      );
      await t.pump();
      return ctx;
    }

    testWidgets('أول تشغيل: لا حوار، ويُسجَّل الإصدار', (t) async {
      SharedPreferences.setMockInitialValues({});
      final ctx = await pumpHost(t);
      await maybeShowWhatsNew(ctx);
      await t.pump();
      expect(find.byType(AlertDialog), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('last_seen_version'), AppInfo.version);
    });

    testWidgets('ترقية: يظهر مرة واحدة فقط ثم لا يتكرر', (t) async {
      SharedPreferences.setMockInitialValues({'last_seen_version': '1.1.0'});
      final ctx = await pumpHost(t);
      final shown = maybeShowWhatsNew(ctx);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('الجديد في ${AppInfo.version}'), findsOneWidget);
      await t.tap(find.text('تمام'));
      await t.pumpAndSettle();
      await shown;
      // مرة تانية: صمت.
      await maybeShowWhatsNew(ctx);
      await t.pump();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('رجوع لإصدار أقدم: لا حوار', (t) async {
      SharedPreferences.setMockInitialValues({'last_seen_version': '99.0.0'});
      final ctx = await pumpHost(t);
      await maybeShowWhatsNew(ctx);
      await t.pump();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('بالإنجليزية: عنوان ونصوص إنجليزية', (t) async {
      SharedPreferences.setMockInitialValues({'last_seen_version': '1.1.0'});
      final ctx = await pumpHost(t, locale: LocaleController.english);
      final shown = maybeShowWhatsNew(ctx);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text("What's new in ${AppInfo.version}"), findsOneWidget);
      // نصوص الإصدار الحالي 27.1.0 تصف ركن التلاوات فقط؛
      // الإذاعة حُذفت نهائيًا فلا تظهر في الجديد.
      expect(
        find.textContaining('A new corner for Quran recitations'),
        findsOneWidget,
      );
      expect(find.textContaining('religious radio station'), findsNothing);
      await t.tap(find.text('Got it'));
      await t.pumpAndSettle();
      await shown;
    });
  });
}
