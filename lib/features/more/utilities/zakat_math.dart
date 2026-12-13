import 'dart:convert';
import 'dart:math' as math;

/// حساب زكاة المال — منطق نقي قابل للاختبار، بلا واجهة.
///
/// الأرقام الثابتة هنا هي المشهورة المستقرة فقط:
/// - نصاب الذهب ٨٥ جرامًا (٢٠ دينارًا/مثقالًا) ونصاب الفضة ٥٩٥ جرامًا
///   (٢٠٠ درهم = خمس أواق) — التقدير المعاصر الشائع لأوزان النصاب
///   الشرعية بالجرام. أصل نصاب الفضة حديث «ليس فيما دون خمس أواق
///   صدقة» (متفق عليه: البخاري ١٤٠٥، مسلم ٩٧٩).
/// - النسبة ربع العشر = ٢٫٥٪، كما في كتاب أبي بكر رضي الله عنه
///   (صحيح البخاري ١٤٥٤).
/// - مصارف الزكاة مذكورة في سورة التوبة، الآية ٦٠ (تُذكر في الواجهة
///   إحالةً فقط، بلا تفصيل).
///
/// المسائل المختلف فيها بين أهل العلم (زكاة الحلي، الرواتب، الأسهم،
/// خصم الديون، وتقدير نصاب النقود بالذهب أو بالفضة) لا تحسمها هذه
/// الحاسبة: خصم الديون وأساس النصاب خياران بيد المستخدم موسومان في
/// الواجهة بأنهما محل اختلاف، وباقي الأموال تُدخل يدويًا بمبالغ
/// محايدة. الحاسبة أداة حساب لا فتوى.
abstract final class ZakatMath {
  /// نصاب الذهب بالجرام (٢٠ مثقالًا).
  static const double nisabGoldGrams = 85;

  /// نصاب الفضة بالجرام (٢٠٠ درهم).
  static const double nisabSilverGrams = 595;

  /// ربع العشر.
  static const double rate = 0.025;

  /// مفتاح سجل الحسابات المحفوظة على الجهاز.
  ///
  /// السجل يحمل مبالغ مالية شخصية (صافي المال والزكاة)، فهو مستبعد
  /// عمدًا من النسخة الاحتياطية النصية (انظر backup_prefs.dart):
  /// يبقى على هذا الجهاز فقط، ولا يُستورد من نسخة قديمة فوقه.
  static const String historyKey = 'zakat_history_v1';

  /// أقصى عدد حسابات محفوظة في السجل.
  static const int historyCap = 20;
}

/// أساس تقدير النصاب للنقود وعروض التجارة: بالذهب أو بالفضة.
/// التقدير المعاصر محل اختلاف، فهو اختيار المستخدم لا حسم منا.
enum NisabBasis { gold, silver }

/// مدخلات الحاسبة كما أدخلها المستخدم (مبالغ بعملته المحلية).
class ZakatInputs {
  final double cash;
  final double goldGrams;
  final int goldKarat;
  final double goldPricePerGram24;
  final double silverGrams;
  final double silverPricePerGram;
  final double tradeGoods;

  /// أموال أخرى يضيفها المستخدم بنفسه (محايد: لا نحسم ما يدخل فيها).
  final double otherAssets;
  final double debts;

  /// خصم الديون محل اختلاف بين أهل العلم؛ الخيار للمستخدم.
  final bool deductDebts;
  final NisabBasis basis;

  const ZakatInputs({
    this.cash = 0,
    this.goldGrams = 0,
    this.goldKarat = 21,
    this.goldPricePerGram24 = 0,
    this.silverGrams = 0,
    this.silverPricePerGram = 0,
    this.tradeGoods = 0,
    this.otherAssets = 0,
    this.debts = 0,
    this.deductDebts = true,
    this.basis = NisabBasis.gold,
  });
}

/// نتيجة الحساب مع تفصيل كل بند، لعرضها بشفافية.
class ZakatResult {
  final double goldValue;
  final double silverValue;

  /// مجموع الأموال قبل خصم الديون.
  final double gross;

  /// ما خُصم فعلًا من الديون (صفر إذا أوقف المستخدم الخصم).
  final double debtDeducted;

  /// صافي المال الخاضع للحساب (لا ينزل عن صفر).
  final double net;

  /// قيمة النصاب بالعملة، أو null إذا غاب سعر أساس النصاب المختار
  /// فلا يمكن الحكم ببلوغه — عندها [zakat] أيضًا null لا صفر،
  /// حتى لا نوهِم بأن لا زكاة.
  final double? nisab;
  final NisabBasis basis;

  const ZakatResult({
    required this.goldValue,
    required this.silverValue,
    required this.gross,
    required this.debtDeducted,
    required this.net,
    required this.nisab,
    required this.basis,
  });

  /// هل بلغ الصافي النصاب؟ (المساواة بلوغ). null إذا النصاب مجهول.
  bool? get reachesNisab => nisab == null ? null : net >= nisab!;

  /// كم ينقص الصافي عن النصاب (صفر عند البلوغ)، أو null للمجهول.
  double? get shortfall => nisab == null ? null : math.max(0.0, nisab! - net);

  /// الزكاة المستحقة: ٢٫٥٪ من الصافي عند بلوغ النصاب، وصفر دونه،
  /// وnull إذا تعذّر معرفة النصاب لغياب السعر.
  double? get zakat {
    final reaches = reachesNisab;
    if (reaches == null) return null;
    return reaches ? net * ZakatMath.rate : 0.0;
  }
}

/// قيمة غير صالحة (سالبة/NaN/لا نهائية) تُعامل صفرًا لا تُفسد الحساب.
double _clean(double v) => (v.isFinite && v > 0) ? v : 0;

/// يحسب الزكاة وتفصيلها من [inputs].
ZakatResult computeZakat(ZakatInputs inputs) {
  final karat = inputs.goldKarat.clamp(0, 24);
  final goldValue = _clean(inputs.goldGrams) *
      (karat / 24.0) *
      _clean(inputs.goldPricePerGram24);
  final silverValue =
      _clean(inputs.silverGrams) * _clean(inputs.silverPricePerGram);
  final gross = _clean(inputs.cash) +
      goldValue +
      silverValue +
      _clean(inputs.tradeGoods) +
      _clean(inputs.otherAssets);
  final debtDeducted = inputs.deductDebts ? _clean(inputs.debts) : 0.0;
  final net = math.max(0.0, gross - debtDeducted);

  final double? nisab = switch (inputs.basis) {
    NisabBasis.gold => _clean(inputs.goldPricePerGram24) > 0
        ? ZakatMath.nisabGoldGrams * inputs.goldPricePerGram24
        : null,
    NisabBasis.silver => _clean(inputs.silverPricePerGram) > 0
        ? ZakatMath.nisabSilverGrams * inputs.silverPricePerGram
        : null,
  };

  return ZakatResult(
    goldValue: goldValue,
    silverValue: silverValue,
    gross: gross,
    debtDeducted: debtDeducted,
    net: net,
    nisab: nisab,
    basis: inputs.basis,
  );
}

/// حساب واحد محفوظ في السجل المحلي.
class ZakatHistoryEntry {
  final int atMs;
  final double net;
  final double nisab;
  final double zakat;
  final NisabBasis basis;
  final bool deductDebts;

  const ZakatHistoryEntry({
    required this.atMs,
    required this.net,
    required this.nisab,
    required this.zakat,
    required this.basis,
    required this.deductDebts,
  });

  Map<String, dynamic> toJson() => {
        'at': atMs,
        'net': net,
        'nisab': nisab,
        'zakat': zakat,
        'basis': basis.name,
        'deductDebts': deductDebts,
      };

  /// قراءة متسامحة: أي سجل تالف يُتخطى بدل إسقاط السجل كله.
  static ZakatHistoryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    double? num_(String k) {
      final v = raw[k];
      return v is num && v.isFinite ? v.toDouble() : null;
    }

    final at = raw['at'];
    final net = num_('net');
    final nisab = num_('nisab');
    final zakat = num_('zakat');
    if (at is! num || net == null || nisab == null || zakat == null) {
      return null;
    }
    return ZakatHistoryEntry(
      atMs: at.toInt(),
      net: net,
      nisab: nisab,
      zakat: zakat,
      basis: raw['basis'] == 'silver' ? NisabBasis.silver : NisabBasis.gold,
      deductDebts: raw['deductDebts'] == true,
    );
  }
}

/// يفكّ سجلًا محفوظًا (JSON)؛ التالف منه يُتجاهل بهدوء.
List<ZakatHistoryEntry> decodeZakatHistory(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .map(ZakatHistoryEntry.fromJson)
        .whereType<ZakatHistoryEntry>()
        .toList();
  } catch (_) {
    return const [];
  }
}

String encodeZakatHistory(List<ZakatHistoryEntry> entries) =>
    jsonEncode(entries.map((e) => e.toJson()).toList());

/// يضيف حسابًا في أول السجل ويقصّه عند [ZakatMath.historyCap].
List<ZakatHistoryEntry> prependZakatHistory(
  List<ZakatHistoryEntry> entries,
  ZakatHistoryEntry entry,
) {
  return [entry, ...entries].take(ZakatMath.historyCap).toList();
}
