part of 'qibla_screen.dart';

// جزء من نفس مكتبة qibla_screen.dart، فالدوال دي أعضاء في
// _QiblaScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// شيت تفاصيل القبلة.
/// اتقصّ من qibla_screen.dart زي ما هو، بلا أي تغيير.

extension _QiblaDetailsSheet on _QiblaScreenState {
  void _openDetailsSheet(
    double angle,
    double distanceKm,
    String direction,
    double? accuracy,
  ) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.qiblaDetails,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                resolveLocationLabel(l10n, _locationLabel),
                style: TextStyle(color: thalabMuted(context)),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _QiblaInfoTile(
                      icon: Icons.explore_rounded,
                      label:
                          '${l10n.qiblaAngleLabel} ${l10n.qiblaAngleFromTrueNorth}',
                      value: '${angle.toStringAsFixed(0)}° • $direction',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QiblaInfoTile(
                      icon: Icons.straighten_rounded,
                      label:
                          '${l10n.qiblaDistanceLabel} ${l10n.qiblaDistanceStraight}',
                      value: _useMiles
                          ? l10n.qiblaDistanceMiles(
                              (distanceKm * 0.621371).round(),
                            )
                          : l10n.qiblaDistanceKm(distanceKm.toStringAsFixed(0)),
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.qiblaVibrateOnArrive),
                subtitle: Text(l10n.qiblaVibrateOnArriveSub),
                value: _vibrateOnArrive,
                onChanged: (v) async {
                  setState(() => _vibrateOnArrive = v);
                  setSheet(() {});
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('qibla_vibrate_on_arrive', v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.qiblaKeepAwake),
                subtitle: Text(l10n.qiblaKeepAwakeSub),
                value: _keepAwake,
                onChanged: (v) async {
                  setState(() => _keepAwake = v);
                  setSheet(() {});
                  // اليقظة للقبلة فقط: تشغيل/إطفاء فوري وأنت فيها،
                  // وdispose والخلفية يطفئانها دائمًا.
                  ScreenAwake.apply(v);
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('qibla_keep_awake', v);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.qiblaDistanceUnit),
                trailing: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.qiblaUnitKm)),
                    ButtonSegment(value: true, label: Text(l10n.qiblaUnitMile)),
                  ],
                  selected: {_useMiles},
                  onSelectionChanged: (sel) async {
                    setState(() => _useMiles = sel.first);
                    setSheet(() {});
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setBool('qibla_use_miles', _useMiles);
                  },
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.all_inclusive_rounded,
                  color: ThalabPalette.accentReadable(context),
                ),
                title: Text(l10n.qiblaLastCalibration),
                subtitle: Text(_lastCalibrationText(l10n, accuracy)),
                trailing: TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openCalibrationSheet(
                      accuracy: accuracy,
                      angle: angle,
                      direction: direction,
                    );
                  },
                  child: Text(l10n.qiblaCalibrateAction),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
