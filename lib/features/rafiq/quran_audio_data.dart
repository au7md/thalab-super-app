part of 'quran_screen.dart';

// التلاوة الصوتية: تنزيل عند الطلب من AlQuran Cloud (خدمة islamic.network)
// وكاش محلي على الجهاز. مفيش أي صوت محزَّم في التطبيق نفسه.
//
// الشروط المنشورة (alquran.cloud/terms-and-conditions، تحديث 2026-11-13):
// «You may stream, embed and download the recitations for personal and
// educational use» و«Please cache audio on your side»، والتسجيلات تبقى
// ملك قرّائها. التطبيق مجاني وغير ربحي، فنسبة القارئ والمصدر مطلوبة في
// شاشة «المصادر والحقوق».

/// مجلد الكاش داخل مستندات التطبيق.
const String kQuranAudioDirName = 'quran_audio';

/// سقف أمان لملف سورة واحدة (أطول سورة ١٢١٫٨ ميجا عند ١٢٨k).
const int kQuranSurahAudioMaxBytes = 200 * 1024 * 1024;

/// أقل حجم يُعتبر ملفًا صالحًا (ملف فاضي أو رد خطأ صغير لا يُعتمد).
const int kQuranAudioMinValidBytes = 50 * 1024;

/// سقف أمان لملف آية واحدة (أطول آية عند ١٢٨k أقل من ميجا).
const int kQuranAyahAudioMaxBytes = 5 * 1024 * 1024;

/// رابط سورة كاملة (١٢٨ كيلوبت/ث).
String quranSurahAudioUrl(int surah) =>
    'https://cdn.islamic.network/quran/audio-surah/128/'
    '$kQuranAudioEdition/$surah.mp3';

/// رابط آية واحدة بالترقيم العام للمصحف (١٢٨ كيلوبت/ث).
String quranAyahAudioUrl(int ayahNumber) =>
    'https://cdn.islamic.network/quran/audio/128/'
    '$kQuranAudioEdition/$ayahNumber.mp3';

/// رقم الآية العام في المصحف (١…٦٢٣٦) — الـCDN بيستخدم الترقيم العام.
int quranGlobalAyahNumber(int surah, int verse) {
  var n = verse;
  for (var s = 1; s < surah; s++) {
    n += quran.getVerseCount(s);
  }
  return n;
}

/// خطأ تنزيل مقروء للمستخدم.
class QuranAudioException implements Exception {
  final String code;
  const QuranAudioException(this.code);
  @override
  String toString() => 'QuranAudioException($code)';
}

/// كاش التلاوة: ملف لكل سورة، تنزيل ذرّي (ملف مؤقت ثم إعادة تسمية)،
/// وحذف فردي أو كلي. كل المسارات هنا تحت مستندات التطبيق وحدها.
abstract final class QuranAudioStore {
  /// مجلد بديل للاختبارات فقط.
  @visibleForTesting
  static Directory? debugDirOverride;

  static Future<Directory> dir() async {
    final override = debugDirOverride;
    if (override != null) return override;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/$kQuranAudioDirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<File> fileForSurah(int surah) async =>
      File('${(await dir()).path}/surah_$surah.mp3');

  static Future<File> fileForAyah(int globalAyah) async =>
      File('${(await dir()).path}/ayah_$globalAyah.mp3');

  /// الآيات المحفوظة لسورة معيّنة (بالترقيم العام).
  static Future<Set<int>> cachedAyahsOfSurah(int surah) async {
    final first = quranGlobalAyahNumber(surah, 1);
    final last = quranGlobalAyahNumber(surah, quran.getVerseCount(surah));
    final out = <int>{};
    for (var n = first; n <= last; n++) {
      final file = await fileForAyah(n);
      if (await file.exists() &&
          await file.length() >= kQuranAudioMinValidBytes) {
        out.add(n);
      }
    }
    return out;
  }

  /// تنزيل آية واحدة (نفس القواعد: ملف مؤقت ثم إعادة تسمية).
  static Future<File> downloadAyah(
    int globalAyah, {
    void Function(int received, int total)? onProgress,
  }) async {
    final file = await fileForAyah(globalAyah);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client
          .getUrl(Uri.parse(quranAyahAudioUrl(globalAyah)))
          .timeout(const Duration(seconds: 20));
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw QuranAudioException('http_${res.statusCode}');
      }
      final total = res.contentLength > 0 ? res.contentLength : 0;
      final tmp = File('${file.path}.part');
      final sink = tmp.openWrite();
      var received = 0;
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 40))) {
          received += chunk.length;
          if (received > kQuranAyahAudioMaxBytes) {
            throw const QuranAudioException('too_large');
          }
          sink.add(chunk);
          onProgress?.call(received, total);
        }
      } finally {
        await sink.close();
      }
      if (received < 1024) {
        if (await tmp.exists()) await tmp.delete();
        throw const QuranAudioException('short_body');
      }
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);
      return file;
    } finally {
      client.close(force: true);
    }
  }

  /// حذف كل آيات سورة.
  static Future<void> deleteAyahsOfSurah(int surah) async {
    final first = quranGlobalAyahNumber(surah, 1);
    final last = quranGlobalAyahNumber(surah, quran.getVerseCount(surah));
    for (var n = first; n <= last; n++) {
      final file = await fileForAyah(n);
      if (await file.exists()) await file.delete();
    }
  }

  /// هل السورة محفوظة كاملة وصالحة؟
  static Future<bool> isDownloaded(int surah) async {
    final file = await fileForSurah(surah);
    if (!await file.exists()) return false;
    return await file.length() >= kQuranAudioMinValidBytes;
  }

  /// السور المحفوظة حاليًا.
  static Future<Set<int>> downloadedSurahs() async {
    final base = await dir();
    final out = <int>{};
    await for (final entity in base.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      final match = RegExp(r'^surah_(\d+)\.mp3$').firstMatch(name);
      if (match == null) continue;
      if (await entity.length() < kQuranAudioMinValidBytes) continue;
      final surah = int.tryParse(match.group(1)!);
      if (surah != null && surah >= 1 && surah <= 114) out.add(surah);
    }
    return out;
  }

  /// إجمالي ما تشغله التلاوة على الجهاز.
  static Future<int> totalBytes() async {
    final base = await dir();
    var total = 0;
    await for (final entity in base.list()) {
      if (entity is File) total += await entity.length();
    }
    return total;
  }

  static Future<void> deleteSurah(int surah) async {
    final file = await fileForSurah(surah);
    if (await file.exists()) await file.delete();
    final part = File('${file.path}.part');
    if (await part.exists()) await part.delete();
  }

  static Future<void> deleteAll() async {
    final base = await dir();
    if (!await base.exists()) return;
    await for (final entity in base.list()) {
      if (entity is File) await entity.delete();
    }
  }

  /// تنزيل سورة كاملة مع تقدّم بالبايت. يرجّع الملف بعد التحقق من
  /// الحجم؛ ويرمي [QuranAudioException] بالسبب عند الفشل.
  static Future<File> downloadSurah(
    int surah, {
    void Function(int received, int total)? onProgress,
  }) async {
    final file = await fileForSurah(surah);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      Object? lastError;
      for (var attempt = 0; attempt < 3; attempt++) {
        try {
          final req = await client
              .getUrl(Uri.parse(quranSurahAudioUrl(surah)))
              .timeout(const Duration(seconds: 20));
          final res = await req.close().timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) {
            lastError = QuranAudioException('http_${res.statusCode}');
            continue;
          }
          final total = res.contentLength > 0 ? res.contentLength : 0;
          final tmp = File('${file.path}.part');
          final sink = tmp.openWrite();
          var received = 0;
          var tooBig = false;
          try {
            await for (final chunk in res.timeout(
              const Duration(seconds: 40),
            )) {
              received += chunk.length;
              if (received > kQuranSurahAudioMaxBytes) {
                tooBig = true;
                break;
              }
              sink.add(chunk);
              onProgress?.call(received, total);
            }
          } finally {
            await sink.close();
          }
          if (tooBig) {
            if (await tmp.exists()) await tmp.delete();
            throw const QuranAudioException('too_large');
          }
          if (received < kQuranAudioMinValidBytes) {
            if (await tmp.exists()) await tmp.delete();
            lastError = const QuranAudioException('short_body');
            continue;
          }
          if (await file.exists()) await file.delete();
          await tmp.rename(file.path);
          return file;
        } catch (e) {
          lastError = e;
        }
      }
      throw lastError is QuranAudioException
          ? lastError
          : const QuranAudioException('download_failed');
    } finally {
      client.close(force: true);
    }
  }
}
