part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تبويب «المزيد»: تنبيهات أخرى، ثم الأذان والحالة (الهدوء
/// والصوت وقناته)، ثم صوتي الخاص، ويُختم بالحالة والاختبار.
/// نفس لغة بطاقات الصلوات والأذكار: شارة أيقونة دائرية،
/// وعنوان عريض، وشرائح معلومات، وفواصل مبدوءة من تحت النص.
/// المنطق والمفاتيح كما هي تمامًا؛ هذا تنظيم بصري فقط.

extension _NotificationsHubQuiet on _NotificationsHubScreenState {
  /// شارة الأيقونة الدائرية نفسها في سطور التذكير وبطاقات
  /// الصلوات: تدرّج خفيف من لون الثيم، وتخفت مع الموقوف.
  Widget _quietBadge(IconData icon, {bool dim = false}) {
    final accent = ThalabPalette.accent(context);
    return Opacity(
      opacity: dim ? 0.55 : 1,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: dim ? 0.06 : 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 19,
          color: ThalabPalette.readable(context, accent),
        ),
      ),
    );
  }

  Widget _volumeCard(AppLocalizations l10n) {
    final accent = ThalabPalette.accent(context);
    final readable = ThalabPalette.readable(context, accent);
    final silent = _volumePct == 0;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _quietBadge(
                silent ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                dim: silent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Opacity(
                  opacity: silent ? 0.6 : 1,
                  child: Text(
                    l10n.notifVolumeLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _infoChip(
                icon: silent
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                label: '$_volumePct%',
                muted: silent,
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
              activeColor: readable,
              inactiveColor: accent.withValues(alpha: 0.18),
              label: '$_volumePct%',
              onChanged: (v) => setState(() => _volumePct = v.round()),
              onChangeEnd: (v) =>
                  _save('adhan_volume_pct', v.round(), resync: false),
            ),
          ),
          // الملاحظة تحت عمود النص لا تحت الشارة، كفواصل
          // البطاقات المجمّعة، فتقرأ البطاقة كوحدة واحدة.
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 52),
            child: Text(
              silent ? l10n.notifVolumeZero : l10n.notifVolumeNote,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: thalabMuted(context),
              ),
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
      // الموقوف أو التابع المعطَّل يخفت بشارته ونصه وحدهما،
      // كسطور التذكير؛ المفتاح يبقى واضحًا بحالته الفعلية.
      final dim = !enabled || !value;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _quietBadge(icon, dim: dim),
            const SizedBox(width: 12),
            Expanded(
              child: Opacity(
                opacity: dim ? 0.6 : 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 2),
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
            ),
            const SizedBox(width: 6),
            _labelledSwitch(label: title, value: value, onChanged: onChanged),
          ],
        ),
      );
    }

    // بطاقة مجموعة كأقسام «المزيد»: فاصلها مبدوء من تحت
    // النص لا من تحت الشارة.
    return _groupedCard([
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
    ]);
  }

  /// ختام التبويب بعد بطاقة الحالة: اختبار الأذان وإعادة
  /// الجدولة، بزرّين بنفس انحناء أزرار المركز وارتفاعها.
  Widget _testCard(AppLocalizations l10n) {
    final readable = ThalabPalette.readable(
      context,
      ThalabPalette.accent(context),
    );
    return _card(
      bottomMargin: 4,
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: ThalabPalette.accent(context),
                minimumSize: const Size(0, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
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
                foregroundColor: readable,
                side: BorderSide(color: readable.withValues(alpha: 0.55)),
                minimumSize: const Size(0, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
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
            // بدء بعد الفجر يجعل النافذة معظم اليوم (ADH-10):
            // تحذير في السطر نفسه بدل كتم صامت، بلا قيد يغيّر
            // اختيار المستخدم. بلا مواقيت بعدُ لا تحذير يُخمَّن.
            subtitle:
                _pt != null &&
                    quietWindowCoversMostOfDay(
                      startHour: _quietH,
                      startMin: _quietM,
                      fajrMinutes: _pt!.fajr.hour * 60 + _pt!.fajr.minute,
                    )
                ? l10n.notifQuietLongWindowWarning
                : '',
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
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                  side: BorderSide(
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accent(context),
                    ).withValues(alpha: 0.55),
                  ),
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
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
              // بلا قلم تعديل: الضغط على سطر الصوت نفسه يعيد
              // تسميته، كباقي سطور المركز (الضغط يفتح تخصيصه).
              // شارة السطر وفاصله كسطور المجموعة تمامًا.
              for (final (i, u) in _userSounds.indexed) ...[
                if (i == 0)
                  const SizedBox(height: 6)
                else
                  const Divider(height: 1, indent: 52, endIndent: 2),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  horizontalTitleGap: 12,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: _quietBadge(Icons.person_rounded),
                  title: Text(
                    u.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                  subtitle: Text(
                    l10n.notifUserSoundNote(_formatSize(l10n, u.bytes)),
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: thalabMuted(context),
                    ),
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
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.accent(context),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.notifSoundDeleteTooltip(u.name),
                        onPressed: () => _deleteUserSound(u),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: thalabMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.storage_rounded,
                    size: 15,
                    color: thalabMuted(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.notifSoundsStorageTotal(
                        _formatSize(l10n, _soundsStorageBytes),
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.5,
                        color: thalabMuted(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // الحالة والاختبار ختام التبويب، بإيقاع البطاقات
        // نفسه بلا فراغ زائد بينهما وبين ما قبلهما.
        _statusCard(l10n),
        _testCard(l10n),
      ],
    );
  }
}
