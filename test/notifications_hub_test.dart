// ignore_for_file: deprecated_member_use
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/notifications_hub_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// ركن الأذان والإشعارات: خطة المناسبات الهجرية (ومنها الأيام البيض
/// اللي كانت الواجهة تَعِد بها بلا جدولة)، وصدق اختيار «تنبيه النظام
/// الافتراضي»، وبطاقة حالة الأذونات في مركز الإشعارات.
void main() {
  DateTime gregorianOf(int hYear, int hMonth, int hDay, {int hour = 9}) {
    final g = HijriCalendar().hijriToGregorian(hYear, hMonth, hDay);
    return DateTime(g.year, g.month, g.day, hour);
  }

  group('خطة تذكيرات المناسبات الهجرية', () {
    test('الأيام البيض تُجدوَل شهريًا قبلها بيوم، لا صباح 13', () {
      // أول صفر: الأيام البيض لصفر وربيع الأول والثاني داخل نافذة 60 يومًا
      // (الثالث على الحافة، فبنثبّت أول اثنين على الأقل).
      final now = gregorianOf(1448, 2, 1);
      final plan = hijriReminderPlan(now, 0);
      final white = plan
          .where((r) => r.label.contains('الأيام البيض'))
          .toList();
      expect(white.length, greaterThanOrEqualTo(2));
      for (final r in white) {
        expect(r.startsTomorrow, isTrue);
        expect(r.notifyAt.hour, 8);
        // يوم التذكير هو 12 من الشهر الهجري، والمناسبة تبدأ 13.
        final notifyH = HijriCalendar.fromDate(r.notifyAt);
        expect(notifyH.hDay, 12);
      }
      expect(white.first.notifyAt, gregorianOf(1448, 2, 12, hour: 8));
    });

    test('لا أيام بيض في ذي الحجة (13 منه من أيام التشريق)', () {
      final now = gregorianOf(1448, 11, 1);
      final plan = hijriReminderPlan(now, 0);
      final white = plan.where((r) => r.label.contains('الأيام البيض'));
      expect(white, isNotEmpty); // ذو القعدة ومحرم السنة الجاية
      for (final r in white) {
        final startH = HijriCalendar.fromDate(
          r.notifyAt.add(const Duration(days: 1)),
        );
        expect(startH.hMonth, isNot(12));
        expect(startH.hDay, 13);
      }
    });

    test('تاسوعاء قبلها بيوم وعاشوراء في يومها، والماضي لا يُجدوَل', () {
      final now = gregorianOf(1448, 1, 1, hour: 7);
      final plan = hijriReminderPlan(now, 0);
      final tasua = plan.singleWhere((r) => r.label.contains('تاسوعاء'));
      expect(tasua.startsTomorrow, isTrue);
      expect(tasua.notifyAt, gregorianOf(1448, 1, 8, hour: 8));
      final ashura = plan.singleWhere(
        (r) => r.label.contains('عاشوراء المبارك'),
      );
      expect(ashura.startsTomorrow, isFalse);
      expect(ashura.notifyAt, gregorianOf(1448, 1, 10, hour: 8));
      for (final r in plan) {
        expect(r.notifyAt.isAfter(now), isTrue);
        expect(r.notifyAt.difference(now).inDays, lessThanOrEqualTo(60));
      }
      final sorted = [...plan]
        ..sort((a, b) => a.notifyAt.compareTo(b.notifyAt));
      expect(plan, sorted);
    });

    test('فرق الهلال يزيح يوم التذكير بنفس المقدار', () {
      final now = gregorianOf(1448, 2, 5);
      final base = hijriReminderPlan(
        now,
        0,
      ).firstWhere((r) => r.label.contains('الأيام البيض'));
      final shifted = hijriReminderPlan(
        now,
        1,
      ).firstWhere((r) => r.label.contains('الأيام البيض'));
      expect(
        base.notifyAt.difference(shifted.notifyAt),
        const Duration(days: 1),
      );
    });
  });

  group('اختيار صوت الأذان كما يصل للنظام الأصلي', () {
    test('الافتراضي يبقى افتراضيًا بنغمة النظام', () {
      expect(
        nativeMuezzinArg('default', AdhanSounds.defaultId),
        kNativeDefaultSound,
      );
    });

    test('المستورد المتاح يمر كما هو، وغير المتاح يصل بالافتراضي', () {
      expect(nativeMuezzinArg('user_1_1', 'user_1_1'), 'user_1_1');
      expect(
        nativeMuezzinArg('user_1_1', AdhanSounds.defaultId),
        kNativeDefaultSound,
      );
      // اختيار قديم مزال حُسم للافتراضي قبل الإرسال.
      expect(
        nativeMuezzinArg('old_removed_id', AdhanSounds.defaultId),
        kNativeDefaultSound,
      );
    });
  });

  group('مركز الإشعارات يعرض حالة النظام بصدق', () {
    const adhanChannel = MethodChannel('com.au7md.thalab_app/adhan');
    const pluginChannel = MethodChannel(
      'dexterous.com/flutter/local_notifications',
    );
    // جهاز التشخيص ونداءات القناة الأصلية: صف التشغيل التلقائي
    // (ADH-08) يظهر لأوبو/ريلمي فقط وزرّه يفتح شاشة ColorOS.
    var device = 'test';
    var autoStartOpens = true;
    final nativeCalls = <String>[];

    setUp(() {
      device = 'test';
      autoStartOpens = true;
      nativeCalls.clear();
      SharedPreferences.setMockInitialValues(<String, Object>{});
      AdhanSounds.testDirOverride = Directory.systemTemp.createTempSync(
        'thalab_adhan_test',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(adhanChannel, (call) async {
        if (call.method == 'diagnostics') {
          return <String, dynamic>{
            'notificationsEnabled': false,
            'canExact': false,
            'batteryIgnored': false,
            'dnd': true,
            'ringer': 'silent',
            'scheduledCount': 150,
            'nextAlarmMs': DateTime.now()
                .add(const Duration(hours: 3))
                .millisecondsSinceEpoch,
            'device': device,
            'sdk': 35,
          };
        }
        nativeCalls.add(call.method);
        if (call.method == 'openAutoStart') return autoStartOpens;
        return true;
      });
      messenger.setMockMethodCallHandler(pluginChannel, (call) async {
        switch (call.method) {
          case 'pendingNotificationRequests':
            return <dynamic>[];
          case 'areNotificationsEnabled':
          case 'canScheduleExactNotifications':
            return false;
          default:
            return null;
        }
      });
    });

    tearDown(() {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(adhanChannel, null);
      messenger.setMockMethodCallHandler(pluginChannel, null);
      AdhanSounds.testDirOverride?.deleteSync(recursive: true);
      AdhanSounds.testDirOverride = null;
    });

    Future<void> pumpHub(WidgetTester tester, Locale locale) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: locale,
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const NotificationsHubScreen(),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    // فك الشاشة وتصفية المؤقتات/إعادة التخطيط المعلّقة، على نمط
    // unmountScreen في test/support/screen_harness.dart.
    Future<void> unmount(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
    }

    Future<void> openStatus(WidgetTester tester, String moreTab) async {
      await tester.tap(find.text(moreTab));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.scrollUntilVisible(find.textContaining('150'), 300);
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets(
      'أذونات مقفولة تظهر بأسبابها وأزرار إصلاحها والموقع الافتراضي',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpHub(tester, const Locale('ar', 'EG'));

        // الحالة في تبويب «المزيد» (كان «الهدوء»).
        expect(find.text('الصلوات'), findsOneWidget);
        expect(find.text('الأذكار'), findsOneWidget);
        expect(find.text('قوة التنبيه'), findsNothing);
        await tester.tap(find.text('المزيد'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.scrollUntilVisible(
          find.text('حالة الأذان والأذونات'),
          300,
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('إذن الإشعارات'), findsOneWidget);
        expect(
          find.textContaining('مقفول — الأذان والتذكيرات مش هيوصلوا'),
          findsOneWidget,
        );
        expect(find.text('تفعيل'), findsOneWidget);
        // دقة التذكيرات منفصلة عن دقة الأذان نفسه (منبّه نظام).
        expect(find.textContaining('الأذان نفسه دقيق دائمًا'), findsOneWidget);
        // GEN-24: لا زر منح exact — USE_EXACT_ALARM ممنوح تلقائيًا
        // من أندرويد 13، والصف إخباري فقط بلا مسار إصلاح ميت.
        expect(find.text('السماح بالمنبهات الدقيقة'), findsNothing);
        expect(find.text('الاستثناء من توفير البطارية'), findsOneWidget);
        expect(find.textContaining('عدم الإزعاج مفعّل'), findsOneWidget);
        expect(find.textContaining('أذانات مجدولة: 150'), findsOneWidget);
        // لا موقع محفوظ: القاهرة الافتراضية معلنة لا صامتة.
        expect(find.textContaining('القاهرة (افتراضي'), findsOneWidget);
        // مفاتيح لها تسميات قارئ شاشة.
        // التصميم المعتمد: بلا مفتاح يفعّل الكل.
        expect(find.bySemanticsLabel('تفعيل كل التنبيهات'), findsNothing);
        await tester.scrollUntilVisible(
          find.text('الأذان يحترم وضع الصامت'),
          -300,
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.bySemanticsLabel('الأذان يحترم وضع الصامت'),
          findsOneWidget,
        );

        semantics.dispose();
        await unmount(tester);
      },
    );

    testWidgets('ADH-08: صف تشغيل تلقائي لأوبو يفتح شاشة ColorOS', (
      tester,
    ) async {
      device = 'OPPO CPH2375';
      await pumpHub(tester, const Locale('ar', 'EG'));
      await openStatus(tester, 'المزيد');
      expect(find.text('التشغيل التلقائي (ColorOS)'), findsOneWidget);
      expect(find.textContaining('أوبو وريلمي'), findsOneWidget);
      await tester.ensureVisible(find.text('فتح إعدادات التشغيل التلقائي'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('فتح إعدادات التشغيل التلقائي'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(nativeCalls, contains('openAutoStart'));
      expect(nativeCalls, isNot(contains('openAppSettings')));
      await unmount(tester);
    });

    testWidgets('ADH-08: صف تشغيل تلقائي لريلمي بالإنجليزية', (tester) async {
      device = 'realme RMX3830';
      await pumpHub(tester, const Locale('en'));
      await openStatus(tester, 'More');
      expect(find.text('Auto-start (ColorOS)'), findsOneWidget);
      expect(find.text('Open auto-start settings'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('ADH-08: لا صف تشغيل تلقائي لغير أوبو/ريلمي', (tester) async {
      device = 'samsung SM-S918B';
      await pumpHub(tester, const Locale('ar', 'EG'));
      await openStatus(tester, 'المزيد');
      expect(find.text('التشغيل التلقائي (ColorOS)'), findsNothing);
      expect(find.text('فتح إعدادات التشغيل التلقائي'), findsNothing);
      await unmount(tester);
    });

    testWidgets('ADH-08: فشل فتح ColorOS يوجّه لإعدادات التطبيق', (
      tester,
    ) async {
      device = 'OPPO CPH2375';
      autoStartOpens = false;
      await pumpHub(tester, const Locale('ar', 'EG'));
      await openStatus(tester, 'المزيد');
      await tester.ensureVisible(find.text('فتح إعدادات التشغيل التلقائي'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('فتح إعدادات التشغيل التلقائي'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        nativeCalls,
        containsAllInOrder(['openAutoStart', 'openAppSettings']),
      );
      expect(find.textContaining('السماح بالنشاط في الخلفية'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('صوت مستورد يظهر مع استيراد ومعاينة وحذف', (tester) async {
      final semantics = tester.ensureSemantics();
      // صوت مستورد موجود فعلًا: ملف في مجلد الأذان + بياناته.
      final dir = AdhanSounds.testDirOverride!;
      File('${dir.path}/user_1_1.mp3').writeAsBytesSync(List.filled(6000, 3));
      SharedPreferences.setMockInitialValues(<String, Object>{
        UserAdhanSounds.prefsKey: jsonEncode([
          {
            'id': 'user_1_1',
            'name': 'أذان مسجدنا',
            'ext': 'mp3',
            'bytes': 6000,
            'addedMs': 1,
          },
        ]),
        'prayer_muezzin_dhuhr': 'user_1_1',
      });
      UserAdhanSounds.resetCacheForTest();
      // قراءة ملف الصوت IO حقيقي: تُحمَّل داخل runAsync قبل البناء،
      // والشاشة تعرض الذاكرة فورًا ثم تتحقق من القرص.
      await tester.runAsync(() => UserAdhanSounds.load(force: true));
      await pumpHub(tester, const Locale('ar', 'EG'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('المزيد'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.scrollUntilVisible(find.text('صوتي الخاص'), 300);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('استيراد صوت أذان من جهازي'), findsOneWidget);
      expect(find.textContaining('لا تدخل النسخة الاحتياطية'), findsOneWidget);
      expect(
        find.textContaining('مساحة أصوات الأذان على الجهاز'),
        findsOneWidget,
      );
      // معاينة وحذف موسومان (tooltip = تسمية قارئ الشاشة)،
      // وبلا تلميح إعادة تسمية في سطر الصوت: الضغط على اسم
      // الصوت نفسه يفتح إعادة التسمية. قلم التخصيص مكانه
      // بطاقات الصلوات بجوار مفتاح كل صلاة (يُثبَت تحت).
      expect(find.byTooltip('معاينة أذان مسجدنا'), findsOneWidget);
      expect(find.byTooltip('إعادة تسمية أذان مسجدنا'), findsNothing);
      expect(find.byTooltip('حذف أذان مسجدنا من الجهاز'), findsOneWidget);
      await tester.tap(find.text('أذان مسجدنا'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlertDialog), findsOneWidget);
      final renameField = tester.widget<TextField>(find.byType(TextField));
      expect(renameField.controller!.text, 'أذان مسجدنا');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('أذان مسجدنا'), findsOneWidget);

      // وفي بطاقة الصلاة يظهر اختيار الظهر باسم الصوت لا معرّفه.
      // بطاقات الصلوات أعلى قسم الأصوات في التصميم المعتمد،
      // فالتمرير راجع لأعلى (delta سالبة) حتى بطاقة الظهر نفسها.
      // التبويبات أعلى الشاشة وقد تمررت خارج العرض: نرجع لأعلى أولًا.
      for (var i = 0; i < 4 && find.text('الصلوات').evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, 1200));
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.tap(find.text('الصلوات'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.scrollUntilVisible(find.text('الظهر'), 200);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('أذان مسجدنا'), findsWidgets);
      // قلم تخصيص الظهر بجوار مفتاحها في بطاقتها المستقلة.
      expect(find.byTooltip('تخصيص أذان الظهر'), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsWidgets);

      semantics.dispose();
      UserAdhanSounds.resetCacheForTest();
      await unmount(tester);
    });

    testWidgets('بطاقة مستقلة لكل صلاة بقلم وشرائح ملخص بلا تجاوز', (
      tester,
    ) async {
      // عرض هاتف ضيق كما في فيديو أحمد: كل صلاة بطاقتها
      // المستقلة الهادئة، قلمها بجوار مفتاحها وشرائحها تعرض
      // المؤذن وتنبيهَي قبل/بعد، بلا تجاوز ولا قصّ.
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const NotificationsHubScreen(),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.scrollUntilVisible(find.text('الظهر'), 200);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      // بطاقة الظهر المستقلة (InkWell الضغط) أطول من سطر
      // الملخص القديم (84): صف الاسم/الوقت/القلم/المفتاح
      // وتحته شرائح الملخص، وكلها داخل البطاقة نفسها.
      final card = find.ancestor(
        of: find.text('الظهر'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(card.first).height, greaterThan(84));
      // القلم موجود وموسوم بتخصيص الظهر، وبجواره مفتاحها:
      // نفس الصف تقريبًا ومسافة أفقية قصيرة بين مركزيهما.
      final pencil = find.byTooltip('تخصيص أذان الظهر');
      expect(pencil, findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsWidgets);
      final toggle = find.descendant(
        of: card.first,
        matching: find.byType(Switch),
      );
      expect(toggle, findsOneWidget);
      final pencilCenter = tester.getCenter(pencil);
      final toggleCenter = tester.getCenter(toggle);
      expect((pencilCenter.dy - toggleCenter.dy).abs(), lessThan(24));
      expect((pencilCenter.dx - toggleCenter.dx).abs(), lessThan(90));
      // شرائح ملخص الظهر بقرار 2026-12-30: ناصر القطامي،
      // تنبيه قبل 15 دقيقة، وبلا تنبيه بعد افتراضيًا داخل
      // بطاقة الظهر نفسها (بعد 15 للفجر وحده).
      expect(
        find.descendant(of: card.first, matching: find.text('ناصر القطامي')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card.first, matching: find.text('قبل 15 دقائق')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card.first, matching: find.text('بعد 15 دقيقة')),
        findsNothing,
      );
      expect(find.text('مشاري راشد العفاسي'), findsNothing);
      await unmount(tester);
    });

    testWidgets('افتراضيات إسلام صبحي/قطامي بقلم وشرائح ورمضان بالمزيد', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpHub(tester, const Locale('ar', 'EG'));

      // بلا أي اختيار محفوظ بقرار 2026-12-30: الفجر إسلام
      // صبحي — فجر، وباقي الصلوات كلها ناصر القطامي، ولا
      // عفاسي ولا عبد الباسط ولا «تنبيه النظام الافتراضي».
      expect(find.textContaining('إسلام صبحي'), findsWidgets);
      expect(find.textContaining('مشاري راشد العفاسي'), findsNothing);
      expect(find.textContaining('ناصر القطامي'), findsWidgets);
      expect(find.textContaining('عبد الباسط'), findsNothing);
      expect(find.textContaining('تنبيه النظام الافتراضي'), findsNothing);
      // شرائح ملخص غير الفجر فيها تنبيه قبل 15 دقيقة
      // افتراضيًا وبلا بعد؛ «بعد 15 دقيقة» شريحة الفجر وحده.
      expect(find.text('قبل 15 دقائق'), findsWidgets);
      expect(find.text('بعد 15 دقيقة'), findsWidgets);
      // قلم edit_outlined بجوار مفتاح كل صلاة، موسوم
      // بتخصيصها، وبلا كلمة «تعديل» ولا تلميحها العام.
      expect(find.byIcon(Icons.edit_outlined), findsWidgets);
      expect(find.byTooltip('تخصيص أذان الظهر'), findsOneWidget);
      expect(find.byTooltip('تعديل'), findsNothing);
      expect(find.text('تعديل'), findsNothing);
      // ضغطة القلم نفسه تفتح تخصيص الظهر.
      await tester.ensureVisible(find.byTooltip('تخصيص أذان الظهر'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byTooltip('تخصيص أذان الظهر'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.textContaining('ناصر القطامي'), findsWidgets);
      // أذكار بعد الصلاة داخل تخصيص الظهر نفسه، افتراضيًا
      // بعد 30 دقيقة، لا في تبويب الأذكار.
      final sheetAdhkar = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('أذكار بعد الصلاة'),
      );
      await tester.scrollUntilVisible(
        sheetAdhkar,
        200,
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(sheetAdhkar, findsOneWidget);
      expect(find.text('وقت أذكار بعد الصلاة'), findsOneWidget);
      expect(find.text('بعد 30 دقيقة'), findsWidgets);
      expect(tester.takeException(), isNull);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BottomSheet), findsNothing);
      // وضغطة بطاقة الصلاة نفسها تفتح التخصيص أيضًا كما كان.
      await tester.ensureVisible(find.text('الظهر'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('الظهر'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BottomSheet), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BottomSheet), findsNothing);

      // الأذكار: الاستيقاظ أولها بوقته، وبعد الصلاة ليست هنا
      // (مكانها تخصيص كل صلاة)، وتذكير رمضان ليس في هذا
      // التبويب. التبويبات أعلى
      // القائمة الكسولة وقد لا تكون مبنية أصلًا بعد التمرير
      // لبطاقات الصلوات، فـensureVisible وحده يفشل؛ نرجع
      // لأعلى القائمة حتى يظهر التبويب ثم نضغطه.
      Future<void> backToTabs(String label) async {
        for (var i = 0; i < 8 && find.text(label).evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView).first, const Offset(0, 600));
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.ensureVisible(find.text(label).first);
      }

      await backToTabs('الأذكار');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('الأذكار').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('أذكار الاستيقاظ'), findsOneWidget);
      expect(find.text('ابدأ يومك بذكره'), findsOneWidget);
      expect(find.text('أذكار بعد الصلاة'), findsNothing);
      expect(find.textContaining('رمضان'), findsNothing);
      expect(tester.takeException(), isNull);

      // المزيد: تذكير رمضان هنا ضمن «تنبيهات أخرى»، وهي أعلى
      // من «ساعات الهدوء»، وخيارا
      // قناة الوسائط وقفل الصوت موجودان والتابع معطَّل بدونها.
      await backToTabs('المزيد');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('المزيد').first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('تنبيهات أخرى'), findsOneWidget);
      expect(find.textContaining('رمضان'), findsWidgets);
      expect(find.text('رفيقي اليومي'), findsNothing);
      await tester.scrollUntilVisible(find.text('ساعات الهدوء'), 300);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.getTopLeft(find.text('تنبيهات أخرى')).dy,
        lessThan(tester.getTopLeft(find.text('ساعات الهدوء')).dy),
      );
      await tester.scrollUntilVisible(
        find.text('قناة صوت الأذان: الوسائط'),
        300,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('قفل الصوت بمجرد الضغط على زرار الصوت'), findsOneWidget);
      final stopRow = find
          .ancestor(
            of: find.text('قفل الصوت بمجرد الضغط على زرار الصوت'),
            matching: find.byType(Row),
          )
          .first;
      final stopSwitch = tester.widget<Switch>(
        find.descendant(of: stopRow, matching: find.byType(Switch)),
      );
      expect(
        stopSwitch.onChanged,
        isNull,
        reason: 'قفل الصوت تابع لقناة الوسائط وهي مقفولة افتراضيًا',
      );
      expect(tester.takeException(), isNull);

      semantics.dispose();
      await unmount(tester);
    });

    test('هجرة أذكار بعد الصلاة العامة لمفاتيح كل صلاة', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'notif_after_prayer': false,
        'notif_after_prayer_mins': 10,
        // اختيار فرض محفوظ لا تكتب الهجرة فوقه.
        'prayer_notif_maghrib_adhkar': true,
        'prayer_notif_maghrib_adhkar_mins': 15,
      });
      final prefs = await SharedPreferences.getInstance();
      await RafiqNotificationsService.migrateAfterPrayerPrefs(prefs);
      for (final key in RafiqNotificationsService.afterPrayerPrayerKeys) {
        expect(prefs.containsKey('prayer_notif_${key}_adhkar'), isTrue);
        expect(prefs.containsKey('prayer_notif_${key}_adhkar_mins'), isTrue);
      }
      expect(
        RafiqNotificationsService.afterPrayerEnabledFor(prefs, 'dhuhr'),
        isFalse,
      );
      expect(RafiqNotificationsService.afterPrayerMinsFor(prefs, 'dhuhr'), 10);
      expect(
        RafiqNotificationsService.afterPrayerEnabledFor(prefs, 'maghrib'),
        isTrue,
      );
      expect(
        RafiqNotificationsService.afterPrayerMinsFor(prefs, 'maghrib'),
        15,
      );
      expect(prefs.containsKey('notif_after_prayer'), isFalse);
      expect(prefs.containsKey('notif_after_prayer_mins'), isFalse);
      // بلا اختيار محفوظ: مفعّلة بعد 30 دقيقة.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final fresh = await SharedPreferences.getInstance();
      await RafiqNotificationsService.migrateAfterPrayerPrefs(fresh);
      expect(
        RafiqNotificationsService.afterPrayerEnabledFor(fresh, 'fajr'),
        isTrue,
      );
      expect(RafiqNotificationsService.afterPrayerMinsFor(fresh, 'fajr'), 30);
      expect(fresh.containsKey('prayer_notif_fajr_adhkar'), isFalse);
    });

    test('وجهة الاستيقاظ ومفاتيح النسخة الاحتياطية', () {
      expect(
        RafiqNotificationsService.payloadForId(
          RafiqNotificationsService.wakingAdhkarNotificationId,
        ),
        'adhkar:istiqaz',
      );
      expect(RafiqNotificationsService.payloadForId(905), 'adhkar:salah');
      for (final key in [
        'prayer_notif_fajr_adhkar',
        'prayer_notif_isha_adhkar_mins',
        'notif_azkar_waking',
        'notif_waking_hour',
        'notif_waking_min',
        // العامان القديمتان يبقيان مقبولين من نسخة قديمة
        // لتهاجرهما الجدولة/المركز لمفاتيح كل صلاة.
        'notif_after_prayer',
        'notif_after_prayer_mins',
      ]) {
        expect(isBackupAllowedKey(key), isTrue, reason: key);
      }
    });

    testWidgets('الشاشة بالإنجليزية من ARB', (tester) async {
      await pumpHub(tester, const Locale('en'));
      expect(find.text('Notifications center'), findsWidgets);
      await tester.tap(find.text('More'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.scrollUntilVisible(
        find.text('Adhan status and permissions'),
        300,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Notification permission'), findsOneWidget);
      await unmount(tester);
    });
  });
}
