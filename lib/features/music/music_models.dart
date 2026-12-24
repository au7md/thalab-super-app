// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

// أنماط ثابتة تُبنى مرة واحدة: التنظيف والتطبيع يعملان على كل
// عنوان في فلترة وفرز المكتبات الكبيرة.
final RegExp _audioExtPattern = RegExp(
  r'\.(mp3|m4a|aac|wav|ogg|opus|flac|mp4)$',
  caseSensitive: false,
);
final RegExp _audioSitePattern = RegExp(
  r'(www\.)?[a-z0-9\-]+\.(com|net|org|io|me|cc|co|app)\b',
  caseSensitive: false,
);
final RegExp _underscoresPattern = RegExp(r'_+');
final RegExp _multiSpacePattern = RegExp(r'\s{2,}');
final RegExp _titleEdgePattern = RegExp(r'^[\-–—:|•\s]+|[\-–—:|•\s]+$');
final RegExp _diacriticsPattern = RegExp(r'[\u064B-\u065F\u0670\u0640]');
final RegExp _alefPattern = RegExp(r'[إأآٱ]');

/// ينظّف أسماء الملفات: يحذف اللاحقة وأسماء مواقع التحميل ويحوّل _ إلى مسافة.
String cleanAudioTitle(String raw) {
  var t = raw.trim();
  t = t.replaceAll(_audioExtPattern, '');
  t = t.replaceAll(_audioSitePattern, '');
  t = t.replaceAll(_underscoresPattern, ' ');
  t = t.replaceAll(_multiSpacePattern, ' ').trim();
  t = t.replaceAll(_titleEdgePattern, '');
  return t.isEmpty ? raw.trim() : t;
}

/// تطبيع النص العربي للبحث: يشيل التشكيل والتطويل ويوحّد الألف والياء والتاء المربوطة.
String normalizeArabic(String input) {
  var s = input.toLowerCase();
  s = s.replaceAll(_diacriticsPattern, '');
  s = s.replaceAll(_alefPattern, 'ا');
  s = s.replaceAll('ى', 'ي');
  s = s.replaceAll('ة', 'ه');
  s = s.replaceAll('ؤ', 'و');
  s = s.replaceAll('ئ', 'ي');
  return s;
}

/// غلاف ثابت لكل مقطع: نفس الاسم يعطي دايماً نفس الألوان.
List<Color> audioCoverColors(String seed) {
  final palettes = <List<Color>>[
    // أغلفة هادئة على طريقة رفيق: طيني/مريمية/ذهبي مطفي،
    // بلا جمر أو برتقالي صارخ.
    [const Color(0xFF6E5540), const Color(0xFF86664C)],
    [const Color(0xFF4F5B45), const Color(0xFF68755A)],
    [const Color(0xFF7A5F33), const Color(0xFF85683C)],
    [const Color(0xFF3E362F), const Color(0xFF574A3F)],
    [const Color(0xFF7A5B47), const Color(0xFF82634D)],
    [const Color(0xFF4C5844), const Color(0xFF6E5F3D)],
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

/// مدة إجمالية مختصرة بلغة الواجهة: "3 س 20 د" / "3h 20m".
String fmtTotalLocalized(AppLocalizations l10n, int totalSeconds) {
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  if (h > 0) return l10n.musicTotalDurationHM(h, m);
  return l10n.musicTotalDurationM(m);
}

/// عدد المقاطع بصيغة جمع صحيحة بلغة الواجهة (plural في ARB).
String tracksCountLocalized(AppLocalizations l10n, int n) =>
    l10n.musicTracksCount(n);

enum RepeatMode { off, all, one }

/// ينظّف قيمة وصفية من MediaStore: null و`<unknown>` والفراغات تعني
/// «غير معروف» فترجع فارغة — لا نخترع فنانًا أو ألبومًا غير موجود.
String sanitizeAudioMeta(Object? raw) {
  final v = raw?.toString().trim() ?? '';
  return (v.isEmpty || v == '<unknown>') ? '' : v;
}

/// هل يطابق المقطع استعلام بحث مطبّعًا أصلًا بـ[normalizeArabic]؟
/// يبحث في العنوان المعروض والفنان والألبوم والمجلد والوصف.
bool trackMatchesQuery(
  ThalabAudioTrack t,
  String displayTitle,
  String normalizedQuery,
) {
  if (normalizedQuery.isEmpty) return true;
  return normalizeArabic(displayTitle).contains(normalizedQuery) ||
      normalizeArabic(t.artist).contains(normalizedQuery) ||
      normalizeArabic(t.album).contains(normalizedQuery) ||
      normalizeArabic(t.subtitle).contains(normalizedQuery) ||
      normalizeArabic(t.folder).contains(normalizedQuery);
}

/// ترتيب حسب الفنان أو الألبوم: المعروف أولًا أبجديًا (بتطبيع عربي)،
/// وغير المعروف في الآخر، ثم العنوان المعروض كاسرًا للتعادل.
int compareTracksByMeta(
  ThalabAudioTrack a,
  ThalabAudioTrack b, {
  required bool byAlbum,
  required String Function(ThalabAudioTrack) titleOf,
}) {
  final av = byAlbum ? a.album : a.artist;
  final bv = byAlbum ? b.album : b.artist;
  if (av.isEmpty != bv.isEmpty) return av.isEmpty ? 1 : -1;
  final r = normalizeArabic(av).compareTo(normalizeArabic(bv));
  if (r != 0) return r;
  // داخل نفس الألبوم: الفنان ثم العنوان؛ وداخل نفس الفنان: الألبوم ثم العنوان.
  final second = normalizeArabic(byAlbum ? a.artist : a.album)
      .compareTo(normalizeArabic(byAlbum ? b.artist : b.album));
  if (second != 0) return second;
  return normalizeArabic(titleOf(a)).compareTo(normalizeArabic(titleOf(b)));
}

/// فرز بالمفاتيح المطبّعة نفسها التي يقارنها [compareTracksByMeta]
/// (أو العنوان وحده عند [byName]) لكن التطبيع يُحسب مرة واحدة لكل
/// مقطع لا مرتين في كل مقارنة: فرز ٥٠٠٠ مقطع كان يعيد تطبيع
/// العناوين ~١٢٠ ألف مرة في كل إعادة بناء للشاشة. التعادل التام
/// يحفظ ترتيب الإدخال (فرز Dart غير مستقر أصلًا).
List<ThalabAudioTrack> sortTracksByNormalizedMeta(
  List<ThalabAudioTrack> tracks, {
  required bool byAlbum,
  bool byName = false,
  required String Function(ThalabAudioTrack) titleOf,
}) {
  final decorated = <(int, bool, String, String, String, ThalabAudioTrack)>[
    for (var i = 0; i < tracks.length; i++)
      (
        i,
        !byName && (byAlbum ? tracks[i].album : tracks[i].artist).isEmpty,
        byName
            ? normalizeArabic(titleOf(tracks[i]))
            : normalizeArabic(byAlbum ? tracks[i].album : tracks[i].artist),
        byName
            ? ''
            : normalizeArabic(byAlbum ? tracks[i].artist : tracks[i].album),
        byName ? '' : normalizeArabic(titleOf(tracks[i])),
        tracks[i],
      ),
  ];
  decorated.sort((a, b) {
    if (a.$2 != b.$2) return a.$2 ? 1 : -1;
    var r = a.$3.compareTo(b.$3);
    if (r != 0) return r;
    r = a.$4.compareTo(b.$4);
    if (r != 0) return r;
    r = a.$5.compareTo(b.$5);
    return r != 0 ? r : a.$1.compareTo(b.$1);
  });
  return [for (final e in decorated) e.$6];
}

/// عدد صحيح متسامح من قيمة قناة أصلية: رقم أو نص رقمي يُقبل،
/// وأي نوع آخر (أو سالب/غير منتهٍ) يرجع صفرًا بدل أن يرمي
/// ويُفرغ مكتبة الصوتيات كلها لعنصر واحد مشوّه.
int tolerantAudioInt(Object? raw) {
  final value = switch (raw) {
    num v when v.isFinite => v.toInt(),
    String v =>
      int.tryParse(v.trim()) ?? double.tryParse(v.trim())?.toInt() ?? 0,
    _ => 0,
  };
  return value < 0 ? 0 : value;
}

/// عنصر مكتبة جهاز واحد من القناة الأصلية، بفكّ متسامح لكل
/// حقل: عنصر مشوّه الحقول يبقى مقطعًا بقيم آمنة ما دام له
/// مسار أو رابط محتوى، ولا يرمي أبدًا فيُسقط بقية المكتبة.
/// يرجع null لغير الخريطة ولمن لا مسار ولا رابط له.
ThalabAudioTrack? trackFromDeviceAudioItem(
  Object? item, {
  required String fallbackFolder,
  required String fallbackTitle,
  required String recordingsSubtitle,
}) {
  if (item is! Map) return null;
  final path = item['path']?.toString() ?? '';
  final uri = item['uri']?.toString() ?? '';
  // مقطع بلا مسار خام لكن برابط محتوى صالح يُشغَّل بالرابط؛
  // إسقاطه كان يخفي صوتيات موجودة فعلًا في مكتبة الجهاز.
  if (path.isEmpty && uri.isEmpty) return null;
  final folder = item['folder']?.toString() ?? fallbackFolder;
  final isRec = folder == 'Thalab Recordings';
  // الفنان/الألبوم من وسوم الملف نفسه؛ التسجيلات بلا وسوم صادقة.
  final artist = isRec ? '' : sanitizeAudioMeta(item['artist']);
  final album = isRec ? '' : sanitizeAudioMeta(item['album']);
  return ThalabAudioTrack(
    id: item['id']?.toString() ?? (path.isNotEmpty ? path : uri),
    title: cleanAudioTitle(item['title']?.toString() ?? fallbackTitle),
    subtitle: isRec ? recordingsSubtitle : (artist.isEmpty ? folder : artist),
    folder: folder,
    path: path,
    uri: uri,
    durationSeconds: tolerantAudioInt(item['durationSec']),
    dateAdded: tolerantAudioInt(item['dateAdded']) * 1000,
    sourceType: isRec ? 'recording' : 'device',
    sizeBytes: tolerantAudioInt(item['size']),
    artist: artist,
    album: album,
  );
}

class ThalabAudioTrack {
  final String id;
  final String title;
  final String subtitle;
  final String folder;
  final String path;

  /// رابط محتوى MediaStore (`content://…`) لمقاطع مكتبة الجهاز؛
  /// فارغ للملفات الداخلية. التشغيل يفضّله على المسار الخام لأن
  /// إدراج MediaStore لا يضمن فتح المسار مباشرة في التخزين
  /// المقيّد (ملفات تطبيقات أخرى/بطاقة ذاكرة/تنزيلات).
  final String uri;
  final int durationSeconds;

  /// بالمللي ثانية (موحّد لكل المصادر)
  final int dateAdded;
  final String sourceType;
  final int sizeBytes;

  /// الفنان والألبوم كما في وسوم الملف (MediaStore)؛ فارغان إن لم يُعرفا.
  /// لا غلاف حقيقي متاح بلا إضافة جديدة، فالغلاف مولّد بصدق من هذه البيانات.
  final String artist;
  final String album;

  const ThalabAudioTrack({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.folder,
    required this.path,
    this.uri = '',
    required this.durationSeconds,
    required this.dateAdded,
    required this.sourceType,
    this.sizeBytes = 0,
    this.artist = '',
    this.album = '',
  });

  bool get hasArtist => artist.isNotEmpty;
  bool get hasAlbum => album.isNotEmpty;

  /// سطر الوصف المعروض: «الفنان • الألبوم»، وإلا الوصف القديم (مجلد/مصدر).
  String get metadataLine {
    final parts = <String>[if (hasArtist) artist, if (hasAlbum) album];
    return parts.isEmpty ? subtitle : parts.join(' • ');
  }

  /// بذرة ألوان الغلاف المولّد: مقاطع الألبوم الواحد تتشارك نفس الألوان.
  String get coverSeed => hasAlbum ? album : (hasArtist ? artist : title);

  /// حرف الغلاف المولّد: أول حرف حقيقي من الألبوم/الفنان/العنوان.
  String get coverInitial {
    for (final src in <String>[album, artist, title]) {
      for (final ch in src.trim().split('')) {
        if (RegExp(r'[\p{L}]', unicode: true).hasMatch(ch)) {
          return ch.toUpperCase();
        }
      }
    }
    return '♪';
  }

  /// الملفات الداخلية للتطبيق id = المسار؛ ملفات مكتبة الجهاز id رقم MediaStore.
  bool get isFileOnly => !RegExp(r'^\d+$').hasMatch(id);
}

/// ترتيب محاولات تحميل مقطع: رابط محتوى MediaStore أولًا (المسار
/// المضمون بإذن القراءة)، ثم المسار الخام احتياطيًا لما يملكه
/// التطبيق أو يفتحه النظام مباشرة. بلا تكرار وبلا روابط مشوّهة.
List<Uri> trackLoadUris(ThalabAudioTrack t) {
  final uris = <Uri>[];
  final raw = t.uri.trim();
  if (raw.isNotEmpty) {
    final parsed = Uri.tryParse(raw);
    if (parsed != null && parsed.scheme == 'content') uris.add(parsed);
  }
  if (t.path.trim().isNotEmpty) {
    final fileUri = Uri.file(t.path);
    if (!uris.contains(fileUri)) uris.add(fileUri);
  }
  return uris;
}

enum TrackLoadFailureKind { missing, unsupported }

/// تصنيف فشل التحميل بعد استنفاد المحاولات بصدق: مسار لا يُرى
/// أصلًا (حُذف/بطاقة غير مركّبة/إذن سُحب) ورابط المحتوى فشل
/// معه = غير متاح؛ ومسار موجود رفضه المشغّل = صيغة غير مدعومة
/// أو تالف.
TrackLoadFailureKind classifyTrackLoadFailure(
  ThalabAudioTrack t, {
  required bool pathExists,
}) {
  return pathExists
      ? TrackLoadFailureKind.unsupported
      : TrackLoadFailureKind.missing;
}
