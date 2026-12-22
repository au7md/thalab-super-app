import 'dart:convert';
import 'dart:math' as math;

import '../../core/corrupt_json_quarantine.dart';
import '../../core/error_log.dart';

/// منطق المعادل الصوتي النقي (بلا واجهة ولا منصة).
///
/// المعادل نفسه حقيقي من المنصة: AndroidEqualizer المدمج في حزمة
/// just_audio الموجودة أصلًا (android.media.audiofx.Equalizer على جلسة
/// تشغيل المشغّل)، وعدد النطاقات وتردداتها ومدى الكسب تأتي من الجهاز
/// نفسه وقت التشغيل — لا نطاقات مخترعة ولا منزلقات وهمية. هذا الملف
/// يحسب فقط: إعدادات محفوظة، وضبطات جاهزة تُترجم لكسب حقيقي لكل نطاق
/// بحسب تردده المركزي الفعلي، وتنسيق العرض.
const String eqPrefsKey = 'audio_equalizer_v1';

/// سقف أمان لأي كسب محفوظ/مستورد قبل قصّه لمدى الجهاز الفعلي عند التطبيق.
const double eqGainSanityDb = 15.0;

class EqSettings {
  final bool enabled;

  /// كسب كل نطاق بالديسيبل بترتيب نطاقات الجهاز وقت الحفظ. إن اختلف
  /// عدد نطاقات جهاز آخر عن المحفوظ لا تُطبّق (انظر MusicController) —
  /// تطبيق كسب نطاق على تردد مختلف صامتًا أخطر من عدم التطبيق.
  final List<double> gainsDb;

  const EqSettings({this.enabled = false, this.gainsDb = const <double>[]});

  EqSettings copyWith({bool? enabled, List<double>? gainsDb}) => EqSettings(
    enabled: enabled ?? this.enabled,
    gainsDb: gainsDb ?? this.gainsDb,
  );

  String encode() =>
      jsonEncode(<String, dynamic>{'enabled': enabled, 'gainsDb': gainsDb});
}

/// فكّ متسامح: أي تشوّه يرجع إعدادات مطفأة فارغة بدل إسقاط القسم،
/// والكسب يُقصّ لسقف الأمان ويُستبعد غير المحدود.
EqSettings decodeEqSettings(String? raw) {
  if (raw == null || raw.isEmpty) return const EqSettings();
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(where: 'music:eq-settings-decode', raw: raw);
    ErrorLog.instance.record(
      'music: EQ settings JSON unreadable',
      StackTrace.current,
      kind: 'music',
      where: 'music:eq-settings-decode',
      errorType: '${e.runtimeType}',
    );
    return const EqSettings();
  }
  if (decoded is! Map) return const EqSettings();
  final gains = <double>[];
  final rawGains = decoded['gainsDb'];
  if (rawGains is List) {
    for (final g in rawGains) {
      final v = g is num ? g.toDouble() : null;
      if (v == null || !v.isFinite) {
        gains.add(0);
      } else {
        gains.add(v.clamp(-eqGainSanityDb, eqGainSanityDb).toDouble());
      }
    }
  }
  return EqSettings(enabled: decoded['enabled'] == true, gainsDb: gains);
}

/// ضبطات جاهزة: نقاط ارتكاز (تردد هرتز ← كسب ديسيبل) تُستوفى
/// لوغاريتميًا على ترددات نطاقات الجهاز الفعلية، فتعمل على ٥ نطاقات
/// أو غيرها بلا افتراض عدد ثابت.
enum EqPreset { flat, bass, treble, vocal, soft }

const Map<EqPreset, List<List<double>>> _presetAnchors =
    <EqPreset, List<List<double>>>{
      EqPreset.flat: <List<double>>[
        <double>[20, 0],
        <double>[20000, 0],
      ],
      EqPreset.bass: <List<double>>[
        <double>[31, 5],
        <double>[62, 4],
        <double>[125, 2.5],
        <double>[250, 1],
        <double>[500, 0],
        <double>[20000, 0],
      ],
      EqPreset.treble: <List<double>>[
        <double>[20, 0],
        <double>[1000, 0],
        <double>[4000, 2],
        <double>[8000, 3.5],
        <double>[16000, 4.5],
      ],
      EqPreset.vocal: <List<double>>[
        <double>[62, -2],
        <double>[250, -1],
        <double>[1000, 2],
        <double>[2000, 3],
        <double>[4000, 2],
        <double>[8000, 0],
        <double>[16000, -1],
      ],
      EqPreset.soft: <List<double>>[
        <double>[31, -2],
        <double>[250, 0],
        <double>[1000, 1],
        <double>[4000, 0],
        <double>[8000, -2],
        <double>[16000, -3],
      ],
    };

double _anchorGain(List<List<double>> anchors, double freqHz) {
  if (freqHz <= anchors.first[0]) return anchors.first[1];
  if (freqHz >= anchors.last[0]) return anchors.last[1];
  for (var i = 1; i < anchors.length; i++) {
    final hi = anchors[i];
    if (freqHz > hi[0]) continue;
    final lo = anchors[i - 1];
    // استيفاء على مقياس لوغاريتمي للتردد (هكذا تُدرك الأذن النطاقات).
    final t =
        (math.log(freqHz) - math.log(lo[0])) /
        (math.log(hi[0]) - math.log(lo[0]));
    return lo[1] + (hi[1] - lo[1]) * t;
  }
  return anchors.last[1];
}

/// كسب كل نطاق لضبطة جاهزة، مقصوصًا لمدى الجهاز الحقيقي [minDb]..[maxDb].
List<double> eqPresetGains(
  EqPreset preset,
  List<double> centerFreqsHz, {
  required double minDb,
  required double maxDb,
}) {
  final anchors = _presetAnchors[preset]!;
  final lo = math.min(minDb, maxDb);
  final hi = math.max(minDb, maxDb);
  return <double>[
    for (final f in centerFreqsHz)
      (f.isFinite && f > 0 ? _anchorGain(anchors, f) : 0.0)
          .clamp(lo, hi)
          .toDouble(),
  ];
}

/// هل تطابق الكسبات الحالية ضبطة جاهزة (بهامش نصف ديسيبل)؟ لتمييز
/// الشريحة النشطة بصدق بدل ادعاء ضبطة عدّلها المستخدم يدويًا بعدها.
bool eqMatchesPreset(
  EqPreset preset,
  List<double> gainsDb,
  List<double> centerFreqsHz, {
  required double minDb,
  required double maxDb,
}) {
  if (gainsDb.length != centerFreqsHz.length || gainsDb.isEmpty) return false;
  final target = eqPresetGains(
    preset,
    centerFreqsHz,
    minDb: minDb,
    maxDb: maxDb,
  );
  for (var i = 0; i < gainsDb.length; i++) {
    if ((gainsDb[i] - target[i]).abs() > 0.5) return false;
  }
  return true;
}

/// 60 → «60 Hz» ، 1000 → «1 kHz» ، 14000 → «14 kHz» ، 2500 → «2.5 kHz»
String formatEqFrequency(double hz) {
  if (!hz.isFinite || hz <= 0) return '—';
  if (hz < 1000) return '${hz.round()} Hz';
  final khz = hz / 1000;
  final s = khz == khz.roundToDouble()
      ? khz.round().toString()
      : khz.toStringAsFixed(1);
  return '$s kHz';
}

/// ‎+3.0 dB / ‎-1.5 dB / ‎0.0 dB
String formatEqGain(double db) {
  final v = db.isFinite ? db : 0.0;
  final sign = v > 0 ? '+' : '';
  return '$sign${v.toStringAsFixed(1)} dB';
}
