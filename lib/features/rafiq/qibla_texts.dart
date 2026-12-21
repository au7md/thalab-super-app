part of 'qibla_screen.dart';

// جزء من نفس مكتبة qibla_screen.dart، فالدوال دي أعضاء في
// _QiblaScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// نصوص الدقة وآخر معايرة واسم الاتجاه.
/// اتقصّ من qibla_screen.dart زي ما هو، بلا أي تغيير.

extension _QiblaTexts on _QiblaScreenState {
  String _accuracyLevel(AppLocalizations l10n, double? accuracy) {
    if (accuracy == null) return l10n.qiblaAccuracyUnknown;
    if (accuracy <= 15) return l10n.qiblaAccuracyGood;
    if (accuracy <= 25) return l10n.qiblaAccuracyMedium;
    return l10n.qiblaAccuracyLow;
  }

  String _locationAccuracyText(AppLocalizations l10n) {
    final acc = _gpsAccuracyM;
    if (acc == null) return l10n.qiblaLocationSet;
    return acc <= 50
        ? l10n.qiblaLocationAccuracyGood
        : l10n.qiblaLocationAccuracyMedium;
  }

  String _lastCalibrationText(AppLocalizations l10n, double? accuracy) {
    final ms = _lastCalibrationMs;
    if (ms == null) return l10n.qiblaNeverCalibrated;
    final when = DateTime.fromMillisecondsSinceEpoch(ms);
    final base = DateTime.now().difference(when).inMinutes < 60
        ? l10n.qiblaCalibratedJustNow
        : l10n.qiblaCalibratedOn('${when.day}/${when.month}/${when.year}');
    return '$base • ${_accuracyLevel(l10n, accuracy)}';
  }

  String _directionName(AppLocalizations l10n, double bearing) {
    switch (QiblaMath.cardinalSector(bearing)) {
      case 0:
        return l10n.qiblaDirN;
      case 1:
        return l10n.qiblaDirNE;
      case 2:
        return l10n.qiblaDirE;
      case 3:
        return l10n.qiblaDirSE;
      case 4:
        return l10n.qiblaDirS;
      case 5:
        return l10n.qiblaDirSW;
      case 6:
        return l10n.qiblaDirW;
      default:
        return l10n.qiblaDirNW;
    }
  }
}
