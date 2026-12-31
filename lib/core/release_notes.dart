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

import '../l10n/app_localizations.dart';
import 'app_info.dart';

/// ملخص اللي اتغير في كل إصدار، من ARB بلغة الواجهة. مفتاح كل
/// خريطة هو رقم الإصدار، والقائمة الفاضية = لا شيء يُقال.
///
/// 1.1.0 هو المنشور للمستخدمين؛ نصوص 1.1.1 تصف ما في هذا البناء نفسه
/// (تقسيم APK وR8 وسجل الأخطاء موجودة في الكود/إعدادات البناء) وتظهر
/// فقط لمن يرقّي فعليًا إلى 1.1.1، لا لمن ما زال على 1.1.0.
Map<String, List<String>> kWhatIsNew(AppLocalizations l10n) =>
    <String, List<String>>{
      '27.1.0': <String>[
        l10n.releaseNote2710Recitations,
        l10n.releaseNote2710Radio,
      ],
      // 27.1.2 منشور في 30 ديسمبر 2026؛ نصوصه تصف ما تغيّر فعلًا
      // وتظهر فقط لمن يرقّي إلى 27.1.2 نفسه.
      '27.1.2': <String>[
        l10n.releaseNote2712Mushaf,
        l10n.releaseNote2712Defaults,
        l10n.releaseNote2712KhatmaFont,
        l10n.releaseNote2712AdhanClose,
        l10n.releaseNote2712Alarm,
        l10n.releaseNote2712Cleanup,
      ],
      // الإصدار الرسمي 27.1.2 يحمل كل ما جهز قبل نشره
      // التجريبي أيضًا، فتظهر نصوصه مجمعة تحت رقم واحد.
      '1.2.0': <String>[
        l10n.releaseNote121Mushaf,
        l10n.releaseNote121Marks,
        l10n.releaseNote121Cards,
        l10n.releaseNote121Tafsir,
        l10n.releaseNote121Sources,
        l10n.releaseNote120Sky,
        l10n.releaseNote120Fajr,
        l10n.releaseNote120Widgets,
        l10n.releaseNote120Hardening,
      ],
      '1.1.1': <String>[
        l10n.releaseNote111Split,
        l10n.releaseNote111Size,
        l10n.releaseNote111ErrorLog,
        l10n.releaseNote111Font,
      ],
      '1.1.0': <String>[
        l10n.releaseNote110First,
        l10n.releaseNote110Gallery,
        l10n.releaseNote110Vault,
      ],
    };

/// نصوص الإصدار المطلوب بلغة الواجهة، أو null لو مفيش نصوص مسجلة له
/// أو كانت فاضية — وساعتها مفيش حوار «جديد» أصلًا.
List<String>? releaseNotesFor(String version, AppLocalizations l10n) {
  final notes = kWhatIsNew(l10n)[version.trim()];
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
