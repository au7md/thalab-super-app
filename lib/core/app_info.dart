/// مصدر واحد لاسم الإصدار الظاهر داخل التطبيق.
///
/// البناء على CI يمرّر الاسم نفسه المستخدم في versionName عبر
/// `--dart-define=APP_VERSION=...`، فاللي يظهر في التطبيق هو حرفيًا
/// نفس الرقم المكتوب في الـAPK. القيمة الافتراضية للتشغيل المحلي فقط،
/// وهي مطابقة لسطر version في pubspec.yaml.
class AppInfo {
  AppInfo._();

  static const String version =
      String.fromEnvironment('APP_VERSION', defaultValue: '1.1.1');

  /// رقم البناء (versionCode) — يمرّره CI أيضاً، فارغ في التشغيل المحلي.
  static const String build =
      String.fromEnvironment('APP_BUILD', defaultValue: '');

  /// "1.1.0" أو "1.1.0 (5100)"
  static String get display => build.isEmpty ? version : '$version ($build)';

  /// إيميل المطوّر الذي يُوجَّه إليه «بلّغ عن مشكلة» فيفتح بريد
  /// المستخدم موجهًا إليه ليراجع ويرسل بنفسه (بلا إرسال تلقائي).
  ///
  /// فارغ عمدًا: فُحص الريبو كله (lib وdocs وREADME وAndroidManifest)
  /// في 2026-12-17 فلا إيميل مطوّر موثّق في أي مكان، ولا يُخترع
  /// إيميل. أحمد يعبّئه هنا مرة واحدة فيعمل مسار البريد؛ وحتى
  /// تعبئته يرجع البلاغ لمشاركة النظام كما كان.
  static const String developerEmail = 'vahmedmohammed@gmail.com';
}
