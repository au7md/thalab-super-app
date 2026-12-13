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
import '../../core/prayer_calc.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/theme.dart';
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
    _PrayerSpec('fajr', Icons.wb_twilight_rounded, Color(0xFF2B5876)),
    _PrayerSpec('dhuhr', Icons.wb_sunny_rounded, Color(0xFFD97706)),
    _PrayerSpec('asr', Icons.wb_sunny_outlined, ThalabTheme.foxOrange),
    _PrayerSpec('maghrib', Icons.nights_stay_outlined, Color(0xFF9D174D)),
    _PrayerSpec('isha', Icons.dark_mode_rounded, Color(0xFF4F46E5)),
  ];
  static const List<int> _beforeOptions = [0, 5, 10, 15, 30];
  static const List<int> _afterOptions = [0, 10, 15, 20, 25];

  bool _master = true;
  bool _followRinger = true;
  final Map<String, bool> _adhan = {};
  final Map<String, String> _muezzin = {};
  final Map<String, int> _before = {};
  final Map<String, int> _after = {};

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

  /// الأصوات المتاحة على الجهاز، والتقدم لكل صوت بينزل دلوقتي.
  Set<String> _downloaded = {AdhanSounds.bundledId};
  final Map<String, double> _downloading = {};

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
    // ثم _refreshDownloaded يتحقق من القرص ويحدّث.
    _userSounds = UserAdhanSounds.cached;
    _downloaded = {
      AdhanSounds.bundledId,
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
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _master = prefs.getBool('notif_master_enabled') ?? true;
      _followRinger = prefs.getBool('adhan_follow_ringer') ?? true;
      for (final p in _prayers) {
        final k = p.key;
        _adhan[k] = prefs.getBool('prayer_notif_${k}_adhan') ?? true;
        // الافتراضي الصوت المدمج: بيشتغل من غير إنترنت ومن غير تنزيل.
        _muezzin[k] =
            prefs.getString('prayer_muezzin_$k') ?? AdhanSounds.bundledId;
        _before[k] =
            prefs.getInt('prayer_notif_${k}_before') ?? (k == 'fajr' ? 15 : 10);
        _after[k] =
            prefs.getInt('prayer_notif_${k}_after') ?? (k == 'fajr' ? 20 : 15);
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
      _volumePct = prefs.getInt('adhan_volume_pct') ?? 100;
      _locName = prefs.getString('saved_loc_name');
      _locIsDefault = prefs.getDouble('saved_lat') == null &&
          prefs.getDouble('prayer_lat') == null;
    });
    _recalcTimes(prefs);
    await _refreshDownloaded();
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
    final pt =
        PrayerTimes(Coordinates(lat, lng), DateComponents.from(now), params);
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
            _prayerName(l10n, p.key), _timeLabel(l10n, t.hour, t.minute), rel);
      }
    }
    if (_activePrayers == 0) return l10n.notifAllAdhanOff;
    final first = _prayers.firstWhere((p) => _adhan[p.key] == true);
    final tomorrowTimes = _timesMap(_ptTomorrow);
    final t = tomorrowTimes?[first.key];
    if (t == null) return l10n.notifActiveCount('$_activePrayers');
    return l10n.notifNextAdhanTomorrow(
        _prayerName(l10n, first.key), _timeLabel(l10n, t.hour, t.minute));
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
    for (final m in [
      ...RafiqNotificationsService.fajrMuezzins,
      ...RafiqNotificationsService.generalMuezzins,
    ]) {
      if (m.id == muezzinId) return m.nameFor(AppLocalizations.of(context));
    }
    return AdhanSounds.nameOf(muezzinId);
  }

  String _timeLabel(AppLocalizations l10n, int h, int m) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? l10n.notifAm : l10n.notifPm}';
  }

  Future<void> _refreshDownloaded() async {
    final user = await UserAdhanSounds.load(force: true);
    final set = await AdhanSounds.downloaded();
    final storage = await AdhanSounds.downloadedBytes();
    if (mounted) {
      setState(() {
        _userSounds = user;
        _downloaded = set;
        _soundsStorageBytes = storage;
      });
    }
  }

  /// خيارات المؤذن لصلاة: المدمجة/المنزَّلة كما هي، وبجانبها أصوات
  /// المستخدم المستوردة (للفجر وباقي الصلوات على حد سواء).
  List<MuezzinOption> _muezzinOptions(AppLocalizations l10n, String key) {
    final base = key == 'fajr'
        ? RafiqNotificationsService.fajrMuezzins
        : RafiqNotificationsService.generalMuezzins;
    return [
      ...base,
      for (final u in _userSounds)
        MuezzinOption(
          u.id,
          nameOverride: u.name,
          noteOverride:
              l10n.notifUserSoundOptionNote(_formatSize(l10n, u.bytes)),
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
        UserAdhanError.copyFailed =>
          l10n.notifUserSoundErrFailed,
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
      await _refreshDownloaded();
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
      await _refreshDownloaded();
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
    // أي صلاة كانت تستخدمه ترجع للمدمج صراحة، لا اختيار معلّق.
    final prefs = await SharedPreferences.getInstance();
    for (final prayer in _prayers) {
      if (_muezzin[prayer.key] == sound.id) {
        _muezzin[prayer.key] = AdhanSounds.bundledId;
        await prefs.setString(
          'prayer_muezzin_${prayer.key}',
          AdhanSounds.bundledId,
        );
      }
    }
    await _refreshDownloaded();
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.notifSoundDeleted(sound.name))));
  }

  /// ينزّل صوت أذان ويتحقق من بصمته، وبعدها يعيد جدولة التنبيهات
  /// عشان المواقيت الجاية تشتغل بالصوت الجديد.
  Future<void> _downloadSound(String id, {VoidCallback? onTick}) async {
    if (_downloading.containsKey(id)) return;
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    setState(() => _downloading[id] = 0);
    onTick?.call();
    try {
      await AdhanSounds.download(id, onProgress: (prog) {
        if (mounted) setState(() => _downloading[id] = prog);
        onTick?.call();
      });
      await _refreshDownloaded();
      await RafiqNotificationsService.instance.resyncFromSavedLocation();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(l10n.notifSoundDownloaded(AdhanSounds.nameOf(id)))));
    } catch (e) {
      if (!mounted) return;
      // رسالة مفهومة بدل نص الاستثناء الخام.
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.notifSoundDownloadFailed)));
    } finally {
      if (mounted) setState(() => _downloading.remove(id));
      onTick?.call();
    }
  }

  Future<void> _deleteSound(String id) async {
    if (AdhanSounds.isBundled(id)) return;
    final l10n = AppLocalizations.of(context);
    Haptics.selectionClick();
    await AdhanSounds.deleteDownload(id);
    await _refreshDownloaded();
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l10n.notifSoundDeleted(AdhanSounds.nameOf(id)))));
  }

  Widget _soundTile(AppLocalizations l10n, AdhanSound s) {
    final theme = Theme.of(context);
    final bundled = AdhanSounds.isBundled(s.id);
    final done = _downloaded.contains(s.id);
    final prog = _downloading[s.id];
    final mb = (s.bytes / (1024 * 1024)).toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: ThalabTheme.foxOrange
                  .withValues(alpha: bundled ? 0.18 : 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
                bundled ? Icons.verified_rounded : Icons.download_rounded,
                size: 18,
                color: bundled ? ThalabTheme.foxOrange : thalabMuted(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // أسماء المؤذنين أعلام تبقى بالعربية في كل اللغات.
                Text(s.nameFor(l10n),
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                Text(
                  bundled
                      ? l10n.notifSoundBundledNote
                      : prog != null
                          ? l10n
                              .notifSoundDownloading('${(prog * 100).round()}')
                          : done
                              ? l10n.notifSoundOnDevice(mb)
                              : l10n.notifSoundDownloadSize(mb),
                  style: TextStyle(fontSize: 11, color: thalabMuted(context)),
                ),
                if (prog != null) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: prog,
                      minHeight: 4,
                      backgroundColor: theme.dividerColor,
                      color: ThalabTheme.foxOrange,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (bundled)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Text(l10n.notifSoundInApp,
                  style: const TextStyle(
                      fontSize: 10.5, fontWeight: FontWeight.w700)),
            )
          else if (prog != null)
            const SizedBox(
              width: 34,
              height: 34,
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (done)
            IconButton(
              tooltip: l10n.notifSoundDeleteTooltip(s.nameFor(l10n)),
              visualDensity: VisualDensity.compact,
              onPressed: () => _deleteSound(s.id),
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
            )
          else
            IconButton(
              tooltip: l10n.notifSoundDownloadTooltip(s.nameFor(l10n)),
              visualDensity: VisualDensity.compact,
              onPressed: () => _downloadSound(s.id),
              icon: const Icon(Icons.download_rounded, size: 20),
            ),
        ],
      ),
    );
  }

  Widget _soundsCard(AppLocalizations l10n) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.notifSoundsIntro,
            style: TextStyle(
                fontSize: 11.5, height: 1.6, color: thalabMuted(context)),
          ),
          const SizedBox(height: 6),
          for (final s in AdhanSounds.all) _soundTile(l10n, s),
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
              onPressed: _importingUserSound ? null : _importUserSound,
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
              color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.person_rounded,
              size: 18,
              color: ThalabTheme.foxOrange,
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
            visualDensity: VisualDensity.compact,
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
            visualDensity: VisualDensity.compact,
            onPressed: () => _renameUserSound(u),
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
          IconButton(
            tooltip: l10n.notifSoundDeleteTooltip(u.name),
            visualDensity: VisualDensity.compact,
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
    // المعاينة لازم تسمع اللي هيشتغل فعلًا: صوت لسه ما نزلش يعني
    // المدمج، ونقول كده صراحة بدل ما المستخدم يفتكر إنه سمع اختياره.
    final available = muezzinId == 'default' || _downloaded.contains(muezzinId);
    final playId = available ? muezzinId : AdhanSounds.bundledId;
    final ok =
        await RafiqNotificationsService.instance.nativeAction('playNow', {
      'title': l10n.notifPreviewListen,
      'body': _nameOf(playId),
      'muezzin': nativeMuezzinArg(muezzinId, playId),
      'followRinger': false,
    });
    if (!mounted) return;
    setState(() => _previewing = ok ? muezzinId : null);
    if (ok && !available) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.notifPreviewFallback)));
    }
  }

  Future<void> _pickTime(String hKey, String mKey, int h, int m,
      void Function(int, int) apply) async {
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
            child: Text(title,
                style: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w900)),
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
                    ThalabTheme.foxOrange.withValues(alpha: 0.35),
                    ThalabTheme.foxOrange.withValues(alpha: 0),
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
    return Semantics(
      label: label,
      child: Switch(
        value: value,
        activeThumbColor: ThalabTheme.foxOrange,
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
            colors: _master
                ? [
                    ThalabTheme.foxOrange
                        .withValues(alpha: isDark ? 0.30 : 0.18),
                    theme.cardColor,
                  ]
                : [theme.cardColor, theme.cardColor],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(26),
          border:
              Border.all(color: ThalabTheme.foxOrange.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                FoxMascot(
                  size: 58,
                  mood: _master ? FoxMood.happy : FoxMood.sleepy,
                  showBadge: false,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.notifHubTitle,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 3),
                      Text(
                        _master ? _nextAdhanLine(l10n) : l10n.notifAllOff,
                        style: TextStyle(
                            fontSize: 12.5, color: thalabMuted(context)),
                      ),
                    ],
                  ),
                ),
                _labelledSwitch(
                  label: l10n.settingsAllNotifications,
                  value: _master,
                  onChanged: (v) {
                    setState(() => _master = v);
                    _save('notif_master_enabled', v);
                  },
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
                  Icon(Icons.vibration_rounded,
                      color: ThalabTheme.foxOrange, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _followRinger
                          ? l10n.notifFollowRingerOn
                          : l10n.notifFollowRingerOff,
                      style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: thalabMuted(context)),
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
            ? ThalabTheme.foxOrange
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
                Text(title,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: thalabMuted(context))),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 4),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ThalabTheme.foxOrange,
                      side: BorderSide(color: ThalabTheme.foxOrange),
                      minimumSize: const Size(0, 38),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: onAction,
                    child: Text(actionLabel,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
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
                  child: Text(l10n.notifStatusTitle,
                      style: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w900)),
                ),
              ),
              IconButton(
                tooltip: l10n.notifStatusRefresh,
                visualDensity: VisualDensity.compact,
                onPressed: _refreshDiagnostics,
                icon: Icon(Icons.refresh_rounded,
                    color: ThalabTheme.foxOrange, size: 20),
              ),
            ],
          ),
          if (diag == null)
            Text(l10n.notifStatusChecking,
                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)))
          else if ((diag['nativeError'] as String? ?? '').isNotEmpty &&
              diag['notificationsEnabled'] == null)
            Text(l10n.notifStatusUnavailable,
                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)))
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
                        await RafiqNotificationsService.instance
                            .nativeAction('openAppSettings');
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
                  : () => RafiqNotificationsService.instance
                      .nativeAction('openBatterySettings'),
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
                      '${(diag['scheduledCount'] as num).toInt()}'),
                if (diag['pluginPending'] is num &&
                    (diag['pluginPending'] as num) >= 0)
                  l10n.notifPendingReminders(
                      '${(diag['pluginPending'] as num).toInt()}'),
              ].join(' • '),
              style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
            ),
            if (diag['nextAlarmMs'] is num && (diag['nextAlarmMs'] as num) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  l10n.notifNextAlarm(_alarmLabel(
                      l10n,
                      DateTime.fromMillisecondsSinceEpoch(
                          (diag['nextAlarmMs'] as num).toInt()))),
                  style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                ),
              ),
            if ((diag['lastError'] as String? ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  l10n.notifLastError(diag['lastError'] as String),
                  style: TextStyle(
                      fontSize: 11, color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
          const Divider(height: 18),
          _statusRow(
            icon: Icons.place_rounded,
            title: l10n.notifLocationBasis(place),
            subtitle: l10n.notifLocationTravelNote,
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
    final on = _adhan[p.key] == true && _master;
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
                    ThalabTheme.foxOrange.withValues(alpha: 0.06),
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
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
                Text(_prayerName(l10n, p.key),
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 15)),
                if (isNext && on) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: p.color,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(l10n.notifNextBadge,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold)),
                  ),
                ],
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _adhan[p.key] == true
                      ? l10n.notifAdhanOnHint
                      : remindersOn
                          ? l10n.notifAdhanOffRemindersOn
                          : l10n.notifAdhanOff,
                  style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _miniChip(Icons.record_voice_over_rounded,
                        _nameOf(_muezzin[p.key] ?? currentMuezzin)),
                    _miniChip(
                        Icons.notifications_none_rounded,
                        before > 0
                            ? l10n.notifChipBefore('$before')
                            : l10n.notifChipBeforeOff),
                    _miniChip(
                        Icons.timer_outlined,
                        after > 0
                            ? l10n.notifChipAfter('$after')
                            : l10n.notifChipAfterOff),
                  ],
                ),
              ],
            ),
            trailing: _labelledSwitch(
              label: l10n.notifPrayerAdhanSemantics(_prayerName(l10n, p.key)),
              value: _adhan[p.key] == true,
              onChanged: (v) {
                setState(() => _adhan[p.key] = v);
                _save('prayer_notif_${p.key}_adhan', v);
              },
            ),
            children: [
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.color,
                    side: BorderSide(color: p.color),
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => _openPrayerSheet(l10n, p),
                  icon: const Icon(Icons.tune_rounded),
                  label: Text(l10n.notifCustomizeButton,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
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
                  18, 4, 18, 18 + MediaQuery.of(sheetCtx).viewInsets.bottom),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.notifSheetTitle(_prayerName(l10n, p.key)),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: p.color)),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: currentMuezzin,
                      isExpanded: true,
                      decoration:
                          InputDecoration(labelText: l10n.notifMuezzinLabel),
                      items: muezzins
                          .map((m) => DropdownMenuItem(
                                value: m.id,
                                child: Text(m.nameFor(l10n),
                                    overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _muezzin[p.key] = v);
                        _save('prayer_muezzin_${p.key}', v);
                        changed();
                        // الصوت مش على الجهاز؟ ننزّله فوراً؛ لحد ما يخلص
                        // الأذان بيشتغل بالمدمج.
                        if (v != 'default' &&
                            !UserAdhanSounds.isUserId(v) &&
                            !_downloaded.contains(v)) {
                          _downloadSound(v, onTick: changed);
                        }
                      },
                    ),
                    if (currentMuezzin != 'default') ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            _downloaded.contains(currentMuezzin)
                                ? Icons.check_circle_rounded
                                : Icons.cloud_download_rounded,
                            size: 16,
                            color: _downloaded.contains(currentMuezzin)
                                ? ThalabTheme.foxOrange
                                : thalabMuted(context),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _downloading.containsKey(currentMuezzin)
                                  ? l10n.notifSoundDownloadingFallback
                                  : _downloaded.contains(currentMuezzin)
                                      ? l10n.notifSoundReady
                                      : l10n.notifSoundNotDownloaded,
                              style: TextStyle(
                                  fontSize: 11, color: thalabMuted(context)),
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
                                labelText: l10n.notifBeforeLabel),
                            items: _beforeOptions
                                .map((v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(v == 0
                                          ? l10n.notifNone
                                          : l10n.notifMinutes('$v')),
                                    ))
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
                                labelText: l10n.notifAfterLabel),
                            items: _afterOptions
                                .map((v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(v == 0
                                          ? l10n.notifNone
                                          : l10n.notifMinutes('$v')),
                                    ))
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
                          color: thalabMuted(context)),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: p.color,
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () async {
                        await _previewMuezzin(p.key, currentMuezzin);
                        setSheet(() {});
                      },
                      icon: Icon(isPreviewing
                          ? Icons.stop_circle_rounded
                          : Icons.play_circle_fill_rounded),
                      label: Text(
                          isPreviewing
                              ? l10n.notifPreviewStop
                              : l10n.notifPreviewListen,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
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
        color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: ThalabTheme.foxOrange),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ThalabTheme.foxOrange),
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
              color: ThalabTheme.foxOrange.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: ThalabTheme.foxOrange, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14)),
                Text(subtitle,
                    style:
                        TextStyle(fontSize: 11.5, color: thalabMuted(context))),
              ],
            ),
          ),
          if (onTimeTap != null)
            IconButton(
              tooltip: l10n.notifChangeTimeTooltip(title),
              visualDensity: VisualDensity.compact,
              onPressed: onTimeTap,
              icon: Icon(Icons.schedule_rounded,
                  color: ThalabTheme.foxOrange, size: 20),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(l10n.notifHubTitle),
        centerTitle: true,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? const [Color(0xFF121316), Color(0xFF1B1410)]
                : const [Color(0xFFFFF8F0), Color(0xFFFFE9D3)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            _hero(l10n),
            const SizedBox(height: 10),
            _statusCard(l10n),
            _sectionTitle('🔊', l10n.notifVolumeSection),
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.volume_up_rounded,
                          color: ThalabTheme.foxOrange),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(l10n.notifVolumeLabel,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14)),
                      ),
                      Text('$_volumePct%',
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: ThalabTheme.foxOrange)),
                    ],
                  ),
                  Semantics(
                    label: l10n.notifVolumeLabel,
                    child: Slider(
                      value: _volumePct.toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 20,
                      activeColor: ThalabTheme.foxOrange,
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
                        color: thalabMuted(context)),
                  ),
                ],
              ),
            ),
            _sectionTitle('⬇️', l10n.notifSoundsSection),
            _soundsCard(l10n),
            _sectionTitle('🕌', l10n.notifPrayersSection),
            for (var i = 0; i < _prayers.length; i++)
              _prayerCard(l10n, i, _prayers[i]),
            _sectionTitle('📿', l10n.notifRemindersSection),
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
                  'notif_morning_hour', 'notif_morning_min', _mH, _mM, (h, m) {
                _mH = h;
                _mM = m;
              }),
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
                  'notif_evening_hour', 'notif_evening_min', _eH, _eM, (h, m) {
                _eH = h;
                _eM = m;
              }),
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
                  'notif_sleep_hour', 'notif_sleep_min', _sH, _sM, (h, m) {
                _sH = h;
                _sM = m;
              }),
            ),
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
                  'notif_wird_hour', 'notif_wird_min', _wH, _wM, (h, m) {
                _wH = h;
                _wM = m;
              }),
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
            _sectionTitle('🛠️', l10n.notifTestSection),
            _card(
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ThalabTheme.foxOrange,
                        minimumSize: const Size(0, 46),
                      ),
                      onPressed: () async {
                        await RafiqNotificationsService.instance
                            .sendTestScheduledAdhan(delaySeconds: 5);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.notifTestAdhanHint)));
                      },
                      icon: const Icon(Icons.timer_rounded),
                      label: Text(l10n.notifTestAdhanButton,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ThalabTheme.foxOrange,
                        side: BorderSide(color: ThalabTheme.foxOrange),
                        minimumSize: const Size(0, 46),
                      ),
                      onPressed: () async {
                        await RafiqNotificationsService.instance
                            .resyncFromSavedLocation();
                        await _refreshDiagnostics();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.notifResyncDone)));
                      },
                      icon: const Icon(Icons.sync_rounded),
                      label: Text(l10n.notifResyncButton,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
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
