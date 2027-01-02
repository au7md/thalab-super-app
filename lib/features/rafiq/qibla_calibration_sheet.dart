part of 'qibla_screen.dart';

// جزء من نفس مكتبة qibla_screen.dart، فالدوال دي أعضاء في
// _QiblaScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// شيت المعايرة وشيت «مفيش بوصلة».
/// اتقصّ من qibla_screen.dart زي ما هو، بلا أي تغيير.

extension _QiblaCalibrationSheet on _QiblaScreenState {
  void _openCalibrationSheet({
    required double? accuracy,
    required double angle,
    required String direction,
  }) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.compass_calibration_rounded,
                    color: ThalabPalette.accentReadable(context),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.qiblaCalibrateTitle,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  _AccuracyBadge(text: _accuracyLevel(l10n, accuracy)),
                ],
              ),
              const SizedBox(height: 8),
              const Center(child: _FigureEight()),
              const SizedBox(height: 8),
              for (final (i, step) in [
                l10n.qiblaCalibrateStep1,
                l10n.qiblaCalibrateStep2,
                l10n.qiblaCalibrateStep3,
              ].indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: ThalabPalette.accent(context),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            // الأبيض فوق برتقالي الثيم 3.23:1.
                            color: ThalabPalette.onAccent(context),
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(step, style: const TextStyle(height: 1.55)),
                      ),
                    ],
                  ),
                ),
              Text(
                l10n.qiblaCalibrateBody,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: thalabMuted(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.qiblaCalibrateNowAccuracy(_accuracyLevel(l10n, accuracy)),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.6,
                  color: thalabMuted(context),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: () async {
                  final now = DateTime.now().millisecondsSinceEpoch;
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setInt('qibla_last_calibration_ms', now);
                  if (mounted) setState(() => _lastCalibrationMs = now);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text(l10n.qiblaCalibrateDone),
              ),
              TextButton(
                onPressed: () => _openNoCompassSheet(angle, direction),
                child: Text(l10n.qiblaNoCompassQuestion),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// بديل «الهاتف مفيهوش بوصلة؟»: الزاوية مرجعًا ثابتًا من الشمال.
  void _openNoCompassSheet(double angle, String direction) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.explore_off_rounded,
                  color: ThalabPalette.accentReadable(context),
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.qiblaNoCompassTitle,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.qiblaNoCompassBody(angle.toStringAsFixed(1), direction),
              style: const TextStyle(height: 1.65, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
