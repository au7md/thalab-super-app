// إصلاحات المزيد/الإعدادات: صدقة افتراضية ٨ صباحًا مع احترام
// الإطفاء الصريح، رقاقة مخصصة واحدة في التركيز، QR بلا تحليل،
// ثيم شامل الأسطح، فحص تحديث كل ١٠ أيام، اهتزاز حقيقي بالمفتاح.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/haptics.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/update_checker.dart';
import 'package:thalab_app/features/more/focus/pomodoro_screen.dart';
import 'package:thalab_app/features/rafiq/sadaqah_screen.dart';
import 'package:thalab_app/features/more/utilities/qr_corner_screen.dart';

import 'support/screen_harness.dart';

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 6600);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(appFor(screen));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('صدقة: التذكير مفعّل ٨ صباحًا لمن لم يغيّره', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester, const SadaqahScreen());
    final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches, hasLength(1));
    expect(switches.single.value, isTrue);
    expect(find.textContaining(RegExp('[8٨]')), findsWidgets);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('صدقة: الإطفاء الصريح يُحترم ولا يعود مفعّلًا', (tester) async {
    SharedPreferences.setMockInitialValues({
      'more_sadaqah_reminder_enabled': false,
      'more_sadaqah_reminder_hour': 21,
    });
    await _pump(tester, const SadaqahScreen());
    final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches.single.value, isFalse);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('التركيز: رقاقة مخصصة واحدة لكل صف مدد لا مكررة', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester, const PomodoroProScreen());
    // الرئيسية الهادئة: صفا العمل والاستراحة فقط، ولكلٍّ مخصصة
    // واحدة؛ قبل الإصلاح كانت تتكرر بعد كل مدة.
    expect(find.text('مخصصة'), findsNWidgets(2));
    // التخصيص في شاشته المنفصلة: الاستراحة الطويلة وهدف اليوم.
    await tester.tap(find.text('تخصيص الواحة'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('الوقت والدورة'), findsOneWidget);
    expect(find.text('التشغيل التلقائي'), findsOneWidget);
    expect(find.text('التنبيه والهدوء'), findsOneWidget);
    expect(find.text('مخصصة'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('التركيز: الإحصاءات في شاشتها وبمدى ٧/٣٠/الكل', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester, const PomodoroProScreen());
    // الرئيسية بلا إحصاءات مكدسة؛ المدخل فقط.
    expect(find.text('إحصاء التركيز'), findsOneWidget);
    expect(find.text('جلسات اليوم'), findsNothing);
    await tester.tap(find.text('إحصاء التركيز'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('جلسات اليوم'), findsOneWidget);
    expect(find.text('دقائق آخر 7 أيام'), findsOneWidget);
    await tester.tap(find.text('٣٠ يومًا'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('دقائق آخر 30 يومًا'), findsOneWidget);
    await tester.tap(find.text('الكل'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('دقائق كل السجل'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  testWidgets('QR: إنشاء فقط بلا تبويب تحليل محتوى', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _pump(tester, const QrCornerScreen());
    expect(find.text('تحليل المحتوى'), findsNothing);
    expect(find.byType(TabBar), findsNothing);
    expect(find.byType(TabBarView), findsNothing);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });

  test('الثيم: أسطح سماوي فاتحًا وداكن هادئ موحّد ليلًا بلمسة لون', () {
    for (final preset in ThalabAccentPreset.values) {
      for (final dark in [false, true]) {
        final s = preset.surfaces(dark);
        final theme = dark
            ? ThalabTheme.buildDarkTheme(preset)
            : ThalabTheme.buildLightTheme(preset);
        // خلفية الشاشة شفافة ليظهر تدرج «سماوي» المعتمد خلفها،
        // والقاعدة الصلبة في الأسطح للأوراق والحقول.
        expect(theme.scaffoldBackgroundColor, Colors.transparent);
        expect(theme.cardColor, s.card);
        expect(theme.dividerColor, s.border);
        if (dark) {
          // بطل ليلي هادئ: أغمق من الخام ومقدمة عاجية مريحة.
          expect(s.heroGradient.colors.first, isNot(preset.primary));
          expect(s.onHero, const Color(0xFFF2EBE2));
        } else {
          // بطل فاتح هادئ على طريقة رفيق: لمسة لون فوق كريمي،
          // لا اللون الخام المشبع، ونص داكن مقروء.
          expect(s.heroGradient.colors.first, isNot(preset.primary));
          expect(s.onHero, const Color(0xFF3A2C1B));
        }
      }
    }
    // الألوان الخمسة لا تتشارك الخلفية نفسها.
    final backgrounds = {
      for (final p in ThalabAccentPreset.values) p.surfaces(false).background,
    };
    expect(backgrounds, hasLength(5));
    // الداكن الهادئ: خلفية ليلية ناعمة واحدة لكل الألوان،
    // والتمييز يظهر في النشط/اللمسة لا في غمس الأسطح.
    final darkBackgrounds = {
      for (final p in ThalabAccentPreset.values) p.surfaces(true).background,
    };
    expect(darkBackgrounds, {const Color(0xFF12100E)});
    final darkTouches = {
      for (final p in ThalabAccentPreset.values) p.darkSecondary,
    };
    expect(darkTouches, hasLength(5));
  });

  test('فحص التحديث: الاستحقاق كل ١٠ أيام وكاش ناجح لا شبكة', () async {
    expect(UpdateChecker.checkInterval, const Duration(days: 10));
    final nineDaysAgo = DateTime.now()
        .subtract(const Duration(days: 9))
        .millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'update_last_check_v1': '$nineDaysAgo',
      'update_latest_v1': '1.1.1',
    });
    final result = await UpdateChecker.check();
    expect(result.state, UpdateCheckState.upToDate);
    // الكاش لم يُحدَّث: لم يحدث فحص شبكة قبل الاستحقاق.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('update_last_check_v1'), '$nineDaysAgo');
  });

  test('الاهتزاز: المفتاح يقرأ حيًا ويُكتب فورًا', () async {
    SharedPreferences.setMockInitialValues({});
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await Haptics.selectionClick();
    expect(calls, contains('HapticFeedback.vibrate'));
    calls.clear();

    await Haptics.setEnabled(false);
    await Haptics.selectionClick();
    await Haptics.mediumImpact();
    expect(calls.where((c) => c == 'HapticFeedback.vibrate'), isEmpty);

    await Haptics.setEnabled(true);
    await Haptics.mediumImpact();
    expect(calls, contains('HapticFeedback.vibrate'));
  });
}
