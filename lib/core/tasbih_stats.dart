import 'dart:convert';

import './corrupt_json_quarantine.dart';
import './error_log.dart';

/// منطق السبحة النقي: أهداف وإحصاءات وأذكار مخصصة — بلا واجهة،
/// حتى يُختبر وحده وتستعمله الشاشة كما هو.
///
/// المحتوى الديني: لا نصوص جديدة هنا؛ الأذكار الافتراضية الموجودة
/// أصلًا في الشاشة، والمخصصة يدخلها المستخدم بنفسه.

/// ذكر واحد في السبحة (افتراضي موجود أو مخصص من المستخدم).
class TasbihPhrase {
  final String text;
  final int target;

  const TasbihPhrase({required this.text, required this.target});

  /// أكبر هدف مقبول؛ يمنع قيمًا عبثية من نسخة احتياطية معدّلة يدويًا.
  static const int maxTarget = 100000;

  static int sanitizeTarget(int? value, {int fallback = 33}) {
    if (value == null || value <= 0) return fallback;
    return value > maxTarget ? maxTarget : value;
  }

  /// ترميز الذكر المخصص للحفظ: JSON حتى لا يكسر نصٌّ يحوي «::»
  /// الصيغة القديمة.
  String encodeCustom() =>
      jsonEncode({'text': text, 'target': sanitizeTarget(target)});

  /// فك ذكر مخصص محفوظ: JSON الجديد، أو الصيغة القديمة
  /// «النص::الهدف» لبيانات ما قبل هذه الوحدة. يعيد null للفاسد.
  static TasbihPhrase? decodeCustom(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('{')) {
      try {
        final map = jsonDecode(trimmed);
        if (map is Map) {
          final text = '${map['text'] ?? ''}'.trim();
          if (text.isEmpty) return null;
          return TasbihPhrase(
            text: text,
            target: sanitizeTarget(
              map['target'] is num ? (map['target'] as num).toInt() : null,
            ),
          );
        }
      } catch (e) {
        CorruptJsonQuarantine.preserve(
          where: 'tasbih:stats-decode',
          raw: trimmed,
        );
        ErrorLog.instance.record(
          'tasbih: stored stats JSON unreadable',
          StackTrace.current,
          kind: 'tasbih',
          where: 'tasbih:stats-decode',
          errorType: '${e.runtimeType}',
        );
        return null;
      }
      return null;
    }
    final sep = trimmed.lastIndexOf('::');
    if (sep <= 0) return null;
    final text = trimmed.substring(0, sep).trim();
    if (text.isEmpty) return null;
    return TasbihPhrase(
      text: text,
      target: sanitizeTarget(int.tryParse(trimmed.substring(sep + 2).trim())),
    );
  }

  static List<TasbihPhrase> decodeCustomList(List<String> raw) => [
    for (final item in raw)
      if (decodeCustom(item) case final phrase?) phrase,
  ];

  @override
  bool operator ==(Object other) =>
      other is TasbihPhrase && other.text == text && other.target == target;

  @override
  int get hashCode => Object.hash(text, target);
}

/// نتيجة ضغطة تسبيح واحدة على عدّاد وهدف.
class TasbihStep {
  /// العدّاد بعد الضغطة (يصفر عند إتمام الحلقة).
  final int count;

  /// هل أتمّت هذه الضغطة حلقة كاملة؟
  final bool roundCompleted;

  const TasbihStep({required this.count, required this.roundCompleted});
}

/// حسابات الهدف والتقدّم والإحصاء اليومي.
abstract final class TasbihStats {
  /// مفتاح حفظ عدد يوم بعينه (نفس صيغة الشاشة منذ إنشائها،
  /// حتى يبقى سجل الأيام القديم مقروءًا).
  static String dayKey(DateTime d) =>
      'tasbih_daily_${d.year}_${d.month}_${d.day}';

  /// أساس عدد «اليوم» قبل زيادة ضغطة: إن كان المحمّل من يوم سابق
  /// (عبور منتصف الليل والشاشة مفتوحة) فالأساس محفوظ اليوم الجديد
  /// وحده — لا مجموع الأمس، حتى لا تضيع الضغطة ولا تُنسب للأمس.
  static int todayBase({
    required String loadedDayKey,
    required int loadedToday,
    required DateTime now,
    required int? Function(String key) read,
  }) {
    final key = dayKey(now);
    return loadedDayKey == key
        ? _nonNegative(loadedToday)
        : _nonNegative(read(key));
  }

  /// نسبة إتمام الهدف الحالي بين 0 و1.
  static double progress(int count, int target) {
    if (target <= 0) return 0;
    return (count / target).clamp(0.0, 1.0).toDouble();
  }

  /// النسبة المئوية الصحيحة لإتمام الهدف.
  static int progressPercent(int count, int target) =>
      (progress(count, target) * 100).round();

  /// المتبقي لإتمام الحلقة الحالية.
  static int remaining(int count, int target) {
    if (target <= 0) return 0;
    final left = target - count;
    return left < 0 ? 0 : left;
  }

  /// ضغطة واحدة: تقدّم، أو إتمام حلقة وتصفير العدّاد.
  static TasbihStep step(int count, int target) {
    final safeTarget = TasbihPhrase.sanitizeTarget(target);
    if (count + 1 >= safeTarget) {
      return const TasbihStep(count: 0, roundCompleted: true);
    }
    return TasbihStep(count: count + 1, roundCompleted: false);
  }

  /// أعداد آخر [days] أيام (الأقدم أولًا، واليوم أخيرًا) من قارئ
  /// مفاتيح؛ القيم السالبة أو الغائبة تُحسب صفرًا.
  static List<int> lastDays(
    int? Function(String key) read, {
    required DateTime now,
    int days = 7,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (var i = days - 1; i >= 0; i--)
        _nonNegative(read(dayKey(today.subtract(Duration(days: i))))),
    ];
  }

  static int sum(Iterable<int> values) =>
      values.fold(0, (a, b) => a + _nonNegative(b));

  static int bestDay(Iterable<int> values) =>
      values.fold(0, (a, b) => b > a ? b : a);

  static int _nonNegative(int? v) => (v == null || v < 0) ? 0 : v;
}
