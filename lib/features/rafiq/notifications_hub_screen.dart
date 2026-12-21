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

part 'notifications_hub_load.dart';
part 'notifications_hub_sounds.dart';
part 'notifications_hub_widgets.dart';

  final List<_PrayerSpec> _prayers = [
    _PrayerSpec('fajr', Icons.wb_twilight_rounded, Color(0xFF5B4A8A)),
    _PrayerSpec('dhuhr', Icons.wb_sunny_rounded, Color(0xFFD59A2A)),
    _PrayerSpec('asr', Icons.wb_sunny_outlined, Color(0xFFF36B21)),
    _PrayerSpec('maghrib', Icons.nights_stay_outlined, Color(0xFFB83A18)),
    _PrayerSpec('isha', Icons.dark_mode_rounded, Color(0xFF78836A)),
  ];
  const List<int> _beforeOptions = [0, 5, 10, 15, 30];
  const List<int> _afterOptions = [0, 5, 10, 15, 20, 25, 30];
  const List<int> _afterPrayerOptions = [5, 10, 15, 30];

/// مركز الإشعارات الموحد: كل تنبيهات رفيق في مكان واحد.
/// يقرأ ويكتب نفس مفاتيح SharedPreferences اللي بتقراها الجدولة، فمفيش نسخ متكررة.
///
/// تنظيم هادئ بلا زحمة (قرار أحمد 2026-12-20): هيرو صغير
/// بالأذان القادم، وثلاثة تبويبات فقط (الصلوات/الأذكار/المزيد)
/// بلا تبويب أصوات وبلا «قوة تنبيه». كل تبويب مجموعات واضحة:
/// بطاقة واحدة لكل مجموعة وسطور مفصولة بخطوط خفيفة، لا بطاقة
/// لكل سطر. الصلوات الخمس بسطور متساوية (الفجر ليس أكبر من
/// غيره) والضغط على السطر يفتح تخصيصه — بلا قلم. سطر الذكر:
/// الاسم والوصف، وحبة الوقت بجوار المفتاح مباشرة — بلا قلم
/// وبلا تكرار الوقت في الوصف. تذكير رمضان مكانه تبويب
/// «المزيد» ضمن «تنبيهات أخرى» (نُقل من تبويب الأذكار)،
/// وحالة الأذونات والتشخيص أسفل «المزيد». تخصيص الصلاة:
/// المؤذن + تنبيه قبل + تنبيه بعد، وكل اختيار في كارت منبثق.
/// منطق الجدولة والمفاتيح كما هي تمامًا؛ هذا تنظيم بصري فقط.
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
            const Icon(Icons.nightlight_round,
                color: Color(0xFFF2C66D), size: 30),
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
                        fontWeight: FontWeight.w700),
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
                        fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _nextAdhanLine(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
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
                          fontWeight: FontWeight.w800),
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
      l10n.notifTabQuiet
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
                          context, ThalabPalette.accent(context)),
                      side: BorderSide(
                          color: ThalabPalette.readable(
                              context, ThalabPalette.accent(context))),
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
                      context, ThalabPalette.accent(context)),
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

  /// سطر صلاة داخل بطاقة الصلوات المجموعة: الصلوات الخمس
  /// بالحجم نفسه تمامًا (الفجر ليس أكبر ولا ملوّنًا أكثر)،
  /// أيقونة هادئة، الاسم والوقت، ملخص واحد (المؤذن • قبل •
  /// بعد، والفجر بلا «قبل»)، والمفتاح. الضغط على السطر نفسه
  /// يفتح التخصيص — بلا قلم وبلا زر إضافي يزحم السطر.
  Widget _prayerCard(AppLocalizations l10n, int index, _PrayerSpec p) {
    final on = _adhan[p.key] == true;
    final isNext = _nextPrayerKey() == p.key;
    final muezzins = _muezzinOptions(l10n, p.key);
    final currentMuezzin = muezzins.any((m) => m.id == _muezzin[p.key])
        ? _muezzin[p.key]!
        : muezzins.first.id;
    final before = _before[p.key] ?? 0;
    final after = _after[p.key] ?? 0;
    final time = _timesMap()?[p.key];
    final isFajr = p.key == 'fajr';

    return FadeSlideIn(
      delay: ThalabMotion.reduced(context)
          ? Duration.zero
          : Duration(milliseconds: 40 + index * 40),
      child: Semantics(
        button: true,
        label: l10n.notifSheetTitle(_prayerName(l10n, p.key)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            Haptics.selectionClick();
            _openPrayerSheet(l10n, p);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.color.withValues(alpha: on ? 0.16 : 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(p.icon, color: p.color, size: 20),
                ),
                const SizedBox(width: 12),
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
                                  : '${_prayerName(l10n, p.key)} • '
                                      '${_timeLabel(l10n, time.hour, time.minute)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14.5,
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
                        '${_nameOf(currentMuezzin)} • '
                        '${isFajr ? '' : before > 0 ? '${l10n.notifChipBefore('$before')} • ' : '${l10n.notifChipBeforeOff} • '}'
                        '${after > 0 ? l10n.notifChipAfter('$after') : l10n.notifChipAfterOff}',
                        // سطران عند الحاجة بدل قصّ اسم المؤذن الطويل.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: thalabMuted(context),
                        ),
                      ),
                      if (isFajr) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(Icons.alarm_rounded,
                                size: 14,
                                color: _fajrPre.enabled
                                    ? p.color
                                    : thalabMuted(context)),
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
                                              arabic: l10n.localeName
                                                  .startsWith('ar'),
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
                const SizedBox(width: 4),
                _labelledSwitch(
                  label:
                      l10n.notifPrayerAdhanSemantics(_prayerName(l10n, p.key)),
                  value: on,
                  onChanged: (v) {
                    setState(() => _adhan[p.key] = v);
                    _save('prayer_notif_${p.key}_adhan', v);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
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
    }.toList()
      ..sort();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF5B4A8A).withValues(
                alpha: theme.brightness == Brightness.dark ? 0.32 : 0.12),
            const Color(0xFFF18A3C).withValues(
                alpha: theme.brightness == Brightness.dark ? 0.20 : 0.10),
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
                child: const Icon(Icons.alarm_rounded,
                    color: Color(0xFF5B4A8A), size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.notifFajrPreTitle,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      l10n.notifFajrPreSub,
                      style: TextStyle(
                          fontSize: 11.5, color: thalabMuted(context)),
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
                Icon(Icons.library_music_outlined,
                    size: 18, color: thalabMuted(context)),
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
                            color: thalabMuted(context)),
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
                  : FajrPreAlarmSettings.displayNameFor(draft.sound,
                      arabic: l10n.localeName.startsWith('ar')),
              onTap: () async {
                final chosen = await _popupChoice<String>(
                  title: l10n.notifFajrPreChooseSound,
                  subtitle: l10n.notifFajrPreSub,
                  options: [
                    for (final name in sounds)
                      (
                        name,
                        FajrPreAlarmSettings.displayNameFor(name,
                            arabic: l10n.localeName.startsWith('ar')),
                        ''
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
    // اختيار من مجموعة الفرض الآخر لا يدخل الورقة أصلًا:
    // الفجر يبدأ بمؤذن فجر، وغيره بمؤذن عام (أو الافتراضي).
    if (!MuezzinCatalog.allowedFor(draftMuezzin, p.key)) {
      draftMuezzin = AdhanSounds.defaultMuezzinFor(p.key);
    }
    var draftBefore = _before[p.key] ??
        (p.key == 'fajr'
            ? 0
            : RafiqNotificationsService.beforePrayerDefaultMins);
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
                          fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${time == null ? '' : '${_timeLabel(l10n, time.hour, time.minute)} • '}'
                      '${l10n.notifPrayersHint}',
                      style: TextStyle(
                          fontSize: 11.5, color: thalabMuted(context)),
                    ),
                    const SizedBox(height: 8),
                    _choiceRow(
                      label: l10n.notifMuezzinLabel,
                      value: _nameOf(draftMuezzin),
                      onTap: () async {
                        final bundled = MuezzinCatalog.bundledForPrayer(p.key);
                        final general =
                            bundled.where((e) => !e.fajrOnly).toList();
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
                          // فصل تام: للفجر مجموعة مؤذنَي الفجر
                          // فقط (لا مجموعة عامين فارغة ولا
                          // عام واحد)، ولغيره العامون فقط.
                          groups: [
                            if (general.isNotEmpty)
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
                                        _formatSize(l10n, u.bytes)),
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
                        await _save('prayer_muezzin_${p.key}', draftMuezzin,
                            resync: false);
                        await _save('prayer_notif_${p.key}_before',
                            p.key == 'fajr' ? 0 : draftBefore,
                            resync: false);
                        await _save('prayer_notif_${p.key}_after', draftAfter,
                            resync: false);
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

  /// سطر تذكير داخل بطاقة مجموعة: أيقونة هادئة، الاسم ووصفه،
  /// ثم حبة الوقت بجوار المفتاح مباشرة — بلا قلم بجانب الذكر
  /// وبلا بطاقة منفصلة لكل سطر. الوصف الفارغ لا يُرسم (الوقت
  /// في حبته وحدها، لا مكررًا في الوصف والحبة معًا).
  Widget _reminderTile({
    required AppLocalizations l10n,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? timeLabel,
    VoidCallback? onTimeTap,
    bool reminderSemantics = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ThalabPalette.accent(context).withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon,
                color: ThalabPalette.readable(
                    context, ThalabPalette.accent(context)),
                size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    height: 1.35,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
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
              ],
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
                    color:
                        ThalabPalette.accent(context).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.schedule_rounded,
                          size: 15, color: Color(0xFFB83A18)),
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
            label: reminderSemantics ? l10n.notifReminderSemantics(title) : title,
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  /// تطبيق إعداد صلاة واحدة (المؤذن/قبل/بعد) على الكل، بفصل
  /// المجموعتين: مؤذن عام لا يُنسخ للفجر ومؤذن فجر لا يُنسخ
  /// لغيره (يبقى اختيار تلك الصلاة كما هو)، و«قبل» لا يُنسخ
  /// للفجر أبدًا.
  Future<void> _applyPrayerToAll(_PrayerSpec source) async {
    for (final p in _prayers) {
      if (p.key == source.key) continue;
      // لا نسخ بين المجموعتين في أي اتجاه؛ يبقى اختيارها كما هو.
      final sourceMuezzin =
          _muezzin[source.key] ?? AdhanSounds.defaultMuezzinFor(source.key);
      if (MuezzinCatalog.allowedFor(sourceMuezzin, p.key)) {
        _muezzin[p.key] = sourceMuezzin;
      }
      // الفجر بلا تنبيه قبل: لا يُنسخ إليه قبلُ غيره أبدًا.
      _before[p.key] = p.key == 'fajr' ? 0 : (_before[source.key] ?? 0);
      _after[p.key] = _after[source.key] ?? 0;
      await _save('prayer_muezzin_${p.key}', _muezzin[p.key]!, resync: false);
      await _save('prayer_notif_${p.key}_before', _before[p.key]!,
          resync: false);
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
                    context, ThalabPalette.accent(context)),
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
                      context, ThalabPalette.accent(context)),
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
                  context, ThalabPalette.accent(context)),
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
              child: Icon(icon,
                  color: ThalabPalette.readable(
                      context, ThalabPalette.accent(context)),
                  size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          height: 1.35)),
                  Text(
                    subtitle,
                    style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: thalabMuted(context)),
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
                await RafiqNotificationsService.instance
                    .sendTestScheduledAdhan(delaySeconds: 5);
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
                    context, ThalabPalette.accent(context)),
                side: BorderSide(
                    color: ThalabPalette.readable(
                        context, ThalabPalette.accent(context))),
                minimumSize: const Size(0, 48),
              ),
              onPressed: () async {
                await RafiqNotificationsService.instance
                    .resyncFromSavedLocation();
                await _refreshDiagnostics();
                if (!mounted) return;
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
    );
  }

  Widget _prayersTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
            l10n.notifPrayersSection, l10n.notifSummaryMuezzinBeforeAfter),
        // الخمس في بطاقة واحدة بسطور متساوية مفصولة بخطوط خفيفة.
        _groupedCard([
          for (var i = 0; i < _prayers.length; i++)
            _prayerCard(l10n, i, _prayers[i]),
        ]),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: ThalabPalette.readable(
                  context, ThalabPalette.accent(context)),
              side: const BorderSide(color: Color(0xFFB83A18)),
              minimumSize: const Size(0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () => _applyPrayerToAll(
                _prayers.firstWhere((p) => p.key == 'maghrib')),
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
        // أذكار اليوم في بطاقة واحدة؛ الوقت في حبته بجوار
        // المفتاح فقط، لا مكررًا في الوصف. تذكير رمضان ليس
        // هنا: مكانه تبويب «المزيد» ضمن «تنبيهات أخرى».
        _groupedCard([
          _reminderTile(
            l10n: l10n,
            title: l10n.notifMorning,
            subtitle: '',
            icon: Icons.wb_sunny_outlined,
            value: _azkarMorning,
            timeLabel: _timeLabel(l10n, _mH, _mM),
            onChanged: (v) {
              setState(() => _azkarMorning = v);
              _save('notif_azkar_morning', v);
            },
            onTimeTap: () async {
              final picked = await _pickTime(
                  'notif_morning_hour', 'notif_morning_min', _mH, _mM, (h, m) {
                _mH = h;
                _mM = m;
              });
              if (picked && !_azkarMorning) {
                setState(() => _azkarMorning = true);
                await _save('notif_azkar_morning', true);
              }
            },
          ),
          _reminderTile(
            l10n: l10n,
            title: l10n.notifEvening,
            subtitle: '',
            icon: Icons.nights_stay_outlined,
            value: _azkarEvening,
            timeLabel: _timeLabel(l10n, _eH, _eM),
            onChanged: (v) {
              setState(() => _azkarEvening = v);
              _save('notif_azkar_evening', v);
            },
            onTimeTap: () async {
              final picked = await _pickTime(
                  'notif_evening_hour', 'notif_evening_min', _eH, _eM, (h, m) {
                _eH = h;
                _eM = m;
              });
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
            subtitle: '',
            icon: Icons.dark_mode_outlined,
            value: _azkarSleep,
            timeLabel: _timeLabel(l10n, _sH, _sM),
            onChanged: (v) {
              setState(() => _azkarSleep = v);
              _save('notif_azkar_sleep', v);
            },
            onTimeTap: () async {
              final picked = await _pickTime(
                  'notif_sleep_hour', 'notif_sleep_min', _sH, _sM, (h, m) {
                _sH = h;
                _sM = m;
              });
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
              final picked = await _pickTime('notif_daily_dhikr_hour',
                  'notif_daily_dhikr_min', _dhikrH, _dhikrM, (h, m) {
                _dhikrH = h;
                _dhikrM = m;
              });
              if (picked && !_dailyDhikr) {
                setState(() => _dailyDhikr = true);
                await _save('notif_daily_dhikr', true);
              }
            },
          ),
          _reminderTile(
            l10n: l10n,
            title: l10n.notifWird,
            subtitle: '',
            icon: Icons.menu_book_rounded,
            value: _wird,
            timeLabel: _timeLabel(l10n, _wH, _wM),
            onChanged: (v) {
              setState(() => _wird = v);
              _save('notif_quran_wird', v);
            },
            onTimeTap: () async {
              final picked = await _pickTime(
                  'notif_wird_hour', 'notif_wird_min', _wH, _wM, (h, m) {
                _wH = h;
                _wM = m;
              });
              if (picked && !_wird) {
                setState(() => _wird = true);
                await _save('notif_quran_wird', true);
              }
            },
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          l10n.notifAdhkarHint,
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: 11, height: 1.6, color: thalabMuted(context)),
        ),
      ],
    );
  }

  Widget _quietTab(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // «تنبيهات أخرى» أعلى التبويب لا أسفله، وتذكير رمضان
        // هنا مكانه (نُقل من تبويب الأذكار) مع الهجري وهدف
        // السبحة ورفيقي اليومي في بطاقة واحدة.
        _sectionTitle(l10n.notifOtherSection, ''),
        _groupedCard([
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
            // بلا حبة وقت: «سحور • إفطار • تراويح» في الوصف
            // أصلًا وليست وقتًا واحدًا قابلًا للضغط.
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
            subtitle: l10n.notifRafiqiDailySub,
            icon: Icons.eco_rounded,
            value: _rafiqiDaily,
            timeLabel: _timeLabel(l10n, _rafiqiH, _rafiqiM),
            onChanged: (v) {
              setState(() => _rafiqiDaily = v);
              _save('notif_rafiqi_daily', v);
            },
            onTimeTap: () => _pickTime(
                'notif_rafiqi_hour', 'notif_rafiqi_min', _rafiqiH, _rafiqiM,
                (h, m) {
              _rafiqiH = h;
              _rafiqiM = m;
            }),
          ),
        ]),
        _sectionTitle(l10n.notifQuietSection, l10n.notifQuietSub),
        // الهدوء ومتابعة الصامت سطران في بطاقة واحدة بنفس
        // شكل سطور التذكير: وقت الهدوء في حبته بجوار مفتاحه،
        // بلا وصف مكرر: وصف القسم فوقه يشرح الهدوء أصلًا.
        _groupedCard([
          _reminderTile(
            l10n: l10n,
            title: l10n.notifQuietHours,
            subtitle: '',
            icon: Icons.nightlight_round,
            value: _quietHours,
            timeLabel: _timeLabel(l10n, _quietH, _quietM),
            onChanged: (v) {
              setState(() => _quietHours = v);
              _save('notif_quiet_hours', v);
            },
            onTimeTap: () => _pickTime(
                'notif_quiet_hour', 'notif_quiet_min', _quietH, _quietM,
                (h, m) {
              _quietH = h;
              _quietM = m;
            }),
            reminderSemantics: false,
          ),
          _reminderTile(
            l10n: l10n,
            title: l10n.settingsFollowRinger,
            subtitle: _followRinger
                ? l10n.notifFollowRingerOn
                : l10n.notifFollowRingerOff,
            icon: Icons.vibration_rounded,
            value: _followRinger,
            onChanged: (v) {
              setState(() => _followRinger = v);
              _save('adhan_follow_ringer', v);
            },
            reminderSemantics: false,
          ),
        ]),
        _volumeCard(l10n),
        _mediaChannelCard(l10n),
        _sectionTitle(l10n.notifOwnSound, ''),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.notifUserSoundsIntro,
                  style: TextStyle(
                      fontSize: 11.5,
                      height: 1.6,
                      color: thalabMuted(context))),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed:
                    _importingUserSound ? null : () => _importUserSound(),
                icon: _importingUserSound
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.audio_file_rounded),
                label: Text(l10n.notifUserSoundImport,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              for (final u in _userSounds)
                // بلا قلم تعديل: الضغط على سطر الصوت نفسه يعيد
                // تسميته، كباقي سطور المركز (الضغط يفتح تخصيصه).
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_rounded,
                      color: Color(0xFFB83A18)),
                  title: Text(u.name,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle:
                      Text(l10n.notifUserSoundNote(_formatSize(l10n, u.bytes))),
                  onTap: () => _renameUserSound(u),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _previewing == u.id
                            ? l10n.notifPreviewStop
                            : l10n.notifUserSoundPreviewTooltip(u.name),
                        onPressed: () => _previewMuezzin('', u.id),
                        icon: Icon(_previewing == u.id
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_outline_rounded),
                      ),
                      IconButton(
                        tooltip: l10n.notifSoundDeleteTooltip(u.name),
                        onPressed: () => _deleteUserSound(u),
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
              Text(
                l10n.notifSoundsStorageTotal(
                    _formatSize(l10n, _soundsStorageBytes)),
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
            Text(l10n.notifHubTitle,
                style: const TextStyle(fontWeight: FontWeight.w900)),
            Text(l10n.notifHubSubtitle,
                style: TextStyle(fontSize: 11, color: thalabMuted(context))),
          ],
        ),
        centerTitle: true,
      ),
      // تدرّج «سماوي» المعتمد خلف الشاشة من خلفية التطبيق
      // نفسها؛ لا حاوية شفافة زائدة هنا.
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _hero(l10n),
          const SizedBox(height: 14),
          _tabs(l10n),
          const SizedBox(height: 6),
          if (_tab == 0)
            _prayersTab(l10n)
          else if (_tab == 1)
            _adhkarTab(l10n)
          else
            _quietTab(l10n),
        ],
      ),
    );
  }
}
