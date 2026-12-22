part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب الهدوء والصوت: ساعات الهدوء ومستوى الصوت وقناة الصوت وبطاقة الاختبار.
/// اتقصّ من notifications_hub_screen.dart زي ما هو، بلا أي تغيير.

extension _NotificationsHubQuiet on _NotificationsHubScreenState {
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
              'notif_quiet_hour',
              'notif_quiet_min',
              _quietH,
              _quietM,
              (h, m) {
                _quietH = h;
                _quietM = m;
              },
            ),
            reminderSemantics: false,
            notificationSwitch: false,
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
            notificationSwitch: false,
          ),
        ]),
        _volumeCard(l10n),
        _mediaChannelCard(l10n),
        _sectionTitle(l10n.notifOwnSound, ''),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                // بلا قلم تعديل: الضغط على سطر الصوت نفسه يعيد
                // تسميته، كباقي سطور المركز (الضغط يفتح تخصيصه).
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
                  onTap: () => _renameUserSound(u),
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
}
