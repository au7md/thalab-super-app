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
import '../../core/prayer_calc.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';

/// مركز الإشعارات الموحد: كل تنبيهات رفيق في مكان واحد.
/// يقرأ ويكتب نفس مفاتيح SharedPreferences اللي بتقراها الجدولة، فمفيش نسخ متكررة.
class NotificationsHubScreen extends StatefulWidget {
  const NotificationsHubScreen({super.key});

  @override
  State<NotificationsHubScreen> createState() => _NotificationsHubScreenState();
}

class _PrayerSpec {
  final String key;
  final String name;
  final IconData icon;
  final Color color;
  const _PrayerSpec(this.key, this.name, this.icon, this.color);
}

class _NotificationsHubScreenState extends State<NotificationsHubScreen> {
  static final List<_PrayerSpec> _prayers = [
    _PrayerSpec('fajr', 'الفجر', Icons.wb_twilight_rounded, Color(0xFF2B5876)),
    _PrayerSpec('dhuhr', 'الظهر', Icons.wb_sunny_rounded, Color(0xFFD97706)),
    _PrayerSpec('asr', 'العصر', Icons.wb_sunny_outlined, ThalabTheme.foxOrange),
    _PrayerSpec(
        'maghrib', 'المغرب', Icons.nights_stay_outlined, Color(0xFF9D174D)),
    _PrayerSpec('isha', 'العشاء', Icons.dark_mode_rounded, Color(0xFF4F46E5)),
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
  PrayerTimes? _pt;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    if (_previewing != null) {
      RafiqNotificationsService.instance.nativeAction('stop');
    }
    super.dispose();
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
    });
    _recalcTimes(prefs);
    await _refreshDownloaded();
  }

  void _recalcTimes(SharedPreferences prefs) {
    final lat = prefs.getDouble('saved_lat') ??
        prefs.getDouble('prayer_lat') ??
        30.0444;
    final lng = prefs.getDouble('saved_lng') ??
        prefs.getDouble('prayer_lng') ??
        31.2357;
    final params = prayerParamsFor(lat, lng);
    params.madhab = Madhab.shafi;
    final pt = PrayerTimes(
        Coordinates(lat, lng), DateComponents.from(DateTime.now()), params);
    if (mounted) setState(() => _pt = pt);
  }

  Map<String, DateTime>? _timesMap() {
    final pt = _pt;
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

  String _nextAdhanLine() {
    final times = _timesMap();
    if (times == null) return 'أذان مفعّل لـ $_activePrayers من 5 صلوات';
    final now = DateTime.now();
    for (final p in _prayers) {
      if (_adhan[p.key] != true) continue;
      final t = times[p.key]!;
      if (t.isAfter(now)) {
        final diff = t.difference(now);
        final h = diff.inHours;
        final m = diff.inMinutes % 60;
        final rel = h > 0 ? 'بعد $h س $m د' : 'بعد $m د';
        return 'الأذان الجاي: ${p.name} ${_timeAr(t.hour, t.minute)} • $rel';
      }
    }
    if (_activePrayers == 0) return 'كل الأذانات متوقفة';
    final first = _prayers.firstWhere((p) => _adhan[p.key] == true);
    return 'الأذان الجاي: ${first.name} غداً';
  }

  /// يحفظ قيمة ثم يعيد جدولة كل التنبيهات فوراً.
  Future<void> _save(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    }
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  int get _activePrayers => _prayers.where((p) => _adhan[p.key] == true).length;

  String _nameOf(String muezzinId) {
    for (final m in [
      ...RafiqNotificationsService.fajrMuezzins,
      ...RafiqNotificationsService.generalMuezzins,
    ]) {
      if (m.id == muezzinId) return m.name;
    }
    return 'الأذان';
  }

  String _timeAr(int h, int m) {
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'صباحاً' : 'مساءً'}';
  }

  Future<void> _refreshDownloaded() async {
    final set = await AdhanSounds.downloaded();
    if (mounted) setState(() => _downloaded = set);
  }

  /// ينزّل صوت أذان ويتحقق من بصمته، وبعدها يعيد جدولة التنبيهات
  /// عشان المواقيت الجاية تشتغل بالصوت الجديد.
  Future<void> _downloadSound(String id, {VoidCallback? onTick}) async {
    if (_downloading.containsKey(id)) return;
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
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تنزيل ${AdhanSounds.nameOf(id)}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('التنزيل ماكملش: $e — جرّب تاني')));
    } finally {
      if (mounted) setState(() => _downloading.remove(id));
      onTick?.call();
    }
  }

  Future<void> _deleteSound(String id) async {
    if (AdhanSounds.isBundled(id)) return;
    Haptics.selectionClick();
    await AdhanSounds.deleteDownload(id);
    await _refreshDownloaded();
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حذف ${AdhanSounds.nameOf(id)} من الجهاز')));
  }

  Widget _soundTile(AdhanSound s) {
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
              color: ThalabPalette.accent(context)
                  .withValues(alpha: bundled ? 0.18 : 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
                bundled ? Icons.verified_rounded : Icons.download_rounded,
                size: 18,
                color: bundled
                    ? ThalabPalette.accent(context)
                    : thalabMuted(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w800)),
                Text(
                  bundled
                      ? 'مدمج — يعمل دايماً بدون إنترنت'
                      : prog != null
                          ? 'بينزل… ${(prog * 100).round()}%'
                          : done
                              ? 'متاح على الجهاز • $mb م.ب'
                              : 'تنزيل • $mb م.ب',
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
                      color: ThalabPalette.accent(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (bundled)
            const Padding(
              padding: EdgeInsetsDirectional.only(end: 6),
              child: Text('داخل التطبيق',
                  style:
                      TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700)),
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
              tooltip: 'حذف من الجهاز',
              visualDensity: VisualDensity.compact,
              onPressed: () => _deleteSound(s.id),
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
            )
          else
            IconButton(
              tooltip: 'تنزيل',
              visualDensity: VisualDensity.compact,
              onPressed: () => _downloadSound(s.id),
              icon: const Icon(Icons.download_rounded, size: 20),
            ),
        ],
      ),
    );
  }

  Widget _soundsCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'أذان واحد مدمج جوه التطبيق بيشتغل دايماً بدون إنترنت. '
            'التسعة الباقيين بينزلوا لما تختارهم، والتنزيل بيتحقق من الملف وبيستكمل لو النت قطع. '
            'المدمج مايتحذفش أبداً.',
            style: TextStyle(
                fontSize: 11.5, height: 1.6, color: thalabMuted(context)),
          ),
          const SizedBox(height: 6),
          for (final s in AdhanSounds.all) _soundTile(s),
        ],
      ),
    );
  }

  Future<void> _previewMuezzin(String key, String muezzinId) async {
    Haptics.selectionClick();
    if (_previewing == muezzinId) {
      await RafiqNotificationsService.instance.nativeAction('stop');
      setState(() => _previewing = null);
      return;
    }
    final ok =
        await RafiqNotificationsService.instance.nativeAction('playNow', {
      'title': 'معاينة الأذان',
      'body': _nameOf(muezzinId),
      'muezzin': muezzinId == 'default' ? '' : muezzinId,
      'followRinger': false,
    });
    if (!mounted) return;
    setState(() => _previewing = ok ? muezzinId : null);
  }

  Future<void> _pickTime(String hKey, String mKey, int h, int m,
      void Function(int, int) apply) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: h, minute: m),
      helpText: 'اختر موعد التذكير',
      cancelText: 'إلغاء',
      confirmText: 'حفظ',
    );
    if (picked == null || !mounted) return;
    setState(() => apply(picked.hour, picked.minute));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(hKey, picked.hour);
    await prefs.setInt(mKey, picked.minute);
    await RafiqNotificationsService.instance.resyncFromSavedLocation();
  }

  // ---------------------------------------------------------------- UI

  /// عنوان قسم موحّد بلا إيموجي: نص + خط رفيع للطرف.
  Widget _sectionTitle(String title) {
    return ThalabSectionHeader(
      title,
      padding:
          const EdgeInsets.only(top: ThalabSpace.x4, bottom: ThalabSpace.x2),
    );
  }

  Widget _card({
    required Widget child,
    EdgeInsetsGeometry? padding,
    CardKind? kind,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ThalabCard(
        kind: kind,
        radius: 22,
        padding: padding ?? const EdgeInsets.all(14),
        child: child,
      ),
    );
  }

  Widget _hero() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return FadeSlideIn(
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _master
                ? [
                    ThalabPalette.accent(context)
                        .withValues(alpha: isDark ? 0.30 : 0.18),
                    theme.cardColor,
                  ]
                : [theme.cardColor, theme.cardColor],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
              color: ThalabPalette.accent(context).withValues(alpha: 0.3)),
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
                      const Text('مركز الإشعارات',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 3),
                      Text(
                        _master ? _nextAdhanLine() : 'كل التنبيهات موقوفة الآن',
                        style: TextStyle(
                            fontSize: 12.5, color: thalabMuted(context)),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _master,
                  activeThumbColor: ThalabPalette.accent(context),
                  onChanged: (v) {
                    Haptics.selectionClick();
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
                      color: ThalabPalette.accent(context), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _followRinger
                          ? 'احترام الصامت مفعّل: لو الموبايل صامت، الأذان يظهر إشعاراً بدون صوت، ويكمل فور تحويله لعادي.'
                          : 'الأذان يتشغّل بالصوت حتى لو الموبايل صامت.',
                      style: TextStyle(
                          fontSize: 11.5,
                          height: 1.5,
                          color: thalabMuted(context)),
                    ),
                  ),
                  Switch(
                    value: _followRinger,
                    activeThumbColor: ThalabPalette.accent(context),
                    onChanged: (v) {
                      Haptics.selectionClick();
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

  Widget _prayerCard(int index, _PrayerSpec p) {
    final theme = Theme.of(context);
    final on = _adhan[p.key] == true && _master;
    final isNext = _nextPrayerKey() == p.key;
    final muezzins = p.key == 'fajr'
        ? RafiqNotificationsService.fajrMuezzins
        : RafiqNotificationsService.generalMuezzins;
    final currentMuezzin = muezzins.any((m) => m.id == _muezzin[p.key])
        ? _muezzin[p.key]!
        : muezzins.first.id;

    return FadeSlideIn(
      delay: Duration(milliseconds: 60 + index * 70),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: on ? 1 : 0.8,
          child: ThalabCard(
            // كل صلاة بلونها: البصمة هنا هي لون الصلاة نفسها.
            signature: p.color,
            radius: 22,
            padding: EdgeInsets.zero,
            child: Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                shape: const RoundedRectangleBorder(side: BorderSide.none),
                collapsedShape:
                    const RoundedRectangleBorder(side: BorderSide.none),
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
                    Text(p.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 15)),
                    if (isNext && on) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: p.color,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text('الجاي',
                            style: TextStyle(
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
                          ? 'الأذان مفعّل • اضغط للتخصيص'
                          : 'الأذان متوقف',
                      style: TextStyle(
                          fontSize: 11.5, color: thalabMuted(context)),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _miniChip(Icons.record_voice_over_rounded,
                            _nameOf(_muezzin[p.key] ?? currentMuezzin)),
                        _miniChip(Icons.notifications_none_rounded,
                            'تنبيه قبل ${_before[p.key] ?? 0} د'),
                        _miniChip(Icons.timer_outlined,
                            'إقامة بعد ${_after[p.key] ?? 0} د'),
                      ],
                    ),
                  ],
                ),
                trailing: Switch(
                  value: _adhan[p.key] == true,
                  activeThumbColor: ThalabPalette.accent(context),
                  onChanged: (v) {
                    Haptics.selectionClick();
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
                      onPressed: () => _openPrayerSheet(p),
                      icon: const Icon(Icons.tune_rounded),
                      label: const Text('تخصيص المؤذن والتنبيهات',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// شيت التخصيص: المؤذن + التنبيه قبل + الإقامة + معاينة، في مكان واحد بدل تمدد الكارت.
  Future<void> _openPrayerSheet(_PrayerSpec p) async {
    final muezzins = p.key == 'fajr'
        ? RafiqNotificationsService.fajrMuezzins
        : RafiqNotificationsService.generalMuezzins;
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
                    Text('تخصيص أذان ${p.name}',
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
                          const InputDecoration(labelText: 'صوت المؤذن'),
                      items: muezzins
                          .map((m) => DropdownMenuItem(
                                value: m.id,
                                child: Text(m.name,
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
                        if (v != 'default' && !_downloaded.contains(v)) {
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
                                ? ThalabPalette.accent(context)
                                : thalabMuted(context),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _downloading.containsKey(currentMuezzin)
                                  ? 'بينزل… لحد ما يخلص هيشتغل أذان الحرم المدمج'
                                  : _downloaded.contains(currentMuezzin)
                                      ? 'الصوت متاح على الجهاز'
                                      : 'الصوت مش محمّل — هيتنزّل لما تختاره، والمدمج بيشتغل لحد ما يخلص',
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
                            decoration: const InputDecoration(
                                labelText: 'تنبيه قبل الأذان'),
                            items: _beforeOptions
                                .map((v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(v == 0 ? 'بدون' : '$v دقيقة'),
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
                            decoration: const InputDecoration(
                                labelText: 'الإقامة بعد الأذان'),
                            items: _afterOptions
                                .map((v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(v == 0 ? 'بدون' : '$v دقيقة'),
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
                              ? 'إيقاف المعاينة'
                              : 'استماع إلى هذا المؤذن',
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
        color: ThalabPalette.accent(context).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: ThalabPalette.accent(context)),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: ThalabPalette.accent(context)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reminderTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    VoidCallback? onTimeTap,
    CardKind? kind,
  }) {
    final accent = kind?.color(context) ?? ThalabPalette.accent(context);
    return _card(
      kind: kind,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 20),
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
              tooltip: 'تغيير الموعد',
              visualDensity: VisualDensity.compact,
              onPressed: onTimeTap,
              icon: Icon(Icons.schedule_rounded, color: accent, size: 20),
            ),
          Switch(
            value: value,
            activeThumbColor: accent,
            onChanged: (v) {
              Haptics.selectionClick();
              onChanged(v);
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('مركز الإشعارات'),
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
            _hero(),
            _sectionTitle('صوت الأذان'),
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.volume_up_rounded,
                          color: ThalabPalette.accent(context)),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text('مستوى صوت المؤذن',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 14)),
                      ),
                      Text('$_volumePct%',
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: ThalabPalette.accent(context))),
                    ],
                  ),
                  Slider(
                    value: _volumePct.toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 20,
                    activeColor: ThalabPalette.accent(context),
                    label: '$_volumePct%',
                    onChanged: (v) => setState(() => _volumePct = v.round()),
                    onChangeEnd: (v) => _save('adhan_volume_pct', v.round()),
                  ),
                  Text(
                    'يُطبَّق على الأذان الفعلي والمعاينة. لو الموبايل صامت أثناء الأذان يكتم الصوت، ويرجع لما يرجع عادي ويكمل.',
                    style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: thalabMuted(context)),
                  ),
                ],
              ),
            ),
            _sectionTitle('أصوات الأذان (تنزيل عند الطلب)'),
            _soundsCard(),
            _sectionTitle('الصلوات الخمس'),
            for (var i = 0; i < _prayers.length; i++)
              _prayerCard(i, _prayers[i]),
            _sectionTitle('الأذكار والمناسبات'),
            _reminderTile(
              title: 'أذكار الصباح',
              subtitle: 'يومياً ${_timeAr(_mH, _mM)}',
              kind: CardKind.hisn,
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
              title: 'أذكار المساء',
              subtitle: 'يومياً ${_timeAr(_eH, _eM)}',
              kind: CardKind.hisn,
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
              title: 'أذكار النوم',
              subtitle: 'يومياً ${_timeAr(_sH, _sM)}',
              kind: CardKind.hisn,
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
              title: 'الورد القرآني اليومي',
              subtitle: 'يومياً ${_timeAr(_wH, _wM)} لمتابعة الختمة',
              kind: CardKind.quran,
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
              title: 'المناسبات الهجرية والأيام البيض',
              subtitle: 'عاشوراء، رمضان، عرفة، والعيدين',
              kind: CardKind.calendar,
              icon: Icons.event_available_rounded,
              value: _hijriEvents,
              onChanged: (v) {
                setState(() => _hijriEvents = v);
                _save('notif_hijri_events', v);
              },
            ),
            _sectionTitle('اختبار وتشخيص'),
            _card(
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: ThalabPalette.accent(context),
                        minimumSize: const Size(0, 46),
                      ),
                      onPressed: () async {
                        await RafiqNotificationsService.instance
                            .sendTestScheduledAdhan(delaySeconds: 5);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text(
                                'أغلق الشاشة، والأذان التجريبي بعد 5 ثوانٍ')));
                      },
                      icon: const Icon(Icons.timer_rounded),
                      label: const Text('أذان تجريبي بعد 5 ثوانٍ',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ThalabPalette.accent(context),
                        side: BorderSide(color: ThalabPalette.accent(context)),
                        minimumSize: const Size(0, 46),
                      ),
                      onPressed: () async {
                        await RafiqNotificationsService.instance
                            .resyncFromSavedLocation();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('تمت إعادة جدولة كل التنبيهات')));
                      },
                      icon: const Icon(Icons.sync_rounded),
                      label: const Text('إعادة جدولة كل التنبيهات',
                          style: TextStyle(fontWeight: FontWeight.w800)),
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
