import 'dart:convert';

import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// كلمات يوفرها المستخدم بنفسه لكل مقطع: ملف ‎.lrc‎ متزامن أو نص عادي
/// يلصقه/يختاره من جهازه. لا جلب من الإنترنت ولا كلمات مولّدة أبدًا —
/// ما لا يرفقه المستخدم لا يظهر.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر): النص الذي أرفقه المستخدم
/// صراحةً لمقطع يدخل نسخته الاحتياطية التي يصدّرها بنفسه (مثل أسمائه
/// المخصصة وقوائمه)، لكن معرّفات الملفات الداخلية الشبيهة بالمسارات
/// تُجرَّد عند التصدير/الاستيراد في backup_prefs.dart فلا يتسرّب مسار
/// جهاز، وكلمات التسجيلات الداخلية لا تغادر الجهاز أصلًا.
const String lyricsPrefsKey = 'audio_lyrics_v1';

/// حدّ سخي لنص الكلمات الواحد (أغنية طويلة جدًا أقل من ذلك بكثير).
const int maxLyricsChars = 100000;

/// حدّ حجم ملف الكلمات المختار من الجهاز.
const int maxLyricsFileBytes = 512 * 1024;

class LyricLine {
  /// وقت ظهور السطر في المقطع، أو null لنص غير متزامن.
  final Duration? time;
  final String text;

  const LyricLine({required this.time, required this.text});

  bool get isTimed => time != null;
}

class ParsedLyrics {
  final List<LyricLine> lines;

  /// هل تحمل الأسطر توقيتات صالحة للعرض المتزامن؟
  final bool synced;

  /// بيانات وصفية من ترويسة LRC إن وُجدت ([ti:] و[ar:]) — تُعرض كما
  /// كتبها صاحب الملف، ولا تُخترع إن غابت.
  final String? title;
  final String? artist;

  const ParsedLyrics({
    required this.lines,
    required this.synced,
    this.title,
    this.artist,
  });

  bool get isEmpty => lines.every((l) => l.text.trim().isEmpty);
}

/// كلمات محفوظة لمقطع واحد كما أرفقها المستخدم (النص الخام، لا المفكوك،
/// حتى يبقى التحرير/التصدير أمينًا للأصل).
class TrackLyrics {
  final String text;

  /// اسم ملف المصدر إن جاءت من ملف (‎.lrc/.txt‎)، فارغ إن لُصقت نصًا.
  final String sourceName;
  final int updatedMs;

  const TrackLyrics({
    required this.text,
    this.sourceName = '',
    this.updatedMs = 0,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'text': text,
    if (sourceName.isNotEmpty) 'source': sourceName,
    'updatedMs': updatedMs,
  };
}

final RegExp _stampTag = RegExp(
  r'\[(\d{1,3}):(\d{1,2})(?::(\d{1,2}))?(?:[.:](\d{1,3}))?\]',
);
final RegExp _metaTag = RegExp(r'^\[([A-Za-z#]+):([^\]]*)\]\s*$');
final RegExp _wordTag = RegExp(r'<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>');

/// مفاتيح ترويسة LRC المعروفة؛ ما عداها (مثل [Chorus]) يبقى نصًا كما هو.
const Set<String> _metaKeys = <String>{
  'ti',
  'ar',
  'al',
  'au',
  'by',
  'length',
  'offset',
  're',
  've',
  'lr',
  'id',
};

Duration _stampDuration(RegExpMatch m) {
  final a = int.parse(m.group(1)!);
  final b = int.parse(m.group(2)!);
  final c = m.group(3);
  var ms = 0;
  final frac = m.group(4);
  if (frac != null) {
    // خانة واحدة أعشار، وخانتان أجزاء من مئة، وثلاث أجزاء من ألف.
    ms = int.parse(frac.padRight(3, '0'));
  }
  if (c != null) {
    // [hh:mm:ss.xx]
    return Duration(
      hours: a,
      minutes: b,
      seconds: int.parse(c),
      milliseconds: ms,
    );
  }
  // [mm:ss.xx] — الدقائق قد تتجاوز ٥٩ في المقاطع الطويلة.
  return Duration(minutes: a, seconds: b, milliseconds: ms);
}

/// يفكّ نص كلمات (LRC أو عادي) إلى أسطر.
///
/// - توقيتات متعددة في أول السطر ([00:10][01:20]نص) تتوسع لأسطر مكررة
///   (مقطع متكرر في الأغنية).
/// - [offset:+500] يقدّم ظهور الكلمات ٥٠٠ms (اصطلاح LRC: القيمة الموجبة
///   تُظهر السطر أبكر)، ولا ينزل الوقت تحت الصفر.
/// - وسوم الكلمات المحسّنة <00:10.50> تُزال ويبقى النص.
/// - ترتيب الأسطر كما كتبه صاحب الملف؛ لا إعادة ترتيب صامتة.
/// - متزامن فقط إن وُجد سطران موقّتان على الأقل (أو سطر موقّت وحيد بلا
///   نص آخر) — توقيت عارض وحيد وسط نص عادي لا يحوّله لعرض متزامن.
ParsedLyrics parseLyrics(String raw) {
  final text = raw
      .replaceFirst('\uFEFF', '')
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  String? title;
  String? artist;
  var offsetMs = 0;
  final lines = <LyricLine>[];
  var timedCount = 0;
  var untimedTextCount = 0;

  for (final rawLine in text.split('\n')) {
    var line = rawLine.trimRight();
    final meta = _metaTag.firstMatch(line.trim());
    if (meta != null && _metaKeys.contains(meta.group(1)!.toLowerCase())) {
      final key = meta.group(1)!.toLowerCase();
      final value = meta.group(2)!.trim();
      if (key == 'ti' && value.isNotEmpty) title = value;
      if (key == 'ar' && value.isNotEmpty) artist = value;
      if (key == 'offset') {
        offsetMs = int.tryParse(value.replaceAll('+', '')) ?? 0;
      }
      continue;
    }

    // توقيتات متتالية في أول السطر.
    final stamps = <Duration>[];
    var rest = line.trimLeft();
    while (true) {
      final m = _stampTag.matchAsPrefix(rest);
      if (m == null) break;
      stamps.add(_stampDuration(m as RegExpMatch));
      rest = rest.substring(m.end).trimLeft();
    }
    final body = rest.replaceAll(_wordTag, '').trim();

    if (stamps.isEmpty) {
      lines.add(LyricLine(time: null, text: line.trim()));
      if (body.isNotEmpty) untimedTextCount++;
    } else {
      for (final s in stamps) {
        // السطر الموقّت الفارغ علامة فاصل موسيقي مقصودة في الملف، يبقى.
        lines.add(LyricLine(time: s, text: body));
        timedCount++;
      }
    }
  }

  final synced = timedCount >= 2 || (timedCount == 1 && untimedTextCount == 0);

  var out = lines;
  if (offsetMs != 0) {
    out = <LyricLine>[
      for (final l in lines)
        LyricLine(
          time: l.time == null
              ? null
              : Duration(
                  milliseconds: (l.time!.inMilliseconds - offsetMs).clamp(
                    0,
                    1 << 62,
                  ),
                ),
          text: l.text,
        ),
    ];
  }

  if (synced) {
    // أسطر فارغة غير موقّتة لا معنى لها في العرض المتزامن.
    out = out.where((l) => l.isTimed || l.text.isNotEmpty).toList();
  } else {
    // نص عادي: قصّ الفراغات الطرفية وطيّ الفراغات المتتالية لواحدة
    // (فواصل المقاطع الشعرية تبقى).
    final collapsed = <LyricLine>[];
    for (final l in out) {
      final t = LyricLine(time: null, text: l.text);
      if (t.text.isEmpty &&
          (collapsed.isEmpty || collapsed.last.text.isEmpty)) {
        continue;
      }
      collapsed.add(t);
    }
    while (collapsed.isNotEmpty && collapsed.last.text.isEmpty) {
      collapsed.removeLast();
    }
    out = collapsed;
  }

  return ParsedLyrics(lines: out, synced: synced, title: title, artist: artist);
}

/// مؤشر السطر النشط عند [position]: آخر سطر موقّت بدأ وقته، أو ‎-1‎ قبل
/// أول سطر. يمسح الكل فلا يفترض ترتيبًا تصاعديًا في ملف المستخدم، وعند
/// تساوي وقتين يفوز الأخير في ترتيب الملف.
int activeLyricIndex(List<LyricLine> lines, Duration position) {
  var best = -1;
  Duration? bestTime;
  for (var i = 0; i < lines.length; i++) {
    final t = lines[i].time;
    if (t == null || t > position) continue;
    if (bestTime == null || t >= bestTime) {
      best = i;
      bestTime = t;
    }
  }
  return best;
}

/// تحقق قبل الحفظ: يرجع رمز خطأ ('empty' / 'tooLarge') أو null إن صالح.
String? validateLyricsText(String text) {
  if (text.trim().isEmpty) return 'empty';
  if (text.length > maxLyricsChars) return 'tooLarge';
  if (parseLyrics(text).isEmpty) return 'empty';
  return null;
}

bool isLyricsFileName(String name) {
  final n = name.trim().toLowerCase();
  return n.endsWith('.lrc') || n.endsWith('.txt');
}

/// ملفا كلمات محتملان بجوار المقطع نفسه (نفس الاسم بلاحقة .lrc/.txt).
/// مجرد مرشّحين للفحص: وجودهما وقابلية قراءتهما يقررهما نظام الملفات،
/// وغيابهما لا يعني شيئًا يُعرض للمستخدم.
List<String> siblingLyricsPaths(String trackPath) {
  final slash = trackPath.lastIndexOf('/');
  final dir = slash >= 0 ? trackPath.substring(0, slash + 1) : '';
  final name = slash >= 0 ? trackPath.substring(slash + 1) : trackPath;
  final dot = name.lastIndexOf('.');
  final base = dot > 0 ? name.substring(0, dot) : name;
  if (base.isEmpty) return const <String>[];
  return <String>['$dir$base.lrc', '$dir$base.txt'];
}

/// ترميز خريطة الكلمات للتخزين (JSON في SharedPreferences).
String encodeLyricsStore(Map<String, TrackLyrics> store) => jsonEncode(
  <String, dynamic>{for (final e in store.entries) e.key: e.value.toJson()},
);

/// فكّ متسامح: JSON مشوّه أو قيمة تالفة تُتخطى وحدها، ولا تُسقط الباقي.
/// يقبل أيضًا قيمة نصية خام (شكل أبسط/أقدم) كنص كلمات مباشر.
Map<String, TrackLyrics> decodeLyricsStore(String? raw) {
  if (raw == null || raw.isEmpty) return <String, TrackLyrics>{};
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'music:lyrics-store-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'music: stored lyrics JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:lyrics-store-decode',
      errorType: '${e.runtimeType}',
    );
    return <String, TrackLyrics>{};
  }
  if (decoded is! Map) return <String, TrackLyrics>{};
  final out = <String, TrackLyrics>{};
  for (final e in decoded.entries) {
    final id = '${e.key}';
    if (id.isEmpty) continue;
    final v = e.value;
    if (v is String) {
      if (v.trim().isNotEmpty) out[id] = TrackLyrics(text: v);
    } else if (v is Map) {
      final text = v['text']?.toString() ?? '';
      if (text.trim().isEmpty) continue;
      out[id] = TrackLyrics(
        text: text,
        sourceName: v['source']?.toString() ?? '',
        updatedMs: (v['updatedMs'] is num
            ? (v['updatedMs'] as num).toInt()
            : 0),
      );
    }
  }
  return out;
}
