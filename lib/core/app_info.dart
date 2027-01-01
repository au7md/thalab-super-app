/// مصدر واحد لاسم الإصدار الظاهر داخل التطبيق.
///
/// البناء على CI يمرّر الاسم نفسه المستخدم في versionName عبر
/// `--dart-define=APP_VERSION=...`، فاللي يظهر في التطبيق هو حرفيًا
/// نفس الرقم المكتوب في الـAPK. القيمة الافتراضية للتشغيل المحلي فقط،
/// وهي مطابقة لسطر version في pubspec.yaml.
class AppInfo {
  AppInfo._();

  static const String version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '27.1.0',
  );

  /// رقم البناء (versionCode) — يمرّره CI أيضاً، فارغ في التشغيل المحلي.
  static const String build = String.fromEnvironment(
    'APP_BUILD',
    defaultValue: '',
  );

  /// "27.1.0" أو "27.1.0 (29800)"
  static String get display => build.isEmpty ? version : '$version ($build)';

  /// إيميل المطوّر الذي يُوجَّه إليه «بلّغ عن مشكلة» فيفتح بريد
  /// المستخدم موجهًا إليه ليراجع ويرسل بنفسه (بلا إرسال تلقائي).
  ///
  /// عبّأه أحمد بنفسه في 2026-12-17 فيعمل مسار البريد؛ ولو فُرّغ
  /// يومًا يرجع البلاغ لمشاركة النظام كما كان.
  static const String developerEmail = 'vahmedmohammed@gmail.com';
}
