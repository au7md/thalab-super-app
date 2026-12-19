import 'dart:async';

import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/haptics.dart';
import '../../core/adhan_sounds.dart';
import '../../core/fajr_pre_alarm.dart';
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
/// بالمحاكاة المعتمدة v3: هيرو ليلي صغير بالأذان القادم، وثلاثة
/// تبويبات فقط (الصلوات/الأذكار/المزيد) بلا تبويب أصوات وبلا
/// «قوة تنبيه». تخصيص الصلاة: المؤذن + تنبيه قبل + تنبيه بعد،
/// وكل اختيار في كارت منبثق. «تنبيهات أخرى» أعلى تبويب المزيد،
/// وحالة الأذونات والتشخيص أسفله.
class NotificationsHubScreen extends StatefulWidget {
  const NotificationsHubScreen({super.key, this.initialTab = 0});

  /// 0 الصلوات، 1 الأذكار، 2 المزيد — المدخل السياقي يفتح تبويبه.
  final int initialTab;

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
    _PrayerSpec('fajr', Icons.wb_twilight_rounded, Color(0xFF5B4A8A)),
    _PrayerSpec('dhuhr', Icons.wb_sunny_rounded, Color(0xFFD59A2A)),
    _PrayerSpec('asr', Icons.wb_sunny_outlined, Color(0xFFF36B21)),
    _PrayerSpec('maghrib', Icons.nights_stay_outlined, Color(0xFFB83A18)),
    _PrayerSpec('isha', Icons.dark_mode_rounded, Color(0xFF78836A)),
  ];
  static const List<int> _beforeOptions = [0, 5, 10, 15, 30];
  static const List<int> _afterOptions = [0, 5, 10, 15, 20, 25, 30];
  static const List<int> _afterPrayerOptions = [5, 10, 15, 30];

  bool _followRinger = true;

  /// قناة صوت الأذان: false قناة الإشعارات كالمعتاد، true قناة
  /// الوسائط (STREAM_MUSIC) فزرار الصوت يوطّي الأذان. و[volumeKeyStop]
  /// تابع لها: أي ضغطة زرار صوت أثناء الأذان توقّفه. يقرأهما
  /// النظام الأصلي من التفضيلات لحظة التشغيل، فلا إعادة جدولة.
  bool _mediaChannel = false;
  bool _volumeKeyStop = false;
  final Map<String, bool> _adhan = {};
  final Map<String, String> _muezzin = {};
  final Map<String, int> _before = {};
  final Map<String, int> _after = {};
  int _tab = 0;
  bool _fajrSpecial = false;
  FajrPreAlarmSettings _fajrPre = const FajrPreAlarmSettings();
  bool _afterPrayer = true;
  int _afterPrayerMins = RafiqNotificationsService.afterPrayerDefaultMins;
  bool _dailyDhikr = true;
  int _dhikrH = 9, _dhikrM = 0;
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
      _mM = 0,
      _eH = 16,
      _eM = 30,
      _sH = 22,
      _sM = 30,
      _wH = 20,
      _wM = 0;

  String? _previewing;
  int _volumePct = 100;

  /// الأصوات المتاحة على الجهاز: الافتراضي دايمًا، زائد
  /// المستوردة الموجودة ملفاتها.
  Set<String> _available = {AdhanSounds.defaultId, ...AdhanSounds.bundledIds};
  bool _migrationNoticeShown = false;

  /// أصوات الأذان المستوردة من المستخدم وحجم كل الأصوات على الجهاز.
  List<UserAdhanSound> _userSounds = const [];
  int _soundsStorageBytes = 0;
  bool _importingUserSound = false;
  PrayerTimes? _pt;
  PrayerTimes? _ptTomorrow;
  Timer? _ticker;

  /// تشخيص النظام (أذونات/بطارية/مجدول) — null لحد أول قراءة.
  /// يُقرأ عند فتح تبويب «المزيد» فقط (أو تحديث يدوي)، لا عند
  /// فتح المركز: قراءته ثقيلة (أصوات مستخدم قسرية + تشخيص
  /// أصلي + عدّ معلّقة) وكانت تنافس أول إطار للشاشة.
  Map<String, dynamic>? _diag;
  bool _diagStale = true;

  /// شارة إذن الهيرو وحدها: فحص خفيف واحد بدل التشخيص الكامل.
  bool _permOk = false;
  String? _locName;
  bool _locIsDefault = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 2);
    // أصوات مستوردة معروفة من تحميل سابق تظهر فورًا بلا وميض،
    // ثم _refreshAvailable يتحقق من القرص ويحدّث.
    _userSounds = UserAdhanSounds.cached;
    _available = {
      AdhanSounds.defaultId,
      ...AdhanSounds.bundledIds,
      ..._userSounds.map((u) => u.id),
    };
    WidgetsBinding.instance.addObserver(this);
    _load();
    _refreshPermBadge();
    if (_tab == 2) _refreshDiagnostics();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      setState(() {});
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
      _refreshPermBadge();
      // التشخيص الكامل عند الرجوع فقط إن كان تبويبه ظاهرًا؛
      // غير ذلك يُعلَّم قديمًا ويُقرأ عند فتح «المزيد».
      if (_tab == 2) {
        _refreshDiagnostics();
      } else {
        _diagStale = true;
      }
    }
  }

  Future<void> _refreshDiagnostics() async {
    final diag = await RafiqNotificationsService.instance.diagnostics();
    if (mounted) {
      setState(() {
        _diag = diag;
        _diagStale = false;
        _permOk = diag['notificationsEnabled'] == true;
      });
    }
  }

  Future<void> _refreshPermBadge() async {
    final ok = await RafiqNotificationsService.instance.notificationsEnabled();
    if (mounted && ok != _permOk) setState(() => _permOk = ok);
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
      // لا مفتاح يفعّل الكل في هذه الشاشة (التصميم المعتمد)؛
      // مفتاح الإعدادات العام إن أُوقف يبقى موقوفًا ولا يُفتح هنا.
      _followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
      _mediaChannel = prefs.getBool('adhan_media_channel') ?? false;
      _volumeKeyStop = prefs.getBool('adhan_volume_key_stop') ?? false;
      for (final p in _prayers) {
        final k = p.key;
        _adhan[k] = prefs.getBool('prayer_notif_${k}_adhan') ?? true;
        // الافتراضي مؤذن الفرض لمن لم يختر أبدًا (الفجر إسلام
        // صبحي — فجر، ولكل فرض آخر مؤذن عام مختلف)؛ اختيار
        // المستخدم المحفوظ محترم ولو كان تنبيه النظام صراحة.
        _muezzin[k] =
            prefs.getString('prayer_muezzin_$k') ??
            AdhanSounds.defaultMuezzinFor(k);
        // الفجر بلا تنبيه قبل الأذان (قرار أحمد)؛ المحفوظ القديم يُتجاهل.
        _before[k] = k == 'fajr'
            ? 0
            : (prefs.getInt('prayer_notif_${k}_before') ?? 10).clamp(0, 120);
        _after[k] =
            (prefs.getInt('prayer_notif_${k}_after') ?? (k == 'fajr' ? 20 : 15))
                .clamp(0, 120);
      }
      _azkarMorning = prefs.getBool('notif_azkar_morning') ?? true;
      _azkarEvening = prefs.getBool('notif_azkar_evening') ?? true;
      _azkarSleep = prefs.getBool('notif_azkar_sleep') ?? true;
      _wird = prefs.getBool('notif_quran_wird') ?? true;
      _hijriEvents = prefs.getBool('notif_hijri_events') ?? true;
      _mH = (prefs.getInt('notif_morning_hour') ?? 6).clamp(0, 23);
      _mM = (prefs.getInt('notif_morning_min') ?? 0).clamp(0, 59);
      _eH = (prefs.getInt('notif_evening_hour') ?? 16).clamp(0, 23);
      _eM = (prefs.getInt('notif_evening_min') ?? 30).clamp(0, 59);
      _sH = (prefs.getInt('notif_sleep_hour') ?? 22).clamp(0, 23);
      _sM = (prefs.getInt('notif_sleep_min') ?? 30).clamp(0, 59);
      _wH = (prefs.getInt('notif_wird_hour') ?? 20).clamp(0, 23);
      _wM = (prefs.getInt('notif_wird_min') ?? 0).clamp(0, 59);
      _fajrSpecial = prefs.getBool('notif_fajr_special') ?? false;
      _fajrPre = FajrPreAlarmSettings.load(prefs);
      _afterPrayer = prefs.getBool('notif_after_prayer') ?? true;
      // الافتراضي 30 دقيقة بعد الأذان لمن لم يغيّرها.
      _afterPrayerMins =
          (prefs.getInt('notif_after_prayer_mins') ??
                  RafiqNotificationsService.afterPrayerDefaultMins)
              .clamp(0, 120);
      _dailyDhikr = prefs.getBool('notif_daily_dhikr') ?? true;
      _dhikrH = (prefs.getInt('notif_daily_dhikr_hour') ?? 9).clamp(0, 23);
      _dhikrM = (prefs.getInt('notif_daily_dhikr_min') ?? 0).clamp(0, 59);
      _ramadanNotif = prefs.getBool('notif_ramadan') ?? true;
      _tasbihGoalNotif = prefs.getBool('notif_tasbih_goal') ?? true;
      _rafiqiDaily = prefs.getBool('notif_rafiqi_daily') ?? true;
      _rafiqiH = (prefs.getInt('notif_rafiqi_hour') ?? 7).clamp(0, 23);
      _rafiqiM = (prefs.getInt('notif_rafiqi_min') ?? 30).clamp(0, 59);
      _quietHours = prefs.getBool('notif_quiet_hours') ?? false;
      _quietH = (prefs.getInt('notif_quiet_hour') ?? 23).clamp(0, 23);
      _quietM = (prefs.getInt('notif_quiet_min') ?? 0).clamp(0, 59);
      // منزلق الصوت ٠..١٠٠: قيمة مستعادة خارجه كانت تكسره.
      _volumePct = (prefs.getInt('adhan_volume_pct') ?? 100).clamp(0, 100);
      _locName = prefs.getString('saved_loc_name');
      _locIsDefault =
          prefs.getDouble('saved_lat') == null &&
          prefs.getDouble('prayer_lat') == null;
    });
    _recalcTimes(prefs);
    // التحقق من قرص الأصوات المستوردة في الخلفية: المعروف من
    // الذاكرة معروض أصلًا، فلا يعلّق فتح الشاشة على IO.
    unawaited(_refreshAvailable());
  }

  void _recalcTimes(SharedPreferences prefs) {
    // نفس سلسلة البدائل في خدمة الجدولة، حتى لا تعرض الشاشة مواقيت
    // موقع بينما الأذان مجدول على موقع آخر.
    final lat =
        prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng =
        prefs.getDouble('saved_lng') ??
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

  /// يحفظ قيمة ثم يطلب إعادة جدولة كل التنبيهات في الخلفية
  /// مجمّعة (الحفظ يرجع فورًا)، إلا لو [resync] مقفولة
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
      // الحفظ يرجع فورًا: إعادة الجدولة الكاملة في الخلفية
      // مجمّعة، والتشخيص يُعلَّم قديمًا ليُقرأ عند فتح المزيد.
      RafiqNotificationsService.instance.requestResyncFromSavedLocation();
      _diagStale = true;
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

  /// خيارات المؤذن لصلاة بالمحاكاة v3: المدمجون بأسمائهم العربية
  /// (12 لأي صلاة، والفجر وحده يرى مؤذنَي الفجر زيادة)،
  /// ثم تنبيه النظام وصوت المستخدم المستورد. مدخل كتالوج غير
  /// مدمج لا يظهر إلا لو مربوط بملف مستورد فعلًا.
  List<MuezzinOption> _muezzinOptions(AppLocalizations l10n, String prayerKey) {
    final arabic = l10n.localeName.startsWith('ar');
    return [
      for (final e in MuezzinCatalog.bundledForPrayer(prayerKey))
        MuezzinOption(
          e.id,
          nameOverride: e.nameFor(arabic),
          noteOverride: e.countryFor(arabic),
        ),
      ...RafiqNotificationsService.muezzinOptions,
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
        UserAdhanError.copyFailed => l10n.notifUserSoundErrFailed,
      };
    }
    return l10n.notifUserSoundErrFailed;
  }

  /// استيراد صوت أذان خاص عبر نافذة ملفات النظام (SAF بلا صلاحية
  /// تخزين)، ثم نسخة داخل تخزين التطبيق — الأصل على الجهاز لا يُمس.
  Future<void> _importUserSound() async {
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
      );
      await _refreshAvailable();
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
      // الاسم الجديد لازم يوصل لنص إشعارات الأذان المجدولة —
      // في الخلفية، بلا تعليق رسالة النجاح على مئات الجدولات.
      RafiqNotificationsService.instance.requestResyncFromSavedLocation();
      _diagStale = true;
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
    // أي صلاة كانت تستخدمه ترجع لمؤذنها الافتراضي صراحة، لا
    // اختيار معلّق ولا تنبيه نظام.
    final prefs = await SharedPreferences.getInstance();
    for (final prayer in _prayers) {
      if (_muezzin[prayer.key] == sound.id) {
        _muezzin[prayer.key] = AdhanSounds.defaultMuezzinFor(prayer.key);
        await prefs.setString(
          'prayer_muezzin_${prayer.key}',
          _muezzin[prayer.key]!,
        );
      }
    }
    await _refreshAvailable();
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
    _diagStale = true;
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.notifSoundDeleted(sound.name))));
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
        'strength': 1,
        'vibrate': false,
      },
    );
    if (!mounted) return;
    setState(() => _previewing = ok ? muezzinId : null);
  }

  /// معاينة صوت قبل الفجر بنفس مشغّل المنبّه الأصلي (مرة
  /// واحدة وبمستوى صوت المنبّه المضبوط)، والضغط ثانية يوقف.
  Future<void> _previewFajrPre(String sound, int volumePct) async {
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    if (_previewing == sound) {
      await RafiqNotificationsService.instance.nativeAction('stop');
      if (mounted) setState(() => _previewing = null);
      return;
    }
    final ok = await RafiqNotificationsService.instance.nativeAction(
      'playNow',
      {
        'title': l10n.notifFajrPreTitle,
        'body': FajrPreAlarmSettings.displayNameFor(
          sound,
          arabic: l10n.localeName.startsWith('ar'),
        ),
        'muezzin': sound,
        'followRinger': false,
        'strength': 1,
        'vibrate': false,
        'repeatCount': 1,
        'volumePct': volumePct,
        'stopLabel': l10n.notifFajrPreStop,
        'prayerKey': 'fajr_pre',
      },
    );
    if (mounted) setState(() => _previewing = ok ? sound : null);
  }

  Future<bool> _pickTime(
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
    if (picked == null || !mounted) return false;
    setState(() => apply(picked.hour, picked.minute));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(hKey, picked.hour);
    await prefs.setInt(mKey, picked.minute);
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
    _diagStale = true;
    return true;
  }

  // ---------------------------------------------------------------- UI

  Widget _card({required Widget child, EdgeInsetsGeometry? padding}) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: padding ?? const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: child,
    );
  }

  Widget _labelledSwitch({
    required String label,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    // container: حدّ دلالي مستقل، وإلا اندمج المفتاح وتسميته في عقدة
    // البطاقة كلها (نصوصها ومفتاحها عقدة واحدة لقارئ الشاشة).
    return Semantics(
      container: true,
      label: label,
      child: Switch(
        value: value,
        // null = معطَّل فعلًا (سطر تابع لقناة الوسائط وهي مقفولة).
        onChanged: onChanged == null
            ? null
            : (v) {
                Haptics.selectionClick();
                onChanged(v);
              },
      ),
    );
  }

  Widget _hero(AppLocalizations l10n) {
    final permOk = _permOk;
    final nextKey = _nextPrayerKey();
    final times = _timesMap();
    final nextTime = nextKey == null ? null : times?[nextKey];
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF131E3A), Color(0xFF3B2A6E)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.nightlight_round,
              color: Color(0xFFF2C66D),
              size: 30,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.notifHeroNext,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    nextKey == null
                        ? _nextAdhanLine(l10n)
                        : '${_prayerName(l10n, nextKey)}'
                              '${nextTime == null ? '' : ' • ${_timeLabel(l10n, nextTime.hour, nextTime.minute)}'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _nextAdhanLine(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      permOk
                          ? l10n.notifPermOkOffline
                          : l10n.notifPermCheckOffline,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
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

  Widget _tabs(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final labels = [
      l10n.notifTabPrayers,
      l10n.notifTabAdhkar,
      l10n.notifTabQuiet,
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: _tab == i,
                label: labels[i],
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Haptics.selectionClick();
                    setState(() => _tab = i);
                    if (i == 2 && (_diag == null || _diagStale)) {
                      _refreshDiagnostics();
                    }
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _tab == i
                          ? ThalabPalette.accent(context)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        color: _tab == i
                            ? ThalabPalette.onAccent(context)
                            : thalabMuted(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          Flexible(
            child: Text(
              subtitle,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
          ),
        ],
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
        ? ThalabPalette.readable(context, ThalabPalette.accent(context))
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
                      foregroundColor: ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      ),
                      side: BorderSide(
                        color: ThalabPalette.readable(
                          context,
                          ThalabPalette.accent(context),
                        ),
                      ),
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
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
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
              actionLabel: diag['canExact'] == true
                  ? null
                  : l10n.notifExactButton,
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
    final time = _timesMap()?[p.key];
    // الفجر وحده كارت أكبر: تحريره يحمل منبّه قبل الفجر زيادة
    // على المؤذن والتنبيهين، فملخصه سطران لا سطر.
    final isFajr = p.key == 'fajr';

    // بطاقة مضغوطة بالمحاكاة v3: أيقونة ملوّنة، اسم ووقت، سطر
    // ملخص واحد (المؤذن • قبل • بعد)، تعديل، مفتاح.
    return FadeSlideIn(
      delay: ThalabMotion.reduced(context)
          ? Duration.zero
          : Duration(milliseconds: 40 + index * 40),
      child: Container(
        margin: EdgeInsets.only(bottom: isFajr ? 12 : 8),
        padding: EdgeInsets.symmetric(
          horizontal: isFajr ? 16 : 12,
          vertical: isFajr ? 14 : 8,
        ),
        decoration: BoxDecoration(
          gradient: isFajr
              ? LinearGradient(
                  colors: [
                    const Color(0xFF5B4A8A).withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.35 : 0.14,
                    ),
                    const Color(0xFFF18A3C).withValues(
                      alpha: theme.brightness == Brightness.dark ? 0.22 : 0.12,
                    ),
                  ],
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                )
              : null,
          color: isFajr ? null : theme.cardColor,
          borderRadius: BorderRadius.circular(isFajr ? 22 : 18),
          border: Border.all(
            color: isNext && on
                ? p.color
                : (on ? p.color.withValues(alpha: 0.35) : theme.dividerColor),
            width: (isNext && on) || isFajr ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: isFajr ? 48 : 38,
              height: isFajr ? 48 : 38,
              decoration: BoxDecoration(
                color: p.color.withValues(alpha: on ? 0.20 : 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(p.icon, color: p.color, size: isFajr ? 24 : 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          time == null
                              ? _prayerName(l10n, p.key)
                              : '${_prayerName(l10n, p.key)} • ${_timeLabel(l10n, time.hour, time.minute)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: isFajr ? 16.5 : 14.5,
                          ),
                        ),
                      ),
                      if (isNext && on) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: p.color,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            l10n.notifNextBadge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_nameOf(_muezzin[p.key] ?? currentMuezzin)} • '
                    '${isFajr ? '' : '${before > 0 ? l10n.notifChipBefore('$before') : l10n.notifChipBeforeOff} • '}'
                    '${after > 0 ? l10n.notifChipAfter('$after') : l10n.notifChipAfterOff}',
                    // سطران عند الحاجة بدل قصّ اسم المؤذن الطويل.
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isFajr ? 12 : 11,
                      height: 1.4,
                      color: thalabMuted(context),
                    ),
                  ),
                  if (isFajr) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.alarm_rounded,
                          size: 14,
                          color: _fajrPre.enabled
                              ? p.color
                              : thalabMuted(context),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            !_fajrPre.enabled
                                ? l10n.notifFajrPreSummaryOff
                                : _fajrPre.sound.isEmpty
                                ? l10n.notifFajrPreSummaryNoSound
                                : l10n.notifFajrPreSummaryOn(
                                    '${_fajrPre.minutesBefore}',
                                    FajrPreAlarmSettings.displayNameFor(
                                      _fajrPre.sound,
                                      arabic: l10n.localeName.startsWith('ar'),
                                    ),
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: _fajrPre.enabled
                                  ? p.color
                                  : thalabMuted(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            // قلم جميل بدل كلمة «تعديل»: دائرة ملوّنة بلون الصلاة
            // وقلم داخلها، والتسمية لقارئ الشاشة والتلميح فقط.
            IconButton(
              tooltip: l10n.notifEdit,
              onPressed: () {
                Haptics.selectionClick();
                _openPrayerSheet(l10n, p);
              },
              style: IconButton.styleFrom(
                backgroundColor: p.color.withValues(alpha: 0.12),
                foregroundColor: p.color,
                minimumSize: const Size(48, 48),
                shape: const CircleBorder(),
              ),
              icon: const Icon(Icons.edit_rounded, size: 19),
            ),
            _labelledSwitch(
              label: l10n.notifPrayerAdhanSemantics(_prayerName(l10n, p.key)),
              value: on,
              onChanged: (v) {
                setState(() => _adhan[p.key] = v);
                _save('prayer_notif_${p.key}_adhan', v);
              },
            ),
          ],
        ),
      ),
    );
  }

  /// كارت منبثق في منتصف الشاشة لاختيار واحد، بعنوان وإغلاق
  /// وعلامة على المختار — القوائم باينة دائمًا كما طلب أحمد.
  Future<T?> _popupChoice<T>({
    required String title,
    required String subtitle,
    required List<(T, String, String)> options,
    required T selected,
    bool searchable = false,
    String? searchHint,
    Widget Function(T value)? trailingFor,
    List<(String, List<(T, String, String)>)>? groups,
  }) async {
    final l10n = AppLocalizations.of(context);
    var query = '';
    return showDialog<T>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          bool matches((T, String, String) o) =>
              query.isEmpty || o.$2.contains(query) || o.$3.contains(query);
          Widget optionTile((T, String, String) o) {
            final isSel = o.$1 == selected;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              leading: Icon(
                isSel ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: isSel
                    ? ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      )
                    : thalabMuted(context),
              ),
              title: Text(
                o.$2,
                style: TextStyle(
                  fontWeight: isSel ? FontWeight.w900 : FontWeight.w700,
                ),
              ),
              subtitle: o.$3.isEmpty ? null : Text(o.$3),
              trailing: trailingFor?.call(o.$1),
              onTap: () => Navigator.pop(ctx, o.$1),
            );
          }

          return AlertDialog(
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
            contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            title: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: thalabMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonCancel,
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (searchable) ...[
                    TextField(
                      decoration: InputDecoration(
                        hintText: searchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onChanged: (v) => setDlg(() => query = v.trim()),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        if (groups != null)
                          for (final g in groups) ...[
                            if (g.$2.any(matches))
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
                                child: Text(
                                  g.$1,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            for (final o in g.$2)
                              if (matches(o)) optionTile(o),
                          ]
                        else
                          for (final o in options)
                            if (matches(o)) optionTile(o),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _choiceRow({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFB83A18),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Icon(thalabForwardChevron(context)),
        ],
      ),
      onTap: onTap,
    );
  }

  /// قسم «منبه قبل الفجر» داخل تحرير الفجر فقط: تفعيل، صوت من
  /// ملفات fajr_pre_* الموجودة فعلًا في هذا البناء (قائمة
  /// ديناميكية؛ فارغة بحالة صادقة قبل وصول أي ملف)، قبل الفجر
  /// بكام دقيقة، تكرار ١–٥، مستوى صوت، اهتزاز، احترام الصامت.
  Widget _fajrPreSection(
    AppLocalizations l10n, {
    required FajrPreAlarmSettings draft,
    required List<String> sounds,
    required ValueChanged<FajrPreAlarmSettings> apply,
  }) {
    final theme = Theme.of(context);
    Widget chips<T>({
      required List<T> options,
      required T selected,
      required String Function(T) label,
      required ValueChanged<T> onPick,
    }) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(label(o)),
              selected: o == selected,
              showCheckmark: false,
              selectedColor: const Color(0xFF5B4A8A),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w800,
                color: o == selected ? Colors.white : null,
              ),
              onSelected: (_) {
                Haptics.selectionClick();
                onPick(o);
              },
            ),
        ],
      );
    }

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
      ),
    );

    final minuteOptions = <int>{
      ...FajrPreAlarmSettings.minuteOptions,
      draft.minutesBefore,
    }.toList()..sort();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF5B4A8A).withValues(
              alpha: theme.brightness == Brightness.dark ? 0.32 : 0.12,
            ),
            const Color(0xFFF18A3C).withValues(
              alpha: theme.brightness == Brightness.dark ? 0.20 : 0.10,
            ),
          ],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFF5B4A8A).withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF5B4A8A).withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.alarm_rounded,
                  color: Color(0xFF5B4A8A),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.notifFajrPreTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      l10n.notifFajrPreSub,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
                ),
              ),
              _labelledSwitch(
                label: l10n.notifFajrPreTitle,
                value: draft.enabled,
                onChanged: (v) => apply(draft.copyWith(enabled: v)),
              ),
            ],
          ),
          const Divider(height: 24),
          if (sounds.isEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.library_music_outlined,
                  size: 18,
                  color: thalabMuted(context),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.notifFajrPreSound,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.notifFajrPreEmpty,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: thalabMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            _choiceRow(
              label: l10n.notifFajrPreSound,
              value: draft.sound.isEmpty
                  ? l10n.notifFajrPreNoSound
                  : FajrPreAlarmSettings.displayNameFor(
                      draft.sound,
                      arabic: l10n.localeName.startsWith('ar'),
                    ),
              onTap: () async {
                final chosen = await _popupChoice<String>(
                  title: l10n.notifFajrPreChooseSound,
                  subtitle: l10n.notifFajrPreSub,
                  options: [
                    for (final name in sounds)
                      (
                        name,
                        FajrPreAlarmSettings.displayNameFor(
                          name,
                          arabic: l10n.localeName.startsWith('ar'),
                        ),
                        '',
                      ),
                  ],
                  selected: draft.sound,
                  searchable: sounds.length > 6,
                  searchHint: l10n.notifSearchMuezzin,
                  trailingFor: (name) => IconButton(
                    tooltip: _previewing == name
                        ? l10n.notifPreviewStop
                        : l10n.notifPreviewListen,
                    onPressed: () async {
                      await _previewFajrPre(name, draft.volumePct);
                      apply(draft);
                    },
                    icon: Icon(
                      _previewing == name
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_outline_rounded,
                    ),
                  ),
                );
                if (chosen != null) apply(draft.copyWith(sound: chosen));
              },
            ),
          label(l10n.notifFajrPreMinutes),
          chips<int>(
            options: minuteOptions,
            selected: draft.minutesBefore,
            label: (v) => l10n.notifFajrPreMinutesValue('$v'),
            onPick: (v) => apply(draft.copyWith(minutesBefore: v)),
          ),
          label(l10n.notifFajrPreRepeat),
          chips<int>(
            options: const [1, 2, 3, 4, 5],
            selected: draft.repeatCount,
            label: (v) => '$v×',
            onPick: (v) => apply(draft.copyWith(repeatCount: v)),
          ),
          label('${l10n.notifFajrPreVolume} • ${draft.volumePct}%'),
          Slider(
            value: draft.volumePct.toDouble(),
            min: 0,
            max: 100,
            divisions: 20,
            activeColor: const Color(0xFF5B4A8A),
            label: '${draft.volumePct}%',
            onChanged: (v) => apply(draft.copyWith(volumePct: v.round())),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.notifFajrPreVibrate),
            value: draft.vibrate,
            onChanged: (v) => apply(draft.copyWith(vibrate: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.notifFajrPreRespectSilent),
            subtitle: Text(l10n.notifFajrPreRespectSilentSub),
            value: draft.respectSilent,
            onChanged: (v) => apply(draft.copyWith(respectSilent: v)),
          ),
        ],
      ),
    );
  }

  /// تخصيص صلاة بالمحاكاة v3: ٣ حاجات بس — اختيار المؤذن، تنبيه
  /// قبل الأذان، تنبيه بعد الأذان — وكل اختيار في كارت منبثق.
  /// الحفظ يطبّق، والإلغاء يرمي التعديلات. الفجر وحده فيه تكرار
  /// التنبيه بعد ٥ دقائق.
  Future<void> _openPrayerSheet(AppLocalizations l10n, _PrayerSpec p) async {
    var draftMuezzin = _muezzin[p.key] ?? AdhanSounds.defaultMuezzinFor(p.key);
    var draftBefore = _before[p.key] ?? 0;
    var draftAfter = _after[p.key] ?? 0;
    var draftFajrSpecial = _fajrSpecial;
    var draftFajrPre = _fajrPre;
    // قائمة أصوات قبل الفجر من موارد هذا البناء فعلًا؛ للفجر
    // فقط، وقبل فتح الورقة حتى تظهر حالتها من أول إطار.
    final fajrPreSounds = p.key == 'fajr'
        ? await RafiqNotificationsService.instance.listFajrPreSounds()
        : const <String>[];
    if (!mounted) return;
    final time = _timesMap()?[p.key];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final arabic = l10n.localeName.startsWith('ar');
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
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${time == null ? '' : '${_timeLabel(l10n, time.hour, time.minute)} • '}'
                      '${l10n.notifPrayersHint}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: thalabMuted(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _choiceRow(
                      label: l10n.notifMuezzinLabel,
                      value: _nameOf(draftMuezzin),
                      onTap: () async {
                        final bundled = MuezzinCatalog.bundledForPrayer(p.key);
                        final general = bundled
                            .where((e) => !e.fajrOnly)
                            .toList();
                        final fajr = bundled.where((e) => e.fajrOnly).toList();
                        final chosen = await _popupChoice<String>(
                          title: l10n.notifChooseMuezzin,
                          subtitle: l10n.notifChooseMuezzinSub,
                          options: const [],
                          selected: draftMuezzin,
                          searchable: true,
                          searchHint: l10n.notifSearchMuezzin,
                          trailingFor: (id) => IconButton(
                            tooltip: _previewing == id
                                ? l10n.notifPreviewStop
                                : l10n.notifPreviewListen,
                            onPressed: () async {
                              await _previewMuezzin(p.key, id);
                              setSheet(() {});
                            },
                            icon: Icon(
                              _previewing == id
                                  ? Icons.stop_circle_rounded
                                  : Icons.play_circle_outline_rounded,
                            ),
                          ),
                          groups: [
                            (
                              l10n.notifBundledSheikhs,
                              [
                                for (final e in general)
                                  (
                                    e.id,
                                    e.nameFor(arabic),
                                    e.countryFor(arabic),
                                  ),
                              ],
                            ),
                            if (fajr.isNotEmpty)
                              (
                                l10n.notifFajrSheikhs,
                                [
                                  for (final e in fajr)
                                    (
                                      e.id,
                                      e.nameFor(arabic),
                                      e.countryFor(arabic),
                                    ),
                                ],
                              ),
                            (
                              l10n.notifOwnSound,
                              [
                                (
                                  AdhanSounds.defaultId,
                                  l10n.notifMuezzinDefaultName,
                                  l10n.notifMuezzinDefaultNote,
                                ),
                                for (final u in _userSounds)
                                  (
                                    u.id,
                                    u.name,
                                    l10n.notifUserSoundOptionNote(
                                      _formatSize(l10n, u.bytes),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        );
                        if (chosen != null) {
                          setSheet(() => draftMuezzin = chosen);
                        }
                      },
                    ),
                    // الفجر بلا اختيار تنبيه قبل الأذان (قرار أحمد)؛
                    // يبقى تنبيه بعد وتنبيه الفجر الخاص ومنبّه قبل الفجر.
                    if (p.key != 'fajr') ...[
                      const Divider(height: 1),
                      _choiceRow(
                        label: l10n.notifBeforeLabel,
                        value: draftBefore > 0
                            ? l10n.notifChipBefore('$draftBefore')
                            : l10n.notifChipBeforeOff,
                        onTap: () async {
                          final chosen = await _popupChoice<int>(
                            title: l10n.notifBeforeLabel,
                            subtitle: _prayerName(l10n, p.key),
                            options: [
                              for (final v in _beforeOptions)
                                (
                                  v,
                                  v == 0
                                      ? l10n.notifChipBeforeOff
                                      : l10n.notifChipBefore('$v'),
                                  '',
                                ),
                            ],
                            selected: draftBefore,
                          );
                          if (chosen != null) {
                            setSheet(() => draftBefore = chosen);
                          }
                        },
                      ),
                    ],
                    const Divider(height: 1),
                    _choiceRow(
                      label: l10n.notifAfterLabel,
                      value: draftAfter > 0
                          ? l10n.notifChipAfter('$draftAfter')
                          : l10n.notifChipAfterOff,
                      onTap: () async {
                        final chosen = await _popupChoice<int>(
                          title: l10n.notifAfterLabel,
                          subtitle: _prayerName(l10n, p.key),
                          options: [
                            for (final v in _afterOptions)
                              (
                                v,
                                v == 0
                                    ? l10n.notifChipAfterOff
                                    : l10n.notifChipAfter('$v'),
                                '',
                              ),
                          ],
                          selected: draftAfter,
                        );
                        if (chosen != null) {
                          setSheet(() => draftAfter = chosen);
                        }
                      },
                    ),
                    if (p.key == 'fajr') ...[
                      const Divider(height: 1),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.notifFajrSpecial),
                        subtitle: Text(l10n.notifFajrSpecialSub),
                        value: draftFajrSpecial,
                        onChanged: (v) => setSheet(() => draftFajrSpecial = v),
                      ),
                      _fajrPreSection(
                        l10n,
                        draft: draftFajrPre,
                        sounds: fajrPreSounds,
                        apply: (v) => setSheet(() => draftFajrPre = v),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ThalabPalette.accent(context),
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () async {
                        setState(() {
                          _muezzin[p.key] = draftMuezzin;
                          _before[p.key] = p.key == 'fajr' ? 0 : draftBefore;
                          _after[p.key] = draftAfter;
                          _fajrSpecial = draftFajrSpecial;
                          if (p.key == 'fajr') _fajrPre = draftFajrPre;
                        });
                        await _save(
                          'prayer_muezzin_${p.key}',
                          draftMuezzin,
                          resync: false,
                        );
                        await _save(
                          'prayer_notif_${p.key}_before',
                          p.key == 'fajr' ? 0 : draftBefore,
                          resync: false,
                        );
                        await _save(
                          'prayer_notif_${p.key}_after',
                          draftAfter,
                          resync: false,
                        );
                        if (p.key == 'fajr') {
                          // حفظ فعلي كامل ثم إعادة جدولة واحدة في
                          // الحفظ الأخير أدناه (resync).
                          final prefs = await SharedPreferences.getInstance();
                          await draftFajrPre.save(prefs);
                        }
                        await _save('notif_fajr_special', draftFajrSpecial);
                        if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                      },
                      child: Text(
                        l10n.notifSavePrayer(_prayerName(l10n, p.key)),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.pop(sheetCtx),
                      child: Text(l10n.commonCancel),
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

  Widget _reminderTile({
    required AppLocalizations l10n,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? timeLabel,
    VoidCallback? onTimeTap,
  }) {
    return _card(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        // النص يلتف كاملًا ولا يُقصّ ولا يتداخل مع حبة الوقت:
        // العنوان والوصف بلا maxLines/ellipsis، والحبة والمفتاح
        // ثابتا الحجم بجانبهما فيضيق عمود النص ويلتف لا ينكسر.
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: ThalabPalette.accent(context).withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ),
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (timeLabel != null)
            Semantics(
              button: true,
              label: l10n.notifChangeTimeTooltip(title),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onTimeTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ThalabPalette.accent(context)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: Color(0xFFB83A18),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        timeLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFB83A18),
                        ),
                      ),
                    ],
                  ),
                ),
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

  /// تطبيق إعداد صلاة واحدة (المؤذن/قبل/بعد) على الكل عدا الفجر
  /// في تسجيلات الفجر فقط.
  Future<void> _applyPrayerToAll(_PrayerSpec source) async {
    for (final p in _prayers) {
      if (p.key == source.key) continue;
      // تسجيل فجر فقط لا يُنسخ لباقي الصلوات؛ يبقى اختيارها كما هو.
      final sourceMuezzin =
          _muezzin[source.key] ?? AdhanSounds.defaultMuezzinFor(source.key);
      if (MuezzinCatalog.allowedFor(sourceMuezzin, p.key)) {
        _muezzin[p.key] = sourceMuezzin;
      }
      // الفجر بلا تنبيه قبل: لا يُنسخ إليه قبلُ غيره أبدًا.
      _before[p.key] = p.key == 'fajr' ? 0 : (_before[source.key] ?? 0);
      _after[p.key] = _after[source.key] ?? 0;
      await _save('prayer_muezzin_${p.key}', _muezzin[p.key]!, resync: false);
      await _save(
        'prayer_notif_${p.key}_before',
        _before[p.key]!,
        resync: false,
      );
      await _save('prayer_notif_${p.key}_after', _after[p.key]!, resync: false);
    }
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
    _diagStale = true;
    if (mounted) setState(() {});
  }

  Widget _volumeCard(AppLocalizations l10n) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.volume_up_rounded,
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ),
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
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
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
              activeColor: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              label: '$_volumePct%',
              onChanged: (v) => setState(() => _volumePct = v.round()),
              onChangeEnd: (v) =>
                  _save('adhan_volume_pct', v.round(), resync: false),
            ),
          ),
          Text(
            _volumePct == 0 ? l10n.notifVolumeZero : l10n.notifVolumeNote,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: thalabMuted(context),
            ),
          ),
        ],
      ),
    );
  }

  /// قناة صوت الأذان: افتراضيًا قناة الإشعارات كما هو؛ خيار
  /// نقلها لقناة الوسائط (STREAM_MUSIC) فزرار الصوت يوطّي
  /// الأذان، وسطر تابع لقفل الصوت بأي ضغطة زرار صوت أثناء
  /// الأذان (يعمل مع قناة الوسائط فقط، فيُعطَّل بدونها).
  /// يقرأهما النظام الأصلي لحظة التشغيل: حفظ بلا إعادة جدولة.
  Widget _mediaChannelCard(AppLocalizations l10n) {
    Widget row({
      required IconData icon,
      required String title,
      required String subtitle,
      required bool value,
      required ValueChanged<bool>? onChanged,
    }) {
      final enabled = onChanged != null;
      return Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                icon,
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ),
                size: 20,
              ),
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
                      height: 1.35,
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
                ],
              ),
            ),
            _labelledSwitch(label: title, value: value, onChanged: onChanged),
          ],
        ),
      );
    }

    return _card(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        children: [
          row(
            icon: Icons.speaker_rounded,
            title: l10n.notifMediaChannel,
            subtitle: l10n.notifMediaChannelSub,
            value: _mediaChannel,
            onChanged: (v) {
              setState(() => _mediaChannel = v);
              _save('adhan_media_channel', v, resync: false);
            },
          ),
          const Divider(height: 20),
          row(
            icon: Icons.volume_off_rounded,
            title: l10n.notifVolumeKeyStop,
            subtitle: l10n.notifVolumeKeyStopSub,
            value: _volumeKeyStop,
            onChanged: _mediaChannel
                ? (v) {
                    setState(() => _volumeKeyStop = v);
                    _save('adhan_volume_key_stop', v, resync: false);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  Widget _testCard(AppLocalizations l10n) {
    return _card(
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ThalabPalette.accent(context),
                minimumSize: const Size(0, 48),
              ),
              onPressed: () async {
                await RafiqNotificationsService.instance.sendTestScheduledAdhan(
                  delaySeconds: 5,
                );
                if (!mounted) return;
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
                foregroundColor: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ),
                side: BorderSide(
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
                minimumSize: const Size(0, 48),
              ),
              onPressed: () async {
                await RafiqNotificationsService.instance
                    .resyncFromSavedLocation();
                await _refreshDiagnostics();
                if (!mounted) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n.notifResyncDone)));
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
    );
  }

  Widget _prayersTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          l10n.notifPrayersSection,
          l10n.notifSummaryMuezzinBeforeAfter,
        ),
        for (var i = 0; i < _prayers.length; i++)
          _prayerCard(l10n, i, _prayers[i]),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
              side: const BorderSide(color: Color(0xFFB83A18)),
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () => _applyPrayerToAll(
              _prayers.firstWhere((p) => p.key == 'maghrib'),
            ),
            child: Text(
              l10n.notifApplyMaghrib,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.notifPrayersHint,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: thalabMuted(context)),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.notifSoundsDesignNote,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: thalabMuted(context)),
        ),
      ],
    );
  }

  Widget _adhkarTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(l10n.notifAdhkarSection, l10n.notifTapTimeChange),
        _reminderTile(
          l10n: l10n,
          title: l10n.notifMorning,
          subtitle: l10n.notifDailyAt(_timeLabel(l10n, _mH, _mM)),
          icon: Icons.wb_sunny_outlined,
          value: _azkarMorning,
          timeLabel: _timeLabel(l10n, _mH, _mM),
          onChanged: (v) {
            setState(() => _azkarMorning = v);
            _save('notif_azkar_morning', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_morning_hour',
              'notif_morning_min',
              _mH,
              _mM,
              (h, m) {
                _mH = h;
                _mM = m;
              },
            );
            if (picked && !_azkarMorning) {
              setState(() => _azkarMorning = true);
              await _save('notif_azkar_morning', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          title: l10n.notifEvening,
          subtitle: l10n.notifDailyAt(_timeLabel(l10n, _eH, _eM)),
          icon: Icons.nights_stay_outlined,
          value: _azkarEvening,
          timeLabel: _timeLabel(l10n, _eH, _eM),
          onChanged: (v) {
            setState(() => _azkarEvening = v);
            _save('notif_azkar_evening', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_evening_hour',
              'notif_evening_min',
              _eH,
              _eM,
              (h, m) {
                _eH = h;
                _eM = m;
              },
            );
            if (picked && !_azkarEvening) {
              setState(() => _azkarEvening = true);
              await _save('notif_azkar_evening', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          title: l10n.notifAfterPrayer,
          subtitle: l10n.notifAfterPrayerSub('$_afterPrayerMins'),
          icon: Icons.self_improvement_rounded,
          value: _afterPrayer,
          timeLabel: l10n.notifChipAfter('$_afterPrayerMins'),
          onChanged: (v) {
            setState(() => _afterPrayer = v);
            _save('notif_after_prayer', v);
          },
          onTimeTap: () async {
            final chosen = await _popupChoice<int>(
              title: l10n.notifAfterPrayerMinsTitle,
              subtitle: l10n.notifAfterPrayer,
              options: [
                for (final v in _afterPrayerOptions)
                  (v, l10n.notifChipAfter('$v'), ''),
              ],
              selected: _afterPrayerMins,
            );
            if (chosen != null) {
              setState(() {
                _afterPrayerMins = chosen;
                _afterPrayer = true;
              });
              await _save('notif_after_prayer_mins', chosen, resync: false);
              await _save('notif_after_prayer', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          title: l10n.notifSleep,
          subtitle: l10n.notifDailyAt(_timeLabel(l10n, _sH, _sM)),
          icon: Icons.dark_mode_outlined,
          value: _azkarSleep,
          timeLabel: _timeLabel(l10n, _sH, _sM),
          onChanged: (v) {
            setState(() => _azkarSleep = v);
            _save('notif_azkar_sleep', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_sleep_hour',
              'notif_sleep_min',
              _sH,
              _sM,
              (h, m) {
                _sH = h;
                _sM = m;
              },
            );
            if (picked && !_azkarSleep) {
              setState(() => _azkarSleep = true);
              await _save('notif_azkar_sleep', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          title: l10n.notifDailyDhikr,
          subtitle: l10n.notifDailyDhikrSub,
          icon: Icons.favorite_rounded,
          value: _dailyDhikr,
          timeLabel: _timeLabel(l10n, _dhikrH, _dhikrM),
          onChanged: (v) {
            setState(() => _dailyDhikr = v);
            _save('notif_daily_dhikr', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_daily_dhikr_hour',
              'notif_daily_dhikr_min',
              _dhikrH,
              _dhikrM,
              (h, m) {
                _dhikrH = h;
                _dhikrM = m;
              },
            );
            if (picked && !_dailyDhikr) {
              setState(() => _dailyDhikr = true);
              await _save('notif_daily_dhikr', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          title: l10n.notifWird,
          subtitle: l10n.notifWirdDaily(_timeLabel(l10n, _wH, _wM)),
          icon: Icons.menu_book_rounded,
          value: _wird,
          timeLabel: _timeLabel(l10n, _wH, _wM),
          onChanged: (v) {
            setState(() => _wird = v);
            _save('notif_quran_wird', v);
          },
          onTimeTap: () async {
            final picked = await _pickTime(
              'notif_wird_hour',
              'notif_wird_min',
              _wH,
              _wM,
              (h, m) {
                _wH = h;
                _wM = m;
              },
            );
            if (picked && !_wird) {
              setState(() => _wird = true);
              await _save('notif_quran_wird', true);
            }
          },
        ),
        _reminderTile(
          l10n: l10n,
          title: l10n.notifRamadan,
          subtitle: l10n.notifRamadanSub,
          icon: Icons.nightlight_round,
          value: _ramadanNotif,
          // بلا حبة وقت: «سحور • إفطار • تراويح» كانت تزحم النص
          // وتقصّه، والوصف يقولها أصلًا وليست قابلة للضغط.
          onChanged: (v) {
            setState(() => _ramadanNotif = v);
            _save('notif_ramadan', v);
          },
        ),
        const SizedBox(height: 4),
        Text(
          l10n.notifAdhkarHint,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            height: 1.6,
            color: thalabMuted(context),
          ),
        ),
      ],
    );
  }

  Widget _quietTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // «تنبيهات أخرى» أعلى التبويب لا أسفله.
        _sectionTitle(l10n.notifOtherSection, ''),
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
          subtitle: l10n.notifRafiqiDailySub,
          icon: Icons.eco_rounded,
          value: _rafiqiDaily,
          timeLabel: _timeLabel(l10n, _rafiqiH, _rafiqiM),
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
        _sectionTitle(l10n.notifQuietSection, l10n.notifQuietSub),
        _card(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.10),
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
              Semantics(
                button: true,
                label: l10n.notifChangeTimeTooltip(l10n.notifQuietHours),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _pickTime(
                    'notif_quiet_hour',
                    'notif_quiet_min',
                    _quietH,
                    _quietM,
                    (h, m) {
                      _quietH = h;
                      _quietM = m;
                    },
                  ),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ThalabPalette.accent(context)
                          .withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _timeLabel(l10n, _quietH, _quietM),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFB83A18),
                      ),
                    ),
                  ),
                ),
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
        _card(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              const Icon(
                Icons.vibration_rounded,
                color: Color(0xFFB83A18),
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.settingsFollowRinger,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      _followRinger
                          ? l10n.notifFollowRingerOn
                          : l10n.notifFollowRingerOff,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ],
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
        _volumeCard(l10n),
        _mediaChannelCard(l10n),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.notifOwnSound,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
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
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _importingUserSound
                    ? null
                    : () => _importUserSound(),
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
              for (final u in _userSounds)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.person_rounded,
                    color: Color(0xFFB83A18),
                  ),
                  title: Text(
                    u.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    l10n.notifUserSoundNote(_formatSize(l10n, u.bytes)),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _previewing == u.id
                            ? l10n.notifPreviewStop
                            : l10n.notifUserSoundPreviewTooltip(u.name),
                        onPressed: () => _previewMuezzin('', u.id),
                        icon: Icon(
                          _previewing == u.id
                              ? Icons.stop_circle_rounded
                              : Icons.play_circle_outline_rounded,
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
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                l10n.notifSoundsStorageTotal(
                  _formatSize(l10n, _soundsStorageBytes),
                ),
                style: TextStyle(fontSize: 11, color: thalabMuted(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        _statusCard(l10n),
        _testCard(l10n),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              l10n.notifHubTitle,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            Text(
              l10n.notifHubSubtitle,
              style: TextStyle(fontSize: 11, color: thalabMuted(context)),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // شفاف: تدرّج «سماوي» المعتمد خلف الشاشة كلها.
            colors: [Colors.transparent, Colors.transparent],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _hero(l10n),
            const SizedBox(height: 12),
            _tabs(l10n),
            const SizedBox(height: 12),
            if (_tab == 0)
              _prayersTab(l10n)
            else if (_tab == 1)
              _adhkarTab(l10n)
            else
              _quietTab(l10n),
          ],
        ),
      ),
    );
  }
}
