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
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../core/user_gender.dart';
import '../../l10n/app_localizations.dart';
import 'onboarding_state.dart';

/// خطوات الترحيب بالترتيب الثابت:
/// مرحباً (+ اللغة والمظهر) ← الأقسام ← الاسم ← الأذونات واحدًا واحدًا ← جاهز.
///
/// الأذونات بالتتابع: كل إذن له شاشة ببيان سببه ووقت احتياجه، وزر
/// «تفعيل»، وزر «تخطي» في الشريط السفلي. لا إلزام بإذن للمتابعة.
/// الجنس لا يُطلب هنا (يُضبط في الإعدادات > الملف الشخصي)، والقيمة
/// المحفوظة تُعاد كما هي. في وضع [replay] تُعبَّأ القيم الحالية.
enum _Step { welcome, features, permissions, ready }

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

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  final PageController _pc = PageController();
  final TextEditingController _name = TextEditingController();
  int _page = 0;
  UserGender _gender = UserGender.male;

  /// لمس المستخدم الاسم فعلًا: التخطي بعدها يحفظه، وقبلها لا يمسح قيمة موجودة.
  bool _profileTouched = false;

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

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _profileTouched) return;
    setState(() {
      _name.text = (prefs.getString(OnboardingState.userNameKey) ?? '').trim();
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
      debugPrint('onboarding: $e');
    }
  }

  bool get _needsAutoStart {
    const brands = [
      'oppo', 'realme', 'oneplus', 'xiaomi', 'redmi', 'poco', 'vivo',
      'huawei', 'honor', 'samsung',
    ];
    return brands.any((b) => _device.contains(b));
  }

  /// الخطوات الحالية. التشغيل التلقائي يظهر فقط على الأجهزة التي تحتاجه.
  List<_Step> get _steps => const [
        _Step.welcome,
        _Step.features,
        _Step.permissions,
        _Step.ready,
      ];

  bool get _isLast => _page == _steps.length - 1;

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _go(int p) async {
    final target = p.clamp(0, _steps.length - 1);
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
    if (!_isLast) {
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

  /// تخطي الترحيب كله: يُحفظ الإتمام ويُفتح التطبيق. الأذونات تُطلب لاحقًا
  /// في سياقها (تشخيص الأذان) فلا يضيع المستخدم.
  Future<void> _skipAll() async {
    final prefs = await SharedPreferences.getInstance();
    await OnboardingState.markComplete(
      prefs,
      saveProfile: _profileTouched,
      name: _name.text,
      gender: _gender,
    );
    _exit();
  }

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

  // ---------------- البناء ----------------
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final muted = thalabMuted(context);
    final steps = _steps;
    final page = _page.clamp(0, steps.length - 1);

    return PopScope(
      canPop: page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && page > 0) _go(page - 1);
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
                _topRow(muted, page == steps.length - 1),
                Expanded(
                  child: PageView(
                    controller: _pc,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [
                      for (final s in steps) _pageFor(s, muted),
                    ],
                  ),
                ),
                _bottomBar(l10n, muted, steps.length, page),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageFor(_Step s, Color muted) => switch (s) {
        _Step.welcome => _welcomePage(muted),
        _Step.features => _featuresPage(muted),
        _Step.permissions => _permissionsPage(muted),
        _Step.ready => _readyPage(muted),
      };

  Widget _topRow(Color muted, bool isLast) {
    final l10n = AppLocalizations.of(context);
    // في الخطوة الأخيرة لا تخطٍّ؛ الارتفاع ثابت حتى لا يقفز التخطيط.
    if (isLast) return const SizedBox(height: 48);
    return SizedBox(
      height: 48,
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ThalabSpacing.xl),
          child: TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _skipAll,
            child: Text(
              l10n.commonSkip,
              style: TextStyle(color: muted, fontWeight: ThalabType.semibold),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(AppLocalizations l10n, Color muted, int total, int page) {
    final theme = Theme.of(context);
    final isLast = page == total - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          ThalabSpacing.mega, ThalabSpacing.md, ThalabSpacing.mega, ThalabSpacing.huge),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 72),
            child: page > 0
                ? TextButton(
                    style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: () => _go(page - 1),
                    child: Text(l10n.commonBack, style: TextStyle(color: muted)),
                  )
                : const SizedBox(height: 48),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              label: l10n.onboardingStepProgress(page + 1, total),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(total, (i) {
                    final active = i == page;
                    return AnimatedContainer(
                      duration:
                          ThalabMotion.effective(context, ThalabMotion.navItem),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: active
                            ? ThalabTheme.foxOrange
                            : theme.dividerColor.withValues(alpha: 0.6),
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
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: ThalabRadius.lgAll),
              ),
              onPressed: _next,
              child: Text(
                isLast
                    ? (widget.replay ? l10n.onboardingReplayDone : l10n.onboardingStartNow)
                    : l10n.commonNext,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: ThalabType.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- أدوات الشاشات ----------------
  Widget _title(String t) => Semantics(
        header: true,
        child: Text(
          t,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, fontWeight: ThalabType.heavy, height: 1.4),
        ),
      );

  Widget _sub(String t, Color muted) => Text(
        t,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14.5, color: muted, height: 1.7, fontWeight: FontWeight.w500),
      );

  /// صفحة وسطية قابلة للتمرير: تتمدد مع تكبير النص بدل أن تفيض.
  Widget _centeredPage(Widget child) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
            child: Center(child: child),
          ),
        ),
      );

  // ---------------- مرحباً + اللغة + المظهر ----------------
  Widget _welcomePage(Color muted) {
    final l10n = AppLocalizations.of(context);
    return _centeredPage(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FoxMascot(size: 150, mood: FoxMood.happy),
          const SizedBox(height: 22),
          FadeSlideIn(
              delay: const Duration(milliseconds: 200),
              child: _title(l10n.onboardingWelcomeTitle)),
          const SizedBox(height: 8),
          FadeSlideIn(
              delay: const Duration(milliseconds: 350),
              child: _sub(l10n.onboardingWelcomeSubtitle, muted)),
          const SizedBox(height: 20),
          _nameField(l10n),
          const SizedBox(height: 22),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(l10n.onboardingLanguageQuestion,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<Locale>(
            valueListenable: LocaleController.instance.locale,
            builder: (_, current, __) => Row(
              children: [
                Expanded(
                  child: _choiceTile(
                    l10n.settingsLanguageArabic,
                    current.languageCode != 'en',
                    () => LocaleController.instance.setLocale(LocaleController.arabic),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _choiceTile(
                    l10n.settingsLanguageEnglish,
                    current.languageCode == 'en',
                    () => LocaleController.instance.setLocale(LocaleController.english),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(l10n.settingsLanguagePilotNote,
                style: TextStyle(color: muted, fontSize: 12, height: 1.5)),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(l10n.onboardingAppearance,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) => Row(
              children: [
                Expanded(
                  child: _themeTile(ThemeMode.light, l10n.themeLight, mode == ThemeMode.light,
                      () => ThemeController.instance.setTheme(ThemeMode.light)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _themeTile(ThemeMode.dark, l10n.themeDark, mode == ThemeMode.dark,
                      () => ThemeController.instance.setTheme(ThemeMode.dark)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _themeTile(ThemeMode.system, l10n.themeSystem, mode == ThemeMode.system,
                      () => ThemeController.instance.setTheme(ThemeMode.system)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- الأقسام ----------------
  Widget _featuresPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final items = [
      (Icons.auto_stories_rounded, l10n.onboardingFeatureRafiqTitle, l10n.onboardingFeatureRafiqDesc),
      (Icons.photo_library_rounded, l10n.onboardingFeatureGalleryTitle, l10n.onboardingFeatureGalleryDesc),
      (Icons.headphones_rounded, l10n.onboardingFeatureAudioTitle, l10n.onboardingFeatureAudioDesc),
      (Icons.grid_view_rounded, l10n.onboardingFeatureMoreTitle, l10n.onboardingFeatureMoreDesc),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
      child: Column(
        children: [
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

  Widget _featureCard(IconData icon, String title, String desc, Color muted) {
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
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: ThalabTheme.foxOrange),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 3),
                Text(desc, style: TextStyle(color: muted, fontSize: 12.5, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nameField(AppLocalizations l10n) {
    final theme = Theme.of(context);
    return Semantics(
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
    );
  }

  // ---------------- الأذونات: شاشة واحدة، الإذن التالي يظهر تلقائيًا ----------------
  /// الترتيب: الموقع للصلاة، ثم الإشعارات، ثم البطارية، ثم التشغيل التلقائي عند الحاجة.
  List<_PermSpec> _specs(AppLocalizations l10n) => [
        _PermSpec(
          icon: Icons.location_on_rounded,
          title: l10n.onboardingPermLocationTitle,
          why: l10n.onboardingPermLocationWhy,
          granted: _locationOk,
          button: l10n.commonEnable,
          onTap: _askLocation,
          bulk: true,
        ),
        _PermSpec(
          icon: Icons.notifications_active_rounded,
          title: l10n.onboardingPermNotificationsTitle,
          why: l10n.onboardingPermNotificationsWhy,
          granted: _notifOk,
          button: l10n.commonEnable,
          onTap: _askNotif,
          bulk: true,
        ),
        _PermSpec(
          icon: Icons.battery_saver_rounded,
          title: l10n.onboardingPermBatteryTitle,
          why: l10n.onboardingPermBatteryWhy,
          granted: _batteryOk,
          button: l10n.onboardingPermBatteryButton,
          onTap: _askBattery,
        ),
        if (_needsAutoStart)
          _PermSpec(
            icon: Icons.rocket_launch_rounded,
            title: l10n.onboardingPermAutoStartTitle,
            why: l10n.onboardingPermAutoStartWhy,
            granted: _autoStartDone,
            button: l10n.onboardingPermAutoStartButton,
            onTap: _askAutoStart,
          ),
      ];

  /// تفعيل دفعة واحدة: الموقع والإشعارات فقط (حوار النظام). البطارية
  /// والتشغيل التلقائي يفتحان شاشة إعدادات فيُفعَّلان فرادى.
  Future<void> _enableAll(List<_PermSpec> pending) async {
    for (final s in pending.where((s) => s.bulk)) {
      await s.onTap();
    }
  }

  Widget _permissionsPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final specs = _specs(l10n);
    final pending = specs.where((s) => !s.granted).toList();
    final current = pending.isEmpty ? null : pending.first;
    final bulkPending = pending.where((s) => s.bulk).length;
    final index = current == null ? specs.length : specs.indexOf(current) + 1;

    return _centeredPage(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.onboardingStepProgress(index, specs.length),
            style: TextStyle(color: muted, fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navIndicator),
            child: current == null
                ? _permDone()
                : _permCard(current, l10n, muted, key: ValueKey(current.title)),
          ),
          const SizedBox(height: 22),
          if (current != null && bulkPending > 1)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(180, 48),
                shape: RoundedRectangleBorder(borderRadius: ThalabRadius.lgAll),
              ),
              onPressed: () => _enableAll(pending),
              child: Text(l10n.onboardingEnableAll,
                  style: const TextStyle(fontWeight: ThalabType.bold)),
            ),
          const SizedBox(height: 16),
          Text(l10n.onboardingPermissionsOptionalNote,
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 12, height: 1.6)),
        ],
      ),
    );
  }

  Widget _permCard(_PermSpec s, AppLocalizations l10n, Color muted, {Key? key}) {
    return Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 96,
          height: 96,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(s.icon, size: 44, color: ThalabTheme.foxOrange),
        ),
        const SizedBox(height: 22),
        _title(s.title),
        const SizedBox(height: 10),
        _sub(s.why, muted),
        const SizedBox(height: 22),
        Semantics(
          label: l10n.onboardingPermActionLabel(s.button, s.title),
          child: FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
            onPressed: s.onTap,
            child: Text(s.button, style: const TextStyle(fontWeight: ThalabType.semibold)),
          ),
        ),
      ],
    );
  }

  Widget _permDone() {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('done'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 72),
        const SizedBox(height: 16),
        _title(l10n.onboardingPermGranted),
      ],
    );
  }

  // ---------------- جاهز ----------------
  Widget _readyPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim().isEmpty ? l10n.onboardingReadyDefaultName : _name.text.trim();
    final done = [_notifOk, _batteryOk, _locationOk].where((e) => e).length;
    return Stack(
      children: [
        _centeredPage(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FoxMascot(size: 150, mood: FoxMood.happy),
              const SizedBox(height: 24),
              _title(l10n.onboardingReadyTitle(name)),
              const SizedBox(height: 10),
              _sub(done >= 2 ? l10n.onboardingReadyDone : l10n.onboardingReadyPending, muted),
              const SizedBox(height: 18),
              FoxSays(l10n.onboardingReadyDua),
            ],
          ),
        ),
      ],
    );
  }

  /// اختيار اللغة: بطاقة بأيقونة وعلامة صح، الاسم بلغته نفسها.
  Widget _choiceTile(String label, bool selected, VoidCallback onTap) {
    final theme = Theme.of(context);
    final accent = ThalabTheme.foxOrange;
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.12) : theme.cardColor,
          borderRadius: ThalabRadius.lgAll,
          border: Border.all(
            color: selected ? accent : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.language_rounded,
                size: 20, color: selected ? accent : theme.hintColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: ThalabType.bold,
                  color: selected ? accent : null,
                ),
              ),
            ),
            AnimatedOpacity(
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              opacity: selected ? 1 : 0,
              child: Icon(Icons.check_circle_rounded, size: 20, color: accent),
            ),
          ],
        ),
      ),
    );
  }

  /// بطاقة مظهر بمعاينة مصغّرة: فاتح، ليلي، أو نصف/نصف للنظام.
  Widget _themeTile(ThemeMode mode, String label, bool selected, VoidCallback onTap) {
    final theme = Theme.of(context);
    final accent = ThalabTheme.foxOrange;
    final light = ThalabTheme.creamBackground;
    final dark = ThalabTheme.darkBackground;
    // الشريط مرن (Expanded) لا عرض ثابت: مع تكبير النص أو نصف البطاقة
    // الضيق لا يفيض الصف.
    Widget bar(Color c) => Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
          ),
        );
    Widget preview(Color bg, Color line) => Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Row(
            children: [
              bar(line),
              const SizedBox(width: 6),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
            ],
          ),
        );
    final Widget thumb = switch (mode) {
      ThemeMode.light => preview(light, const Color(0xFFBFB6AA)),
      ThemeMode.dark => preview(dark, const Color(0xFF3A3F4A)),
      ThemeMode.system => ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Row(
            children: [
              Expanded(child: preview(light, const Color(0xFFBFB6AA))),
              Expanded(child: preview(dark, const Color(0xFF3A3F4A))),
            ],
          ),
        ),
    };
    return PressableScale(
      onTap: onTap,
      semanticLabel: label,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: ThalabRadius.lgAll,
          border: Border.all(
            color: selected ? accent : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 44, child: thumb),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: ThalabType.bold,
                color: selected ? accent : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// وصف إذن واحد في شاشة الأذونات.
class _PermSpec {
  final IconData icon;
  final String title;
  final String why;
  final bool granted;
  final String button;
  final Future<void> Function() onTap;
  final bool bulk;
  const _PermSpec({
    required this.icon,
    required this.title,
    required this.why,
    required this.granted,
    required this.button,
    required this.onTap,
    this.bulk = false,
  });
}
