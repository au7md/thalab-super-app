import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/location_places.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';

/// قطع واجهة شاشة مواقيت الصلاة (البند 7: تقسيم الملفات الكبيرة):
/// بيانات صفوف الصلوات والاختصارات، الدوال المساعدة النقية، وقائمة المدن الأوفلاين.

/// سمة كل وقت صلاة: تدرّج الخلفية، أيقونة السماء، وصف الفترة، ولون النص.
typedef PrayerVisual = ({
  List<Color> gradient,
  IconData skyIcon,
  String periodBadge,
  Color accentText,
});

class OfflineCityPreset {
  /// الاسم العربي القانوني: هو ما يُحفظ في `saved_loc_name` وأماكن
  /// المستخدم المحفوظة مهما كانت لغة الواجهة، حتى تبقى الشاشات
  /// الأخرى (الرئيسية/القبلة/الإشعارات) متوافقة مع البيانات القائمة.
  final String name;
  final String country;

  /// الاسم الإنجليزي المعروف للعرض والبحث فقط (بيانات، لا ARB).
  final String nameEn;
  final String countryEn;
  final double lat;
  final double lng;

  const OfflineCityPreset(
    this.name,
    this.country,
    this.nameEn,
    this.countryEn,
    this.lat,
    this.lng,
  );

  bool _isEnglish(AppLocalizations l10n) => l10n.localeName.startsWith('en');

  String nameFor(AppLocalizations l10n) => _isEnglish(l10n) ? nameEn : name;

  String countryFor(AppLocalizations l10n) =>
      _isEnglish(l10n) ? countryEn : country;

  /// تسمية العرض بلغة الواجهة («القاهرة، مصر» / "Cairo, Egypt").
  String labelFor(AppLocalizations l10n) =>
      l10n.locCityLabel(nameFor(l10n), countryFor(l10n));

  /// التسمية العربية القانونية للحفظ (مطابقة لما كان يُحفظ دائمًا).
  String get labelAr =>
      lookupAppLocalizations(const Locale('ar')).locCityLabel(name, country);
}

/// مدن جاهزة للاختيار بدون إنترنت (الإحداثيات محفوظة داخل التطبيق).
const List<OfflineCityPreset> offlineCityPresets = [
  OfflineCityPreset('القاهرة', 'مصر', 'Cairo', 'Egypt', 30.0444, 31.2357),
  OfflineCityPreset('الجيزة', 'مصر', 'Giza', 'Egypt', 30.0131, 31.2089),
  OfflineCityPreset(
    'الإسكندرية',
    'مصر',
    'Alexandria',
    'Egypt',
    31.2001,
    29.9187,
  ),
  OfflineCityPreset(
    'القليوبية (بنها)',
    'مصر',
    'Qalyubia (Benha)',
    'Egypt',
    30.4591,
    31.1786,
  ),
  OfflineCityPreset(
    'الشرقية (الزقازيق)',
    'مصر',
    'Sharqia (Zagazig)',
    'Egypt',
    30.5877,
    31.5020,
  ),
  OfflineCityPreset(
    'الدقهلية (المنصورة)',
    'مصر',
    'Dakahlia (Mansoura)',
    'Egypt',
    31.0409,
    31.3785,
  ),
  OfflineCityPreset(
    'الغربية (طنطا)',
    'مصر',
    'Gharbia (Tanta)',
    'Egypt',
    30.7865,
    31.0004,
  ),
  OfflineCityPreset(
    'المنوفية (شبين الكوم)',
    'مصر',
    'Monufia (Shebin El Kom)',
    'Egypt',
    30.5586,
    31.0118,
  ),
  OfflineCityPreset(
    'البحيرة (دمنهور)',
    'مصر',
    'Beheira (Damanhur)',
    'Egypt',
    31.0341,
    30.4682,
  ),
  OfflineCityPreset(
    'كفر الشيخ',
    'مصر',
    'Kafr El Sheikh',
    'Egypt',
    31.1107,
    30.9388,
  ),
  OfflineCityPreset('دمياط', 'مصر', 'Damietta', 'Egypt', 31.4175, 31.8144),
  OfflineCityPreset('بورسعيد', 'مصر', 'Port Said', 'Egypt', 31.2653, 32.3019),
  OfflineCityPreset(
    'الإسماعيلية',
    'مصر',
    'Ismailia',
    'Egypt',
    30.5965,
    32.2715,
  ),
  OfflineCityPreset('السويس', 'مصر', 'Suez', 'Egypt', 29.9668, 32.5498),
  OfflineCityPreset('الفيوم', 'مصر', 'Faiyum', 'Egypt', 29.3084, 30.8428),
  OfflineCityPreset('بني سويف', 'مصر', 'Beni Suef', 'Egypt', 29.0661, 31.0994),
  OfflineCityPreset('المنيا', 'مصر', 'Minya', 'Egypt', 28.1099, 30.7503),
  OfflineCityPreset('أسيوط', 'مصر', 'Asyut', 'Egypt', 27.1783, 31.1859),
  OfflineCityPreset('سوهاج', 'مصر', 'Sohag', 'Egypt', 26.5591, 31.6957),
  OfflineCityPreset('قنا', 'مصر', 'Qena', 'Egypt', 26.1551, 32.7160),
  OfflineCityPreset('الأقصر', 'مصر', 'Luxor', 'Egypt', 25.6872, 32.6396),
  OfflineCityPreset('أسوان', 'مصر', 'Aswan', 'Egypt', 24.0889, 32.8998),
  OfflineCityPreset(
    'البحر الأحمر (الغردقة)',
    'مصر',
    'Red Sea (Hurghada)',
    'Egypt',
    27.2579,
    33.8116,
  ),
  OfflineCityPreset(
    'الوادي الجديد (الخارجة)',
    'مصر',
    'New Valley (Kharga)',
    'Egypt',
    25.4390,
    30.5586,
  ),
  OfflineCityPreset(
    'مطروح (مرسى مطروح)',
    'مصر',
    'Matrouh (Marsa Matruh)',
    'Egypt',
    31.3543,
    27.2373,
  ),
  OfflineCityPreset(
    'شمال سيناء (العريش)',
    'مصر',
    'North Sinai (Arish)',
    'Egypt',
    31.1321,
    33.8033,
  ),
  OfflineCityPreset(
    'جنوب سيناء (الطور)',
    'مصر',
    'South Sinai (El Tor)',
    'Egypt',
    28.2417,
    33.6222,
  ),
  OfflineCityPreset(
    'مكة المكرمة',
    'السعودية',
    'Makkah',
    'Saudi Arabia',
    21.4225,
    39.8262,
  ),
  OfflineCityPreset(
    'المدينة المنورة',
    'السعودية',
    'Madinah',
    'Saudi Arabia',
    24.4672,
    39.6111,
  ),
  OfflineCityPreset(
    'الرياض',
    'السعودية',
    'Riyadh',
    'Saudi Arabia',
    24.7136,
    46.6753,
  ),
  OfflineCityPreset('دبي', 'الإمارات', 'Dubai', 'UAE', 25.2048, 55.2708),
  OfflineCityPreset('عمّان', 'الأردن', 'Amman', 'Jordan', 31.9454, 35.9284),
  OfflineCityPreset(
    'الكويت',
    'الكويت',
    'Kuwait City',
    'Kuwait',
    29.3759,
    47.9774,
  ),
  OfflineCityPreset('الدوحة', 'قطر', 'Doha', 'Qatar', 25.2854, 51.5310),
];

String formatPrayerTime(AppLocalizations l10n, DateTime? dt) {
  if (dt == null) return '--:--';
  final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
  final m = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? l10n.commonPm : l10n.commonAm;
  return '$h:$m $period';
}

/// عدّاد تنازلي HH:MM:SS. السالب (لحظة دخول الوقت بين نبضتين) يُثبّت
/// عند الصفر بدل عرض دقائق ملتفّة مثل 00:59.
String formatCountdown(Duration d) {
  final t = d.isNegative ? Duration.zero : d;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.inHours)}:${two(t.inMinutes % 60)}:${two(t.inSeconds % 60)}';
}

/// اسم الصلاة بلغة الواجهة (من مفاتيح prayer* المشتركة في ARB).
String localizedPrayerName(AppLocalizations l10n, Prayer p) {
  switch (p) {
    case Prayer.fajr:
    case Prayer.none:
      return l10n.prayerFajr;
    case Prayer.sunrise:
      return l10n.prayerSunrise;
    case Prayer.dhuhr:
      return l10n.prayerDhuhr;
    case Prayer.asr:
      return l10n.prayerAsr;
    case Prayer.maghrib:
      return l10n.prayerMaghrib;
    case Prayer.isha:
      return l10n.prayerIsha;
  }
}

PrayerVisual prayerTheme(AppLocalizations l10n, Prayer p) {
  switch (p) {
    case Prayer.fajr:
    case Prayer.none:
      return (
        gradient: const [
          Color(0xFF3E4636),
          Color(0xFF78836A),
          Color(0xFFD98236),
        ],
        skyIcon: Icons.wb_twilight_rounded,
        periodBadge: l10n.rafiqHomePeriodFajr,
        accentText: const Color(0xFFFFE4C4),
      );
    case Prayer.sunrise:
    case Prayer.dhuhr:
      return (
        gradient: const [
          Color(0xFFB83A18),
          Color(0xFFF18A3C),
          Color(0xFFE8A46B),
        ],
        skyIcon: Icons.wb_sunny_rounded,
        periodBadge: l10n.rafiqHomePeriodMidday,
        accentText: Colors.white,
      );
    case Prayer.asr:
      return (
        gradient: const [
          Color(0xFFD96B14),
          Color(0xFFF39237),
          Color(0xFFF7B267),
        ],
        skyIcon: Icons.wb_sunny_outlined,
        periodBadge: l10n.rafiqHomePeriodAsr,
        accentText: Colors.white,
      );
    case Prayer.maghrib:
      return (
        gradient: const [
          Color(0xFF8A2E14),
          Color(0xFFC65B3C),
          Color(0xFFB83A18),
        ],
        skyIcon: Icons.nights_stay_outlined,
        periodBadge: l10n.rafiqHomePeriodMaghrib,
        accentText: const Color(0xFFFFE8D6),
      );
    case Prayer.isha:
      return (
        gradient: const [
          Color(0xFF171310),
          Color(0xFF211C18),
          Color(0xFF33291F),
        ],
        skyIcon: Icons.bedtime_rounded,
        periodBadge: l10n.rafiqHomePeriodIsha,
        accentText: const Color(0xFFEDE0D0),
      );
  }
}

/// يعرض تسمية موقع محفوظة بلغة الواجهة: التسمية المخزّنة عربية
/// قانونية («القاهرة، مصر» أو اسم مدينة وحده من القبلة، وربما بلاحقة
/// إحداثيات GPS)، فتُطابَق بمدينة أوفلاين وتُعرض باسمها الموطّن مع
/// إبقاء لاحقة الإحداثيات كما هي. تسمية لا تطابق مدينة معروفة
/// (مكان GPS سمّاه المستخدم مثلًا) تُعرض كما حُفظت حرفيًا.
String resolveLocationLabel(AppLocalizations l10n, String storedLabel) {
  final base = stripCoordsSuffix(storedLabel);
  final suffix = storedLabel.trim().substring(base.length);
  // تسمية GPS القبلة المحفوظة («موقعك الحالي (… )» أو نظيرتها
  // الإنجليزية من نسخ أقدم) تُعاد صياغتها بلغة الواجهة الحالية.
  final current = RegExp(
    r'^(?:موقعك الحالي|Your current location) \(([^)]+)\)$',
  ).firstMatch(storedLabel.trim());
  if (current != null) {
    return l10n.qiblaCurrentLocation(current.group(1)!);
  }
  for (final city in offlineCityPresets) {
    if (base == city.labelAr ||
        base == city.name ||
        base == '${city.nameEn}, ${city.countryEn}' ||
        base == city.nameEn) {
      return '${city.labelFor(l10n)}$suffix';
    }
    // أسماء القبلة السريعة المختصرة («المنصورة، مصر») لمدن اسمها
    // القانوني محافظة وبين قوسين المدينة («الدقهلية (المنصورة)»).
    final arAlias = RegExp(r'\(([^)]+)\)$').firstMatch(city.name)?.group(1);
    final enAlias = RegExp(r'\(([^)]+)\)$').firstMatch(city.nameEn)?.group(1);
    if (arAlias != null && enAlias != null) {
      final arAliasLabel = lookupAppLocalizations(const Locale('ar'))
          .locCityLabel(arAlias, city.country);
      if (base == arAliasLabel || base == arAlias) {
        final alias = l10n.localeName.startsWith('en')
            ? l10n.locCityLabel(enAlias, city.countryEn)
            : arAliasLabel;
        return '$alias$suffix';
      }
    }
  }
  return storedLabel;
}

class PrayerRowData {
  final String key;
  final Prayer prayer;
  final String name;
  final String fard;
  final String sunnahShort;
  final String sunnahDetail;
  final IconData icon;
  final DateTime? time;

  const PrayerRowData({
    required this.key,
    required this.prayer,
    required this.name,
    required this.fard,
    required this.sunnahShort,
    required this.sunnahDetail,
    required this.icon,
    required this.time,
  });
}

class ShortcutData {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool busy;

  const ShortcutData(
    this.label,
    this.icon,
    this.color,
    this.onTap, {
    this.busy = false,
  });
}

class NaflRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String timeWindow;

  const NaflRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.timeWindow,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).brightness == Brightness.dark
        ? ThalabTheme.darkTextPrimary
        : ThalabTheme.darkSlate;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11.5, color: thalabMuted(context)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: ThalabPalette.accentReadable(context).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            timeWindow,
            style: TextStyle(
              color: ThalabPalette.accentReadable(context),
              fontWeight: FontWeight.bold,
              fontSize: 11.5,
            ),
          ),
        ),
      ],
    );
  }
}
