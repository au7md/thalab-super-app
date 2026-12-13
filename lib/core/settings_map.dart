import 'arabic_text.dart';

/// خريطة الإعدادات الموحدة: سجل واحد لكل إعداد في التطبيق، أينما كان
/// يعيش فعليًا (هذه الشاشة، الملف الشخصي، مركز الإشعارات، مواقيت
/// الصلاة، التقويم الهجري، النسخ الاحتياطي، التراخيص...).
///
/// الخريطة لا تملك أي حالة ولا تكتب أي تفضيل: هي فهرس بحث وتنقّل فقط،
/// فلا تتكرر الحالة ولا تتناقض نسختان من نفس المفتاح. كل إدخال إما
/// يمرّر لموضعه داخل شاشة الإعدادات ([SettingsAnchor]) أو يفتح الشاشة
/// الأصلية التي تملك الإعداد ([SettingsDestination]).
///
/// العناوين المعروضة تأتي من ARB في طبقة الواجهة (حسب [SettingsEntry.id])؛
/// هنا فقط معرّفات ثابتة وكلمات بحث بالعربية والإنجليزية معًا، حتى يجد
/// المستخدم الإعداد بأي لغة كتبها، وبالتطبيع العربي الموحد نفسه الذي
/// يستخدمه البحث الشامل (بلا تشكيل، همزات/تاء مربوطة متسامحة).

/// أقسام خريطة الإعدادات بترتيب عرضها.
enum SettingsSection {
  profile,
  appearance,
  language,
  notifications,
  prayer,
  dataPrivacy,
  experience,
  aboutHelp,
}

/// أين يعيش الإعداد فعليًا.
enum SettingsDestination {
  /// داخل شاشة الإعدادات نفسها — التمرير إلى مجموعته.
  inPlace,

  /// شاشة الملف الشخصي والهوية.
  profile,

  /// مركز الإشعارات (المؤذن/الصوت/أوقات التذكير).
  notificationsHub,

  /// شاشة مواقيت الصلاة (اختيار الموقع/المحافظة).
  prayerTimes,

  /// شاشة المناسبات الهجرية (فرق الهلال).
  hijriEvents,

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
}

/// مجموعات داخل شاشة الإعدادات يمكن التمرير إليها من نتيجة بحث.
enum SettingsAnchor {
  appearance,
  language,
  notifications,
  prayer,
  dataPrivacy,
  experience,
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
  // الملف الشخصي — يعيش في شاشته، والخريطة توصّل إليه.
  SettingsEntry(
    id: 'profile',
    section: SettingsSection.profile,
    destination: SettingsDestination.profile,
    keywords: [
      'الاسم',
      'الشخصية',
      'الأفاتار',
      'الجنس',
      'الشعار',
      'هدف التركيز',
      'name',
      'avatar',
      'gender',
      'bio',
      'focus goal',
      'identity',
    ],
  ),
  // المظهر واللغة — داخل هذه الشاشة.
  SettingsEntry(
    id: 'theme_mode',
    section: SettingsSection.appearance,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearance,
    keywords: [
      'الوضع الليلي',
      'الوضع الفاتح',
      'الداكن',
      'حسب النظام',
      'الثيم',
      'dark mode',
      'light mode',
      'system theme',
      'night',
    ],
  ),
  SettingsEntry(
    id: 'accent_color',
    section: SettingsSection.appearance,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.appearance,
    keywords: ['لون التمييز', 'الألوان', 'accent', 'color', 'colour'],
  ),
  SettingsEntry(
    id: 'language',
    section: SettingsSection.language,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.language,
    keywords: ['اللغة', 'العربية', 'الإنجليزية', 'arabic', 'english', 'locale'],
  ),
  // الأذان والتنبيهات — مفاتيح عامة هنا، والتفاصيل في مركز الإشعارات.
  SettingsEntry(
    id: 'all_notifications',
    section: SettingsSection.notifications,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.notifications,
    keywords: ['إيقاف التنبيهات', 'كتم', 'mute', 'disable notifications'],
  ),
  SettingsEntry(
    id: 'follow_ringer',
    section: SettingsSection.notifications,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.notifications,
    keywords: ['الصامت', 'الاهتزاز', 'silent', 'vibrate', 'ringer'],
  ),
  SettingsEntry(
    id: 'notifications_center',
    section: SettingsSection.notifications,
    destination: SettingsDestination.notificationsHub,
    keywords: ['مركز الإشعارات', 'notifications center', 'reminders'],
  ),
  SettingsEntry(
    id: 'muezzin_sound',
    section: SettingsSection.notifications,
    destination: SettingsDestination.notificationsHub,
    keywords: [
      'المؤذن',
      'صوت الأذان',
      'مستوى الصوت',
      'تنزيل الأذان',
      'muezzin',
      'adhan sound',
      'volume',
    ],
  ),
  SettingsEntry(
    id: 'reminder_times',
    section: SettingsSection.notifications,
    destination: SettingsDestination.notificationsHub,
    keywords: [
      'أوقات التذكير',
      'أذكار الصباح',
      'أذكار المساء',
      'الورد اليومي',
      'reminder times',
      'morning adhkar',
      'evening adhkar',
      'wird',
    ],
  ),
  // مواقيت الصلاة والتقويم.
  SettingsEntry(
    id: 'calculation_method',
    section: SettingsSection.prayer,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.prayer,
    keywords: [
      'طريقة الحساب',
      'أم القرى',
      'الهيئة المصرية',
      'المذهب',
      'calculation method',
      'umm al-qura',
      'egyptian',
    ],
  ),
  SettingsEntry(
    id: 'manual_offset',
    section: SettingsSection.prayer,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.prayer,
    keywords: [
      'تعديل يدوي',
      'تقديم',
      'تأخير',
      'دقائق',
      'manual adjustment',
      'offset',
      'minutes',
    ],
  ),
  SettingsEntry(
    id: 'prayer_location',
    section: SettingsSection.prayer,
    destination: SettingsDestination.prayerTimes,
    keywords: [
      'الموقع',
      'المدينة',
      'المحافظة',
      'GPS',
      'location',
      'city',
      'governorate',
    ],
  ),
  SettingsEntry(
    id: 'hijri_offset',
    section: SettingsSection.prayer,
    destination: SettingsDestination.hijriEvents,
    keywords: [
      'فرق الهلال',
      'التقويم الهجري',
      'رؤية الهلال',
      'hijri offset',
      'moon sighting',
      'calendar',
    ],
  ),
  // البيانات والخصوصية.
  SettingsEntry(
    id: 'backup',
    section: SettingsSection.dataPrivacy,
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
    section: SettingsSection.dataPrivacy,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.dataPrivacy,
    keywords: [
      'لقطات الشاشة',
      'الخزنة',
      'الخصوصية',
      'screenshot',
      'vault',
      'privacy',
      'secure screen',
    ],
  ),
  // التجربة.
  SettingsEntry(
    id: 'haptics',
    section: SettingsSection.experience,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.experience,
    keywords: ['الاهتزاز', 'vibration', 'haptics', 'haptic feedback'],
  ),
  SettingsEntry(
    id: 'update_check',
    section: SettingsSection.experience,
    destination: SettingsDestination.inPlace,
    anchor: SettingsAnchor.experience,
    keywords: ['التحديثات', 'إصدار جديد', 'updates', 'new version'],
  ),
  // حول التطبيق والمساعدة — كانت مبعثرة بين «المزيد» وورقة المطوّر.
  SettingsEntry(
    id: 'licenses',
    section: SettingsSection.aboutHelp,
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
    section: SettingsSection.aboutHelp,
    destination: SettingsDestination.errorLog,
    keywords: ['الأخطاء', 'السجل', 'تشخيص', 'errors', 'log', 'diagnostics'],
  ),
  SettingsEntry(
    id: 'report_problem',
    section: SettingsSection.aboutHelp,
    destination: SettingsDestination.reportProblem,
    keywords: ['بلاغ', 'مشكلة', 'دعم', 'report', 'bug', 'support', 'feedback'],
  ),
  SettingsEntry(
    id: 'about_developer',
    section: SettingsSection.aboutHelp,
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
  final tokens =
      normalizeArabic(query).split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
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
