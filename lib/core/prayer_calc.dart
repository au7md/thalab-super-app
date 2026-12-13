import 'package:adhan/adhan.dart';

import 'prayer_settings.dart';

/// يختار طريقة حساب المواقيت حسب المنطقة الجغرافية.
/// الحدود (bounding boxes) تقريبية؛ والمستخدم يقدر يتجاوزها من الإعدادات
/// ([PrayerSettings.methodOverride])، وكذلك يعدّل ±دقايق لكل صلاة
/// ([PrayerSettings.adjustments]).
///
/// الترتيب مهم: الدول الصغيرة داخل حدود السعودية (الكويت/قطر/الإمارات) تُفحص أولاً،
/// ثم مصر قبل السعودية لتفادي تداخل سيناء.
CalculationParameters prayerParamsFor(double lat, double lng) {
  final key = PrayerSettings.methodOverride.isNotEmpty
      ? PrayerSettings.methodOverride
      : _methodKeyFor(lat, lng);
  final method = CalculationMethod.values.firstWhere(
    (m) => m.name.toLowerCase().replaceAll('_', '') == key,
    orElse: () => CalculationMethod.egyptian,
  );
  final params = method.getParameters();
  params.madhab = PrayerSettings.madhab;
  // تعديل المستخدم لكل صلاة — بيسري على الشاشة والإشعارات والويدجت مع بعض.
  params.adjustments = PrayerSettings.adjustments;
  return params;
}

String _methodKeyFor(double lat, double lng) {
  bool inBox(double latMin, double latMax, double lngMin, double lngMax) =>
      lat >= latMin && lat <= latMax && lng >= lngMin && lng <= lngMax;

  if (inBox(28.5, 30.2, 46.5, 48.5)) return 'kuwait';
  if (inBox(24.4, 26.3, 50.7, 51.7)) return 'qatar';
  if (inBox(22.6, 26.1, 51.0, 56.4)) return 'dubai';
  if (inBox(22.0, 31.7, 24.7, 34.9)) return 'egyptian';
  if (inBox(16.0, 32.5, 34.9, 56.0)) return 'ummalqura';
  return 'muslimworldleague';
}

/// مفتاح طريقة الحساب الفعلية المستخدمة (للعرض الموضعي في الواجهة).
String activeMethodKey(double lat, double lng) =>
    PrayerSettings.methodOverride.isNotEmpty
        ? PrayerSettings.methodOverride
        : _methodKeyFor(lat, lng);

/// اسم طريقة الحساب الفعلية المستخدمة (للعرض في الإعدادات).
String activeMethodLabel(double lat, double lng) {
  final key = activeMethodKey(lat, lng);
  for (final m in PrayerSettings.methods) {
    if (m.$1 == key) return m.$2;
  }
  return key;
}

/// فجر الغد محسوبًا فعليًا لتاريخ الغد، لا فجر اليوم + 24 ساعة
/// (يختلف بدقيقة تقريبًا يوميًا، وبساعة كاملة عشية انتقال التوقيت الصيفي).
/// بناء تاريخ الغد بالمكوّنات يزيل أيضًا هشاشة الإضافة المطلقة قرب
/// منتصف ليل الانتقال.
DateTime tomorrowFajr(PrayerTimes today, DateTime now) => PrayerTimes(
      today.coordinates,
      DateComponents.from(DateTime(now.year, now.month, now.day + 1)),
      today.calculationParameters,
    ).fajr;
