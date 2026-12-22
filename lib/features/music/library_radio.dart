import 'dart:convert';
import 'dart:math' as math;

import 'listening_stats.dart';
import 'music_models.dart';
import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// «محطة مكتبتي» (Mu4): طابور تشغيل مولّد بقواعد معلنة من مكتبة
/// المستخدم نفسه — منطق نقي بلا مشغّل ولا واجهة حتى يُختبر وحده.
///
/// صدق القواعد: لا توصيات سحابية ولا «ذكاء»؛ كل وضع له شرط أهلية
/// وترتيب صريحان تراهما الواجهة للمستخدم حرفيًا:
/// - [LibraryRadioMode.rediscover]: حُسبت له استماعة من قبل (انظر
///   عتبة listening_stats.dart)، وآخر استماعة محسوبة منذ أكثر من
///   [libraryRadioRediscoverDays] يومًا — أو قبل بدء تسجيل وقت آخر
///   استماعة فلا وقت لها — وليس في «آخر ما استمعت إليه». الأقدم
///   استماعًا أولًا، وبلا وقت مسجّل في الآخر.
/// - [LibraryRadioMode.favorites]: مفضلة المستخدم فقط، الأكثر
///   استماعًا أولًا.
/// - [LibraryRadioMode.recentlyAdded]: كل المكتبة، الأحدث إضافة أولًا.
/// - [LibraryRadioMode.unplayed]: لا استماعة محسوبة ولا ثانية استماع
///   متراكمة إطلاقًا، الأقدم إضافة أولًا (المنسيّ منذ زمن).
/// - [LibraryRadioMode.mostPlayed]: له استماعة محسوبة، الأكثر عدًّا
///   ثم الأطول وقت استماع أولًا.
/// - [LibraryRadioMode.artist]: فنان واحد يختاره المستخدم (معامل
///   القاعدة)، مطابقة مطبّعة للاسم، الأكثر استماعًا أولًا. بلا
///   فنان مختار الطابور فارغ بصراحة. (وضع «عقد كامل» من التصميم
///   غير ممكن بصدق: بيانات المقاطع بلا سنة إصدار، وتاريخ الإضافة
///   ليس سنة الإصدار فلا يُقدَّم على أنه كذلك.)
///
/// الخلط: يعيد ترتيب نفس المقاطع المختارة بالقاعدة فقط — لا يضيف
/// مقطعًا من خارجها ولا يحذف منها. الاختيار (أول [limit]) يسبق
/// الخلط دائمًا حتى يبقى معنى «الأول» في كل وضع صادقًا.
enum LibraryRadioMode {
  rediscover,
  favorites,
  recentlyAdded,
  unplayed,
  mostPlayed,
  artist,
}

/// اسم التخزين الثابت لكل وضع (لا يعتمد على ترتيب enum).
extension LibraryRadioModeStorage on LibraryRadioMode {
  String get storageName => switch (this) {
    LibraryRadioMode.rediscover => 'rediscover',
    LibraryRadioMode.favorites => 'favorites',
    LibraryRadioMode.recentlyAdded => 'recently_added',
    LibraryRadioMode.unplayed => 'unplayed',
    LibraryRadioMode.mostPlayed => 'most_played',
    LibraryRadioMode.artist => 'artist',
  };

  static LibraryRadioMode? fromStorageName(Object? raw) => switch (raw) {
    'rediscover' => LibraryRadioMode.rediscover,
    'favorites' => LibraryRadioMode.favorites,
    'recently_added' => LibraryRadioMode.recentlyAdded,
    'unplayed' => LibraryRadioMode.unplayed,
    'most_played' => LibraryRadioMode.mostPlayed,
    'artist' => LibraryRadioMode.artist,
    _ => null,
  };
}

/// أقصى طول لطابور المحطة المولّد.
const int libraryRadioQueueLimit = 30;

/// «لم أسمعه منذ زمن»: آخر استماعة محسوبة أقدم من هذا العدد من الأيام.
const int libraryRadioRediscoverDays = 30;

/// مفتاح حفظ المحطات: قائمة JSON من قواعد
/// `{name, mode, shuffle, param?}` — القاعدة فقط (واسم الفنان
/// المختار عند وضع الفنان)، بلا معرّفات مقاطع ولا
/// مسارات، فتدخل النسخة الاحتياطية بأمان وتُعاد توليدها على أي
/// جهاز من مكتبته هو (قرار موثّق في backup_prefs.dart).
const String libraryRadioStationsPrefsKey = 'audio_library_radio_stations_v1';

/// أقصى عدد محطات محفوظة (يمنع نموًا بلا حد من نسخة مشوّهة).
const int libraryRadioStationsCap = 20;

/// محطة محفوظة: قاعدة قابلة لإعادة التوليد، لا قائمة مقاطع مجمّدة.
/// الطابور يتغيّر كلما تغيّرت المكتبة أو الإحصاء — وهذا مقصود ومعلن.
class LibraryRadioStation {
  final String name;
  final LibraryRadioMode mode;
  final bool shuffle;

  /// معامل القاعدة: اسم الفنان في وضع [LibraryRadioMode.artist]،
  /// فارغ في باقي الأوضاع.
  final String param;

  const LibraryRadioStation({
    required this.name,
    required this.mode,
    this.shuffle = false,
    this.param = '',
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'mode': mode.storageName,
    'shuffle': shuffle,
    if (param.isNotEmpty) 'param': param,
  };

  @override
  bool operator ==(Object other) =>
      other is LibraryRadioStation &&
      other.name == name &&
      other.mode == mode &&
      other.shuffle == shuffle &&
      other.param == param;

  @override
  int get hashCode => Object.hash(name, mode, shuffle, param);
}

/// فكّ المحطات المحفوظة بتسامح كامل: مدخل مشوّه (اسم فارغ، وضع
/// مجهول، نوع خاطئ) يُتخطّى ولا يُسقط قسم الموسيقى. الأسماء
/// مكرّرة بعد القص تُبقي الأول، والسقف [libraryRadioStationsCap].
List<LibraryRadioStation> decodeLibraryRadioStations(String? raw) {
  if (raw == null || raw.isEmpty) return <LibraryRadioStation>[];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'music:radio-stations-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'music: radio stations JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:radio-stations-decode',
      errorType: '${e.runtimeType}',
    );
    return <LibraryRadioStation>[];
  }
  if (decoded is! List) return <LibraryRadioStation>[];
  final out = <LibraryRadioStation>[];
  final seen = <String>{};
  for (final entry in decoded) {
    if (entry is! Map) continue;
    final name = '${entry['name'] ?? ''}'.trim();
    final mode = LibraryRadioModeStorage.fromStorageName(entry['mode']);
    if (name.isEmpty || mode == null || !seen.add(name)) continue;
    out.add(
      LibraryRadioStation(
        name: name,
        mode: mode,
        shuffle: entry['shuffle'] == true,
        param: mode == LibraryRadioMode.artist
            ? '${entry['param'] ?? ''}'.trim()
            : '',
      ),
    );
    if (out.length >= libraryRadioStationsCap) break;
  }
  return out;
}

String encodeLibraryRadioStations(List<LibraryRadioStation> stations) =>
    jsonEncode(<Map<String, dynamic>>[for (final s in stations) s.toJson()]);

/// نتيجة التوليد: الطابور المعروض وعدد كل المطابقين للقاعدة
/// (حتى تقول الواجهة «٣٠ من ١٢٤» بصدق بدل إخفاء الباقي).
class LibraryRadioQueue {
  final List<ThalabAudioTrack> tracks;
  final int eligibleCount;

  const LibraryRadioQueue({required this.tracks, required this.eligibleCount});
}

/// توليد طابور المحطة. ترتيب حتمي ثابت عند التعادل (العنوان
/// المطبّع ثم المعرّف) فلا يرقص بين فتحتين؛ العشوائية الوحيدة هي
/// [shuffle] الصريح، و[math.Random] قابل للحقن للاختبار.
LibraryRadioQueue generateLibraryRadioQueue({
  required List<ThalabAudioTrack> tracks,
  required LibraryRadioMode mode,
  required Set<String> favorites,
  required Map<String, int> playCounts,
  required Map<String, TrackListeningStat> stats,
  required List<String> recentIds,
  required String Function(ThalabAudioTrack) titleOf,
  required int nowMs,
  int limit = libraryRadioQueueLimit,
  bool shuffle = false,
  String artist = '',
  math.Random? random,
}) {
  // مكتبة بلا تكرار معرّفات: أول ظهور يفوز.
  final seen = <String>{};
  final library = <ThalabAudioTrack>[
    for (final t in tracks)
      if (seen.add(t.id)) t,
  ];

  int playsOf(ThalabAudioTrack t) => playCounts[t.id] ?? 0;
  double listenedOf(ThalabAudioTrack t) => stats[t.id]?.listenedSeconds ?? 0;
  int lastOf(ThalabAudioTrack t) => stats[t.id]?.lastPlayedMs ?? 0;
  // العنوان المطبّع يُحسب مرة لكل مقطع ويُخزَّن، لا في كل مقارنة.
  final normTitles = <String, String>{};
  String normTitle(ThalabAudioTrack t) =>
      normTitles.putIfAbsent(t.id, () => normalizeArabic(titleOf(t)));
  int byTitle(ThalabAudioTrack a, ThalabAudioTrack b) {
    final r = normTitle(a).compareTo(normTitle(b));
    return r != 0 ? r : a.id.compareTo(b.id);
  }

  final recent = recentIds.toSet();
  final rediscoverCutoff =
      nowMs - libraryRadioRediscoverDays * Duration.millisecondsPerDay;

  final eligible = switch (mode) {
    LibraryRadioMode.rediscover =>
      library.where((t) {
        if (playsOf(t) <= 0 || recent.contains(t.id)) return false;
        final last = lastOf(t);
        return last == 0 || last <= rediscoverCutoff;
      }).toList()..sort((a, b) {
        final la = lastOf(a);
        final lb = lastOf(b);
        // المؤرّخ أولًا من الأقدم، وبلا وقت مسجّل في الآخر.
        if ((la == 0) != (lb == 0)) return la == 0 ? 1 : -1;
        if (la != 0 && la != lb) return la.compareTo(lb);
        final byPlays = playsOf(a).compareTo(playsOf(b));
        return byPlays != 0 ? byPlays : byTitle(a, b);
      }),
    LibraryRadioMode.favorites =>
      library.where((t) => favorites.contains(t.id)).toList()..sort((a, b) {
        final byPlays = playsOf(b).compareTo(playsOf(a));
        if (byPlays != 0) return byPlays;
        final byListened = listenedOf(b).compareTo(listenedOf(a));
        return byListened != 0 ? byListened : byTitle(a, b);
      }),
    LibraryRadioMode.recentlyAdded =>
      List<ThalabAudioTrack>.from(library)..sort((a, b) {
        final byDate = b.dateAdded.compareTo(a.dateAdded);
        return byDate != 0 ? byDate : byTitle(a, b);
      }),
    LibraryRadioMode.unplayed =>
      library.where((t) => playsOf(t) <= 0 && listenedOf(t) <= 0).toList()
        ..sort((a, b) {
          final byDate = a.dateAdded.compareTo(b.dateAdded);
          return byDate != 0 ? byDate : byTitle(a, b);
        }),
    LibraryRadioMode.mostPlayed =>
      library.where((t) => playsOf(t) > 0).toList()..sort((a, b) {
        final byPlays = playsOf(b).compareTo(playsOf(a));
        if (byPlays != 0) return byPlays;
        final byListened = listenedOf(b).compareTo(listenedOf(a));
        return byListened != 0 ? byListened : byTitle(a, b);
      }),
    LibraryRadioMode.artist => () {
      final wanted = normalizeArabic(artist.trim());
      if (wanted.isEmpty) return <ThalabAudioTrack>[];
      return library
          .where((t) => normalizeArabic(t.artist.trim()) == wanted)
          .toList()
        ..sort((a, b) {
          final byPlays = playsOf(b).compareTo(playsOf(a));
          if (byPlays != 0) return byPlays;
          final byListened = listenedOf(b).compareTo(listenedOf(a));
          return byListened != 0 ? byListened : byTitle(a, b);
        });
    }(),
  };

  final cap = limit < 0 ? 0 : limit;
  final queue = eligible.take(cap).toList();
  if (shuffle && queue.length > 1) {
    queue.shuffle(random ?? math.Random());
  }
  return LibraryRadioQueue(tracks: queue, eligibleCount: eligible.length);
}

/// فنانون المكتبة للاختيار في وضع الفنان: اسم عرض واحد لكل اسم
/// مطبّع (أول صورة تظهر)، مرتبين بالاسم المطبّع، مع عدد المقاطع.
List<({String name, int count})> libraryRadioArtists(
  List<ThalabAudioTrack> tracks,
) {
  final byNorm = <String, ({String name, int count})>{};
  for (final t in tracks) {
    final name = t.artist.trim();
    if (name.isEmpty) continue;
    final key = normalizeArabic(name);
    final prev = byNorm[key];
    byNorm[key] = (name: prev?.name ?? name, count: (prev?.count ?? 0) + 1);
  }
  final out = byNorm.values.toList()
    ..sort(
      (a, b) => normalizeArabic(a.name).compareTo(normalizeArabic(b.name)),
    );
  return out;
}
