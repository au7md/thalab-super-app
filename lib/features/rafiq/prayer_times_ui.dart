import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/ui_kit.dart';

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
  final String name;
  final String country;
  final double lat;
  final double lng;

  const OfflineCityPreset(this.name, this.country, this.lat, this.lng);
}

/// مدن جاهزة للاختيار بدون إنترنت (الإحداثيات محفوظة داخل التطبيق).
const List<OfflineCityPreset> offlineCityPresets = [
    OfflineCityPreset('القاهرة', 'مصر', 30.0444, 31.2357),
    OfflineCityPreset('الجيزة', 'مصر', 30.0131, 31.2089),
    OfflineCityPreset('الإسكندرية', 'مصر', 31.2001, 29.9187),
    OfflineCityPreset('القليوبية (بنها)', 'مصر', 30.4591, 31.1786),
    OfflineCityPreset('الشرقية (الزقازيق)', 'مصر', 30.5877, 31.5020),
    OfflineCityPreset('الدقهلية (المنصورة)', 'مصر', 31.0409, 31.3785),
    OfflineCityPreset('الغربية (طنطا)', 'مصر', 30.7865, 31.0004),
    OfflineCityPreset('المنوفية (شبين الكوم)', 'مصر', 30.5586, 31.0118),
    OfflineCityPreset('البحيرة (دمنهور)', 'مصر', 31.0341, 30.4682),
    OfflineCityPreset('كفر الشيخ', 'مصر', 31.1107, 30.9388),
    OfflineCityPreset('دمياط', 'مصر', 31.4175, 31.8144),
    OfflineCityPreset('بورسعيد', 'مصر', 31.2653, 32.3019),
    OfflineCityPreset('الإسماعيلية', 'مصر', 30.5965, 32.2715),
    OfflineCityPreset('السويس', 'مصر', 29.9668, 32.5498),
    OfflineCityPreset('الفيوم', 'مصر', 29.3084, 30.8428),
    OfflineCityPreset('بني سويف', 'مصر', 29.0661, 31.0994),
    OfflineCityPreset('المنيا', 'مصر', 28.1099, 30.7503),
    OfflineCityPreset('أسيوط', 'مصر', 27.1783, 31.1859),
    OfflineCityPreset('سوهاج', 'مصر', 26.5591, 31.6957),
    OfflineCityPreset('قنا', 'مصر', 26.1551, 32.7160),
    OfflineCityPreset('الأقصر', 'مصر', 25.6872, 32.6396),
    OfflineCityPreset('أسوان', 'مصر', 24.0889, 32.8998),
    OfflineCityPreset('البحر الأحمر (الغردقة)', 'مصر', 27.2579, 33.8116),
    OfflineCityPreset('الوادي الجديد (الخارجة)', 'مصر', 25.4390, 30.5586),
    OfflineCityPreset('مطروح (مرسى مطروح)', 'مصر', 31.3543, 27.2373),
    OfflineCityPreset('شمال سيناء (العريش)', 'مصر', 31.1321, 33.8033),
    OfflineCityPreset('جنوب سيناء (الطور)', 'مصر', 28.2417, 33.6222),
    OfflineCityPreset('مكة المكرمة', 'السعودية', 21.4225, 39.8262),
    OfflineCityPreset('المدينة المنورة', 'السعودية', 24.4672, 39.6111),
    OfflineCityPreset('الرياض', 'السعودية', 24.7136, 46.6753),
    OfflineCityPreset('دبي', 'الإمارات', 25.2048, 55.2708),
    OfflineCityPreset('عمّان', 'الأردن', 31.9454, 35.9284),
    OfflineCityPreset('الكويت', 'الكويت', 29.3759, 47.9774),
    OfflineCityPreset('الدوحة', 'قطر', 25.2854, 51.5310),
  ];

  String formatPrayerTime(DateTime? dt) {
    if (dt == null) return '--:--';
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'م' : 'ص';
    return '$h:$m $period';
  }

  /// عدّاد تنازلي HH:MM:SS. السالب (لحظة دخول الوقت بين نبضتين) يُثبّت
  /// عند الصفر بدل عرض دقائق ملتفّة مثل 00:59.
  String formatCountdown(Duration d) {
    final t = d.isNegative ? Duration.zero : d;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.inHours)}:${two(t.inMinutes % 60)}:${two(t.inSeconds % 60)}';
  }

  String arabicPrayerName(Prayer p) {
    switch (p) {
      case Prayer.fajr:
        return 'الفجر';
      case Prayer.sunrise:
        return 'الشروق';
      case Prayer.dhuhr:
        return 'الظهر';
      case Prayer.asr:
        return 'العصر';
      case Prayer.maghrib:
        return 'المغرب';
      case Prayer.isha:
        return 'العشاء';
      case Prayer.none:
        return 'الفجر';
    }
  }

PrayerVisual prayerTheme(Prayer p) {
    switch (p) {
      case Prayer.fajr:
      case Prayer.none:
        return (
          gradient: const [Color(0xFF1E3A5F), Color(0xFF3B6E9C), Color(0xFFD98236)],
          skyIcon: Icons.wb_twilight_rounded,
          periodBadge: 'نسائم الفجر',
          accentText: const Color(0xFFFFE4C4),
        );
      case Prayer.sunrise:
      case Prayer.dhuhr:
        return (
          gradient: const [Color(0xFF1976D2), Color(0xFF42A5F5), Color(0xFF64B5F6)],
          skyIcon: Icons.wb_sunny_rounded,
          periodBadge: 'ضياء الظهيرة',
          accentText: Colors.white,
        );
      case Prayer.asr:
        return (
          gradient: const [Color(0xFFD96B14), Color(0xFFF39237), Color(0xFFF7B267)],
          skyIcon: Icons.wb_sunny_outlined,
          periodBadge: 'أصيل العصر',
          accentText: Colors.white,
        );
      case Prayer.maghrib:
        return (
          gradient: [Color(0xFF4A1D5C), Color(0xFFA8385D), ThalabTheme.foxOrange],
          skyIcon: Icons.nights_stay_outlined,
          periodBadge: 'شفق المغرب',
          accentText: const Color(0xFFFFE8D6),
        );
      case Prayer.isha:
        return (
          gradient: const [Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)],
          skyIcon: Icons.bedtime_rounded,
          periodBadge: 'سكون العشاء',
          accentText: const Color(0xFFE2E8F0),
        );
    }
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

  const ShortcutData(this.label, this.icon, this.color, this.onTap, {this.busy = false});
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
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: textColor),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11.5, color: thalabMuted(context))),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: ThalabTheme.foxOrange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            timeWindow,
            style: TextStyle(
              color: ThalabTheme.foxOrange,
              fontWeight: FontWeight.bold,
              fontSize: 11.5,
            ),
          ),
        ),
      ],
    );
  }
}
