import 'dart:async';

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/adhan_sounds.dart';
import '../../core/motion.dart';
import '../../core/muezzin_catalog.dart';
import '../../core/prayer_calc.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../more/vault2/vault2_picker.dart';

/// مركز الإشعارات الموحد: كل تنبيهات رفيق في مكان واحد.
/// يقرأ ويكتب نفس مفاتيح SharedPreferences اللي بتقراها الجدولة، فمفيش نسخ متكررة.
///
/// أعلى الشاشة بطاقة حالة صريحة (إذن الإشعارات، دقة التذكيرات،
/// استثناء البطارية، عدم الإزعاج، عدد المجدول، الموقع المستخدم):
/// قبل كده كانت المفاتيح تظهر مفعّلة حتى لو النظام مانع الإشعارات
/// أصلًا، فالأذان يغيب من غير ما المستخدم يعرف السبب. دي كمان شاشة
/// «تشخيص الأذان» اللي وعدت بها شاشة الترحيب.
class NotificationsHubScreen extends StatefulWidget {
  const NotificationsHubScreen({super.key});

  @override
  State<NotificationsHubScreen> createState() => _NotificationsHubScreenState();
}

class _PrayerSpec {
  final String key;
  final IconData icon;
  final Color color;
  const _PrayerSpec(this.key, this.icon, this.color);
}

class _NotificationsHubScreenState extends State<NotificationsHubScreen>
    with WidgetsBindingObserver {
  static final List<_PrayerSpec> _prayers = [
    _PrayerSpec('fajr', Icons.wb_twilight_rounded, Color(0xFF76685D)),
    _PrayerSpec('dhuhr', Icons.wb_sunny_rounded, Color(0xFFD59A2A)),
    _PrayerSpec('asr', Icons.wb_sunny_outlined, const Color(0xFFB83A18)),
    _PrayerSpec('maghrib', Icons.nights_stay_outlined, Color(0xFFB83A18)),
    _PrayerSpec('isha', Icons.dark_mode_rounded, Color(0xFF78836A)),
  ];
  static const List<int> _beforeOptions = [0, 5, 10, 15, 30];
  static const List<int> _afterOptions = [0, 10, 15, 20, 25];

  bool _followRinger = true;
  final Map<String, bool> _adhan = {};
  final Map<String, String> _muezzin = {};
  final Map<String, int> _before = {};
  final Map<String, int> _after = {};
  final Map<String, int> _strength = {};
  final Map<String, bool> _vibrate = {};
  bool _fajrSpecial = false;
  bool _afterPrayer = true;
  int _afterPrayerMins = 5;
  bool _dailyDhikr = true;
  int _dhikrH = 7, _dhikrM = 0;
  bool _ramadanNotif = true;
  bool _tasbihGoalNotif = true;
  bool _rafiqiDaily = true;
  int _rafiqiH = 7, _rafiqiM = 30;
  bool _quietHours = false;
  int _quietH = 23, _quietM = 0;

  bool _azkarMorning = true;
  bool _azkarEvening = true;
  bool _azkarSleep = true;
  bool _wird = true;
  bool _hijriEvents = true;
  int _mH = 6,
      _mM = 30,
      _eH = 17,
      _eM = 30,
      _sH = 22,
      _sM = 30,
      _wH = 20,
      _wM = 0;

  String? _previewing;
  int _volumePct = 100;

  /// الأصوات المتاحة على الجهاز: الافتراضي دايمًا، زائد
  /// المستوردة الموجودة ملفاتها.
  Set<String> _available = {AdhanSounds.defaultId};
  bool _migrationNoticeShown = false;

  /// أصوات الأذان المستوردة من المستخدم وحجم كل الأصوات على الجهاز.
  List<UserAdhanSound> _userSounds = const [];
  int _soundsStorageBytes = 0;
  bool _importingUserSound = false;
  PrayerTimes? _pt;
  PrayerTimes? _ptTomorrow;
  Timer? _ticker;

  /// تشخيص النظام (أذونات/بطارية/مجدول) — null لحد أول قراءة.
  Map<String, dynamic>? _diag;
  String? _locName;
  bool _locIsDefault = false;

  @override
  void initState() {
    super.initState();
    // أصوات مستوردة معروفة من تحميل سابق تظهر فورًا بلا وميض،
    // ثم _refreshAvailable يتحقق من القرص ويحدّث.
    _userSounds = UserAdhanSounds.cached;
    _available = {
      AdhanSounds.defaultId,
      ..._userSounds.map((u) => u.id),
    };
    WidgetsBinding.instance.addObserver(this);
    _load();
    _refreshDiagnostics();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    if (_previewing != null) {
      RafiqNotificationsService.instance.nativeAction('stop');
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // الرجوع من إعدادات النظام (منح إذن/استثناء بطارية) لازم ينعكس
    // فورًا في بطاقة الحالة، وإلا تفضل تعرض «مقفول» بعد ما اتفتح.
    if (state == AppLifecycleState.resumed) {
      _load();
      _refreshDiagnostics();
    }
  }

  Future<void> _refreshDiagnostics() async {
    final diag = await RafiqNotificationsService.instance.diagnostics();
    if (mounted) setState(() => _diag = diag);
  }

  Future<void> _load() async {
    // هجرة اختيار قديم من التسجيلات المزالة قبل قراءته، وإشعار مرة
    // واحدة يشرح السبب إن حصلت هجرة فعلًا.
    await AdhanSounds.migrateRemovedSelections();
    // حذف ملفات القديم المنزَّلة بلا انتظار: IO قرص لا يعلّق الشاشة.
    unawaited(AdhanSounds.deleteLegacyFiles());
    final prefs = await SharedPreferences.getInstance();
    if (!_migrationNoticeShown &&
        (prefs.getBool(AdhanSounds.migrationNoticeKey) ?? false)) {
      _migrationNoticeShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final l10n = AppLocalizations.of(context);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.adhanMigrationNoticeTitle),
            content: Text(l10n.adhanMigrationNoticeBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.adhanMigrationNoticeOk),
              ),
            ],
          ),
        );
        await prefs.setBool(AdhanSounds.migrationNoticeKey, false);
      });
    }
    if (!mounted) return;
    setState(() {
      // لا مفتاح يفعّل الكل (التصميم المعتمد): المفتاح القديم يُفتح
      // مرة واحدة حتى تحكم مفاتيح كل صلاة وحدها في الجدولة.
      if (!(prefs.getBool('notif_master_enabled') ?? true)) {
        prefs.setBool('notif_master_enabled', true);
      }
      _followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
      for (final p in _prayers) {
        final k = p.key;
        _adhan[k] = prefs.getBool('prayer_notif_${k}_adhan') ?? true;
        // الافتراضي تنبيه النظام القياسي.
        _muezzin[k] =
            prefs.getString('prayer_muezzin_$k') ?? AdhanSounds.defaultId;
        _before[k] =
            prefs.getInt('prayer_notif_${k}_before') ?? (k == 'fajr' ? 15 : 10);
        _after[k] =
            prefs.getInt('prayer_notif_${k}_after') ?? (k == 'fajr' ? 20 : 15);
        _strength[k] = prefs.getInt('prayer_notif_${k}_strength') ?? 1;
        _vibrate[k] = prefs.getBool('prayer_notif_${k}_vibrate') ?? false;
      }
      _azkarMorning = prefs.getBool('notif_azkar_morning') ?? true;
      _azkarEvening = prefs.getBool('notif_azkar_evening') ?? true;
      _azkarSleep = prefs.getBool('notif_azkar_sleep') ?? true;
      _wird = prefs.getBool('notif_quran_wird') ?? true;
      _hijriEvents = prefs.getBool('notif_hijri_events') ?? true;
      _mH = prefs.getInt('notif_morning_hour') ?? 6;
      _mM = prefs.getInt('notif_morning_min') ?? 30;
      _eH = prefs.getInt('notif_evening_hour') ?? 17;
      _eM = prefs.getInt('notif_evening_min') ?? 30;
      _sH = prefs.getInt('notif_sleep_hour') ?? 22;
      _sM = prefs.getInt('notif_sleep_min') ?? 30;
      _wH = prefs.getInt('notif_wird_hour') ?? 20;
      _wM = prefs.getInt('notif_wird_min') ?? 0;
      _fajrSpecial = prefs.getBool('notif_fajr_special') ?? false;
      _afterPrayer = prefs.getBool('notif_after_prayer') ?? true;
      _afterPrayerMins = prefs.getInt('notif_after_prayer_mins') ?? 5;
      _dailyDhikr = prefs.getBool('notif_daily_dhikr') ?? true;
      _dhikrH = prefs.getInt('notif_daily_dhikr_hour') ?? 7;
      _dhikrM = prefs.getInt('notif_daily_dhikr_min') ?? 0;
      _ramadanNotif = prefs.getBool('notif_ramadan') ?? true;
      _tasbihGoalNotif = prefs.getBool('notif_tasbih_goal') ?? true;
      _rafiqiDaily = prefs.getBool('notif_rafiqi_daily') ?? true;
      _rafiqiH = prefs.getInt('notif_rafiqi_hour') ?? 7;
      _rafiqiM = prefs.getInt('notif_rafiqi_min') ?? 30;
      _quietHours = prefs.getBool('notif_quiet_hours') ?? false;
      _quietH = prefs.getInt('notif_quiet_hour') ?? 23;
      _quietM = prefs.getInt('notif_quiet_min') ?? 0;
      _volumePct = prefs.getInt('adhan_volume_pct') ?? 100;
      _locName = prefs.getString('saved_loc_name');
      _locIsDefault = prefs.getDouble('saved_lat') == null &&
          prefs.getDouble('prayer_lat') == null;
    });
    _recalcTimes(prefs);
    await _refreshAvailable();
  }

  void _recalcTimes(SharedPreferences prefs) {
    // نفس سلسلة البدائل في خدمة الجدولة، حتى لا تعرض الشاشة مواقيت
    // موقع بينما الأذان مجدول على موقع آخر.
    final lat = prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng = prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final params = prayerParamsFor(lat, lng);
    final now = DateTime.now();
    final pt = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(now),
      params,
    );
    final tomorrow = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(DateTime(now.year, now.month, now.day + 1)),
      params,
    );
    if (mounted) {
      setState(() {
        _pt = pt;
        _ptTomorrow = tomorrow;
      });
    }
  }

  Map<String, DateTime>? _timesMap([PrayerTimes? source]) {
    final pt = source ?? _pt;
    if (pt == null) return null;
    return {
      'fajr': pt.fajr,
      'dhuhr': pt.dhuhr,
      'asr': pt.asr,
      'maghrib': pt.maghrib,
      'isha': pt.isha,
    };
  }

  /// مفتاح الصلاة الجاية (حتى لو أذانها متوقف)، أو null لو مفيش مواقيت.
  String? _nextPrayerKey() {
    final times = _timesMap();
    if (times == null) return null;
    final now = DateTime.now();
    for (final p in _prayers) {
      if (times[p.key]!.isAfter(now)) return p.key;
    }
    return 'fajr';
  }

  String _prayerName(AppLocalizations l10n, String key) => switch (key) {
        'fajr' => l10n.prayerFajr,
        'dhuhr' => l10n.prayerDhuhr,
        'asr' => l10n.prayerAsr,
        'maghrib' => l10n.prayerMaghrib,
        'isha' => l10n.prayerIsha,
        _ => key,
      };

  String _nextAdhanLine(AppLocalizations l10n) {
    final times = _timesMap();
    if (times == null) return l10n.notifActiveCount('$_activePrayers');
    final now = DateTime.now();
    for (final p in _prayers) {
      if (_adhan[p.key] != true) continue;
      final t = times[p.key]!;
      if (t.isAfter(now)) {
        final diff = t.difference(now);
        final h = diff.inHours;
        final m = diff.inMinutes % 60;
        final rel = h > 0
            ? l10n.notifInHoursMinutes('$h', '$m')
            : l10n.notifInMinutes('$m');
        return l10n.notifNextAdhan(
          _prayerName(l10n, p.key),
          _timeLabel(l10n, t.hour, t.minute),
          rel,
        );
      }
    }
    if (_activePrayers == 0) return l10n.notifAllAdhanOff;
    final first = _prayers.firstWhere((p) => _adhan[p.key] == true);
    final tomorrowTimes = _timesMap(_ptTomorrow);
    final t = tomorrowTimes?[first.key];
    if (t == null) return l10n.notifActiveCount('$_activePrayers');
    return l10n.notifNextAdhanTomorrow(
      _prayerName(l10n, first.key),
      _timeLabel(l10n, t.hour, t.minute),
    );
  }

  /// يحفظ قيمة ثم يعيد جدولة كل التنبيهات فوراً، إلا لو [resync] مقفولة
  /// (مستوى الصوت يقرأه النظام الأصلي لحظة التشغيل، فإعادة جدولة
  /// 30 يومًا عند كل تحريك للمنزلق هدر بلا أثر).
  Future<void> _save(String key, Object value, {bool resync = true}) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    }
    if (resync) {
      await RafiqNotificationsService.instance.resyncFromSavedLocation();
      await _refreshDiagnostics();
    }
  }

  int get _activePrayers => _prayers.where((p) => _adhan[p.key] == true).length;

  String _nameOf(String muezzinId) {
    for (final m in RafiqNotificationsService.muezzinOptions) {
      if (m.id == muezzinId) return m.nameFor(AppLocalizations.of(context));
    }
    return AdhanSounds.nameOf(muezzinId);
  }

  String _timeLabel(AppLocalizations l10n, int h, int m) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? l10n.notifAm : l10n.notifPm}';
  }

  Future<void> _refreshAvailable() async {
    final user = await UserAdhanSounds.load(force: true);
    final set = await AdhanSounds.available();
    final storage = await AdhanSounds.importedBytes();
    if (mounted) {
      setState(() {
        _userSounds = user;
        _available = set;
        _soundsStorageBytes = storage;
      });
    }
  }

  /// خيارات صوت الأذان لصلاة: الافتراضي، كتالوج المؤذنين (25 لأي
  /// صلاة + 5 فجر تظهر في تخصيص الفجر فقط)، وأصوات المستخدم.
  /// مدخل كتالوج بلا ملف مربوط اختياره محفوظ لكن تشغيله يرجع
  /// لتنبيه النظام — يُقال ذلك في ملاحظته، بلا معاينة وهمية.
  List<MuezzinOption> _muezzinOptions(AppLocalizations l10n, String prayerKey) {
    final arabic = l10n.localeName.startsWith('ar');
    return [
      ...RafiqNotificationsService.muezzinOptions,
      for (final e in MuezzinCatalog.forPrayer(prayerKey))
        MuezzinOption(
          e.id,
          nameOverride: e.nameFor(arabic),
          noteOverride: _linkedSound(e.id) != null
              ? l10n.notifCatalogLinked(_linkedSound(e.id)!.name)
              : '${e.countryFor(arabic)} • ${l10n.notifCatalogNoFile}',
        ),
      for (final u in _userSounds)
        MuezzinOption(
          u.id,
          nameOverride: u.name,
          noteOverride: l10n.notifUserSoundOptionNote(
            _formatSize(l10n, u.bytes),
          ),
        ),
    ];
  }

  UserAdhanSound? _linkedSound(String catalogId) {
    for (final u in _userSounds) {
      if (u.catalogId == catalogId) return u;
    }
    return null;
  }

  /// اختيار مؤذن كتالوج: عام لكل الصلوات، وفجر فقط للفجر وحده.
  Future<void> _selectCatalog(MuezzinCatalogEntry e) async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    for (final prayer in _prayers) {
      if (e.fajrOnly && prayer.key != 'fajr') continue;
      _muezzin[prayer.key] = e.id;
      await prefs.setString('prayer_muezzin_${prayer.key}', e.id);
    }
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
    await _refreshDiagnostics();
    if (!mounted) return;
    setState(() {});
    if (_linkedSound(e.id) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.notifCatalogChosen(
            e.nameFor(l10n.localeName.startsWith('ar')),
          )),
        ),
      );
    }
  }

  String _formatSize(AppLocalizations l10n, int bytes) {
    if (bytes >= 1024 * 1024) {
      return l10n.notifSizeMb((bytes / (1024 * 1024)).toStringAsFixed(1));
    }
    if (bytes >= 1024) {
      return l10n.notifSizeKb((bytes / 1024).toStringAsFixed(0));
    }
    return l10n.notifSizeBytes('$bytes');
  }

  String _userSoundError(AppLocalizations l10n, Object e) {
    if (e is Vault2PickerException && e.code == 'too_large') {
      return l10n.notifUserSoundErrTooLarge(
        '${UserAdhanSounds.maxBytes ~/ (1024 * 1024)}',
      );
    }
    if (e is UserAdhanException) {
      return switch (e.error) {
        UserAdhanError.unsupportedType => l10n.notifUserSoundErrUnsupported,
        UserAdhanError.tooLarge => l10n.notifUserSoundErrTooLarge(
            '${UserAdhanSounds.maxBytes ~/ (1024 * 1024)}',
          ),
        UserAdhanError.tooSmall => l10n.notifUserSoundErrTooSmall,
        UserAdhanError.tooMany => l10n.notifUserSoundErrTooMany(
            '${UserAdhanSounds.maxCount}',
          ),
        UserAdhanError.emptyName => l10n.notifUserSoundErrEmptyName,
        UserAdhanError.notFound ||
        UserAdhanError.copyFailed =>
          l10n.notifUserSoundErrFailed,
      };
    }
    return l10n.notifUserSoundErrFailed;
  }

  /// استيراد صوت أذان خاص عبر نافذة ملفات النظام (SAF بلا صلاحية
  /// تخزين)، ثم نسخة داخل تخزين التطبيق — الأصل على الجهاز لا يُمس.
  Future<void> _importUserSound({String? catalogId}) async {
    if (_importingUserSound) return;
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    setState(() => _importingUserSound = true);
    List<Vault2PickedFile> picked = const [];
    try {
      picked = await Vault2Picker.pick(
        imagesOnly: false,
        multiple: false,
        mimeType: 'audio/*',
        maxBytes: UserAdhanSounds.maxBytes,
      );
      if (picked.isEmpty || !mounted) return;
      final file = picked.first;
      final sound = await UserAdhanSounds.importFile(
        sourcePath: file.path,
        originalName: file.name,
        mime: file.mime,
        fallbackName: l10n.notifUserSoundDefaultName,
        catalogId: catalogId,
      );
      await _refreshAvailable();
      // ربط بكتالوج = اختياره فورًا (فجر فقط للفجر) وإعادة جدولة.
      final entry = catalogId == null ? null : MuezzinCatalog.byId(catalogId);
      if (entry != null) await _selectCatalog(entry);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notifUserSoundImported(sound.name))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_userSoundError(l10n, e))));
    } finally {
      await Vault2Picker.cleanup(picked);
      if (mounted) setState(() => _importingUserSound = false);
    }
  }

  Future<void> _renameUserSound(UserAdhanSound sound) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: sound.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.notifUserSoundRenameTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: UserAdhanSounds.maxNameLength,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.notifUserSoundRenameTitle,
          ),
          onSubmitted: (v) => Navigator.of(dialogCtx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(controller.text),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || !mounted) return;
    try {
      final renamed = await UserAdhanSounds.rename(sound.id, newName);
      await _refreshAvailable();
      // الاسم الجديد لازم يوصل لنص إشعارات الأذان المجدولة.
      await RafiqNotificationsService.instance.resyncFromSavedLocation();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notifUserSoundRenamed(renamed.name))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_userSoundError(l10n, e))));
    }
  }

  Future<void> _deleteUserSound(UserAdhanSound sound) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.notifUserSoundDeleteTitle(sound.name)),
        content: Text(l10n.notifUserSoundDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_previewing == sound.id) {
      await RafiqNotificationsService.instance.nativeAction('stop');
      if (mounted) setState(() => _previewing = null);
    }
    await UserAdhanSounds.delete(sound.id);
    // أي صلاة كانت تستخدمه ترجع للافتراضي صراحة، لا اختيار معلّق.
    final prefs = await SharedPreferences.getInstance();
    for (final prayer in _prayers) {
      if (_muezzin[prayer.key] == sound.id) {
        _muezzin[prayer.key] = AdhanSounds.defaultId;
        await prefs.setString(
          'prayer_muezzin_${prayer.key}',
          AdhanSounds.defaultId,
        );
      }
    }
    await _refreshAvailable();
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.notifSoundDeleted(sound.name))));
  }

  Widget _soundsCard(AppLocalizations l10n) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.notifSoundsIntro,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.6,
              color: thalabMuted(context),
            ),
          ),
          const Divider(height: 24),
          Text(
            l10n.notifUserSoundsTitle,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.notifUserSoundsIntro,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.6,
              color: thalabMuted(context),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _importingUserSound ? null : () => _importUserSound(),
              icon: _importingUserSound
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.audio_file_rounded),
              label: Text(
                l10n.notifUserSoundImport,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          for (final u in _userSounds) _userSoundTile(l10n, u),
          const SizedBox(height: 8),
          Text(
            l10n.notifSoundsStorageTotal(
              _formatSize(l10n, _soundsStorageBytes),
            ),
            style: TextStyle(fontSize: 11, color: thalabMuted(context)),
          ),
          const Divider(height: 28),
          Text(
            l10n.notifCatalogTitle,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.notifCatalogIntro,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.6,
              color: thalabMuted(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.notifCatalogGeneral,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          for (final e in MuezzinCatalog.general) _catalogTile(l10n, e),
          const SizedBox(height: 8),
          Text(
            l10n.notifCatalogFajrOnly,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          for (final e in MuezzinCatalog.fajrOnlyEntries) _catalogTile(l10n, e),
        ],
      ),
    );
  }

  Widget _catalogTile(AppLocalizations l10n, MuezzinCatalogEntry e) {
    final arabic = l10n.localeName.startsWith('ar');
    final linked = _linkedSound(e.id);
    final selected = e.fajrOnly
        ? _muezzin['fajr'] == e.id
        : _prayers.every((p) => _muezzin[p.key] == e.id);
    final previewing = _previewing == e.id;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFB83A18).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              e.fajrOnly
                  ? Icons.wb_twilight_rounded
                  : Icons.record_voice_over_rounded,
              size: 18,
              color: const Color(0xFFB83A18),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.nameFor(arabic),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  linked != null
                      ? '${e.countryFor(arabic)} • '
                          '${l10n.notifCatalogLinked(linked.name)}'
                      : '${e.countryFor(arabic)} • '
                          '${l10n.notifCatalogNoFile}',
                  style: TextStyle(fontSize: 11, color: thalabMuted(context)),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: selected ? null : () => _selectCatalog(e),
                      child: Text(
                        selected
                            ? l10n.notifCatalogSelected
                            : e.fajrOnly
                                ? l10n.notifCatalogSelectFajr
                                : l10n.notifCatalogSelectAll,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: _importingUserSound
                          ? null
                          : () => _importUserSound(catalogId: e.id),
                      icon: const Icon(Icons.audio_file_rounded, size: 16),
                      label: Text(
                        l10n.notifCatalogImportLink,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    // معاينة فقط عند وجود ملف مربوط فعلًا.
                    if (linked != null)
                      IconButton(
                        tooltip: previewing
                            ? l10n.notifPreviewStop
                            : l10n.notifPreviewListen,
                        onPressed: () =>
                            _previewMuezzin(e.fajrOnly ? 'fajr' : '', e.id),
                        icon: Icon(
                          previewing
                              ? Icons.stop_circle_rounded
                              : Icons.play_circle_outline_rounded,
                          size: 22,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _userSoundTile(AppLocalizations l10n, UserAdhanSound u) {
    final previewing = _previewing == u.id;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFB83A18).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.person_rounded,
              size: 18,
              color: const Color(0xFFB83A18),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  u.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  l10n.notifUserSoundNote(_formatSize(l10n, u.bytes)),
                  style: TextStyle(fontSize: 11, color: thalabMuted(context)),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: previewing
                ? l10n.notifPreviewStop
                : l10n.notifUserSoundPreviewTooltip(u.name),
            onPressed: () => _previewMuezzin('', u.id),
            icon: Icon(
              previewing
                  ? Icons.stop_circle_rounded
                  : Icons.play_circle_outline_rounded,
              size: 22,
            ),
          ),
          IconButton(
            tooltip: l10n.notifUserSoundRenameTooltip(u.name),
            onPressed: () => _renameUserSound(u),
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
          IconButton(
            tooltip: l10n.notifSoundDeleteTooltip(u.name),
            onPressed: () => _deleteUserSound(u),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Future<void> _previewMuezzin(String key, String muezzinId) async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    if (_previewing == muezzinId) {
      await RafiqNotificationsService.instance.nativeAction('stop');
      setState(() => _previewing = null);
      return;
    }
    // لا معاينة وهمية: اختيار بلا تسجيل على الجهاز (كتالوج غير
    // مربوط مثلًا) لا يُشغِّل صوتًا آخر على أنه صوته؛ نقول السبب.
    if (!_available.contains(muezzinId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.notifCatalogPreviewUnavailable)),
      );
      return;
    }
    final playId = await AdhanSounds.resolvedId(muezzinId);
    final ok = await RafiqNotificationsService.instance.nativeAction(
      'playNow',
      {
        'title': l10n.notifPreviewListen,
        'body': _nameOf(muezzinId),
        'muezzin': nativeMuezzinArg(muezzinId, playId),
        'followRinger': false,
        'strength': key.isEmpty ? 1 : (_strength[key] ?? 1),
        'vibrate': key.isEmpty ? false : (_vibrate[key] ?? false),
      },
    );
    if (!mounted) return;
    setState(() => _previewing = ok ? muezzinId : null);
  }

  Future<void> _pickTime(
    String hKey,
    String mKey,
    int h,
    int m,
    void Function(int, int) apply,
  ) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: h, minute: m),
      helpText: l10n.notifPickTimeHelp,
      cancelText: l10n.commonCancel,
      confirmText: l10n.commonSave,
    );
    if (picked == null || !mounted) return;
    setState(() => apply(picked.hour, picked.minute));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(hKey, picked.hour);
    await prefs.setInt(mKey, picked.minute);
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
    await _refreshDiagnostics();
  }

  // ---------------------------------------------------------------- UI

  Widget _sectionTitle(String emoji, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ExcludeSemantics(
            child: Text(emoji, style: const TextStyle(fontSize: 15)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFB83A18).withValues(alpha: 0.35),
                    const Color(0xFFB83A18).withValues(alpha: 0),
                  ],
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child, EdgeInsetsGeometry? padding}) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.dividerColor),
      ),
      child: child,
    );
  }

  Widget _labelledSwitch({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    // container: حدّ دلالي مستقل، وإلا اندمج المفتاح وتسميته في عقدة
    // البطاقة كلها (نصوصها ومفتاحها عقدة واحدة لقارئ الشاشة).
    return Semantics(
      container: true,
      label: label,
      child: Switch(
        value: value,
        activeThumbColor: const Color(0xFFB83A18),
        onChanged: (v) {
          Haptics.selectionClick();
          onChanged(v);
        },
      ),
    );
  }

  Widget _hero(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFB83A18).withValues(alpha: isDark ? 0.30 : 0.18),
              theme.cardColor,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: const Color(0xFFB83A18).withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FoxMascot(
                  size: 58,
                  mood: FoxMood.happy,
                  showBadge: false,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.notifHubTitle,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.notifHubSubtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: thalabMuted(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _nextAdhanLine(l10n),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: thalabMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.vibration_rounded,
                    color: const Color(0xFFB83A18),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _followRinger
                          ? l10n.notifFollowRingerOn
                          : l10n.notifFollowRingerOff,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ),
                  _labelledSwitch(
                    label: l10n.settingsFollowRinger,
                    value: _followRinger,
                    onChanged: (v) {
                      setState(() => _followRinger = v);
                      _save('adhan_follow_ringer', v);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- بطاقة الحالة

  Widget _statusRow({
    required IconData icon,
    required String title,
    required String subtitle,
    bool? ok,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final color = ok == null
        ? thalabMuted(context)
        : ok
            ? const Color(0xFFB83A18)
            : Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              ok == null
                  ? icon
                  : ok
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
              size: 18,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: thalabMuted(context),
                  ),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 4),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB83A18),
                      side: BorderSide(color: const Color(0xFFB83A18)),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onAction,
                    child: Text(
                      actionLabel,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusCard(AppLocalizations l10n) {
    final diag = _diag;
    final place = _locIsDefault
        ? l10n.notifLocationDefault
        : (_locName?.trim().isNotEmpty == true
            ? _locName!
            : l10n.notifLocationDefault);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.notifStatusTitle,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.notifStatusRefresh,
                onPressed: _refreshDiagnostics,
                icon: Icon(
                  Icons.refresh_rounded,
                  color: const Color(0xFFB83A18),
                  size: 20,
                ),
              ),
            ],
          ),
          if (diag == null)
            Text(
              l10n.notifStatusChecking,
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            )
          else if ((diag['nativeError'] as String? ?? '').isNotEmpty &&
              diag['notificationsEnabled'] == null)
            Text(
              l10n.notifStatusUnavailable,
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            )
          else ...[
            _statusRow(
              icon: Icons.notifications_rounded,
              title: l10n.notifPermNotifications,
              subtitle: diag['notificationsEnabled'] == true
                  ? l10n.notifPermGranted
                  : l10n.notifPermDenied,
              ok: diag['notificationsEnabled'] == true,
              actionLabel: diag['notificationsEnabled'] == true
                  ? null
                  : l10n.notifPermEnable,
              onAction: diag['notificationsEnabled'] == true
                  ? null
                  : () async {
                      final granted = await RafiqNotificationsService.instance
                          .requestPermissionsFromUi();
                      if (!granted) {
                        await RafiqNotificationsService.instance.nativeAction(
                          'openAppSettings',
                        );
                      }
                      await _refreshDiagnostics();
                    },
            ),
            _statusRow(
              icon: Icons.alarm_rounded,
              title: l10n.notifExactTitle,
              subtitle: diag['canExact'] == true
                  ? l10n.notifExactOn
                  : l10n.notifExactOff,
              ok: diag['canExact'] == true,
              actionLabel:
                  diag['canExact'] == true ? null : l10n.notifExactButton,
              onAction: diag['canExact'] == true
                  ? null
                  : () async {
                      final opened = await RafiqNotificationsService.instance
                          .nativeAction('openExactAlarmSettings');
                      if (!opened) {
                        await RafiqNotificationsService.instance
                            .requestExactAlarmPermission();
                      }
                    },
            ),
            _statusRow(
              icon: Icons.battery_saver_rounded,
              title: l10n.notifBatteryTitle,
              subtitle: diag['batteryIgnored'] == true
                  ? l10n.notifBatteryOn
                  : l10n.notifBatteryOff,
              ok: diag['batteryIgnored'] == true,
              actionLabel: diag['batteryIgnored'] == true
                  ? null
                  : l10n.notifBatteryButton,
              onAction: diag['batteryIgnored'] == true
                  ? null
                  : () => RafiqNotificationsService.instance.nativeAction(
                        'openBatterySettings',
                      ),
            ),
            if (diag['dnd'] == true)
              _statusRow(
                icon: Icons.do_not_disturb_on_rounded,
                title: l10n.notifDndOn,
                subtitle: '',
                ok: false,
              ),
            if (diag['ringer'] == 'silent' || diag['ringer'] == 'vibrate')
              _statusRow(
                icon: Icons.volume_off_rounded,
                title: diag['ringer'] == 'silent'
                    ? l10n.notifRingerSilent
                    : l10n.notifRingerVibrate,
                subtitle: '',
              ),
            const Divider(height: 18),
            Text(
              [
                if (diag['scheduledCount'] is num)
                  l10n.notifScheduledCount(
                    '${(diag['scheduledCount'] as num).toInt()}',
                  ),
                if (diag['pluginPending'] is num &&
                    (diag['pluginPending'] as num) >= 0)
                  l10n.notifPendingReminders(
                    '${(diag['pluginPending'] as num).toInt()}',
                  ),
              ].join(' • '),
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            ),
            if (diag['nextAlarmMs'] is num && (diag['nextAlarmMs'] as num) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  l10n.notifNextAlarm(
                    _alarmLabel(
                      l10n,
                      DateTime.fromMillisecondsSinceEpoch(
                        (diag['nextAlarmMs'] as num).toInt(),
                      ),
                    ),
                  ),
                  style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                ),
              ),
            if ((diag['lastError'] as String? ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  l10n.notifLastError(diag['lastError'] as String),
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
          const Divider(height: 18),
          _statusRow(
            icon: Icons.place_rounded,
            title: l10n.notifLocationBasis(place),
            subtitle: l10n.notifLocationUpdateNote,
            ok: _locIsDefault ? false : true,
          ),
        ],
      ),
    );
  }

  String _alarmLabel(AppLocalizations l10n, DateTime t) =>
      '${t.day}/${t.month} ${_timeLabel(l10n, t.hour, t.minute)}';

  // ------------------------------------------------------------- الصلوات

  Widget _prayerCard(AppLocalizations l10n, int index, _PrayerSpec p) {
    final theme = Theme.of(context);
    final on = _adhan[p.key] == true;
    final isNext = _nextPrayerKey() == p.key;
    final muezzins = _muezzinOptions(l10n, p.key);
    final currentMuezzin = muezzins.any((m) => m.id == _muezzin[p.key])
        ? _muezzin[p.key]!
        : muezzins.first.id;
    final before = _before[p.key] ?? 0;
    final after = _after[p.key] ?? 0;
    final remindersOn = before > 0 || after > 0;

    return FadeSlideIn(
      delay: ThalabMotion.reduced(context)
          ? Duration.zero
          : Duration(milliseconds: 60 + index * 70),
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          gradient: on
              ? LinearGradient(
                  colors: [
                    const Color(0xFFB83A18).withValues(alpha: 0.06),
                    theme.cardColor,
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                )
              : null,
          color: on ? null : theme.cardColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isNext && on
                ? p.color
                : (on ? p.color.withValues(alpha: 0.4) : theme.dividerColor),
            width: isNext && on ? 1.6 : 1,
          ),
        ),
        child: Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            shape: const RoundedRectangleBorder(side: BorderSide.none),
            collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
            leading: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: p.color.withValues(alpha: on ? 0.22 : 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(p.icon, color: p.color, size: 20),
            ),
            title: Row(
              children: [
                // Flexible: زر «تعديل» والمفتاح في trailing يضيّقان
                // العنوان، فالاسم ينكمش بنقاط بدل تجاوز الصف.
                Flexible(
                  child: Text(
                    _prayerName(l10n, p.key),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (isNext && on) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: p.color,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      l10n.notifNextBadge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  // سطر الملخص الظاهر دائمًا: الصوت • قبلها بكام • القوة.
                  '${_nameOf(_muezzin[p.key] ?? currentMuezzin)} • '
                  '${before > 0 ? l10n.notifChipBefore('$before') : l10n.notifChipBeforeOff} • '
                  '${_strengthLabel(l10n, _strength[p.key] ?? 1)}'
                  '${_vibrate[p.key] == true ? ' • ${l10n.notifVibrate}' : ''}',
                  style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                ),
                Text(
                  _adhan[p.key] == true
                      ? l10n.notifAdhanOnHint
                      : remindersOn
                          ? l10n.notifAdhanOffRemindersOn
                          : l10n.notifAdhanOff,
                  style: TextStyle(fontSize: 11, color: thalabMuted(context)),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _miniChip(
                      Icons.record_voice_over_rounded,
                      _nameOf(_muezzin[p.key] ?? currentMuezzin),
                    ),
                    _miniChip(
                      Icons.notifications_none_rounded,
                      before > 0
                          ? l10n.notifChipBefore('$before')
                          : l10n.notifChipBeforeOff,
                    ),
                    _miniChip(
                      Icons.timer_outlined,
                      after > 0
                          ? l10n.notifChipAfter('$after')
                          : l10n.notifChipAfterOff,
                    ),
                  ],
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  // مضغوط أفقيًا ليترك للعنوان والملخص مساحتهما،
                  // مع بقاء ارتفاع اللمس 48.
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(48, 48),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _openPrayerSheet(l10n, p),
                  child: Text(
                    l10n.notifEdit,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: p.color,
                    ),
                  ),
                ),
                _labelledSwitch(
                  label:
                      l10n.notifPrayerAdhanSemantics(_prayerName(l10n, p.key)),
                  value: _adhan[p.key] == true,
                  onChanged: (v) {
                    setState(() => _adhan[p.key] = v);
                    _save('prayer_notif_${p.key}_adhan', v);
                  },
                ),
              ],
            ),
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.color,
                    side: BorderSide(color: p.color),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _openPrayerSheet(l10n, p),
                  icon: const Icon(Icons.tune_rounded),
                  label: Text(
                    l10n.notifCustomizeButton,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// شيت التخصيص: المؤذن + التنبيه قبل + الإقامة + معاينة، في مكان واحد بدل تمدد الكارت.
  Future<void> _openPrayerSheet(AppLocalizations l10n, _PrayerSpec p) async {
    final muezzins = _muezzinOptions(l10n, p.key);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final currentMuezzin = muezzins.any((m) => m.id == _muezzin[p.key])
              ? _muezzin[p.key]!
              : muezzins.first.id;
          final isPreviewing = _previewing == currentMuezzin;
          void changed() {
            setState(() {});
            setSheet(() {});
          }

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                4,
                18,
                18 + MediaQuery.of(sheetCtx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.notifSheetTitle(_prayerName(l10n, p.key)),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: p.color,
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: currentMuezzin,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.notifMuezzinLabel,
                      ),
                      items: muezzins
                          .map(
                            (m) => DropdownMenuItem(
                              value: m.id,
                              child: Text(
                                m.nameFor(l10n),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _muezzin[p.key] = v);
                        _save('prayer_muezzin_${p.key}', v);
                        changed();
                      },
                    ),
                    if (currentMuezzin != 'default') ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            _available.contains(currentMuezzin)
                                ? Icons.check_circle_rounded
                                : Icons.info_outline_rounded,
                            size: 16,
                            color: _available.contains(currentMuezzin)
                                ? const Color(0xFFB83A18)
                                : thalabMuted(context),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _available.contains(currentMuezzin)
                                  ? l10n.notifSoundReady
                                  : l10n.notifSoundNotDownloaded,
                              style: TextStyle(
                                fontSize: 11,
                                color: thalabMuted(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue:
                                _beforeOptions.contains(_before[p.key])
                                    ? _before[p.key]
                                    : 0,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: l10n.notifBeforeLabel,
                            ),
                            items: _beforeOptions
                                .map(
                                  (v) => DropdownMenuItem(
                                    value: v,
                                    child: Text(
                                      v == 0
                                          ? l10n.notifNone
                                          : l10n.notifMinutes('$v'),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() => _before[p.key] = v);
                              _save('prayer_notif_${p.key}_before', v);
                              changed();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: _afterOptions.contains(_after[p.key])
                                ? _after[p.key]
                                : 0,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: l10n.notifAfterLabel,
                            ),
                            items: _afterOptions
                                .map(
                                  (v) => DropdownMenuItem(
                                    value: v,
                                    child: Text(
                                      v == 0
                                          ? l10n.notifNone
                                          : l10n.notifMinutes('$v'),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v == null) return;
                              setState(() => _after[p.key] = v);
                              _save('prayer_notif_${p.key}_after', v);
                              changed();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.notifRemindersIndependentNote,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.5,
                        color: thalabMuted(context),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l10n.notifStrength,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<int>(
                      segments: [
                        ButtonSegment(
                          value: 0,
                          label: Text(l10n.notifStrengthCalm),
                        ),
                        ButtonSegment(
                          value: 1,
                          label: Text(l10n.notifStrengthNormal),
                        ),
                        ButtonSegment(
                          value: 2,
                          label: Text(l10n.notifStrengthStrong),
                        ),
                      ],
                      selected: {_strength[p.key] ?? 1},
                      onSelectionChanged: (s) {
                        setState(() => _strength[p.key] = s.first);
                        _save('prayer_notif_${p.key}_strength', s.first);
                        changed();
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.notifVibrate),
                      value: _vibrate[p.key] ?? false,
                      onChanged: (v) {
                        setState(() => _vibrate[p.key] = v);
                        _save('prayer_notif_${p.key}_vibrate', v);
                        changed();
                      },
                    ),
                    if (p.key == 'fajr')
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.notifFajrSpecial),
                        subtitle: Text(l10n.notifFajrSpecialSub),
                        value: _fajrSpecial,
                        onChanged: (v) {
                          setState(() => _fajrSpecial = v);
                          _save('notif_fajr_special', v);
                          changed();
                        },
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.color,
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.pop(sheetCtx),
                      child: Text(
                        l10n.notifSavePrayer(_prayerName(l10n, p.key)),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.color,
                        side: BorderSide(color: p.color),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () async {
                        await _applyPrayerToAll(p);
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      },
                      child: Text(
                        l10n.notifApplyThisToAll,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.color,
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () async {
                        await _previewMuezzin(p.key, currentMuezzin);
                        setSheet(() {});
                      },
                      icon: Icon(
                        isPreviewing
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_fill_rounded,
                      ),
                      label: Text(
                        isPreviewing
                            ? l10n.notifPreviewStop
                            : l10n.notifPreviewListen,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _miniChip(IconData icon, String text) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFB83A18).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFFB83A18)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFB83A18),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reminderTile({
    required AppLocalizations l10n,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    VoidCallback? onTimeTap,
  }) {
    return _card(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFB83A18).withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFFB83A18), size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                ),
              ],
            ),
          ),
          if (onTimeTap != null)
            IconButton(
              tooltip: l10n.notifChangeTimeTooltip(title),
              onPressed: onTimeTap,
              icon: Icon(
                Icons.schedule_rounded,
                color: const Color(0xFFB83A18),
                size: 20,
              ),
            ),
          _labelledSwitch(
            label: l10n.notifReminderSemantics(title),
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  String _strengthLabel(AppLocalizations l10n, int strength) =>
      switch (strength) {
        0 => l10n.notifStrengthCalm,
        2 => l10n.notifStrengthStrong,
        _ => l10n.notifStrengthNormal,
      };

  /// تطبيق إعداد صلاة واحدة (الصوت/قبل/بعد/القوة/الاهتزاز) على الكل.
  Future<void> _applyPrayerToAll(_PrayerSpec source) async {
    for (final p in _prayers) {
      if (p.key == source.key) continue;
      // تسجيل فجر فقط لا يُنسخ لباقي الصلوات؛ يبقى اختيارها كما هو.
      if (MuezzinCatalog.allowedFor(
          _muezzin[source.key] ?? AdhanSounds.defaultId, p.key)) {
        _muezzin[p.key] = _muezzin[source.key] ?? AdhanSounds.defaultId;
      }
      _before[p.key] = _before[source.key] ?? 0;
      _after[p.key] = _after[source.key] ?? 0;
      _strength[p.key] = _strength[source.key] ?? 1;
      _vibrate[p.key] = _vibrate[source.key] ?? false;
      await _save('prayer_muezzin_${p.key}', _muezzin[p.key]!, resync: false);
      await _save('prayer_notif_${p.key}_before', _before[p.key]!,
          resync: false);
      await _save('prayer_notif_${p.key}_after', _after[p.key]!, resync: false);
      await _save('prayer_notif_${p.key}_strength', _strength[p.key]!,
          resync: false);
      await _save('prayer_notif_${p.key}_vibrate', _vibrate[p.key]!,
          resync: false);
    }
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
    await _refreshDiagnostics();
    if (mounted) setState(() {});
  }

  Future<void> _pickApplySource(AppLocalizations l10n) async {
    final source = await showModalBottomSheet<_PrayerSpec>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.notifApplyToAll,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            for (final prayer in _prayers)
              ListTile(
                leading: Icon(prayer.icon, color: prayer.color),
                title: Text(_prayerName(l10n, prayer.key)),
                subtitle: Text(
                  '${_nameOf(_muezzin[prayer.key] ?? AdhanSounds.defaultId)} • '
                  '${_strengthLabel(l10n, _strength[prayer.key] ?? 1)}',
                ),
                onTap: () => Navigator.pop(ctx, prayer),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (source != null) await _applyPrayerToAll(source);
  }

  /// قسم أكورديون مفتوح افتراضيًا كما في التصميم المعتمد.
  Widget _accordion({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: theme.cardColor.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          shape: const RoundedRectangleBorder(side: BorderSide.none),
          collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
          leading: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFB83A18).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFFB83A18), size: 20),
          ),
          title: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
          ),
          children: children,
        ),
      ),
    );
  }

  Future<void> _openQuietSheet(AppLocalizations l10n) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.notifQuietHours,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_timeLabel(l10n, _quietH, _quietM)} – ${l10n.prayerFajr} • '
                  '${l10n.notifQuietSub}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: thalabMuted(context)),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: const Icon(Icons.nightlight_round),
                  title: Text(_timeLabel(l10n, _quietH, _quietM)),
                  trailing: TextButton(
                    onPressed: () async {
                      await _pickTime(
                        'notif_quiet_hour',
                        'notif_quiet_min',
                        _quietH,
                        _quietM,
                        (h, m) {
                          _quietH = h;
                          _quietM = m;
                        },
                      );
                      setSheet(() {});
                      if (mounted) setState(() {});
                    },
                    child: Text(l10n.prayerChange),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.wb_twilight_rounded),
                  title: Text(l10n.prayerFajr),
                  subtitle: Text(l10n.notifQuietSub),
                ),
                SwitchListTile(
                  title: Text(l10n.notifQuietHours),
                  value: _quietHours,
                  onChanged: (v) {
                    setState(() => _quietHours = v);
                    setSheet(() {});
                    _save('notif_quiet_hours', v);
                  },
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB83A18),
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.commonSave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF211E1A)
          : const Color(0xFFFFF7ED),
      appBar: AppBar(title: Text(l10n.notifHubTitle), centerTitle: true),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF211E1A), Color(0xFF2A211B)]
                : const [Color(0xFFFFF7ED), Color(0xFFFFF1E5)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
          children: [
            _hero(l10n),
            const SizedBox(height: 10),
            _statusCard(l10n),
            _accordion(
              icon: Icons.wb_sunny_rounded,
              title: l10n.notifPrayersSection,
              subtitle: l10n.notifPrayersSub,
              children: [
                for (var i = 0; i < _prayers.length; i++)
                  _prayerCard(l10n, i, _prayers[i]),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB83A18),
                      side: const BorderSide(color: Color(0xFFB83A18)),
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _pickApplySource(l10n),
                    child: Text(
                      l10n.notifApplyToAll,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.notifSoundsDesignNote,
                  style: TextStyle(
                    fontSize: 11,
                    color: thalabMuted(context),
                  ),
                ),
              ],
            ),
            _accordion(
              icon: Icons.auto_awesome_rounded,
              title: l10n.notifAdhkarSection,
              subtitle: l10n.notifAdhkarSub,
              children: [
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifMorning,
                  subtitle: l10n.notifDailyAt(_timeLabel(l10n, _mH, _mM)),
                  icon: Icons.wb_sunny_outlined,
                  value: _azkarMorning,
                  onChanged: (v) {
                    setState(() => _azkarMorning = v);
                    _save('notif_azkar_morning', v);
                  },
                  onTimeTap: () => _pickTime(
                    'notif_morning_hour',
                    'notif_morning_min',
                    _mH,
                    _mM,
                    (h, m) {
                      _mH = h;
                      _mM = m;
                    },
                  ),
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifEvening,
                  subtitle: l10n.notifDailyAt(_timeLabel(l10n, _eH, _eM)),
                  icon: Icons.nights_stay_outlined,
                  value: _azkarEvening,
                  onChanged: (v) {
                    setState(() => _azkarEvening = v);
                    _save('notif_azkar_evening', v);
                  },
                  onTimeTap: () => _pickTime(
                    'notif_evening_hour',
                    'notif_evening_min',
                    _eH,
                    _eM,
                    (h, m) {
                      _eH = h;
                      _eM = m;
                    },
                  ),
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifAfterPrayer,
                  subtitle: l10n.notifAfterPrayerSub('$_afterPrayerMins'),
                  icon: Icons.self_improvement_rounded,
                  value: _afterPrayer,
                  onChanged: (v) {
                    setState(() => _afterPrayer = v);
                    _save('notif_after_prayer', v);
                  },
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifSleep,
                  subtitle: l10n.notifDailyAt(_timeLabel(l10n, _sH, _sM)),
                  icon: Icons.dark_mode_outlined,
                  value: _azkarSleep,
                  onChanged: (v) {
                    setState(() => _azkarSleep = v);
                    _save('notif_azkar_sleep', v);
                  },
                  onTimeTap: () => _pickTime(
                    'notif_sleep_hour',
                    'notif_sleep_min',
                    _sH,
                    _sM,
                    (h, m) {
                      _sH = h;
                      _sM = m;
                    },
                  ),
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifDailyDhikr,
                  subtitle:
                      '${l10n.notifDailyDhikrSub} • ${_timeLabel(l10n, _dhikrH, _dhikrM)}',
                  icon: Icons.favorite_rounded,
                  value: _dailyDhikr,
                  onChanged: (v) {
                    setState(() => _dailyDhikr = v);
                    _save('notif_daily_dhikr', v);
                  },
                  onTimeTap: () => _pickTime(
                    'notif_daily_dhikr_hour',
                    'notif_daily_dhikr_min',
                    _dhikrH,
                    _dhikrM,
                    (h, m) {
                      _dhikrH = h;
                      _dhikrM = m;
                    },
                  ),
                ),
              ],
            ),
            _accordion(
              icon: Icons.favorite_rounded,
              title: l10n.notifRestSection,
              subtitle: l10n.notifRestSub,
              children: [
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifWird,
                  subtitle: l10n.notifWirdDaily(_timeLabel(l10n, _wH, _wM)),
                  icon: Icons.menu_book_rounded,
                  value: _wird,
                  onChanged: (v) {
                    setState(() => _wird = v);
                    _save('notif_quran_wird', v);
                  },
                  onTimeTap: () => _pickTime(
                    'notif_wird_hour',
                    'notif_wird_min',
                    _wH,
                    _wM,
                    (h, m) {
                      _wH = h;
                      _wM = m;
                    },
                  ),
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifHijriTitle,
                  subtitle: l10n.notifHijriSub,
                  icon: Icons.event_available_rounded,
                  value: _hijriEvents,
                  onChanged: (v) {
                    setState(() => _hijriEvents = v);
                    _save('notif_hijri_events', v);
                  },
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifRamadan,
                  subtitle: l10n.notifRamadanSub,
                  icon: Icons.nightlight_round,
                  value: _ramadanNotif,
                  onChanged: (v) {
                    setState(() => _ramadanNotif = v);
                    _save('notif_ramadan', v);
                  },
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifTasbihGoal,
                  subtitle: l10n.notifTasbihGoalSub('100'),
                  icon: Icons.radio_button_checked_rounded,
                  value: _tasbihGoalNotif,
                  onChanged: (v) {
                    setState(() => _tasbihGoalNotif = v);
                    _save('notif_tasbih_goal', v);
                  },
                ),
                _reminderTile(
                  l10n: l10n,
                  title: l10n.notifRafiqiDaily,
                  subtitle:
                      '${l10n.notifRafiqiDailySub} • ${_timeLabel(l10n, _rafiqiH, _rafiqiM)}',
                  icon: Icons.eco_rounded,
                  value: _rafiqiDaily,
                  onChanged: (v) {
                    setState(() => _rafiqiDaily = v);
                    _save('notif_rafiqi_daily', v);
                  },
                  onTimeTap: () => _pickTime(
                    'notif_rafiqi_hour',
                    'notif_rafiqi_min',
                    _rafiqiH,
                    _rafiqiM,
                    (h, m) {
                      _rafiqiH = h;
                      _rafiqiM = m;
                    },
                  ),
                ),
                _card(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFB83A18).withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.nightlight_round,
                          color: Color(0xFFB83A18),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.notifQuietHours,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '${_timeLabel(l10n, _quietH, _quietM)} – '
                              '${l10n.prayerFajr} • ${l10n.notifQuietSub}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: thalabMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => _openQuietSheet(l10n),
                        child: Text(l10n.notifEdit),
                      ),
                      _labelledSwitch(
                        label: l10n.notifQuietHours,
                        value: _quietHours,
                        onChanged: (v) {
                          setState(() => _quietHours = v);
                          _save('notif_quiet_hours', v);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _sectionTitle('🔊', l10n.notifVolumeSection),
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.volume_up_rounded,
                        color: const Color(0xFFB83A18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.notifVolumeLabel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Text(
                        '$_volumePct%',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFFB83A18),
                        ),
                      ),
                    ],
                  ),
                  Semantics(
                    label: l10n.notifVolumeLabel,
                    child: Slider(
                      value: _volumePct.toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 20,
                      activeColor: const Color(0xFFB83A18),
                      label: '$_volumePct%',
                      onChanged: (v) => setState(() => _volumePct = v.round()),
                      onChangeEnd: (v) =>
                          _save('adhan_volume_pct', v.round(), resync: false),
                    ),
                  ),
                  Text(
                    _volumePct == 0
                        ? l10n.notifVolumeZero
                        : l10n.notifVolumeNote,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
            ),
            _sectionTitle('🔊', l10n.notifSoundsSection),
            _soundsCard(l10n),
            _sectionTitle('🛠️', l10n.notifTestSection),
            _card(
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFB83A18),
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () async {
                        await RafiqNotificationsService.instance
                            .sendTestScheduledAdhan(delaySeconds: 5);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.notifTestAdhanHint)),
                        );
                      },
                      icon: const Icon(Icons.timer_rounded),
                      label: Text(
                        l10n.notifTestAdhanButton,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB83A18),
                        side: BorderSide(color: const Color(0xFFB83A18)),
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: () async {
                        await RafiqNotificationsService.instance
                            .resyncFromSavedLocation();
                        await _refreshDiagnostics();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.notifResyncDone)),
                        );
                      },
                      icon: const Icon(Icons.sync_rounded),
                      label: Text(
                        l10n.notifResyncButton,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
