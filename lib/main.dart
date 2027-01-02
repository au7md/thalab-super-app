import 'dart:async';
import 'dart:convert';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'core/transitions.dart';

import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran/quran.dart' as quran;

import 'core/boot_services.dart';
import 'core/corrupt_json_quarantine.dart';
import 'core/error_log.dart';
import 'core/locale_controller.dart';
import 'l10n/app_localizations.dart';
import 'core/prayer_settings.dart';
import 'core/motion.dart';
import 'core/theme.dart';
import 'core/thalab_background.dart';
import 'core/tab_back_guard.dart';
import 'core/payload_route_guard.dart';
import 'core/rafiq_notifications_service.dart';
import 'widgets/floating_nav_bar.dart';
import 'widgets/quick_actions_sheet.dart';
import 'features/onboarding/splash_screen.dart';
import 'core/fox_mascot.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/onboarding_state.dart';
import 'features/rafiq/tasbih_screen.dart';
import 'features/rafiq/prayer_times_screen.dart';
import 'features/rafiq/quran_screen.dart';
import 'features/rafiq/qibla_screen.dart';
import 'features/rafiq/hijri_events_screen.dart';
import 'features/rafiq/ramadan_mode_screen.dart';
import 'features/rafiq/adhkar_hub_screen.dart';
import 'features/rafiq/adhan_screen.dart';
import 'features/rafiq/notifications_hub_screen.dart';
import 'features/rafiq/rafiq_tab.dart';
import 'features/more/backup/backup_screen.dart';
import 'features/more/more_hub_screen.dart';
import 'features/more/alarm/alarm_ringing.dart';
import 'features/more/alarm/alarm_screen.dart';
import 'features/more/alarm/alarm_service.dart';
import 'features/rafiq/recitations_screen.dart';
import 'core/vault_visibility.dart';
import 'features/more/vault2/vault2_screen.dart';
import 'features/more/system/profile_and_settings.dart';
import 'features/more/system/whats_new.dart';
import 'features/media/gallery_screen.dart';
import 'features/music/music_controller.dart';
import 'features/music/music_studio_screen.dart';
import 'home_widgets/widget_data.dart';
import 'home_widgets/widget_snapshot_service.dart';
import 'main_tabs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // سقف ذاكرة الصور: الافتراضي (100MB/1000 صورة) يزاحم المعرض
  // وصفحات المصحف على أجهزة ضعيفة؛ 64MB/300 تكفي المصغرات
  // والصفحات المعروضة وتعيد فك الباقي عند الحاجة.
  PaintingBinding.instance.imageCache
    ..maximumSize = 300
    ..maximumSizeBytes = 64 << 20;
  // يسجّل آخر الأخطاء على الجهاز (بدون أي إرسال) عشان شاشة سجل الأخطاء.
  ErrorLog.instance.install();
  // الخطوط محزومة داخل التطبيق (assets/google_fonts) فلا تنزيل من الشبكة وقت التشغيل.
  GoogleFonts.config.allowRuntimeFetching = false;
  // قبل أول إطار: إعدادات المواقيت والثيم واللغة فقط (قراءات
  // تفضيلات سريعة مستقلة) حتى لا يظهر وميض ألوان ولا حساب
  // مواقيت بإعدادات افتراضية، ومعها حمولة الفتح البارد
  // بالتوازي لا بعدها (GEN-17: كان سقفا التحميلات والحمولة
  // يُجمعان بالتتابع حتى 2.7ث؛ الآن أسوأ انتظار سقف واحد،
  // ثانية، والمسار السليم أبطأ مهمة فعلية فقط). فشل/تعليق
  // مهمة لا يحجب الباقين، والتحميل المتأخر يكمل ويطبّق
  // قيمه أثناء الافتتاحية.
  // باقي التهيئة (الإشعارات والمناطق الزمنية) تعمل في الخلفية أثناء الافتتاحية،
  // فيفتح التطبيق فوراً بدل الانتظار حتى 8 ثوانٍ.
  final payload = await runPreFirstFrame(
    loads: {
      'Prayer settings': PrayerSettings.load,
      'Theme': ThemeController.instance.load,
      'Locale': LocaleController.instance.load,
      'Vault visibility': VaultVisibility.load,
    },
    fetchPayload: () =>
        const MethodChannel('com.au7md.thalab_app/open_payload')
            .invokeMethod<String>('getInitialPayload'),
    onError: (label, e, s) {
      if (label == 'initial-payload') {
        ErrorLog.recordSwallowed(e, where: 'app:initial-payload-root');
      } else {
        debugPrint('$label load failed: $e');
      }
    },
  );
  // تهيئة الخدمات لا تبدأ قبل أول إطار: فكّ قاعدة المناطق
  // الزمنية وتهيئة الإشعارات عمل متزامن ثقيل كان يزاحم حركة
  // الافتتاحية الأولى فيهتزّ الفتح. تبدأ بعد أول إطار ولحظة
  // دخول القوس، وتكمل أثناء بقاء الافتتاحية التي تنتظرها
  // بمهلة قصيرة فوق البقاء ثم تدخل والتهيئة تكمل في الخلفية.
  final boot = Completer<void>();
  // حمولة الفتح البارد قبل أول إطار: إن كانت أذانًا تظهر
  // شاشته مباشرة جذرًا بلا افتتاحية، وغيرها يُحفظ لقشرة
  // التطبيق كما كان حتى لا يتغير فتح الويدجت/الإشعارات.
  String? initialAdhanPayload;
  String? initialAlarmPayload;
  if (payload != null && payload.isNotEmpty) {
    if (parseAdhanPayload(payload) != null) {
      initialAdhanPayload = payload;
    } else if (parseAlarmPayload(payload) != null) {
      initialAlarmPayload = payload;
    } else {
      RafiqNotificationsService.pendingPayload = payload;
    }
  }
  runApp(
    ThalabApp(
      boot: boot.future,
      initialAdhanPayload: initialAdhanPayload,
      initialAlarmPayload: initialAlarmPayload,
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    try {
      await _bootServices();
    } finally {
      if (!boot.isCompleted) boot.complete();
    }
  });
}

/// نقطة دخول تجديد جدولة الأذان بلا واجهة (ADH-01): يوقظها
/// منبّه التجديد الأصلي أسبوعيًا في محرك Flutter منفصل، فتعيد
/// المزامنة الكاملة من الموقع المحفوظ بنفس مسار إعادة جدولة
/// الإقلاع، ويُبنى أفق أذان (30 يومًا) وتنبيهات (14 يومًا)
/// جديد قبل انقضاء الحالي ولو لم يُفتح التطبيق لأسابيع.
/// إعدادات المواقيت واللغة تُحمَّل أولًا وإلا جُدولت النصوص
/// والمواقيت بافتراضيات لا باختيارات المستخدم. مهلة 45 ثانية
/// وإشارة done دائمًا في النهاية حتى يُدمَّر المحرك فورًا ولا
/// يبقى حيًا؛ فشل التجديد لا يقطع السلسلة لأن المستقبل الأصلي
/// أعاد تسليح الأسبوع التالي قبل تشغيل المحرك.
@pragma('vm:entry-point')
Future<void> adhanRenewalEntrypoint() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Future.wait([
      PrayerSettings.load(),
      LocaleController.instance.load(),
    ]);
    await RafiqNotificationsService.instance.resyncFromSavedLocation().timeout(
      const Duration(seconds: 45),
    );
  } catch (e) {
    debugPrint('Adhan renewal sync failed: $e');
  } finally {
    try {
      await const MethodChannel('com.au7md.thalab_app/adhan_renewal')
          .invokeMethod('done');
    } catch (e) {
      // لا مستقبل على الطرف الآخر (تشغيل يدوي): الحارس الأصلي
      // يدمّر المحرك بعد مهلته على أي حال.
      debugPrint('Adhan renewal done signal failed: $e');
    }
  }
}

/// سقف تكبير خط النظام على مستوى التطبيق كله.
const double textScaleCap = 1.6;

/// الحجم الفعلي: تكبير الجهاز × اختيار المستخدم، محصورًا
/// بسقف يمنع الفيض وأرضية تجعل «أصغر» أصغر فعلًا حتى لو
/// كان تكبير الجهاز نفسه صغيرًا (كان يُرفع ل١٫٠ قبل الضرب
/// فلا يصغر شيء عند كثيرين).
double effectiveTextScale(double systemScale, double userScale) =>
    (systemScale.clamp(0.85, textScaleCap) * userScale)
        .clamp(0.8, textScaleCap)
        .toDouble();

/// غلاف جذر التطبيق: خلفية الثعلب + سقف تكبير خط النظام.
///
/// بعض الشاشات مبنية على مقاسات ثابتة، وتكبير أندرويد XXL كان
/// بيفيض فيها. السقف 1.6 (قرار أحمد 2026-12-28 في GEN-10: الوقوف
/// عنده لا رفعه تدريجيًا) يسري على حاصل تكبير النظام × اختيار
/// «أصغر/أكبر» معًا، فلا يتجاوزه أيٌّ منهما وحده أو مجتمعًا،
/// و«أصغر» يظل يصغّر فعلًا حتى تحت السقف (نظام 2.0 × 0.85 = 1.36)
/// بأرضية 0.8 تمنع تصغيرًا يخلّ بمقاسات الشاشات.
Widget buildAppShell(BuildContext context, Widget? child) =>
    ValueListenableBuilder<double>(
      valueListenable: ThemeController.instance.textScale,
      builder: (_, userScale, __) => ValueListenableBuilder<bool>(
        valueListenable: ThemeController.instance.reduceMotion,
        builder: (context, reduceMotion, __) {
          final media = MediaQuery.of(context);
          // تكبير النظام × اختيار المستخدم، محصورًا حتى لا
          // تفيض الشاشات ثابتة المقاسات ولا يصغر النص عبثًا.
          final effective = effectiveTextScale(
            media.textScaler.scale(1),
            userScale,
          );
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(effective),
              disableAnimations: media.disableAnimations || reduceMotion,
            ),
            child: ThalabBackground(child: child ?? const SizedBox.shrink()),
          );
        },
      ),
    );

/// تهيئة الخدمات الثقيلة بالتوازي مع شاشة الافتتاح. لا تُرمي أخطاء أبداً.
///
/// إعادة جدولة الأذان عند كل فتح بارد بلا شرط: تحديث التطبيق
/// يمسح منبّهات النظام، والافتتاحية كانت تطلب إعادة الجدولة
/// فقط لو تأخر الإقلاع، فإقلاع سريع بعد تحديث يترك الصلاة
/// القادمة بلا منبّه أصلًا (ظهر 11:55 في build84). والمهام
/// مستقلة المصير (انظر [runBootServices]): مهلة تهيئة
/// الإشعارات لا تمنع مزامنة المنبّه ولا محاولة إعادة الجدولة.
Future<void> _bootServices() {
  return runBootServices(
    initNotifications: RafiqNotificationsService.instance.init,
    resyncAdhan: RafiqNotificationsService.instance.resyncFromSavedLocation,
    syncAlarm: () async {
      final alarmBundle = await AlarmService.load();
      await AlarmService.syncNative(alarms: alarmBundle.alarms);
    },
    onError: (label, e, stackTrace) {
      if (label == 'notifications-init') {
        // مهلة التجهيز انتهت: الأذان ممكن ما يتجدولش في هذا التشغيل،
        // فالمستخدم لازم يلاقي السبب مسجّلًا لا مطبوعًا في الـconsole فقط.
        ErrorLog.instance.record(
          'notifications: init timed out during boot',
          stackTrace,
          kind: 'notifications',
          where: 'notifications:init-timeout',
          errorType: '${e.runtimeType}',
        );
        debugPrint('Notifications init failed: $e');
      } else {
        ErrorLog.recordSwallowed(e, where: 'boot:$label');
      }
    },
  );
}

/// خط الواجهة المختار (Cairo رسميًا افتراضيًا)؛ النصوص بلا
/// عائلة صريحة ترثه من الثيم، وتبقى آيات المصحف والأذكار
/// على خطها الأميري الصريح كما هي.
ThemeData _withAppFont(ThemeData theme, ThalabFont font) =>
    ThalabTheme.applyFontFamily(
      theme,
      font.family,
    ).copyWith(pageTransitionsTheme: ThalabTransitions.theme);

class ThalabApp extends StatefulWidget {
  /// تنتهي عند اكتمال تهيئة الخدمات في الخلفية (تنتظرها شاشة الافتتاح بحدّ أقصى).
  final Future<void>? boot;

  /// أذان الفتح البارد: شاشته جذر التطبيق مباشرة بلا افتتاحية.
  final String? initialAdhanPayload;
  final String? initialAlarmPayload;
  const ThalabApp({
    super.key,
    this.boot,
    this.initialAdhanPayload,
    this.initialAlarmPayload,
  });

  @override
  State<ThalabApp> createState() => _ThalabAppState();
}

class _ThalabAppState extends State<ThalabApp> {
  static const MethodChannel _openPayloadChannel = MethodChannel(
    'com.au7md.thalab_app/open_payload',
  );

  String? _adhanPayload;
  String? _alarmPayload;

  /// دخول القشرة مباشرة بلا افتتاحية: أذكار بعد صلاة من أذان
  /// بارد اختارها المستخدم صراحة، فلا لمحة افتتاحية بين
  /// ضغطته ووجهته. أول تشغيل وحده يمر بالافتتاحية/الترحيب
  /// كما كان، والحمولة المعلّقة تصل القشرة بعد إتمامه.
  bool _enterShellDirectly = false;

  @override
  void initState() {
    super.initState();
    _adhanPayload = widget.initialAdhanPayload;
    _alarmPayload = widget.initialAlarmPayload;
    // أذان يصل أثناء الافتتاحية (فتح دافئ): يستبدل الجذر
    // فورًا فلا تظهر الافتتاحية قبله. بعد دخول القشرة
    // تستلم هي القناة وتفتحه فوق الشاشة الحالية كما كان.
    _openPayloadChannel.setMethodCallHandler((call) async {
      if (call.method == 'onPayload' && call.arguments is String) {
        final payload = call.arguments as String;
        if (parseAdhanPayload(payload) != null) {
          if (mounted) setState(() => _adhanPayload = payload);
        } else if (parseAlarmPayload(payload) != null) {
          if (mounted) setState(() => _alarmPayload = payload);
        } else {
          RafiqNotificationsService.pendingPayload = payload;
        }
      }
      return null;
    });
  }

  void _closeRootAlarm() {
    _openPayloadChannel.invokeMethod('clearAdhanLock').catchError((Object e) {
      ErrorLog.recordSwallowed(e, where: 'app:clear-alarm-lock-root');
      return null;
    });
    if (mounted) setState(() => _alarmPayload = null);
  }

  Future<void> _closeRootAdhan() async {
    // X/رجوع: الأصلي يطفئ فوق القفل ويرجع بالمهمة لما قبل
    // الأذان إن كان الأذان من قدّمها (بارد: إنهاء النشاط؛
    // دافئ بالخلفية: نقلها للخلفية) فلا تظهر افتتاحية ولا
    // رئيسية مزعجة. إن كان المستخدم يفتح التطبيق أصلًا
    // ووصل الأذان أثناء الافتتاحية، لا رجوع ويكمل فتحه.
    try {
      await _openPayloadChannel.invokeMethod<bool>('closeAdhanScreen');
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'app:close-adhan-root');
      // احتياط: فوق القفل يُطفأ على الأقل كما كان.
      _openPayloadChannel.invokeMethod('clearAdhanLock').catchError((
        Object e2,
      ) {
        ErrorLog.recordSwallowed(e2, where: 'app:clear-adhan-lock-root');
        return null;
      });
    }
    // حمولة الجذر تُمسح في الحالين: عند الرجوع للخلفية حتى
    // لا تظهر شاشة أذان قديمة عند فتح مقصود لاحق، وعند
    // البقاء ليدخل فتح التطبيق الطبيعي (افتتاحية ثم رئيسية).
    if (mounted) setState(() => _adhanPayload = null);
  }

  /// «أذكار بعد الصلاة» من أذان جذر بلا قشرة تحته (بارد من
  /// قفل/رئيسية/تطبيق آخر، أو دافئ أثناء الافتتاحية): ضغطة
  /// صريحة لدخول التطبيق، فتُطفأ فوق القفل (لا closeAdhanScreen
  /// الذي يرجع بالمهمة لما قبل الأذان — ذاك مسار X وحده)،
  /// وتُبنى القشرة وتفتح الأذكار فوقها بحمولتها المعلّقة
  /// نفسها التي تفتحها إشعارات ما بعد الصلاة، فيرجع زر
  /// الرجوع لرئيسية رفيق كما داخل التطبيق تمامًا، وتُبنى
  /// القشرة فتُستهلك الحمولات المعلّقة ويظهر «ما الجديد».
  Future<void> _openRootAdhkar(String prayerKey) async {
    _openPayloadChannel.invokeMethod('clearAdhanLock').catchError((Object e) {
      ErrorLog.recordSwallowed(e, where: 'app:clear-adhan-lock-adhkar');
      return null;
    });
    RafiqNotificationsService.pendingPayload = 'adhkar:salah:$prayerKey';
    var firstLaunch = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      firstLaunch = OnboardingState.isFirstLaunch(prefs);
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'app:root-adhkar-first-launch');
    }
    if (!mounted) return;
    setState(() {
      _adhanPayload = null;
      _enterShellDirectly = !firstLaunch;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.mode,
      builder: (_, currentMode, __) {
        return ValueListenableBuilder<ThalabAccentPreset>(
          valueListenable: ThemeController.instance.accent,
          builder: (_, currentAccent, __) => ValueListenableBuilder<ThalabFont>(
            valueListenable: ThemeController.instance.font,
            builder: (_, currentFont, __) {
              return ValueListenableBuilder<Locale>(
                valueListenable: LocaleController.instance.locale,
                builder: (_, currentLocale, __) {
                  // الوضع الصريح (فاتح/داكن) يبني ثيمه وحده عند
                  // الفتح بدل بناء الثيمين معًا في أول إطار؛ وعند
                  // تبديل الوضع لاحقًا يُبنى الثيم الآخر وقتها فقط.
                  // انتقال SharedAxis الموحّد يسري من الثيم على كل
                  // مسار في التطبيق، حتى الشاشات التي تدفع بنفسها.
                  final lightTheme = currentMode == ThemeMode.dark
                      ? null
                      : _withAppFont(
                          ThalabTheme.buildLightTheme(currentAccent),
                          currentFont,
                        );
                  final darkTheme = currentMode == ThemeMode.light
                      ? null
                      : _withAppFont(
                          ThalabTheme.buildDarkTheme(currentAccent),
                          currentFont,
                        );
                  return MaterialApp(
                    onGenerateTitle: (context) =>
                        AppLocalizations.of(context).appTitle,
                    debugShowCheckedModeBanner: false,
                    theme: lightTheme ?? darkTheme,
                    darkTheme: darkTheme ?? lightTheme,
                    themeMode: currentMode,
                    // سقف لتكبير الخط (نظام × اختيار المستخدم من
                    // الإعدادات): بعض الشاشات ثابتة المقاسات،
                    // فالسقف 1.6 يحفظ التكبير المفيد ويمنع الفيض.
                    builder: buildAppShell,
                    navigatorObservers: [PayloadRouteGuard.instance],
                    locale: currentLocale,
                    supportedLocales: LocaleController.supported,
                    localizationsDelegates: const [
                      AppLocalizations.delegate,
                      // see the material_ui note at the top of this file
                      // ignore: deprecated_member_use
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                      // ignore: deprecated_member_use
                      GlobalCupertinoLocalizations.delegate,
                    ],
                    home: _alarmPayload != null
                        ? _RootAlarmScreen(
                            payload: _alarmPayload!,
                            onClose: _closeRootAlarm,
                          )
                        : _adhanPayload != null
                        ? AdhanScreen(
                            prayerKey: parseAdhanPayload(_adhanPayload!)!
                                .prayerKey,
                            startedAt: DateTime.fromMillisecondsSinceEpoch(
                              parseAdhanPayload(_adhanPayload!)!.startedMs,
                            ),
                            onClose: _closeRootAdhan,
                            onAdhkar: () => _openRootAdhkar(
                              parseAdhanPayload(_adhanPayload!)!.prayerKey,
                            ),
                          )
                        : _enterShellDirectly
                        ? const MainShellScreen()
                        : SplashScreen(
                            boot: widget.boot,
                            homeBuilder: (_) => const MainShellScreen(),
                            onboardingBuilder: (_) => OnboardingScreen(
                              homeBuilder: (_) => const MainShellScreen(),
                            ),
                          ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _RootAlarmScreen extends StatelessWidget {
  const _RootAlarmScreen({required this.payload, required this.onClose});
  final String payload;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlarmRingingScreen(payload: payload, onClose: onClose),
    );
  }
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  /// التبويب الحالي. الصفحات الثقيلة (رفيق) تستمع له لتوقف تحديثاتها وهي مخفية.
  static final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver {
  /// قناة حمولة الفتح الأصلية: ضغطة إشعار الأذان الأصلي أو ودجت
  /// المواقيت تصل من MainActivity بحمولة «prayer» فتفتح المواقيت
  /// بدل مجرد فتح التطبيق على آخر شاشة.
  static const MethodChannel _openPayloadChannel = MethodChannel(
    'com.au7md.thalab_app/open_payload',
  );

  int _selectedIndex = 0;
  final Set<int> _visited = {0};
  DateTime? _lastBack;
  bool _exitHint = false;

  final List<Widget> _pages = const [
    RafiqTab(),
    MediaTab(),
    MusicTab(),
    MoreToolsTab(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MainShellScreen.tabIndex.value = 0;
    // لقطة ويدجت الشاشة الرئيسية ببيانات حقيقية، ومزامنة أفعالها
    // الراجعة (سبحة/أذكار/مهام) عند كل فتح وعودة للتطبيق،
    // و«الجديد في النسخة» مرة واحدة بعد كل تحديث. كلاهما بعد
    // استقرار انتقال الافتتاحية للرئيسية لا في أول إطار منها:
    // حساب اللقطة وإرسالها كانا يزاحمان إطارات التلاشي، وحوار
    // «الجديد» قد يقفز في منتصف الدخول خضةً.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 750));
      if (!mounted) return;
      WidgetSnapshotService.push();
      maybeShowWhatsNew(context);
    });
    // ضغطة إشعار رفيق تفتح وجهتها (صلاة/أذكار/مصحف/رمضان...).
    RafiqNotificationsService.onNotificationTap = _openNotificationPayload;
    final pending = RafiqNotificationsService.pendingPayload;
    if (pending != null) {
      RafiqNotificationsService.pendingPayload = null;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openNotificationPayload(pending),
      );
    }
    // ضغطة أذان أصلي/ودجت: حمولة من MainActivity (باردة أو حية).
    _openPayloadChannel.setMethodCallHandler((call) async {
      if (call.method == 'onPayload' && call.arguments is String) {
        _openNotificationPayload(call.arguments as String);
      }
      return null;
    });
    _openPayloadChannel
        .invokeMethod<String>('getInitialPayload')
        .then((payload) {
          if (payload != null && payload.isNotEmpty && mounted) {
            _openNotificationPayload(payload);
          }
        })
        .catchError((Object e) {
          ErrorLog.recordSwallowed(e, where: 'app:initial-payload');
        });
  }

  @override
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      WidgetSnapshotService.push();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // لا معالج معلّق يشير لحالة ميتة: ضغطة إشعار بعد التخلص كانت
    // تستدعي _openNotificationPayload على State منتهية.
    if (RafiqNotificationsService.onNotificationTap ==
        _openNotificationPayload) {
      RafiqNotificationsService.onNotificationTap = null;
    }
    _openPayloadChannel.setMethodCallHandler(null);
    super.dispose();
  }

  /// شاشة أذان مفتوحة الآن؟ إشعار كامل الشاشة + ضغطة إشعار
  /// معًا كانا يدفعان شاشتين فوق بعضهما.
  bool _adhanScreenOpen = false;
  bool _alarmScreenOpen = false;

  /// إغلاق X/رجوع لشاشة أذان فوق القشرة: الأصلي يقرر أولًا
  /// الرجوع لما قبل الأذان إن كان الأذان من قدّم المهمة من
  /// الخلفية (رئيسية/تطبيق آخر/قفل) فيُنقل التطبيق للخلفية
  /// قبل إزالة المسار، فلا تومض الرئيسية ولا تُكشف شاشة
  /// تركها المستخدم؛ والمسار يُزال بلا حركة وهو بالخلفية حتى
  /// لا تبقى شاشة أذان قديمة عند فتح مقصود لاحق، وحالة
  /// التطبيق تحتها محفوظة كما تركها. إن كان داخل الثعلب
  /// أصلًا: رجوع عادي متحرك لشاشته. الصوت لا يُوقف هنا.
  Future<void> _closeAdhanRoute(ThalabPageRoute<void> route) async {
    var returnedToBackground = false;
    try {
      returnedToBackground =
          await _openPayloadChannel.invokeMethod<bool>('closeAdhanScreen') ??
          false;
    } catch (e) {
      ErrorLog.recordSwallowed(e, where: 'app:close-adhan-route');
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (returnedToBackground) {
      navigator.removeRoute(route);
    } else if (navigator.canPop()) {
      navigator.pop();
    }
  }

  void _openNotificationPayload(String payload) {
    if (!mounted) return;
    // شاشة الأذان عند وقته (إشعار كامل الشاشة/ضغطته): تُفتح
    // فوق أي شاشة حالية، وإغلاقها يطفئ وضع فوق القفل في
    // MainActivity حتى لا يبقى التطبيق ظاهرًا فوق القفل.
    if (parseAlarmPayload(payload) != null) {
      if (_alarmScreenOpen) return;
      _alarmScreenOpen = true;
      Navigator.of(context)
          .push(
            ThalabPageRoute(
              builder: (_) => AlarmRingingScreen(payload: payload),
              fullscreenDialog: true,
              type: ThalabAxisType.scaled,
            ),
          )
          .whenComplete(() {
            _alarmScreenOpen = false;
            _openPayloadChannel.invokeMethod('clearAdhanLock').catchError((
              Object e,
            ) {
              ErrorLog.recordSwallowed(e, where: 'app:clear-alarm-lock');
              return null;
            });
          });
      return;
    }
    final adhan = parseAdhanPayload(payload);
    if (adhan != null) {
      if (_adhanScreenOpen) return;
      _adhanScreenOpen = true;
      late final ThalabPageRoute<void> route;
      route = ThalabPageRoute<void>(
        builder: (_) => AdhanScreen(
          prayerKey: adhan.prayerKey,
          startedAt: DateTime.fromMillisecondsSinceEpoch(adhan.startedMs),
          onClose: () => _closeAdhanRoute(route),
        ),
        fullscreenDialog: true,
        type: ThalabAxisType.scaled,
      );
      Navigator.of(context).push(route).whenComplete(() {
        _adhanScreenOpen = false;
        _openPayloadChannel.invokeMethod('clearAdhanLock').catchError((
          Object e,
        ) {
          ErrorLog.recordSwallowed(e, where: 'app:clear-adhan-lock');
          return null;
        });
      });
      return;
    }
    // حمولات الويدجت قائمة مغلقة؛ وحمولات الإشعارات التي ليست
    // وجهات ويدجت (كبسولة الجيب، ميلاد، أذكار بعد الصلاة) لها
    // وجهاتها هنا — بدونها كانت ضغطة إشعار أذكار الصلاة تهبط
    // في رفيقي بدل وجهتها. حمولتا الإذاعة والصدقة المحذوفتان
    // تسقطان في مسار الحمولة غير المعروفة أدناه (رئيسية رفيق).
    const notificationOnly = {
      'pocket_capsule',
      'age',
      'alarm',
      'adhkar:salah',
      'backup',
    };
    // إشعار أذكار بعد الصلاة يحمل فرضه: adhkar:salah:<فرض>،
    // والحمولة القديمة بلا فرض تبقى مقبولة كما هي.
    final isAfterPrayerPayload =
        payload == 'adhkar:salah' || payload.startsWith('adhkar:salah:');
    if (!notificationOnly.contains(payload) &&
        !isAfterPrayerPayload &&
        !isWidgetPayload(payload)) {
      // إشعار قديم/غير معروف: رئيسية رفيق وحدها، بلا شاشة
      // «رفيقي» المحذوفة. أثناء تحرير غير محفوظ أو حوار
      // مفتوح لا نمسح المكدس متجاوزين PopScope: الحمولة
      // المجهولة تُترك وعمل المستخدم يبقى كما هو.
      if (PayloadRouteGuard.instance.shouldPushAbove) return;
      _select(0);
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    _select(
      payload == 'pocket_capsule' ||
              payload == 'age' ||
              payload == 'alarm' ||
              payload == 'backup'
          ? 3
          : widgetPayloadTab(payload),
    );
    final screen = switch (payload) {
      'prayer' => const PrayerTimesScreen(),
      'mushaf' => const QuranScreen(),
      // الورد يفتح صفحة الختمة الحالية (أو آخر صفحة بلا ختمة)
      // داخل القارئ مباشرة، لا رئيسية المصحف.
      'wird' => const _WidgetWirdScreen(),
      'khatma' => const QuranScreen(openKhatma: true),
      'ramadan' => const RamadanModeScreen(),
      'calendar' => const HijriEventsScreen(initialTab: 0),
      'tasbih' => const TasbihScreen(),
      'qibla' => const QiblaScreen(),
      'gallery' => const GalleryScreen(),
      'music' => const MusicStudioScreen(),
      'more' => const MoreHubScreen(),
      'notifications' => const NotificationsHubScreen(),
      'music:play' => const _WidgetMusicScreen(autoPlay: true),
      'music:next' => const _WidgetMusicScreen(nextTrack: true),
      'music:prev' => const _WidgetMusicScreen(previousTrack: true),
      'music:ff' => const _WidgetMusicScreen(fastForward: true),
      'music:rw' => const _WidgetMusicScreen(rewind: true),
      'pocket_capsule' => const Vault2Screen(),
      'alarm' => const AlarmScreen(),
      'backup' => const BackupScreen(),
      'recitations' => const RecitationsScreen(),
      // دفتر الملاحظات محذوف نهائيًا: حمولته القديمة تهبط
      // في «المزيد» بدل شاشة لم تعد موجودة.
      'notes' => const MoreHubScreen(),
      // حاسبة العمر داخل الملف الشخصي (2026-12-26): حمولة
      // تذكير عيد الميلاد القديمة تفتح الملف حيث عمره.
      'age' => const UserProfileScreen(),
      _ when payload.startsWith('adhkar:') => _adhkarScreen(payload),
      _ when payload.startsWith('verse:') => _verseScreen(payload),
      _ => const AdhkarHubScreen(),
    };
    // تحرير غير محفوظ أو حوار مفتوح فوق الجذر: الوجهة
    // تُدفع فوق الحالي بدل popUntil يمسح المكدس متجاوزًا
    // PopScope، فيرجع المستخدم لعمله بعد الوجهة.
    if (!PayloadRouteGuard.instance.shouldPushAbove) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    _openScreen(screen, fromPayload: true);
  }

  Widget _adhkarScreen(String payload) {
    // adhkar:<قسم> أو adhkar:salah:<فرض>؛ فرض مشوّه يفتح القسم
    // بلا سياق عدد، وحمولة ناقصة تهبط في المركز نفسه.
    final parsed = parseAdhkarPayload(payload);
    if (parsed == null) return const AdhkarHubScreen();
    return AdhkarHubScreen(
      initialCategoryKey: parsed.categoryKey,
      prayerKey: parsed.prayerKey,
    );
  }

  Widget _verseScreen(String payload) {
    // حمولة مشوّهة/قديمة لا تُسقط الفتح: مرجع خارج عدد آيات
    // سورته أو ناقص الأجزاء يهبط في المصحف،
    // مع تسجيل السبب. (الحارس في isWidgetPayload يرفضها قبل
    // الوصول هنا أصلًا؛ هذا دفاع ثانٍ لو تغيّر مسار الفتح.)
    final ref = parseVersePayload(payload);
    if (ref == null) {
      ErrorLog.recordSwallowed(
        const FormatException('invalid verse payload'),
        where: 'payload:verse-invalid',
      );
      return const QuranScreen();
    }
    final (surah, verse) = ref;
    return QuranScreen(
      initialPage: quran.getPageNumber(surah, verse),
      initialSurah: surah,
      initialVerse: verse,
    );
  }

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      _visited.add(index);
    });
    MainShellScreen.tabIndex.value = index;
  }

  /// زر الرجوع: التبويب يخلّص شغله أولاً (تحديد/بحث/ألبوم) ← ثم العودة لرفيق ← ثم ضغطتان للخروج.
  void _onBack(bool didPop, Object? result) {
    if (didPop) return;
    if (TabBackGuard.isBusy(_selectedIndex)) return;
    if (_selectedIndex != 0) {
      _select(0);
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null &&
        now.difference(_lastBack!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    setState(() => _exitHint = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _exitHint = false);
    });
  }

  DateTime? _lastOpenScreenAt;

  Future<void> _openScreen(Widget screen, {bool fromPayload = false}) async {
    if (!mounted) return;
    // حارس دفع مزدوج: ضغطة مزدوجة سريعة كانت تدفع الشاشة
    // مرتين فوق بعضها. حمولات الإشعار/الويدجت مستثناة: قصد
    // صريح من خارج التطبيق، وابتلاعها لأن المستخدم فتح شاشة
    // قبلها بأقل من 600ms كان يهبط به في مكان غير وجهته.
    final now = DateTime.now();
    final last = _lastOpenScreenAt;
    if (!fromPayload &&
        last != null &&
        now.difference(last) < const Duration(milliseconds: 600)) {
      return;
    }
    _lastOpenScreenAt = now;
    await Navigator.push(context, ThalabPageRoute(builder: (_) => screen));
  }

  List<NavQuickAction> _quickActionsFor(AppLocalizations l10n, int tab) {
    switch (tab) {
      case 0:
        // رفيق ستة أبواب فقط: مصحف، أذكار، سبحة، قبلة، تقويم، رمضان.
        return [
          NavQuickAction(
            l10n.quickMushaf,
            Icons.menu_book_rounded,
            const Color(0xFF5F6B52),
            () => _openScreen(const QuranScreen()),
          ),
          NavQuickAction(
            l10n.quickAdhkar,
            Icons.wb_sunny_rounded,
            const Color(0xFFD59A2A),
            () => _openScreen(const AdhkarHubScreen()),
          ),
          NavQuickAction(
            l10n.quickTasbih,
            Icons.radio_button_checked_rounded,
            ThalabTheme.foxOrange,
            () => _openScreen(const TasbihScreen()),
          ),
          NavQuickAction(
            l10n.quickQibla,
            Icons.explore_rounded,
            ThalabPalette.accent(context),
            () => _openScreen(const QiblaScreen()),
          ),
          NavQuickAction(
            l10n.rafiqHomeTileCalendar,
            Icons.calendar_month_rounded,
            const Color(0xFF78836A),
            () => _openScreen(const HijriEventsScreen()),
          ),
          NavQuickAction(
            l10n.ramadanTitle,
            Icons.nightlight_round,
            ThalabPalette.accentReadable(context),
            () => _openScreen(const RamadanModeScreen()),
          ),
        ];
      case 1:
        return [
          NavQuickAction(
            l10n.quickPhotos,
            Icons.photo_library_rounded,
            ThalabPalette.accentReadable(context),
            () => _openScreen(const GalleryScreen(initialCategoryIndex: 1)),
          ),
          NavQuickAction(
            l10n.quickVideos,
            Icons.movie_rounded,
            ThalabPalette.accentClay(context),
            () => _openScreen(const GalleryScreen(initialCategoryIndex: 2)),
          ),
          NavQuickAction(
            l10n.quickAlbums,
            Icons.folder_special_rounded,
            const Color(0xFF8A5A12),
            () => _openScreen(const GalleryScreen(initialCategoryIndex: 3)),
          ),
          NavQuickAction(
            l10n.quickFavorites,
            Icons.favorite_rounded,
            ThalabPalette.accentReadable(context),
            () => _openScreen(const GalleryScreen(initialCategoryIndex: 4)),
          ),
        ];
      case 2:
        return [
          NavQuickAction(
            l10n.quickFavorites,
            Icons.favorite_rounded,
            ThalabPalette.accentReadable(context),
            () => _openScreen(const MusicStudioScreen(initialTabIndex: 2)),
          ),
          NavQuickAction(
            l10n.quickPlaylists,
            Icons.queue_music_rounded,
            ThalabPalette.accentClay(context),
            () => _openScreen(const MusicStudioScreen(initialTabIndex: 3)),
          ),
          NavQuickAction(
            l10n.quickFolders,
            Icons.folder_rounded,
            ThalabPalette.accent(context),
            () => _openScreen(const MusicStudioScreen(initialTabIndex: 1)),
          ),
          NavQuickAction(
            l10n.quickRecordings,
            Icons.mic_rounded,
            const Color(0xFF5F6B52),
            () => _openScreen(const MusicStudioScreen(initialTabIndex: 4)),
          ),
        ];
      case 3:
        return [
          NavQuickAction(
            l10n.quickVault,
            Icons.enhanced_encryption_rounded,
            ThalabPalette.accentDeep(context),
            () => _openScreen(const Vault2Screen()),
          ),
          NavQuickAction(
            l10n.settingsGroupAppearanceLanguage,
            Icons.dark_mode_rounded,
            const Color(0xFF65594D),
            () => _openScreen(const AppSettingsScreen()),
          ),
        ];
      default:
        return const [];
    }
  }

  Future<void> _showQuickActions(int tab) async {
    // الخزنة مخفية من «المزيد»: الضغط المطوّل على تبويب «المزيد»
    // نفسه هو بابها، فيفتحها مباشرة بلا ورقة اختصارات تكشفها.
    // الحكم بعد انتظار التحميل لا قبله: لو تأخر/فشل تحميل ما قبل
    // أول إطار لا يُبنى القرار على قيمة افتراضية قديمة.
    if (tab == 3) await VaultVisibility.load();
    if (!mounted) return;
    if (tab == 3 && VaultVisibility.hidden.value) {
      _select(tab);
      _openScreen(const Vault2Screen());
      return;
    }
    final l10n = AppLocalizations.of(context);
    final actions = _quickActionsFor(l10n, tab);
    if (actions.isEmpty) return;
    const moods = [
      FoxMood.praying,
      FoxMood.camera,
      FoxMood.listening,
      FoxMood.studying,
    ];
    final reduced = ThalabMotion.reduced(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // تقليل الحركة: الورقة تظهر فورًا بلا انزلاق صاعد.
      sheetAnimationStyle: reduced
          ? const AnimationStyle(
              duration: Duration.zero,
              reverseDuration: Duration.zero,
            )
          : null,
      builder: (sheetCtx) => QuickActionsSheet(
        title: l10n.navShortcutsTitle(
          ThalabFloatingNavBar.labelsOf(context)[tab],
        ),
        mood: moods[tab],
        actions: actions,
        onPick: (a) {
          Navigator.pop(sheetCtx);
          // الرجوع من شاشة الاختصار يهبط في قسمها، لا في قسم آخر
          // كان مفتوحًا وقت الضغط المطوّل.
          _select(tab);
          a.onTap();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _onBack,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              for (var i = 0; i < _pages.length; i++)
                if (_visited.contains(i))
                  Positioned.fill(
                    child: Offstage(
                      offstage: _selectedIndex != i,
                      child: TickerMode(
                        enabled: _selectedIndex == i,
                        child: AnimatedOpacity(
                          opacity: _selectedIndex == i ? 1 : 0,
                          duration: ThalabMotion.effective(
                            context,
                            const Duration(milliseconds: 280),
                          ),
                          curve: ThalabMotion.enter,
                          child: AnimatedSlide(
                            offset:
                                _selectedIndex == i ||
                                    ThalabMotion.reduced(context)
                                ? Offset.zero
                                : const Offset(0, 0.025),
                            duration: ThalabMotion.effective(
                              context,
                              const Duration(milliseconds: 320),
                            ),
                            curve: ThalabMotion.enter,
                            child: _pages[i],
                          ),
                        ),
                      ),
                    ),
                  ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 96,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _exitHint ? 1 : 0,
                    duration: ThalabMotion.effective(
                      context,
                      const Duration(milliseconds: 220),
                    ),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.inverseSurface,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          AppLocalizations.of(context).navExitHint,
                          style: TextStyle(
                            color: theme.colorScheme.onInverseSurface,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: ThalabFloatingNavBar(
          currentIndex: _selectedIndex,
          onTap: _select,
          onLongPress: _showQuickActions,
        ),
      ),
    );
  }
}

/// وجهة ورد الويدجت: صفحة الختمة الحالية من خطتها، أو آخر صفحة
/// قراءة بلا ختمة، داخل القارئ مباشرة.
class _WidgetWirdScreen extends StatefulWidget {
  const _WidgetWirdScreen();

  @override
  State<_WidgetWirdScreen> createState() => _WidgetWirdScreenState();
}

class _WidgetWirdScreenState extends State<_WidgetWirdScreen> {
  int? _page;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      var page = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
      final raw = prefs.getString('khatma_plan_v1');
      try {
        if (raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          final list = decoded is List
              ? decoded
              : decoded is Map && decoded['plans'] is List
              ? decoded['plans'] as List
              : const [];
          for (final plan in list.whereType<Map>()) {
            final completedRaw = plan['completedPages'];
            final completed = <int>{
              if (completedRaw is List)
                for (final v in completedRaw)
                  if (v is num && v >= 1 && v <= 604) v.toInt(),
            };
            if (completed.length >= 604) continue;
            final startPage = ((plan['startPage'] as num?)?.toInt() ?? 1).clamp(
              1,
              604,
            );
            for (var i = 0; i < 604; i++) {
              final candidate = ((startPage - 1 + i) % 604) + 1;
              if (!completed.contains(candidate)) {
                page = candidate;
                break;
              }
            }
            break;
          }
        }
      } catch (e) {
        if (raw != null && raw.isNotEmpty) {
          CorruptJsonQuarantine.preserve(
            where: 'app:last-page-decode',
            raw: raw,
          );
        }
        ErrorLog.instance.record(
          'app: last reading page plan unreadable',
          StackTrace.current,
          kind: 'app',
          where: 'app:last-page-decode',
          errorType: '${e.runtimeType}',
        );
        // خطة تالفة: آخر صفحة قراءة هي الوجهة الصادقة.
      }
      setState(() => _page = page);
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    if (page == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return QuranScreen(initialPage: page);
  }
}

/// وجهة صوتيات الويدجت عندما كان التطبيق مقتولًا: تفتح
/// الصوتيات وتشغّل أو تنقل لمقطع تالٍ/سابق بعد استرجاع آخر
/// مقطع، بدل زر ويدجت يرسل بثًا لا يسمعه أحد. التقديم/الإرجاع
/// باقيان لحمولتين قديمتين فقط.
class _WidgetMusicScreen extends StatefulWidget {
  final bool autoPlay;
  final bool nextTrack;
  final bool previousTrack;
  final bool fastForward;
  final bool rewind;
  const _WidgetMusicScreen({
    this.autoPlay = false,
    this.nextTrack = false,
    this.previousTrack = false,
    this.fastForward = false,
    this.rewind = false,
  });

  @override
  State<_WidgetMusicScreen> createState() => _WidgetMusicScreenState();
}

class _WidgetMusicScreenState extends State<_WidgetMusicScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // MusicStudioScreen تهيئ المتحكم وتسترجع آخر مقطع؛ ننتظر
      // لحظة ثم ننفذ قصد الويدجت مرة واحدة.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!mounted) return;
      final music = MusicController.instance;
      if (widget.nextTrack) {
        music.next();
      } else if (widget.previousTrack) {
        music.previous(forceTrack: true);
      } else if (widget.fastForward) {
        music.seekRelative(10);
      } else if (widget.rewind) {
        music.seekRelative(-10);
      } else if (widget.autoPlay && !music.playing.value) {
        music.togglePlay();
      }
    });
  }

  @override
  Widget build(BuildContext context) => const MusicStudioScreen();
}
