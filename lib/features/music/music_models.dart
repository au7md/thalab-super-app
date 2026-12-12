// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// ينظّف أسماء الملفات: يحذف اللاحقة وأسماء مواقع التحميل ويحوّل _ إلى مسافة.
String cleanAudioTitle(String raw) {
  var t = raw.trim();
  t = t.replaceAll(
      RegExp(r'\.(mp3|m4a|aac|wav|ogg|opus|flac|mp4)$', caseSensitive: false),
      '');
  t = t.replaceAll(
      RegExp(r'(www\.)?[a-z0-9\-]+\.(com|net|org|io|me|cc|co|app)\b',
          caseSensitive: false),
      '');
  t = t.replaceAll(RegExp(r'_+'), ' ');
  t = t.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  t = t.replaceAll(RegExp(r'^[\-–—:|•\s]+|[\-–—:|•\s]+$'), '');
  return t.isEmpty ? raw.trim() : t;
}

/// تطبيع النص العربي للبحث: يشيل التشكيل والتطويل ويوحّد الألف والياء والتاء المربوطة.
String normalizeArabic(String input) {
  var s = input.toLowerCase();
  s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
  s = s.replaceAll(RegExp(r'[إأآٱ]'), 'ا');
  s = s.replaceAll('ى', 'ي');
  s = s.replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و');
  s = s.replaceAll('ئ', 'ي');
  return s;
}

/// غلاف ثابت لكل مقطع: نفس الاسم يعطي دايماً نفس الألوان.
List<Color> audioCoverColors(String seed) {
  final palettes = <List<Color>>[
    [ThalabTheme.foxOrange, ThalabTheme.foxOrangeLight],
    [Color(0xFF0F766E), Color(0xFF2DD4BF)],
    [Color(0xFF2563EB), Color(0xFF60A5FA)],
    [Color(0xFF7C3AED), Color(0xFFC084FC)],
    [Color(0xFFBE185D), Color(0xFFF472B6)],
    [Color(0xFF15803D), Color(0xFF4ADE80)],
  ];
  final h = seed.codeUnits.fold<int>(0, (a, b) => a + b);
  return palettes[h % palettes.length];
}

/// 125 → 02:05 ، 3725 → 1:02:05
String fmtClockSeconds(int totalSeconds) {
  final s = totalSeconds < 0 ? 0 : totalSeconds;
  final h = s ~/ 3600;
  final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
  final sec = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$sec' : '$m:$sec';
}

String fmtDurationShort(Duration d) => fmtClockSeconds(d.inSeconds);

/// مدة إجمالية بصيغة عربية مختصرة: "3 س 20 د"
String fmtTotalArabic(int totalSeconds) {
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  if (h > 0) return '$h س ${m.toString()} د';
  return '$m د';
}

/// صيغة عربية صحيحة لعدد المقاطع
String tracksCountAr(int n) {
  if (n == 0) return 'فارغة';
  if (n == 1) return 'مقطع واحد';
  if (n == 2) return 'مقطعان';
  if (n >= 3 && n <= 10) return '$n مقاطع';
  return '$n مقطعاً';
}

enum RepeatMode { off, all, one }

class ThalabAudioTrack {
  final String id;
  final String title;
  final String subtitle;
  final String folder;
  final String path;
  final int durationSeconds;

  /// بالمللي ثانية (موحّد لكل المصادر)
  final int dateAdded;
  final String sourceType;
  final int sizeBytes;

  const ThalabAudioTrack({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.folder,
    required this.path,
    required this.durationSeconds,
    required this.dateAdded,
    required this.sourceType,
    this.sizeBytes = 0,
  });

  /// الملفات الداخلية للتطبيق id = المسار؛ ملفات مكتبة الجهاز id رقم MediaStore.
  bool get isFileOnly => !RegExp(r'^\d+$').hasMatch(id);
}
