part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// الحالة والتشخيص: فحص الأذونات والبطارية والجدولة وشارة الإذن.
/// اتقصّ من notifications_hub_screen.dart زي ما هو، بلا أي تغيير.

extension _NotificationsHubStatus on _NotificationsHubScreenState {
  Future<void> _refreshDiagnostics() async {
    final diag = await RafiqNotificationsService.instance.diagnostics();
    if (mounted) {
      setState(() {
        _diag = diag;
        _diagStale = false;
        // خارج أندرويد لا إذن إشعارات نظاميًا يُبوَّب عليه.
        _permOk = !Platform.isAndroid || diag['notificationsEnabled'] == true;
        _permChecked = true;
      });
    }
  }

  Future<void> _refreshPermBadge() async {
    if (!Platform.isAndroid) {
      if (mounted && (!_permChecked || !_permOk)) {
        setState(() {
          _permOk = true;
          _permChecked = true;
        });
      }
      return;
    }
    final ok = await RafiqNotificationsService.instance.notificationsEnabled();
    if (mounted && (ok != _permOk || !_permChecked)) {
      setState(() {
        _permOk = ok;
        _permChecked = true;
      });
    }
  }

  /// القيمة الفعلية لمفتاح إشعار: التفضيل وإذن أندرويد معًا.
  /// التفضيل المحفوظ لا يُمسّ — يعود ظاهرًا كما كان فور منح
  /// الإذن، بلا إعادة ضبط كل مفتاح.
  bool _effectiveNotifValue(bool pref) => pref && (!_permChecked || _permOk);

  /// بوابة تفعيل أي إشعار: إذن ممنوح يمر فورًا؛ مقفول يُطلب
  /// من النظام، فإن رُفض وُجّه المستخدم لإعدادات التطبيق.
  /// يرجع هل يجوز التفعيل الآن فعلًا.
  Future<bool> _ensureNotificationPermission() async {
    if (!Platform.isAndroid) return true;
    if (_permChecked && _permOk) return true;
    if (!_permChecked) {
      await _refreshPermBadge();
      if (_permOk) return true;
    }
    final granted = await RafiqNotificationsService.instance
        .requestPermissionsFromUi();
    if (granted) {
      if (mounted) {
        setState(() {
          _permOk = true;
          _permChecked = true;
          _diagStale = true;
        });
      }
      return true;
    }
    // الرفض (أو «لا تسأل مجددًا»): التوجيه لإعدادات التطبيق،
    // والمفتاح يبقى مقفولًا كما هو فعليًا حتى يُمنح هناك ويعود.
    await RafiqNotificationsService.instance.nativeAction('openAppSettings');
    await _refreshPermBadge();
    return _permOk;
  }

  /// بوابة التفعيل التلقائي عند اختيار وقت تذكير: لا طلب إذن
  /// إن كان مفعَّلًا ومسموحًا أصلًا، وطلب/توجيه إن كان سيُفعَّل
  /// الآن أو ظاهرًا مقفولًا لقفل إذن النظام.
  Future<bool> _gateAutoEnable(bool currentPref) async =>
      (currentPref && _permChecked && _permOk) ||
      await _ensureNotificationPermission();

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
        // محاذاة وسطية موحدة مع باقي صفوف المركز.
        crossAxisAlignment: CrossAxisAlignment.center,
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
                if (subtitle.isNotEmpty)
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
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                      ),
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
            // فشل تجهيز الإشعارات في هذا التشغيل: صف أحمر صريح بدل
            // أذان صامت بلا سبب معروف.
            if (diag['initFailed'] == true)
              _statusRow(
                icon: Icons.power_settings_new_rounded,
                title: l10n.notifInitFailedTitle,
                subtitle: l10n.notifInitFailedSub,
                ok: false,
              ),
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
                      await _ensureNotificationPermission();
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
              // بلا زر (GEN-24): USE_EXACT_ALARM ممنوح تلقائيًا من
              // أندرويد 13 فلا منح يُطلب، وعلى أندرويد 12 وحده قد
              // تتأخر التنبيهات الثانوية ولا شاشة إعدادات تصلحها
              // بلا SCHEDULE_EXACT_ALARM المحذوف — الصف إخباري فقط،
              // والأذان نفسه دقيق دائمًا بـsetAlarmClock.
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
            // ADH-08: التشغيل التلقائي في ColorOS كان يُفتح من
            // البداية (onboarding) فقط، فمن أنهاها لا يجد طريقًا
            // له من الحالة رغم أن أوبو/ريلمي قد يوقفان التطبيق
            // في الخلفية فيفوّت الأذان. الصف لأوبو/ريلمي فقط
            // (جهاز التشخيص)، وحالته لا تُقرأ من النظام فلا
            // علامة صح/خطأ وهمية — زر فتح الشاشة نفسها دائمًا،
            // وعند تعذر فتحها توجيه مكتوب + إعدادات التطبيق
            // كما في البداية.
            if (((diag['device'] as String? ?? '').toLowerCase()).contains(
                  'oppo',
                ) ||
                ((diag['device'] as String? ?? '').toLowerCase()).contains(
                  'realme',
                ))
              _statusRow(
                icon: Icons.rocket_launch_rounded,
                title: l10n.notifAutoStartTitle,
                subtitle: l10n.notifAutoStartSub,
                actionLabel: l10n.notifAutoStartButton,
                onAction: () async {
                  final svc = RafiqNotificationsService.instance;
                  final opened = await svc.nativeAction('openAutoStart');
                  if (!opened && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.onboardingAutoStartFallback)),
                    );
                    await svc.nativeAction('openAppSettings');
                  }
                },
              ),
            // GEN-23: أندرويد 14+ لا يمنح الشاشة الكاملة تلقائيًا
            // إلا لتطبيقات المكالمات/المنبهات؛ بلا منح المستخدم من
            // الإعدادات لا تظهر شاشة الأذان/المنبّه تلقائيًا ويبقى
            // تنبيه عالٍ فقط. الصف دائم: أخضر بلا زر عند المنح
            // (وقبل 14 الحالة true دائمًا)، وعند الرفض شرح وزر
            // يفتح إعدادات النظام. كان ADH-06 يعرضه عند الرفض فقط.
            _statusRow(
              icon: Icons.fullscreen_rounded,
              title: l10n.notifFullScreenTitle,
              subtitle: diag['canUseFullScreenIntent'] == true
                  ? l10n.notifFullScreenOn
                  : l10n.notifFullScreenOff,
              ok: diag['canUseFullScreenIntent'] == true,
              actionLabel: diag['canUseFullScreenIntent'] == true
                  ? null
                  : l10n.notifFullScreenButton,
              onAction: diag['canUseFullScreenIntent'] == true
                  ? null
                  : () => RafiqNotificationsService.instance.nativeAction(
                      'openFullScreenSettings',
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
}
