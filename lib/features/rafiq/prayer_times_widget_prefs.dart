part of 'prayer_times_screen.dart';

// جزء من نفس مكتبة prayer_times_screen.dart، فالدوال دي أعضاء في
// _PrayerTimesScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// بطاقة مجموعة إعدادات المواقيت وزوايا الطريقة. تخصيص الويدجت
/// نفسه انتقل لقاعدة واحدة في إعدادات «المزيد»، فلا حالة مكررة هنا.

extension _PrayerTimesWidgetPrefs on _PrayerTimesScreenState {
  /// بطاقة مجموعة إعدادات: عنوان بأيقونة ومحتوى مجمع، بلا
  /// أي منطق — التنظيم وحده.
  Widget _settingsGroup({
    required Key key,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: ThalabPalette.accent(context).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  /// زوايا الطريقة كما تحسبها مكتبة adhan فعلًا (فجر/عشاء)،
  /// أو الطريقة الحالية الفعلية لخيار «تلقائي حسب الموقع».
  String _methodAnglesLabel(AppLocalizations l10n, String method) {
    if (method.isEmpty) {
      return l10n.prayerMethodAutoCurrent(
        PrayerSettings.methodLabelFor(
          l10n,
          activeMethodKey(_coords.latitude, _coords.longitude),
        ),
      );
    }
    final calculationMethod = CalculationMethod.values.firstWhere(
      (m) => m.name.toLowerCase().replaceAll('_', '') == method,
      orElse: () => CalculationMethod.egyptian,
    );
    final params = calculationMethod.getParameters();
    String angle(double value) =>
        value == value.roundToDouble() ? '${value.round()}' : '$value';
    final isha = params.ishaInterval > 0
        ? '${l10n.prayerMaghrib} +${params.ishaInterval}'
        : '${angle(params.ishaAngle ?? 0)}°';
    return '${l10n.prayerFajr} ${angle(params.fajrAngle)}° • '
        '${l10n.prayerIsha} $isha';
  }
}
