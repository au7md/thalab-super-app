import 'dart:convert';

import 'music_models.dart';
import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';
import '../../core/playback_speed.dart';

/// «رفّ الصوتيات الطويلة» (Mu2): رفّ للدروس والكتب الصوتية
/// والبودكاست المحلي — استئناف من حيث وقفت لكل ملف، علامات
/// استماع بملاحظة تظهر كفصول، وسرعة خاصة بكل عنصر على الرف.
/// يختلف عن قوائم الأغاني القصيرة: العنصر هنا «كتاب» يُستكمل.
///
/// ملفات المستخدم فقط: لا كتالوج بودكاست ولا جلب شبكي ولا
/// توصيات. العنصر يُعرَّف بمفتاح اسم/مدة لا بمسار جهاز ولا
/// بمعرّف MediaStore، فيُحلّ على أي جهاز بمطابقة مكتبته هو.
///
/// قرار النسخة الاحتياطية: مفتاح [longShelfPrefsKey] يدخل النسخة
/// عمدًا — مواضع وعلامات وملاحظات وسرعات اختارها المستخدم،
/// بمفاتيح اسم/مدة فقط بلا مسارات وبلا معرّفات جهاز (مثل قوائم
/// التشغيل وأسمائها). ملاحظات العلامات نصّ المستخدم وتخرج فقط
/// داخل نسخته التي يصدّرها بنفسه. عنصر لا يوجد ملفه على الجهاز
/// الجديد يبقى ظاهرًا بصدق «غير موجود» ولا يُحذف صامتًا.
/// مختبَر في backup_prefs_test وlong_audio_shelf_test.
const String longShelfPrefsKey = 'audio_long_shelf_v1';

/// حدّ «طويل» لاقتراح الإضافة من المكتبة (20 دقيقة)؛ الإضافة
/// اليدوية لأي مقطع مسموحة — الرف قرار المستخدم لا حكم التطبيق.
const int longShelfSuggestSeconds = 20 * 60;

const int longShelfCap = 200;
const int longShelfBookmarksCap = 200;

/// سرعات الرف المسموحة — نفس مدى سرعات المشغّل القائم عمليًا.
const List<double> longShelfSpeeds = <double>[0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

double _clampSpeed(double speed) {
  if (speed <= 0) return 1.0;
  return clampAudioSpeed(speed);
}

/// مفتاح عنصر الرف: عنوان منظّف مطبّع + مدة بالثواني. بلا مسار
/// وبلا معرّف جهاز، فيصمد أمام النسخة الاحتياطية وتغيّر الجهاز.
String longShelfKeyOf(String title, int durationSeconds) =>
    '${normalizeArabic(cleanAudioTitle(title))}|$durationSeconds';

class LongShelfBookmark {
  final int positionSeconds;
  final String note;

  const LongShelfBookmark({required this.positionSeconds, this.note = ''});

  Map<String, dynamic> toJson() => <String, dynamic>{
    's': positionSeconds,
    if (note.isNotEmpty) 'n': note,
  };

  static LongShelfBookmark? fromJson(Object? raw, int durationSeconds) {
    if (raw is! Map) return null;
    final s = raw['s'];
    if (s is! int || s < 0) return null;
    if (durationSeconds > 0 && s > durationSeconds) return null;
    final note = raw['n'];
    final trimmed = note is String ? note.trim() : '';
    return LongShelfBookmark(
      positionSeconds: s,
      note: trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed,
    );
  }
}

class LongShelfItem {
  /// مفتاح اسم/مدة (انظر [longShelfKeyOf]) — هوية العنصر.
  final String key;
  final String title;
  final int durationSeconds;

  /// موضع الاستئناف بالثواني؛ 0 = لم يبدأ أو انتهى.
  final int positionSeconds;
  final double speed;
  final List<LongShelfBookmark> bookmarks;
  final int addedAtMs;
  final int lastPlayedMs;

  const LongShelfItem({
    required this.key,
    required this.title,
    required this.durationSeconds,
    this.positionSeconds = 0,
    this.speed = 1.0,
    this.bookmarks = const <LongShelfBookmark>[],
    this.addedAtMs = 0,
    this.lastPlayedMs = 0,
  });

  factory LongShelfItem.fromTrack(
    ThalabAudioTrack track, {
    required String displayTitle,
    int nowMs = 0,
  }) => LongShelfItem(
    key: longShelfKeyOf(displayTitle, track.durationSeconds),
    title: displayTitle.trim(),
    durationSeconds: track.durationSeconds,
    addedAtMs: nowMs,
  );

  bool get started => positionSeconds > 0;
  bool get finished =>
      durationSeconds > 0 && positionSeconds >= durationSeconds - 10;

  /// تقدّم 0..1 صادق من الموضع والمدة، أو 0 إن جُهلت المدة.
  double get progress => durationSeconds <= 0
      ? 0
      : (positionSeconds / durationSeconds).clamp(0.0, 1.0);

  int get remainingSeconds => durationSeconds <= 0
      ? 0
      : (durationSeconds - positionSeconds).clamp(0, durationSeconds).toInt();

  LongShelfItem copyWith({
    int? positionSeconds,
    double? speed,
    List<LongShelfBookmark>? bookmarks,
    int? lastPlayedMs,
  }) => LongShelfItem(
    key: key,
    title: title,
    durationSeconds: durationSeconds,
    positionSeconds: positionSeconds ?? this.positionSeconds,
    speed: speed ?? this.speed,
    bookmarks: bookmarks ?? this.bookmarks,
    addedAtMs: addedAtMs,
    lastPlayedMs: lastPlayedMs ?? this.lastPlayedMs,
  );

  /// علامة جديدة مرتبة بموضعها؛ نفس الثانية تُحدّث ملاحظتها بدل
  /// التكرار، والسقف يحمي من تضخم بلا قصّ صامت لعلامات قديمة.
  LongShelfItem withBookmark(int positionSeconds, String note) {
    final clamped = durationSeconds > 0
        ? positionSeconds.clamp(0, durationSeconds).toInt()
        : positionSeconds.clamp(0, 1 << 31).toInt();
    final existing = bookmarks.indexWhere((b) => b.positionSeconds == clamped);
    if (existing < 0 && bookmarks.length >= longShelfBookmarksCap) {
      return this;
    }
    final next = <LongShelfBookmark>[
      for (final b in bookmarks)
        if (b.positionSeconds != clamped) b,
      LongShelfBookmark(positionSeconds: clamped, note: note.trim()),
    ]..sort((a, b) => a.positionSeconds.compareTo(b.positionSeconds));
    return copyWith(bookmarks: next);
  }

  LongShelfItem withoutBookmark(int positionSeconds) => copyWith(
    bookmarks: bookmarks
        .where((b) => b.positionSeconds != positionSeconds)
        .toList(),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'k': key,
    't': title,
    'd': durationSeconds,
    'p': positionSeconds,
    'v': speed,
    if (bookmarks.isNotEmpty) 'b': bookmarks.map((b) => b.toJson()).toList(),
    'a': addedAtMs,
    'l': lastPlayedMs,
  };

  static LongShelfItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final title = raw['t'];
    final duration = raw['d'];
    if (title is! String || title.trim().isEmpty) return null;
    if (duration is! int || duration < 0) return null;
    // المفتاح يُعاد اشتقاقه من الاسم/المدة دائمًا: مفتاح مستورد
    // مشوّه أو مسار متسلل لا يصبح هوية عنصر أبدًا.
    final key = longShelfKeyOf(title, duration);
    int nonNeg(Object? v) => v is int && v > 0 ? v : 0;
    final position = nonNeg(raw['p']);
    final bookmarks = <LongShelfBookmark>[];
    final rawBookmarks = raw['b'];
    if (rawBookmarks is List) {
      final seen = <int>{};
      for (final entry in rawBookmarks) {
        final bookmark = LongShelfBookmark.fromJson(entry, duration);
        if (bookmark != null && seen.add(bookmark.positionSeconds)) {
          bookmarks.add(bookmark);
          if (bookmarks.length >= longShelfBookmarksCap) break;
        }
      }
      bookmarks.sort((a, b) => a.positionSeconds.compareTo(b.positionSeconds));
    }
    final speedRaw = raw['v'];
    return LongShelfItem(
      key: key,
      title: title.trim(),
      durationSeconds: duration,
      positionSeconds: duration > 0
          ? position.clamp(0, duration).toInt()
          : position,
      speed: _clampSpeed(speedRaw is num ? speedRaw.toDouble() : 1.0),
      bookmarks: bookmarks,
      addedAtMs: nonNeg(raw['a']),
      lastPlayedMs: nonNeg(raw['l']),
    );
  }
}

/// ترتيب الرف: ما بدأته ولم تنهِه أولًا بالأحدث استماعًا، ثم
/// الجديد بالأحدث إضافة، والمنتهي آخرًا — رفّ استكمال لا أرشيف.
List<LongShelfItem> sortedLongShelf(List<LongShelfItem> items) {
  int rank(LongShelfItem item) => item.finished ? 2 : (item.started ? 0 : 1);
  return [...items]..sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    final byPlayed = b.lastPlayedMs.compareTo(a.lastPlayedMs);
    if (byPlayed != 0) return byPlayed;
    return b.addedAtMs.compareTo(a.addedAtMs);
  });
}

/// حلّ عنصر الرف إلى مقطع مكتبة هذا الجهاز: مطابقة مفتاح
/// الاسم/المدة تمامًا، وإلا عنوان مطبّع واحد مع مدة متقاربة
/// (±2 ثانية لاختلاف قراءة الوسوم). تعدد المرشحين المتقاربين
/// بلا تطابق تام = لا حلّ، بدل تشغيل ملف خاطئ بثقة زائفة.
ThalabAudioTrack? resolveLongShelfTrack(
  LongShelfItem item,
  List<ThalabAudioTrack> tracks, {
  required String Function(ThalabAudioTrack) titleOf,
}) {
  for (final track in tracks) {
    if (longShelfKeyOf(titleOf(track), track.durationSeconds) == item.key) {
      return track;
    }
  }
  final wantedTitle = normalizeArabic(cleanAudioTitle(item.title));
  final near = tracks.where((track) {
    return normalizeArabic(cleanAudioTitle(titleOf(track))) == wantedTitle &&
        (track.durationSeconds - item.durationSeconds).abs() <= 2;
  }).toList();
  return near.length == 1 ? near.single : null;
}

/// مقاطع طويلة في المكتبة ليست على الرف بعد — اقتراح إضافة فقط،
/// لا إضافة تلقائية أبدًا.
List<ThalabAudioTrack> longShelfCandidates(
  List<ThalabAudioTrack> tracks,
  List<LongShelfItem> shelf, {
  required String Function(ThalabAudioTrack) titleOf,
}) {
  final keys = shelf.map((item) => item.key).toSet();
  return tracks
      .where(
        (track) =>
            track.durationSeconds >= longShelfSuggestSeconds &&
            !keys.contains(
              longShelfKeyOf(titleOf(track), track.durationSeconds),
            ),
      )
      .toList()
    ..sort((a, b) => b.durationSeconds.compareTo(a.durationSeconds));
}

List<LongShelfItem> decodeLongShelf(String? raw) {
  if (raw == null || raw.isEmpty) return const <LongShelfItem>[];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'music:shelf-decode', raw: raw);
    ErrorLog.instance.record(
      'music: long audio shelf JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:shelf-decode',
      errorType: '${e.runtimeType}',
    );
    return const <LongShelfItem>[];
  }
  if (decoded is! List) return const <LongShelfItem>[];
  final byKey = <String, LongShelfItem>{};
  for (final entry in decoded) {
    final item = LongShelfItem.fromJson(entry);
    if (item != null) byKey[item.key] = item;
    if (byKey.length >= longShelfCap) break;
  }
  return byKey.values.toList();
}

String encodeLongShelf(List<LongShelfItem> items) =>
    jsonEncode(items.map((item) => item.toJson()).toList());
