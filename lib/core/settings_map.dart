import 'arabic_text.dart';

/// خريطة إعدادات شاشة الإعدادات: سجل ما تعرضه الشاشة فعلًا، أينما
/// كان يعيش (هذه الشاشة، مركز الإشعارات، النسخ الاحتياطي،
/// التراخيص...). الملف الشخصي ومواقيت الصلاة وفرق الهلال ليست هنا
/// نهائيًا بأمر أحمد — لكلٍّ مكانه الأصلي وحده (بطاقة المزيد،
/// شاشة المواقيت، التقويم) ولا مدخل مكرر لها في الإعدادات.
///
/// الخريطة لا تملك أي حالة ولا تكتب أي تفضيل: هي فهرس تنقّل فقط (بلا بحث في الواجهة بأمر أحمد)،
/// فلا تتكرر الحالة ولا تتناقض نسختان من نفس المفتاح. كل إدخال إما
/// يمرّر لموضعه داخل شاشة الإعدادات ([SettingsAnchor]) أو يفتح الشاشة
/// الأصلية التي تملك الإعداد ([SettingsDestination]).
///
/// العناوين المعروضة تأتي من ARB في طبقة الواجهة (حسب [SettingsEntry.id])؛
/// هنا فقط معرّفات ثابتة وكلمات بحث بالعربية والإنجليزية معًا، حتى يجد
/// المستخدم الإعداد بأي لغة كتبها، وبالتطبيع العربي الموحد نفسه الذي
/// يستخدمه بحث الإعدادات (بلا تشكيل، همزات/تاء مربوطة متسامحة).

/// أقسام خريطة الإعدادات بترتيب عرضها.
enum SettingsSection {
  appearanceLanguage,
  prayerAdhan,
  notifications,
  privacyData,
  about,
}

/// أين يعيش الإعداد فعليًا.
enum SettingsDestination {
  /// داخل شاشة الإعدادات نفسها — التمرير إلى مجموعته.
  inPlace,

  /// مركز الإشعارات (المؤذن/الصوت/أوقات التذكير).
  notificationsHub,

  /// شاشة النسخ الاحتياطي والاستعادة.
  backup,

  /// صفحة التراخيص والإسناد.
  licenses,

  /// شاشة سجل الأخطاء.
  errorLog,

  /// ورقة «بلّغ عن مشكلة».
  reportProblem,

  /// ورقة «عن المطوّر» (وفيها رقم الإصدار).
  developer,

  /// شاشة «المصادر والحقوق»: أصوات الأذان ونص التفسير ومصادرهما.
  sourcesRights,

  /// قاعدة تخصيص ويدجت الشاشة الرئيسية داخل إعدادات «المزيد».
  widgetCustomization,

  /// خزنة الثعلب نفسه (قفلُه وإعداداته يعيشان داخله).
  vault,

  /// ورقة مشاركة التطبيق.
  shareApp,
}

/// مجموعات داخل شاشة الإعدادات يمكن التمرير إليها من نتيجة بحث.
enum SettingsAnchor {
  appearanceLanguage,
  prayerAdhan,
  notifications,
  privacyData,
  about,
}

/// إدخال واحد في خريطة الإعدادات.
class SettingsEntry {
  /// معرّف ثابت لا يتغير بتغير اللغة أو التسمية.
  final String id;
  final SettingsSection section;
  final SettingsDestination destination;

  /// موضع التمرير داخل الشاشة — مطلوب فقط عند [SettingsDestination.inPlace].
  final SettingsAnchor? anchor;

  /// كلمات بحث إضافية بالعربية والإنجليزية (مرادفات لا تظهر في العنوان).
  final List<String> keywords;

  const SettingsEntry({
    required this.id,
    required this.section,
    required this.destination,
    this.anchor,
    this.keywords = const [],
  }) : assert(
         destination != SettingsDestination.inPlace || anchor != null,
         'inPlace entry requires a scroll anchor',
       );
}

/// السجل الكامل بترتيب العرض داخل كل قسم.
const List<SettingsEntry> kSettingsMap = [
  // المظهر واللغة — داخل هذه الشاشة.
  SettingsEntry(
    id: 'theme_mode',
    section: SettingsSection.appearanceLanguage,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearanceLanguage,
    keywords: [
      'الوضع الليلي',
      'الوضع الفاتح',
      'الداكن',
      'الثيم',
      'dark mode',
      'light mode',
      'night',
    ],
  ),
  SettingsEntry(
    id: 'accent_color',
    section: SettingsSection.appearanceLanguage,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearanceLanguage,
    keywords: ['لون التمييز', 'الألوان', 'accent', 'color', 'colour'],
  ),
  SettingsEntry(
    id: 'app_font',
    section: SettingsSection.appearanceLanguage,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearanceLanguage,
    keywords: [
      'الخط',
      'خط التطبيق',
      'الخطوط',
      'font',
      'typeface',
      'Cairo',
      'خط الأصيل',
      'خط الورقة',
      'Readex Pro',
    ],
  ),
  SettingsEntry(
    id: 'text_size',
    section: SettingsSection.appearanceLanguage,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearanceLanguage,
    keywords: [
      'حجم الخط',
      'تكبير الخط',
      'حجم النص',
      'text size',
      'font size',
      'larger text',
    ],
  ),
  SettingsEntry(
    id: 'home_widgets',
    section: SettingsSection.appearanceLanguage,
    destination: SettingsDestination.widgetCustomization,
    keywords: [
      'ويدجت',
      'الويدجت',
      'الشاشة الرئيسية',
      'الكحلي العملي',
      'تخصيص الويدجت',
      'widgets',
      'widget',
      'home screen',
      'practical navy',
      'widget customization',
    ],
  ),
  SettingsEntry(
    id: 'language',
    section: SettingsSection.appearanceLanguage,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearanceLanguage,
    keywords: ['اللغة', 'العربية', 'الإنجليزية', 'arabic', 'english', 'locale'],
  ),
  // الصلاة والأذان والإشعارات — مفاتيح عامة هنا، والتفاصيل في مركز الإشعارات بتبويباته.
  SettingsEntry(
    id: 'all_notifications',
    section: SettingsSection.notifications,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.notifications,
    keywords: ['إيقاف التنبيهات', 'كتم', 'mute', 'disable notifications'],
  ),
  SettingsEntry(
    id: 'follow_ringer',
    section: SettingsSection.prayerAdhan,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.prayerAdhan,
    keywords: ['الصامت', 'الاهتزاز', 'silent', 'vibrate', 'ringer'],
  ),
  SettingsEntry(
    id: 'notifications_center',
    section: SettingsSection.prayerAdhan,
    destination: SettingsDestination.notificationsHub,
    keywords: [
      'مركز الإشعارات',
      'المؤذن',
      'صوت الأذان',
      'أوقات التذكير',
      'أذكار الصباح',
      'أذكار المساء',
      'الورد اليومي',
      'notifications center',
      'reminders',
      'muezzin',
      'adhan sound',
      'reminder times',
    ],
  ),
  // الخصوصية والبيانات.
  SettingsEntry(
    id: 'backup',
    section: SettingsSection.privacyData,
    destination: SettingsDestination.backup,
    keywords: [
      'تصدير',
      'استيراد',
      'استعادة',
      'نقل البيانات',
      'export',
      'import',
      'restore',
      'transfer',
    ],
  ),
  SettingsEntry(
    id: 'vault_secure',
    section: SettingsSection.privacyData,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.privacyData,
    keywords: [
      'لقطات الشاشة',
      'الجيب',
      'الخزنة',
      'الخصوصية',
      'screenshot',
      'pocket',
      'vault',
      'privacy',
      'secure screen',
    ],
  ),
  SettingsEntry(
    id: 'vault_hidden',
    section: SettingsSection.privacyData,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.privacyData,
    keywords: [
      'إخفاء الخزنة',
      'إخفاء الجيب',
      'الضغط المطول',
      'hide vault',
      'hidden vault',
      'long press',
      'pocket',
      'vault',
    ],
  ),
  SettingsEntry(
    id: 'vault_open',
    section: SettingsSection.privacyData,
    destination: SettingsDestination.vault,
    keywords: [
      'خزنة الثعلب',
      'الخزنة',
      'كلمات السر',
      'pocket',
      'vault',
      'passwords',
    ],
  ),
  // موزعة على مجموعاتها الخمس: لا مجموعة «تجربة» منفصلة.
  SettingsEntry(
    id: 'haptics',
    section: SettingsSection.notifications,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.privacyData,
    keywords: ['الاهتزاز', 'vibration', 'haptics', 'haptic feedback'],
  ),
  SettingsEntry(
    id: 'reduce_motion',
    section: SettingsSection.appearanceLanguage,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearanceLanguage,
    keywords: [
      'تقليل الحركة',
      'الحركة',
      'الأنيميشن',
      'reduce motion',
      'animation',
      'motion',
    ],
  ),
  SettingsEntry(
    id: 'update_check',
    section: SettingsSection.about,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.about,
    keywords: ['التحديثات', 'إصدار جديد', 'updates', 'new version'],
  ),
  // حول التطبيق.
  SettingsEntry(
    id: 'reset_defaults',
    section: SettingsSection.privacyData,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.privacyData,
    keywords: [
      'إعادة ضبط',
      'الافتراضي',
      'استعادة',
      'reset',
      'defaults',
      'restore',
    ],
  ),
  SettingsEntry(
    id: 'licenses',
    section: SettingsSection.about,
    destination: SettingsDestination.licenses,
    keywords: [
      'التراخيص',
      'الإسناد',
      'حقوق',
      'المصادر',
      'licenses',
      'attribution',
      'credits',
      'open source',
    ],
  ),
  SettingsEntry(
    id: 'error_log',
    section: SettingsSection.about,
    destination: SettingsDestination.errorLog,
    keywords: ['الأخطاء', 'السجل', 'تشخيص', 'errors', 'log', 'diagnostics'],
  ),
  SettingsEntry(
    id: 'report_problem',
    section: SettingsSection.about,
    destination: SettingsDestination.reportProblem,
    keywords: ['بلاغ', 'مشكلة', 'دعم', 'report', 'bug', 'support', 'feedback'],
  ),
  SettingsEntry(
    id: 'sources_rights',
    section: SettingsSection.about,
    destination: SettingsDestination.sourcesRights,
    keywords: [
      'المصادر والحقوق',
      'الحقوق',
      'المؤذنون',
      'أصوات الأذان',
      'التفسير',
      'المجمع',
      'sources',
      'credits',
      'rights',
      'attribution',
      'muezzin',
      'tafsir',
    ],
  ),
  SettingsEntry(
    id: 'about_developer',
    section: SettingsSection.about,
    destination: SettingsDestination.developer,
    keywords: [
      'عن المطور',
      'رقم الإصدار',
      'الإصدار',
      'تواصل',
      'about',
      'developer',
      'version',
      'contact',
    ],
  ),
  SettingsEntry(
    id: 'adhkar_center',
    section: SettingsSection.notifications,
    destination: SettingsDestination.notificationsHub,
    keywords: [
      'أذكار الصباح',
      'أذكار المساء',
      'التذكيرات اليومية',
      'adhkar',
      'daily reminders',
    ],
  ),
  SettingsEntry(
    id: 'share_app',
    section: SettingsSection.about,
    destination: SettingsDestination.shareApp,
    keywords: ['مشاركة التطبيق', 'شارك', 'share app', 'share'],
  ),
];

/// يطابق إدخالًا مع بحث المستخدم: كل كلمة في البحث يجب أن تظهر (بعد
/// التطبيع العربي) في نص الإدخال المعروض أو كلماته أو اسم قسمه — فبحث
/// «صوت الأذان» يجد المؤذن، و«adhan sound» يجده أيضًا، و«الاذان» بلا
/// همزة يجد «الأذان». بحث فارغ يطابق الكل.
bool settingsEntryMatches(
  SettingsEntry entry,
  String query, {
  required String displayText,
  String sectionText = '',
}) {
  final tokens = normalizeArabic(query)
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty);
  if (tokens.isEmpty) return true;
  final haystack = normalizeArabic(
    '$displayText $sectionText ${entry.keywords.join(' ')}',
  );
  return tokens.every(haystack.contains);
}

/// بحث الخريطة: الإدخالات المطابقة بترتيب السجل نفسه (لا ترتيب غامض).
List<SettingsEntry> searchSettingsMap(
  String query, {
  required String Function(SettingsEntry entry) displayTextOf,
  String Function(SettingsSection section)? sectionTextOf,
  List<SettingsEntry> entries = kSettingsMap,
}) {
  return [
    for (final e in entries)
      if (settingsEntryMatches(
        e,
        query,
        displayText: displayTextOf(e),
        sectionText: sectionTextOf?.call(e.section) ?? '',
      ))
        e,
  ];
}

/// تجميع الإدخالات على أقسامها بترتيب [SettingsSection]، والأقسام
/// الفارغة تسقط — حتى لا تظهر عناوين بلا نتائج أثناء البحث.
List<(SettingsSection, List<SettingsEntry>)> groupSettingsEntries(
  List<SettingsEntry> entries,
) {
  return [
    for (final section in SettingsSection.values)
      if (entries.any((e) => e.section == section))
        (
          section,
          [
            for (final e in entries)
              if (e.section == section) e,
          ],
        ),
  ];
}
