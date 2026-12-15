// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/design_tokens.dart';
import '../../core/fox_mascot.dart';
import '../../core/locale_controller.dart';
import '../../core/motion.dart';
import '../../l10n/app_localizations.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../core/user_gender.dart';
import 'onboarding_state.dart';

/// الترحيب: 5 خطوات (مرحباً، الأقسام، عنك، الأذونات، جاهز).
///
/// كل خطوة قابلة للتخطي، والأذونات اختيارية وتُطلب فرادى عند ضغط زر
/// كلٍّ منها فقط — لا طلب جماعي ولا إلزام بإكمال أي إذن للمتابعة.
/// في وضع [replay] (إعادة الجولة من الإعدادات) تُعبَّأ القيم الحالية
/// مسبقًا، والإنهاء أو التخطي يعود للإعدادات بدل فتح الرئيسية من جديد،
/// دون مسح أي بيانات.
class OnboardingScreen extends StatefulWidget {
  final WidgetBuilder homeBuilder;
  final bool replay;
  const OnboardingScreen({
    super.key,
    required this.homeBuilder,
    this.replay = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with WidgetsBindingObserver {
  static const int _pages = OnboardingState.pageCount;
  final PageController _pc = PageController();
  final TextEditingController _name = TextEditingController();
  int _page = 0;
  UserGender _gender = UserGender.male;

  /// لمس المستخدم الاسم أو صيغة الخطاب فعلًا: التخطي بعدها يحفظ
  /// اختياره، والتخطي قبلها لا يمسح قيمًا موجودة.
  bool _profileTouched = false;

  // حالة الأذونات
  bool _notifOk = false;
  bool _batteryOk = false;
  bool _locationOk = false;
  bool _autoStartDone = false;
  String _device = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadProfile();
    _refreshPerms();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pc.dispose();
    _name.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshPerms();
  }

  /// تعبئة الاسم وصيغة الخطاب الحاليين (إعادة الجولة، أو بيانات
  /// مُستعادة) حتى لا يمسحهما الإنهاء بحقول فارغة.
  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _profileTouched) return;
    setState(() {
      _name.text =
          (prefs.getString(OnboardingState.userNameKey) ?? '').trim();
      _gender =
          UserGender.fromStorage(prefs.getString(OnboardingState.userGenderKey));
    });
  }

  Future<void> _refreshPerms() async {
    try {
      final d = await RafiqNotificationsService.instance.diagnostics();
      final lp = await Geolocator.checkPermission();
      if (!mounted) return;
      setState(() {
        _notifOk = d['notificationsEnabled'] == true;
        _batteryOk = d['batteryIgnored'] == true;
        _device = ((d['device'] ?? '') as String).toLowerCase();
        _locationOk =
            lp == LocationPermission.always || lp == LocationPermission.whileInUse;
      });
    } catch (e) {
      debugPrint('onboarding:64: $e');
    }
  }

  bool get _needsAutoStart {
    const brands = ['oppo', 'realme', 'oneplus', 'xiaomi', 'redmi', 'poco', 'vivo', 'huawei', 'honor', 'samsung'];
    return brands.any((b) => _device.contains(b));
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _go(int p) async {
    final target = OnboardingState.clampPage(p);
    if (ThalabMotion.reduced(context)) {
      _pc.jumpToPage(target);
      return;
    }
    await _pc.animateToPage(
      target,
      duration: const Duration(milliseconds: 420),
      curve: ThalabMotion.enter,
    );
  }

  Future<void> _next() async {
    if (_page < _pages - 1) {
      FocusScope.of(context).unfocus();
      await _go(_page + 1);
    } else {
      await _finish();
    }
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await OnboardingState.markComplete(
      prefs,
      saveProfile: true,
      name: _name.text,
      gender: _gender,
    );
    _exit();
  }

  /// الخروج: إعادة الجولة تعود من حيث جاءت، وأول مرة تفتح الرئيسية.
  void _exit() {
    if (!mounted) return;
    if (widget.replay && Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(context, fadeScaleRoute(widget.homeBuilder));
    }
  }

  // ---------------- الأذونات ----------------
  Future<void> _askNotif() async {
    await RafiqNotificationsService.instance.requestPermissionsFromUi();
    await _refreshPerms();
  }

  Future<void> _askLocation() async {
    final l10n = AppLocalizations.of(context);
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.deniedForever) {
      _toast(l10n.onboardingLocationDeniedForever);
      await Geolocator.openAppSettings();
    }
    await _refreshPerms();
  }

  Future<void> _askBattery() async {
    await RafiqNotificationsService.instance.nativeAction('openBatterySettings');
  }

  Future<void> _askAutoStart() async {
    final l10n = AppLocalizations.of(context);
    final svc = RafiqNotificationsService.instance;
    final ok = await svc.nativeAction('openAutoStart');
    if (!ok) {
      _toast(l10n.onboardingAutoStartFallback);
      await svc.nativeAction('openAppSettings');
    }
    if (mounted) setState(() => _autoStartDone = true);
  }

  // لا زر «تفعيل الكل»: كل إذن يُطلب وحده عند ضغط زرّه بعد شرح سببه،
  // والمتابعة ممكنة دون أيٍّ منها (تُفعَّل لاحقًا من تشخيص الأذان).

  // ---------------- البناء ----------------
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final muted = thalabMuted(context);
    final isLast = _page == _pages - 1;

    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page > 0) _go(_page - 1);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: Colors.transparent,
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: theme.brightness == Brightness.dark
                  ? const [ThalabTheme.darkBackground, Color(0xFF1B1410)]
                  : const [ThalabTheme.creamBackground, Color(0xFFFFE9D3)],
            ),
          ),
          child: SafeArea(
          child: Column(
            children: [
              _skipRow(muted),
              Expanded(
                child: PageView(
                  controller: _pc,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    _welcomePage(muted),
                    _featuresPage(muted),
                    _aboutPage(muted),
                    _permissionsPage(muted),
                    _readyPage(muted),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    ThalabSpacing.mega, ThalabSpacing.md, ThalabSpacing.mega, ThalabSpacing.huge),
                child: Row(
                  children: [
                    // عرض مرن لا ثابت: مع تكبير النص يكبر الزر بدل أن
                    // يُقصّ نصه أو يفيض الصف.
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 72),
                      child: _page > 0
                          ? TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: () =>
                                  _go(OnboardingState.previousPage(_page)),
                              child: Text(l10n.commonBack,
                                  style: TextStyle(color: muted)),
                            )
                          : const SizedBox(height: 48),
                    ),
                    Expanded(
                      // النقاط بصرية؛ لقارئ الشاشة «الخطوة س من ص»
                      // وتُعلن عند تغيّرها (liveRegion).
                      child: Semantics(
                        liveRegion: true,
                        label: l10n.onboardingStepProgress(
                            _page + 1, _pages),
                        child: ExcludeSemantics(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(_pages, (i) {
                              final active = i == _page;
                              return AnimatedContainer(
                                duration: ThalabMotion.effective(
                                    context, ThalabMotion.navItem),
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                width: active ? 22 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  color: active
                                      ? ThalabTheme.foxOrange
                                      : theme.dividerColor
                                          .withValues(alpha: 0.6),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 116),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: ThalabTheme.foxOrange,
                          foregroundColor: ThalabTheme.onAccent,
                          minimumSize: const Size(48, 48),
                          padding:
                              const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: ThalabRadius.lgAll),
                        ),
                        onPressed: _next,
                        child: Text(
                          isLast
                              ? (widget.replay
                                  ? l10n.onboardingReplayDone
                                  : l10n.onboardingStartNow)
                              : l10n.commonNext,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: ThalabType.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  /// تخطي الترحيب: يُحفظ الإتمام ويُفتح التطبيق مباشرة (الأذونات
  /// تُطلب لاحقًا في سياقها). الاسم وصيغة الخطاب يُحفظان فقط إن
  /// لمسهما المستخدم، فلا يضيع اختيار تمّ ولا يُمسح اسم موجود.
  Future<void> _skip() async {
    final prefs = await SharedPreferences.getInstance();
    await OnboardingState.markComplete(
      prefs,
      saveProfile: _profileTouched,
      name: _name.text,
      gender: _gender,
    );
    _exit();
  }

  Widget _skipRow(Color muted) {
    final l10n = AppLocalizations.of(context);
    // في الخطوة الأخيرة لا زر تخطٍّ أصلًا (لا معطّلًا مخفيًا يصل إليه
    // قارئ الشاشة أو التركيز)، مع بقاء الارتفاع حتى لا يقفز التخطيط.
    if (!OnboardingState.canSkip(_page)) {
      return const SizedBox(height: 48);
    }
    return SizedBox(
      height: 48,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ThalabSpacing.xl),
          child: TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _skip,
            child: Text(
              l10n.commonSkip,
              style: TextStyle(color: muted, fontWeight: ThalabType.semibold),
            ),
          ),
        ),
      ),
    );
  }

  /// عنوان الخطوة: يُعلن كعنوان (header) لقارئ الشاشة.
  Widget _title(String t) => Semantics(
        header: true,
        child: Text(
          t,
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 26, fontWeight: ThalabType.heavy, height: 1.4),
        ),
      );

  /// صفحة وسطية قابلة للتمرير: مع تكبير النص أو شاشة قصيرة تتمدد
  /// بدل أن تفيض، وتبقى في المنتصف عند توفر المساحة.
  Widget _centeredPage(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
        child: ConstrainedBox(
          constraints:
              BoxConstraints(minHeight: constraints.maxHeight - 24),
          child: Center(child: child),
        ),
      ),
    );
  }

  Widget _sub(String t, Color muted) => Text(
        t,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14.5, color: muted, height: 1.7, fontWeight: FontWeight.w500),
      );

  // 0) مرحباً
  Widget _welcomePage(Color muted) {
    final l10n = AppLocalizations.of(context);
    return _centeredPage(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FoxMascot(size: 170, mood: FoxMood.happy),
          const SizedBox(height: 30),
          FadeSlideIn(delay: const Duration(milliseconds: 200), child: _title(l10n.onboardingWelcomeTitle)),
          const SizedBox(height: 10),
          FadeSlideIn(
            delay: const Duration(milliseconds: 380),
            child: _sub(l10n.onboardingWelcomeSubtitle, muted),
          ),
          const SizedBox(height: 22),
          FadeSlideIn(
            delay: const Duration(milliseconds: 600),
            child: FoxSays(l10n.onboardingWelcomeFox),
          ),
        ],
      ),
    );
  }

  // 1) الأقسام
  Widget _featuresPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final items = [
      ('🕌', l10n.onboardingFeatureRafiqTitle, l10n.onboardingFeatureRafiqDesc),
      ('📸', l10n.onboardingFeatureGalleryTitle, l10n.onboardingFeatureGalleryDesc),
      ('🎧', l10n.onboardingFeatureAudioTitle, l10n.onboardingFeatureAudioDesc),
      ('🧰', l10n.onboardingFeatureMoreTitle, l10n.onboardingFeatureMoreDesc),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
      child: Column(
        children: [
          const FoxMascot(size: 84, mood: FoxMood.idle, showBadge: false),
          const SizedBox(height: 14),
          _title(l10n.onboardingFeaturesTitle),
          const SizedBox(height: 18),
          for (var i = 0; i < items.length; i++)
            FadeSlideIn(
              delay: Duration(milliseconds: 150 + i * 140),
              child: _featureCard(items[i].$1, items[i].$2, items[i].$3, muted),
            ),
        ],
      ),
    );
  }

  Widget _featureCard(String emoji, String title, String desc, Color muted) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            // الرمز زخرفة؛ عنوان القسم ووصفه يحملان المعنى.
            child: ExcludeSemantics(
                child: Icon(icon, size: 26, color: ThalabTheme.foxOrange)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 3),
                Text(desc, style: TextStyle(color: muted, fontSize: 12.5, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 2) عنك
  Widget _aboutPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(child: FoxMascot(size: 92, mood: _name.text.trim().isEmpty ? FoxMood.idle : FoxMood.happy)),
          const SizedBox(height: 14),
          Center(child: _title(l10n.onboardingAboutTitle)),
          const SizedBox(height: 22),
          Text(l10n.onboardingNameQuestion, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Semantics(
            label: l10n.onboardingNameQuestion,
            child: TextField(
            controller: _name,
            onChanged: (_) => setState(() => _profileTouched = true),
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.words,
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            decoration: InputDecoration(
              hintText: l10n.onboardingNameHint,
              filled: true,
              fillColor: theme.cardColor,
              prefixIcon: Icon(Icons.person_rounded, color: ThalabTheme.foxOrange),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: theme.dividerColor.withValues(alpha: 0.6)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: ThalabRadius.lgAll,
                borderSide: BorderSide(color: ThalabTheme.foxOrange, width: 1.6),
              ),
            ),
            ),
          ),
          const SizedBox(height: 20),
          Text(l10n.onboardingLanguageQuestion, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ValueListenableBuilder<Locale>(
            valueListenable: LocaleController.instance.locale,
            builder: (_, current, __) => Row(
              children: [
                Expanded(
                  child: _languageChoice(
                    l10n.settingsLanguageArabic,
                    current.languageCode != 'en',
                    () => LocaleController.instance
                        .setLocale(LocaleController.arabic),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _languageChoice(
                    l10n.settingsLanguageEnglish,
                    current.languageCode == 'en',
                    () => LocaleController.instance
                        .setLocale(LocaleController.english),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // صدق النطاق: الإنجليزية تجريبية وتغطي شاشات محدودة حتى الآن.
          Text(l10n.settingsLanguagePilotNote,
              style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
          const SizedBox(height: 20),
          Text(l10n.onboardingGenderQuestion, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _choice('👨', l10n.genderMale, _gender == UserGender.male, () => setState(() { _gender = UserGender.male; _profileTouched = true; }))),
              const SizedBox(width: 10),
              Expanded(child: _choice('👩', l10n.genderFemale, _gender == UserGender.female, () => setState(() { _gender = UserGender.female; _profileTouched = true; }))),
            ],
          ),
          const SizedBox(height: 20),
          Text(l10n.onboardingAppearance, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) => Row(
              children: [
                Expanded(
                  child: _themeCard(l10n.themeLight, false, mode == ThemeMode.light,
                      () => ThemeController.instance.setTheme(ThemeMode.light)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _themeCard(l10n.themeDark, true, mode == ThemeMode.dark,
                      () => ThemeController.instance.setTheme(ThemeMode.dark)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _themeCard(l10n.themeSystem,
                      ThemeController.instance.isDark, mode == ThemeMode.system,
                      () => ThemeController.instance.setTheme(ThemeMode.system)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(l10n.onboardingChoicesNote,
              style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
        ],
      ),
    );
  }

  /// اختيار لغة: حالة الاختيار معلنة لقارئ الشاشة، والتطبيق فوري
  /// ومحفوظ عبر [LocaleController] كما في الإعدادات.
  Widget _languageChoice(String label, bool selected, VoidCallback onTap) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.16)
              : theme.cardColor,
          borderRadius: ThalabRadius.lgAll,
          border: Border.all(
            color: selected
                ? ThalabTheme.foxOrange
                : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: ThalabType.bold,
            color: selected ? ThalabTheme.foxOrange : null,
          ),
        ),
      ),
    );
  }

  Widget _choice(String emoji, String label, bool selected, VoidCallback onTap) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? ThalabTheme.foxOrange : theme.cardColor,
          borderRadius: ThalabRadius.lgAll,
          border: Border.all(
            color: selected ? ThalabTheme.foxOrange : theme.dividerColor.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExcludeSemantics(
                child: Text(emoji, style: const TextStyle(fontSize: 20))),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: ThalabType.bold,
                  // onAccent لا الأبيض: تباين الأبيض فوق البرتقالي
                  // يفشل AA (انظر ThalabAccentPreset).
                  color: selected ? ThalabTheme.onAccent : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeCard(String label, bool dark, bool selected, VoidCallback onTap) {
    final bg = dark ? ThalabTheme.darkBackground : ThalabTheme.creamBackground;
    final card = dark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface;
    final line = dark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: ThalabRadius.xlAll,
          border: Border.all(
            color: selected ? ThalabTheme.foxOrange : line,
            width: selected ? 2.2 : 1,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: ThalabTheme.foxOrange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 36,
                    height: 6,
                    decoration: BoxDecoration(
                      color: line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: ThalabType.bold,
                fontSize: 13,
                color: dark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3) الأذونات
  Widget _permissionsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      child: Column(
        children: [
          const FoxMascot(size: 84, mood: FoxMood.praying),
          const SizedBox(height: 12),
          _title(l10n.onboardingPermissionsTitle),
          const SizedBox(height: 8),
          _sub(l10n.onboardingPermissionsSubtitle, muted),
          const SizedBox(height: 12),
          // بلا أنماط مظلمة: الاختيارية والمتابعة دون أي إذن مكتوبة
          // صراحة قبل الأزرار، لا مدفونة بعدها.
          Text(
            l10n.onboardingPermissionsOptionalNote,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 12.5, height: 1.6),
          ),
          const SizedBox(height: 16),
          _permRow(
            icon: Icons.location_on_rounded,
            title: l10n.onboardingPermLocationTitle,
            why: l10n.onboardingPermLocationWhy,
            granted: _locationOk,
            button: l10n.commonEnable,
            onTap: _askLocation,
          ),
          _permRow(
            icon: Icons.notifications_active_rounded,
            title: l10n.onboardingPermNotificationsTitle,
            why: l10n.onboardingPermNotificationsWhy,
            granted: _notifOk,
            button: l10n.commonEnable,
            onTap: _askNotif,
          ),
          _permRow(
            icon: Icons.battery_saver_rounded,
            title: l10n.onboardingPermBatteryTitle,
            why: l10n.onboardingPermBatteryWhy,
            granted: _batteryOk,
            button: l10n.onboardingPermBatteryButton,
            onTap: _askBattery,
          ),
          if (_needsAutoStart)
            _permRow(
              icon: Icons.rocket_launch_rounded,
              title: l10n.onboardingPermAutoStartTitle,
              why: l10n.onboardingPermAutoStartWhy,
              granted: _autoStartDone,
              button: l10n.onboardingPermAutoStartButton,
              onTap: _askAutoStart,
            ),
          const SizedBox(height: 8),
          Text(l10n.onboardingMicNote, style: TextStyle(color: muted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _permRow({
    required IconData icon,
    required String title,
    required String why,
    required bool granted,
    required String button,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    final l10n = AppLocalizations.of(context);
    const green = Color(0xFF16A34A);
    return AnimatedContainer(
      duration: ThalabMotion.effective(context, ThalabMotion.navIndicator),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: ThalabRadius.xlAll,
        border: Border.all(color: granted ? green.withValues(alpha: 0.6) : theme.dividerColor.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
              child: Icon(icon, size: 26, color: ThalabTheme.foxOrange)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text(why, style: TextStyle(color: muted, fontSize: 12, height: 1.45)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedSwitcher(
            duration:
                ThalabMotion.effective(context, ThalabMotion.navIndicator),
            child: granted
                ? Semantics(
                    key: const ValueKey('ok'),
                    label: l10n.onboardingPermActionLabel(
                        l10n.onboardingPermGranted, title),
                    child: const Icon(Icons.check_circle_rounded,
                        color: green, size: 28),
                  )
                // تسمية مميزة لكل زر («تفعيل: الإشعارات») بدل «تفعيل»
                // مكررة لا يعرف قارئ الشاشة صاحبها.
                : Semantics(
                    key: const ValueKey('btn'),
                    label: l10n.onboardingPermActionLabel(button, title),
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48)),
                      onPressed: onTap,
                      child: Text(button,
                          style: const TextStyle(
                              fontWeight: ThalabType.semibold)),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // 4) جاهز
  Widget _readyPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim().isEmpty ? l10n.onboardingReadyDefaultName : _name.text.trim();
    final done = [_notifOk, _batteryOk, _locationOk].where((e) => e).length;
    return Stack(
      children: [
        if (_page == _pages - 1) const Positioned.fill(child: FoxConfetti()),
        _centeredPage(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FoxMascot(size: 160, mood: FoxMood.happy),
              const SizedBox(height: 26),
              _title(l10n.onboardingReadyTitle(name)),
              const SizedBox(height: 10),
              _sub(
                done >= 2
                    ? l10n.onboardingReadyDone
                    : l10n.onboardingReadyPending,
                muted,
              ),
              const SizedBox(height: 18),
              FoxSays(l10n.onboardingReadyDua),
            ],
          ),
        ),
      ],
    );
  }
}
