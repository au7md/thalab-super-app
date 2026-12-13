/// نصوص «الجديد في النسخة» ومقارنة الإصدارات.
///
/// الإصدار نفسه بييجي من [AppInfo] (يُمرّره البناء عبر --dart-define)،
/// فالمقارنة بتتم على نفس الرقم اللي ظاهر في التطبيق والـAPK.
///
/// قاعدة الصدق: النصوص هنا تصف إصدارًا واحدًا بعينه هو اللي شغال فعليًا
/// على جهاز المستخدم. ممنوع إضافة ميزات لسه في الطابور أو لم تُنشر بعد
/// إلى نصوص إصدار قائم؛ الميزة تدخل النصوص فقط مع رفع رقم الإصدار الذي
/// سيحملها فعلًا. إصدار بلا نصوص (قائمة فاضية أو غائب من الخريطة) معناه
/// ببساطة: لا حوار «جديد» — صمت صادق بدل ادعاءات.
library;

import 'app_info.dart';

/// ملاحظات إصدار واحد بلغتي التطبيق. القائمة الفاضية = لا شيء يُقال.
class ReleaseNotes {
  const ReleaseNotes({required this.ar, this.en = const <String>[]});

  final List<String> ar;
  final List<String> en;

  /// نصوص لغة بعينها، مع رجوع للعربية لو الترجمة غائبة.
  List<String> forLanguage(String? languageCode) =>
      languageCode == 'en' && en.isNotEmpty ? en : ar;

  bool get isEmpty => ar.isEmpty && en.isEmpty;
}

/// ملخص اللي اتغير في كل إصدار. مفتاح كل خريطة هو رقم الإصدار.
///
/// 1.1.0 هو المنشور للمستخدمين؛ نصوص 1.1.1 تصف ما في هذا البناء نفسه
/// (تقسيم APK وR8 وسجل الأخطاء موجودة في الكود/إعدادات البناء) وتظهر
/// فقط لمن يرقّي فعليًا إلى 1.1.1، لا لمن ما زال على 1.1.0.
const Map<String, ReleaseNotes> kWhatIsNew = <String, ReleaseNotes>{
  '1.1.1': ReleaseNotes(
    ar: <String>[
      'نسخة مقسومة حسب نوع المعالج، فحجم التحميل أصغر لكل جهاز.',
      'تقليل حجم التطبيق بـR8 وتقليص الموارد.',
      'سجل أخطاء محلي تقدر تشوفه وتبعته بنفسك.',
      'تحسين عرض النصوص لما تكبّر خط الموبايل.',
    ],
    en: <String>[
      'Split builds per processor type, so each device downloads less.',
      'Smaller app size with R8 and resource shrinking.',
      'A local error log you can view and send yourself.',
      'Better text layout when you enlarge the system font.',
    ],
  ),
  '1.1.0': ReleaseNotes(
    ar: <String>[
      'أول إصدار رسمي: مواقيت الصلاة والأذان، المصحف، الأذكار، القبلة، التقويم الهجري.',
      'المعرض والصوتيات وأدوات يومية.',
      'الخزنة الموحّدة برقم سري واحد وبصمة.',
    ],
    en: <String>[
      'First official release: prayer times and adhan, Mushaf, adhkar, qibla, Hijri calendar.',
      'Gallery, audio, and everyday tools.',
      'Unified vault with one PIN and fingerprint.',
    ],
  ),
};

/// نصوص الإصدار المطلوب بلغة الواجهة، أو null لو مفيش نصوص مسجلة له
/// أو كانت فاضية — وساعتها مفيش حوار «جديد» أصلًا.
List<String>? releaseNotesFor(String version, {String? languageCode}) {
  final notes = kWhatIsNew[version.trim()]?.forLanguage(languageCode);
  if (notes == null || notes.isEmpty) return null;
  return notes;
}

/// قرار عرض «الجديد في النسخة» — منطق نقي قابل للاختبار بلا واجهة.
enum WhatsNewDecision {
  /// أول تشغيل على الإطلاق: نسجّل الإصدار ولا نعرض شيئًا.
  firstRun,

  /// المستخدم شاف نصوص هذا الإصدار قبل كده.
  alreadySeen,

  /// الإصدار الحالي أقدم مما شافه (رجوع للخلف): لا «جديد» يُدّعى.
  downgrade,

  /// ترقية حقيقية لكن بلا نصوص مسجلة لهذا الإصدار: صمت صادق.
  noNotes,

  /// ترقية حقيقية وفيه نصوص: اعرض مرة واحدة.
  show,
}

/// يحسم قرار العرض من آخر إصدار شافه المستخدم والإصدار الحالي ونصوصه.
WhatsNewDecision whatsNewDecision({
  required String? lastSeen,
  required String current,
  required List<String>? notes,
}) {
  if (lastSeen == null || lastSeen.trim().isEmpty) {
    return WhatsNewDecision.firstRun;
  }
  final cmp = compareVersions(lastSeen, current);
  if (cmp == 0) return WhatsNewDecision.alreadySeen;
  if (cmp > 0) return WhatsNewDecision.downgrade;
  if (notes == null || notes.isEmpty) return WhatsNewDecision.noNotes;
  return WhatsNewDecision.show;
}

/// هل ده أول تشغيل بعد ترقية؟ [lastSeen] آخر إصدار فتحه المستخدم.
/// الرجوع لإصدار أقدم ليس ترقية ولا يعرض «الجديد».
bool isNewVersion(String? lastSeen, [String current = AppInfo.version]) =>
    lastSeen != null &&
    lastSeen.trim().isNotEmpty &&
    compareVersions(lastSeen, current) < 0;

/// مقارنة نسختين على شكل "1.2.3". سالب لو [a] أقدم من [b].
///
/// تتسامح مع بادئة v ورقم بناء بعد + ("v1.2.3+9300" == "1.2.3")،
/// ونسخة ما قبل الإصدار أقدم من إصدارها ("1.2.3-beta" < "1.2.3")
/// كما في SemVer. أي جزء غير رقمي يُعامل كصفر بدل أن يكسر المقارنة.
int compareVersions(String a, String b) {
  (List<int>, String) parse(String v) {
    var s = v.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    s = s.split('+').first; // رقم البناء لا يغيّر ترتيب الإصدارات
    final dash = s.indexOf('-');
    final core = dash < 0 ? s : s.substring(0, dash);
    final pre = dash < 0 ? '' : s.substring(dash + 1);
    final parts = core
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    return (parts, pre);
  }

  final (pa, preA) = parse(a);
  final (pb, preB) = parse(b);
  final n = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < n; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x - y;
  }
  if (preA == preB) return 0;
  if (preA.isEmpty) return 1; // الإصدار الكامل أحدث من ما قبله
  if (preB.isEmpty) return -1;
  return preA.compareTo(preB);
}
