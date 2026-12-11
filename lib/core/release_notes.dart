/// نصوص «الجديد في النسخة» ومقارنة الإصدارات.
///
/// الإصدار نفسه بييجي من [AppInfo] (يُمرّره البناء عبر --dart-define)،
/// فالمقارنة بتتم على نفس الرقم اللي ظاهر في التطبيق والـAPK.
library;

import 'app_info.dart';

/// ملخص اللي اتغير في كل إصدار. مفتاح كل خريطة هو رقم الإصدار.
const Map<String, List<String>> kWhatIsNew = <String, List<String>>{
  '1.1.1': <String>[
    'نسخة مقسومة حسب نوع المعالج: نص الحجم تقريبًا لكل جهاز.',
    'تقليل حجم التطبيق بـR8 وتقليص الموارد.',
    'معالجة كل ملاحظات المحلل: صفر تحذيرات.',
    'سجل أخطاء محلي تقدر تشوفه وتبعته بنفسك.',
    'تحسين عرض النصوص لما تكبّر خط الموبايل.',
  ],
  '1.1.0': <String>[
    'أول إصدار رسمي: مواقيت الصلاة والأذان، المصحف، الأذكار، القبلة، التقويم الهجري.',
    'المعرض والصوتيات وأدوات يومية.',
    'الخزنة الموحّدة برقم سري واحد وبصمة.',
  ],
};

/// نصوص الإصدار الحالي، أو null لو مفيش نصوص مسجلة له.
List<String>? releaseNotesFor(String version) => kWhatIsNew[version];

/// هل ده أول تشغيل بعد تحديث؟ [lastSeen] آخر إصدار فتحه المستخدم.
bool isNewVersion(String? lastSeen) =>
    lastSeen != null && lastSeen.isNotEmpty && lastSeen != AppInfo.version;

/// مقارنة نسختين على شكل "1.2.3". سالب لو [a] أقدم من [b].
int compareVersions(String a, String b) {
  List<int> parts(String v) => v
      .split('.')
      .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();
  final pa = parts(a);
  final pb = parts(b);
  final n = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < n; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x - y;
  }
  return 0;
}
