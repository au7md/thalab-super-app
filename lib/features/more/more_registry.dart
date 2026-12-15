import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../core/app_routes.dart';
import '../../core/arabic_text.dart';
import '../../l10n/app_localizations.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../media/gallery_screen.dart';
import '../media/photo_stories_screen.dart';
import '../music/practice_transcript_screens.dart';
import '../music/ringtone_maker_screen.dart';
import '../music/music_studio_screen.dart';
import '../rafiq/dua_journal_screen.dart';
import '../rafiq/hifz_screen.dart';
import '../rafiq/hijri_events_screen.dart';
import '../rafiq/hijri_personal_screen.dart';
import '../rafiq/prayer_journal_screen.dart';
import '../rafiq/travel_companion_screen.dart';
import 'dashboard_screen.dart';
import 'expenses_screen.dart';
import 'inbox/share_inbox_screen.dart';
import 'medications_screen.dart';
import 'scanner/document_scanner_screen.dart';
import 'system/report_problem.dart';
import 'utilities/gis_tools.dart';
import 'utilities/qr_reader_screen.dart';
import 'utilities/qr_screen.dart';
import 'utilities/quick_utilities.dart';
import '../../core/theme.dart';
import '../../core/design/thalab_design.dart';

/// تصنيفات قسم «المزيد»؛ الاسم بلغة الواجهة من [labelFor].
///
/// دمج التنقّل (Task C): المساحة/GIS والأدوات السريعة والزكاة كلها
/// تحت «أدوات» واحدة؛ لا تصنيف GIS منفصل بعد اليوم، والأدوات نفسها
/// ومساراتها كما هي (انظر docs/NAVIGATION_MERGES.md).
enum MoreCategory {
  tools(Icons.handyman_rounded),
  faith(Icons.mosque_rounded);

  final IconData icon;
  const MoreCategory(this.icon);

  String labelFor(AppLocalizations l10n) => switch (this) {
        MoreCategory.tools => l10n.moreCategoryTools,
        MoreCategory.faith => l10n.moreCategoryFaith,
      };
}

/// عنصر واحد (أداة أو وحدة كبيرة) في سجل «المزيد».
///
/// العنوان والوصف بلغة الواجهة عبر المعرّف الثابت إلى مفاتيح
/// moreTool* في ARB؛ كلمات البحث عربية وإنجليزية معًا بالتصميم
/// حتى يعمل البحث باللغتين مهما كانت لغة الواجهة.
class MoreTool {
  final String id;
  final IconData icon;
  final Color color;
  final MoreCategory? category; // null = وحدة كبيرة (Bento)

  /// المضيف الذي دُمج هذا الركن داخله (Task C): لا يظهر في شبكة
  /// «المزيد» ولا في شرائح التصنيفات، ومدخله اليومي داخل مضيفه
  /// (المعرض/الأذكار/التقويم/استوديو الصوت/مكتبة الموسيقى/المشاركة/
  /// الإعدادات/رئيسية المزيد). يبقى في السجل بمعرّفه نفسه حتى يعمل
  /// البحث الشامل والمفضلة والأخيرة كرابط عميق لشاشته مباشرة — دمج
  /// تنقّل فقط، بلا حذف شاشة ولا بيانات ولا تغيير مسار.
  final String? parentId;
  final List<String> keywords;
  final FutureOr<void> Function(BuildContext context) open;

  /// عنوان/وصف صريح لأدوات خارج السجل (اختبارات)؛ أدوات السجل
  /// نفسها بلا تجاوز فتأتي من ARB.
  final String? _titleOverride;
  final String? _subtitleOverride;

  const MoreTool({
    required this.id,
    String? title,
    String? subtitle,
    required this.icon,
    required this.color,
    required this.open,
    this.category,
    this.parentId,
    this.keywords = const [],
  })  : _titleOverride = title,
        _subtitleOverride = subtitle;

  bool get isModule => category == null;

  /// يظهر في شبكة «المزيد» (وحدة كبيرة أو أداة غير مدمجة داخل مضيف).
  bool get isTopLevel => parentId == null;

  String titleFor(AppLocalizations l10n) =>
      _titleOverride ??
      switch (id) {
        'student_hub' => l10n.moreToolStudentHubTitle,
        'focus' => l10n.moreToolFocusTitle,
        'habits' => l10n.moreToolHabitsTitle,
        'vault' => l10n.moreToolVaultTitle,
        'units' => l10n.moreToolUnitsTitle,
        'coords' => l10n.moreToolCoordsTitle,
        'utm' => l10n.moreToolUtmTitle,
        'bearing' => l10n.moreToolBearingTitle,
        'polygon_area' => l10n.moreToolPolygonAreaTitle,
        'leveling' => l10n.moreToolLevelingTitle,
        'scale' => l10n.moreToolScaleTitle,
        'report_problem' => l10n.moreToolReportProblemTitle,
        'error_log' => l10n.moreToolErrorLogTitle,
        'voice_studio' => l10n.moreToolVoiceStudioTitle,
        'library_radio' => l10n.moreToolLibraryRadioTitle,
        'age' => l10n.moreToolAgeTitle,
        'password' => l10n.moreToolPasswordTitle,
        'text' => l10n.moreToolTextTitle,
        'percent' => l10n.moreToolPercentTitle,
        'date_diff' => l10n.moreToolDateDiffTitle,
        'qr' => l10n.moreToolQrTitle,
        'qr-reader' => l10n.moreToolQrReaderTitle,
        'backup' => l10n.moreToolBackupTitle,
        'zakat' => l10n.moreToolZakatTitle,
        'adhkar' => l10n.moreToolAdhkarTitle,
        'tasbih' => l10n.moreToolTasbihTitle,
        'qibla' => l10n.moreToolQiblaTitle,
        'quran' => l10n.moreToolQuranTitle,
        'smart_albums' => l10n.moreToolSmartAlbumsTitle,
        'hifz' => l10n.moreToolHifzTitle,
        'calendar' => l10n.moreToolCalendarTitle,
        'hijri_personal' => l10n.moreToolHijriPersonalTitle,
        'collage' => l10n.moreToolCollageTitle,
        'prayer_journal' => l10n.moreToolPrayerJournalTitle,
        'long_shelf' => l10n.moreToolLongShelfTitle,
        'compare_cull' => l10n.moreToolCompareCullTitle,
        'travel' => l10n.moreToolTravelTitle,
        'dua_journal' => l10n.moreToolDuaJournalTitle,
        'medications' => l10n.moreToolMedicationsTitle,
        'photo_stories' => l10n.moreToolPhotoStoriesTitle,
        'ringtone_maker' => l10n.moreToolRingtoneMakerTitle,
        'practice_studio' => l10n.moreToolPracticeStudioTitle,
        'transcript_desk' => l10n.moreToolTranscriptDeskTitle,
        'dashboard' => l10n.moreToolDashboardTitle,
        'expenses' => l10n.moreToolExpensesTitle,
        'private_album' => l10n.moreToolPrivateAlbumTitle,
        'document_scanner' => l10n.moreToolScannerTitle,
        'share_inbox' => l10n.moreToolShareInboxTitle,
        _ => id,
      };

  String subtitleFor(AppLocalizations l10n) =>
      _subtitleOverride ??
      switch (id) {
        'student_hub' => l10n.moreToolStudentHubSubtitle,
        'focus' => l10n.moreToolFocusSubtitle,
        'habits' => l10n.moreToolHabitsSubtitle,
        'vault' => l10n.moreToolVaultSubtitle,
        'units' => l10n.moreToolUnitsSubtitle,
        'coords' => l10n.moreToolCoordsSubtitle,
        'utm' => l10n.moreToolUtmSubtitle,
        'bearing' => l10n.moreToolBearingSubtitle,
        'polygon_area' => l10n.moreToolPolygonAreaSubtitle,
        'leveling' => l10n.moreToolLevelingSubtitle,
        'scale' => l10n.moreToolScaleSubtitle,
        'report_problem' => l10n.moreToolReportProblemSubtitle,
        'error_log' => l10n.moreToolErrorLogSubtitle,
        'voice_studio' => l10n.moreToolVoiceStudioSubtitle,
        'library_radio' => l10n.moreToolLibraryRadioSubtitle,
        'age' => l10n.moreToolAgeSubtitle,
        'password' => l10n.moreToolPasswordSubtitle,
        'text' => l10n.moreToolTextSubtitle,
        'percent' => l10n.moreToolPercentSubtitle,
        'date_diff' => l10n.moreToolDateDiffSubtitle,
        'qr' => l10n.moreToolQrSubtitle,
        'qr-reader' => l10n.moreToolQrReaderSubtitle,
        'backup' => l10n.moreToolBackupSubtitle,
        'zakat' => l10n.moreToolZakatSubtitle,
        'adhkar' => l10n.moreToolAdhkarSubtitle,
        'tasbih' => l10n.moreToolTasbihSubtitle,
        'qibla' => l10n.moreToolQiblaSubtitle,
        'quran' => l10n.moreToolQuranSubtitle,
        'smart_albums' => l10n.moreToolSmartAlbumsSubtitle,
        'hifz' => l10n.moreToolHifzSubtitle,
        'calendar' => l10n.moreToolCalendarSubtitle,
        'hijri_personal' => l10n.moreToolHijriPersonalSubtitle,
        'collage' => l10n.moreToolCollageSubtitle,
        'prayer_journal' => l10n.moreToolPrayerJournalSubtitle,
        'long_shelf' => l10n.moreToolLongShelfSubtitle,
        'compare_cull' => l10n.moreToolCompareCullSubtitle,
        'travel' => l10n.moreToolTravelSubtitle,
        'dua_journal' => l10n.moreToolDuaJournalSubtitle,
        'medications' => l10n.moreToolMedicationsSubtitle,
        'photo_stories' => l10n.moreToolPhotoStoriesSubtitle,
        'ringtone_maker' => l10n.moreToolRingtoneMakerSubtitle,
        'practice_studio' => l10n.moreToolPracticeStudioSubtitle,
        'transcript_desk' => l10n.moreToolTranscriptDeskSubtitle,
        'dashboard' => l10n.moreToolDashboardSubtitle,
        'expenses' => l10n.moreToolExpensesSubtitle,
        'private_album' => l10n.moreToolPrivateAlbumSubtitle,
        'document_scanner' => l10n.moreToolScannerSubtitle,
        'share_inbox' => l10n.moreToolShareInboxSubtitle,
        _ => '',
      };

  /// بحث ثنائي اللغة: العنوان والوصف بالعربية والإنجليزية معًا
  /// (بتطبيع عربي متسامح مع التشكيل) + كلمات البحث باللغتين.
  bool matches(String query) {
    if (query.trim().isEmpty) return true;
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));
    return arabicContains(titleFor(ar), query) ||
        arabicContains(subtitleFor(ar), query) ||
        arabicContains(titleFor(en), query) ||
        arabicContains(subtitleFor(en), query) ||
        keywords.any((k) => arabicContains(k, query));
  }
}

Future<void> _push(BuildContext context, Widget page) async {
  await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

/// السجل الموحّد لكل ما في قسم «المزيد»: أي أداة جديدة تُضاف هنا فقط.
class MoreRegistry {
  MoreRegistry._();

  static final List<MoreTool> all = [
    // ---------- الوحدات الكبيرة ----------
    MoreTool(
      id: 'student_hub',
      icon: Icons.school_rounded,
      color: ThalabTheme.foxOrange,
      keywords: const [
        'دراسة',
        'مواد',
        'معدل',
        'gpa',
        'جدول',
        'مذاكرة',
        'students',
        'study',
        'subjects',
        'schedule',
      ],
      open: (c) => AppRoutes.push(c, AppRoute.studentHub),
    ),
    MoreTool(
      id: 'focus',
      icon: Icons.timer_rounded,
      color: MoreSunny.sage,
      keywords: const ['بومودورو', 'تركيز', 'مؤقت', 'pomodoro', 'timer'],
      open: (c) => AppRoutes.push(c, AppRoute.pomodoro),
    ),
    MoreTool(
      id: 'habits',
      icon: Icons.checklist_rounded,
      color: MoreSunny.clay,
      keywords: const ['عادات', 'مهام', 'التزام', 'habit', 'habits', 'tasks'],
      open: (c) => AppRoutes.push(c, AppRoute.habits),
    ),
    // خزنة واحدة فقط: الملاحظات والحسابات والكبسولات من القديمة + الصور
    // والملفات والمجلدات، كلها تحت رقم سري واحد من 6 أرقام.
    MoreTool(
      id: 'vault',
      icon: Icons.enhanced_encryption_rounded,
      color: MoreSunny.emberDeep,
      keywords: const [
        'خزنة',
        'ملاحظات',
        'حسابات',
        'كلمات سر',
        'كبسولة',
        'صور',
        'ملفات',
        'مجلدات',
        'تشفير',
        '6 أرقام',
        'سري',
        'vault',
        'notes',
        'accounts',
        'passwords',
        'capsule',
        'files',
        'folders',
        'encryption',
        'secret',
      ],
      open: (c) => AppRoutes.push(c, AppRoute.vault2),
    ),

    // ---------- أدوات: المساحة و GIS والأدوات السريعة والزكاة ----------
    MoreTool(
      id: 'units',
      icon: Icons.square_foot_rounded,
      color: MoreSunny.sage,
      category: MoreCategory.tools,
      keywords: const [
        'فدان',
        'قيراط',
        'سهم',
        'متر',
        'تحويل',
        'وحدات',
        'مساحة',
        'feddan',
        'qirat',
        'sahm',
        'hectare',
        'convert',
        'area',
        'units',
      ],
      open: (c) async => QuickUtilitiesSheet.showUnitConverter(c),
    ),
    MoreTool(
      id: 'coords',
      icon: Icons.explore_rounded,
      color: MoreSunny.clay,
      category: MoreCategory.tools,
      keywords: const [
        'إحداثيات',
        'درجات',
        'خط طول',
        'دائرة عرض',
        'dms',
        'dd',
        'gis',
        'coordinates',
        'degrees',
        'longitude',
        'latitude',
      ],
      open: (c) async => QuickUtilitiesSheet.showCoordConverter(c),
    ),

    MoreTool(
      id: 'utm',
      icon: Icons.grid_on_rounded,
      color: MoreSunny.clay,
      category: MoreCategory.tools,
      keywords: const [
        'utm',
        'wgs84',
        'إسقاط',
        'easting',
        'northing',
        'إحداثيات',
      ],
      open: (c) async => GisTools.showUtm(c),
    ),
    MoreTool(
      id: 'bearing',
      icon: Icons.straighten_rounded,
      color: MoreSunny.ember,
      category: MoreCategory.tools,
      keywords: const [
        'سمت',
        'azimuth',
        'bearing',
        'مسافة',
        'اتجاه',
        'traverse',
        'distance',
        'direction',
      ],
      open: (c) async => GisTools.showBearingDistance(c),
    ),
    MoreTool(
      id: 'polygon_area',
      icon: Icons.crop_square_rounded,
      color: MoreSunny.sage,
      category: MoreCategory.tools,
      keywords: const [
        'مساحة',
        'محيط',
        'مضلع',
        'قطعة',
        'حدود',
        'polygon',
        'area',
        'gpx',
        'csv',
        'gps',
        'مشروع',
        'تصدير',
        'land',
        'parcel',
        'boundary',
        'export',
      ],
      open: (c) async => GisTools.showPolygonArea(c),
    ),
    MoreTool(
      id: 'leveling',
      icon: Icons.height_rounded,
      color: MoreSunny.orange,
      category: MoreCategory.tools,
      keywords: const [
        'ميزانية',
        'مناسيب',
        'leveling',
        'bs',
        'fs',
        'منسوب',
        'ارتفاع',
        'elevation',
        'height',
      ],
      open: (c) async => GisTools.showLeveling(c),
    ),
    MoreTool(
      id: 'scale',
      icon: Icons.map_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      keywords: const ['مقياس', 'scale', 'خريطة', 'رسم', 'map', 'drawing'],
      open: (c) async => GisTools.showScale(c),
    ),

    // ---------- أدوات (تابع) ----------
    MoreTool(
      id: 'report_problem',
      icon: Icons.report_problem_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      keywords: const [
        'بلاغ',
        'مشكلة',
        'شكوى',
        'report',
        'feedback',
        'problem',
        'bug report',
      ],
      open: (c) async => showReportProblemSheet(c),
    ),
    MoreTool(
      id: 'error_log',
      icon: Icons.bug_report_rounded,
      color: MoreSunny.emberDeep,
      category: MoreCategory.tools,
      parentId: 'settings',
      keywords: const ['خطأ', 'أخطاء', 'سجل', 'مشكلة', 'bug', 'error', 'crash'],
      open: (c) => AppRoutes.push(c, AppRoute.errorLog),
    ),
    MoreTool(
      id: 'voice_studio',
      icon: Icons.mic_rounded,
      color: MoreSunny.sage,
      category: MoreCategory.tools,
      keywords: const [
        'تسجيل',
        'صوت',
        'مسجل',
        'تدريب',
        'تفريغ',
        'قص',
        'recorder',
        'voice',
        'record',
        'trim',
        'practice',
        'transcript',
        'transcription',
      ],
      open: (c) => _push(c, const MusicStudioScreen(initialTabIndex: 4)),
    ),
    MoreTool(
      id: 'library_radio',
      icon: Icons.radio_rounded,
      color: MoreSunny.sage,
      category: MoreCategory.tools,
      parentId: 'music_library',
      keywords: const [
        'محطة',
        'راديو',
        'مكتبتي',
        'اكتشاف',
        'لم أسمعه',
        'radio',
        'station',
        'rediscover',
        'unplayed',
        'shuffle queue',
      ],
      open: (c) => _push(
        c,
        const MusicStudioScreen(initialTabIndex: 3, initialSmart: 'radio'),
      ),
    ),
    MoreTool(
      id: 'age',
      icon: Icons.cake_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      keywords: const ['عمر', 'ميلاد', 'تاريخ', 'age', 'birthday', 'birth'],
      open: (c) async => QuickUtilitiesSheet.showAgeCalculator(c),
    ),
    MoreTool(
      id: 'password',
      icon: Icons.password_rounded,
      color: MoreSunny.ember,
      category: MoreCategory.tools,
      keywords: const ['باسورد', 'password', 'أمان', 'generator', 'security'],
      open: (c) async => QuickUtilitiesSheet.showPasswordGenerator(c),
    ),
    MoreTool(
      id: 'text',
      icon: Icons.text_fields_rounded,
      color: MoreSunny.ember,
      category: MoreCategory.tools,
      keywords: const [
        'نص',
        'كلمات',
        'أحرف',
        'text',
        'words',
        'characters',
        'reading',
      ],
      open: (c) async => QuickUtilitiesSheet.showTextAnalyzer(c),
    ),
    MoreTool(
      id: 'percent',
      icon: Icons.percent_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      keywords: const ['نسبة', 'مئوية', 'خصم', 'percent', '%', 'تغير'],
      open: (c) async => QuickUtilitiesSheet.showPercentCalculator(c),
    ),
    MoreTool(
      id: 'date_diff',
      icon: Icons.date_range_rounded,
      color: MoreSunny.sage,
      category: MoreCategory.tools,
      keywords: const [
        'تاريخ',
        'فرق',
        'أيام',
        'موعد',
        'date',
        'days',
        'difference',
      ],
      open: (c) async => QuickUtilitiesSheet.showDateDiffCalculator(c),
    ),

    MoreTool(
      id: 'qr',
      icon: Icons.qr_code_2_rounded,
      color: MoreSunny.ink,
      category: MoreCategory.tools,
      keywords: const [
        'qr',
        'رمز',
        'باركود',
        'واي فاي',
        'wifi',
        'رابط',
        'جهة اتصال',
        'مشاركة',
        'barcode',
      ],
      open: (c) => _push(c, const QrToolScreen()),
    ),

    MoreTool(
      id: 'qr-reader',
      icon: Icons.qr_code_scanner_rounded,
      color: MoreSunny.nightSoft,
      category: MoreCategory.tools,
      keywords: const [
        'qr',
        'قارئ',
        'مسح',
        'ماسح',
        'رمز',
        'باركود',
        'رابط',
        'واي فاي',
        'reader',
        'scanner',
        'scan',
        'barcode',
      ],
      open: (c) => _push(c, const QrReaderScreen()),
    ),
    MoreTool(
      id: 'backup',
      icon: Icons.cloud_sync_rounded,
      color: MoreSunny.clay,
      category: MoreCategory.tools,
      keywords: const [
        'نسخ',
        'احتياطي',
        'استعادة',
        'backup',
        'json',
        'تصدير',
        'export',
        'restore',
      ],
      open: (c) => AppRoutes.push(c, AppRoute.backup),
    ),

    // ---------- إسلاميات ----------
    MoreTool(
      id: 'zakat',
      icon: Icons.volunteer_activism_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.tools,
      keywords: const [
        'زكاة',
        'نصاب',
        'ذهب',
        'فضة',
        'مال',
        'zakat',
        'nisab',
        'silver',
      ],
      open: (c) async => QuickUtilitiesSheet.showZakatCalculator(c),
    ),
    MoreTool(
      id: 'adhkar',
      icon: Icons.auto_stories_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.faith,
      keywords: const [
        'أذكار',
        'صباح',
        'مساء',
        'دعاء',
        'حصن',
        'مفضلة',
        'adhkar',
        'morning',
        'evening',
        'dua',
        'دفتر دعائي',
        'dua journal',
      ],
      open: (c) => AppRoutes.push(c, AppRoute.adhkar),
    ),
    MoreTool(
      id: 'tasbih',
      icon: Icons.fingerprint_rounded,
      color: MoreSunny.emberDeep,
      category: MoreCategory.faith,
      keywords: const [
        'تسبيح',
        'سبحة',
        'ذكر',
        'tasbih',
        'tasbeeh',
        'counter',
        'dhikr',
      ],
      open: (c) => AppRoutes.push(c, AppRoute.tasbih),
    ),
    MoreTool(
      id: 'qibla',
      icon: Icons.navigation_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.faith,
      keywords: const [
        'قبلة',
        'بوصلة',
        'اتجاه',
        'qibla',
        'compass',
        'direction',
      ],
      open: (c) => AppRoutes.push(c, AppRoute.qibla),
    ),
    MoreTool(
      id: 'quran',
      icon: Icons.menu_book_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.faith,
      keywords: const [
        'قرآن',
        'مصحف',
        'ختمة',
        'ورد',
        'quran',
        'mushaf',
        'khatmah',
        'wird',
      ],
      open: (c) => AppRoutes.push(c, AppRoute.quran),
    ),
    // ألبومات المعرض الذكية (G1): ركن معرض، لكنه يدخل السجل مثل
    // أركان رفيق أعلاه فيصل للبحث الشامل والمفضلة/الأخيرة، ويفتح
    // المعرض على فئته مباشرة.
    MoreTool(
      id: 'smart_albums',
      icon: Icons.auto_awesome_rounded,
      color: MoreSunny.ember,
      category: MoreCategory.tools,
      keywords: const [
        'ألبوم',
        'ألبومات ذكية',
        'معرض',
        'صور',
        'قواعد',
        'وسوم',
        'smart album',
        'smart albums',
        'gallery',
        'rules',
        'tags',
      ],
      open: (c) => _push(c, const GalleryScreen(initialCategoryIndex: 10)),
    ),
    MoreTool(
      id: 'hifz',
      icon: Icons.record_voice_over_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.faith,
      keywords: const [
        'حفظ',
        'حفظي',
        'تسميع',
        'مراجعة',
        'hifz',
        'memorize',
        'memorization',
        'recitation',
        'spaced',
      ],
      open: (c) => _push(c, const HifzScreen()),
    ),
    // «التقويم»: المناسبات الهجرية وتقويمي الشخصي مدخل واحد؛
    // الشخصي داخل شاشة التقويم، ومدخله في السجل رابط عميق (parentId).
    MoreTool(
      id: 'calendar',
      icon: Icons.calendar_month_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.faith,
      keywords: const [
        'تقويم',
        'مناسبات',
        'هجري',
        'تقويمي',
        'شخصي',
        'calendar',
        'occasions',
        'hijri',
        'personal calendar',
      ],
      open: (c) => _push(c, const HijriEventsScreen(initialTab: 0)),
    ),
    MoreTool(
      id: 'hijri_personal',
      icon: Icons.event_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.faith,
      parentId: 'calendar',
      keywords: const [
        'تقويم',
        'هجري',
        'مناسبة',
        'ميلاد',
        'ذكرى',
        'hijri',
        'calendar',
        'occasion',
        'birthday',
        'anniversary',
      ],
      open: (c) => _push(c, const HijriPersonalScreen()),
    ),
    MoreTool(
      id: 'collage',
      icon: Icons.dashboard_rounded,
      color: MoreSunny.emberDeep,
      category: MoreCategory.tools,
      parentId: 'gallery',
      keywords: const [
        'لوحات',
        'تجميع صور',
        'كولاج',
        'collage',
        'grid',
        'combine photos',
      ],
      // اللوحة تبدأ من تحديد المعرض؛ المدخل يفتح الصور مباشرة.
      open: (c) => _push(c, const GalleryScreen(initialCategoryIndex: 1)),
    ),
    MoreTool(
      id: 'prayer_journal',
      icon: Icons.fact_check_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.faith,
      keywords: const [
        'سجل صلاتي',
        'صلاة',
        'قضاء',
        'تسجيل الصلاة',
        'prayer journal',
        'prayer log',
        'prayer tracker',
        'makeup prayer',
      ],
      open: (c) => _push(c, const PrayerJournalScreen()),
    ),
    MoreTool(
      id: 'long_shelf',
      icon: Icons.headphones_rounded,
      color: MoreSunny.ember,
      category: MoreCategory.tools,
      parentId: 'music_library',
      keywords: const [
        'رف الصوتيات',
        'دروس',
        'كتاب صوتي',
        'بودكاست',
        'استكمال',
        'علامات استماع',
        'long audio',
        'audiobook',
        'podcast',
        'lessons',
        'resume',
        'bookmarks',
      ],
      open: (c) => _push(
        c,
        const MusicStudioScreen(initialTabIndex: 3, initialSmart: 'shelf'),
      ),
    ),
    MoreTool(
      id: 'compare_cull',
      icon: Icons.compare_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      keywords: const [
        'قارن',
        'مقارنة صور',
        'فرز صور',
        'تنظيف المعرض',
        'compare photos',
        'cull',
        'side by side',
        'clean gallery',
      ],
      // المقارنة تبدأ من تحديد المعرض؛ المدخل يفتح الصور مباشرة.
      open: (c) => _push(c, const GalleryScreen(initialCategoryIndex: 1)),
    ),
    MoreTool(
      id: 'travel',
      icon: Icons.flight_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.faith,
      keywords: const [
        'سفر',
        'رحلة',
        'رفيق السفر',
        'مواقيت السفر',
        'محطات',
        'travel',
        'trip',
        'journey',
        'travel prayer times',
      ],
      open: (c) => _push(c, const TravelCompanionScreen()),
    ),
    // «دفتر دعائي» (R5): ركن رفيق يدخل السجل فيصل للبحث الشامل
    // والمفضلة/الأخيرة كأركان رفيق أعلاه.
    MoreTool(
      id: 'dua_journal',
      icon: Icons.menu_book_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.faith,
      parentId: 'adhkar',
      keywords: const [
        'دعاء',
        'دفتر دعائي',
        'أدعية',
        'استجيب',
        'dua',
        'dua journal',
        'supplication',
        'answered dua',
      ],
      open: (c) => _push(c, const DuaJournalScreen()),
    ),
    // «أدويتي» (Mo4): تذكير فقط بلا أي نصيحة طبية.
    MoreTool(
      id: 'medications',
      icon: Icons.medication_rounded,
      color: MoreSunny.sage,
      category: MoreCategory.tools,
      keywords: const [
        'دواء',
        'أدوية',
        'جرعة',
        'قياس',
        'تذكير دواء',
        'medication',
        'medicine',
        'dose',
        'pill reminder',
        'measurement',
      ],
      open: (c) => _push(c, const MedicationsScreen()),
    ),
    // قصصي (G3): ركن معرض يدخل السجل فيصل للبحث الشامل
    // والمفضلة/الأخيرة، ويفتح شاشته مباشرة.
    MoreTool(
      id: 'photo_stories',
      icon: Icons.slideshow_rounded,
      color: MoreSunny.ember,
      category: MoreCategory.tools,
      parentId: 'gallery',
      keywords: const [
        'قصصي',
        'عرض شرائح',
        'صور بموسيقى',
        'ذكريات',
        'photo stories',
        'slideshow',
        'photos with music',
        'memories show',
      ],
      open: (c) => _push(c, const PhotoStoriesScreen()),
    ),
    // صانع النغمات (Mu3): ركن موسيقى يدخل السجل كذلك.
    MoreTool(
      id: 'ringtone_maker',
      icon: Icons.ring_volume_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      keywords: const [
        'نغمة',
        'نغمات',
        'رنين',
        'منبه',
        'صوت إشعار',
        'ringtone',
        'ringtone maker',
        'alarm sound',
        'notification sound',
      ],
      open: (c) => _push(c, const RingtoneMakerScreen()),
    ),
    // استوديو التدريب (Mu1): ركن موسيقى يدخل السجل فيصل للبحث
    // الشامل والمفضلة/الأخيرة، ويفتح شاشته مباشرة.
    MoreTool(
      id: 'practice_studio',
      icon: Icons.repeat_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.tools,
      parentId: 'voice_studio',
      keywords: const [
        'تدريب',
        'استوديو التدريب',
        'تكرار مقطع',
        'مترونوم',
        'إبطاء',
        'حفظ أناشيد',
        'practice studio',
        'a-b loop',
        'loop section',
        'metronome',
        'slow down',
      ],
      open: (c) => _push(c, const PracticeStudioScreen()),
    ),
    // مكتب التفريغ اليدوي (Mu5): تفريغ بيد المستخدم صراحة،
    // بلا تفريغ تلقائي مدّعى.
    MoreTool(
      id: 'transcript_desk',
      icon: Icons.subtitles_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      parentId: 'voice_studio',
      keywords: const [
        'تفريغ',
        'مكتب التفريغ',
        'تفريغ يدوي',
        'ختم زمني',
        'srt',
        'transcript',
        'transcribe',
        'transcription',
        'timestamps',
        'subtitles',
      ],
      open: (c) => _push(c, const TranscriptDeskScreen()),
    ),
    // «لوحتي» (Mo5): بلاطات حالة حية قراءة فقط من الأقسام الأربعة
    // بترتيب المستخدم؛ تدخل السجل فيصلها البحث الشامل والمفضلة/
    // الأخيرة، وترتيب بلاطاتها يدخل النسخة الاحتياطية (قرار موثّق
    // في dashboard_tiles.dart).
    MoreTool(
      id: 'dashboard',
      icon: Icons.dashboard_customize_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.tools,
      parentId: 'more_home',
      keywords: const [
        'لوحتي',
        'لوحة',
        'بلاطات',
        'ملخص اليوم',
        'dashboard',
        'tiles',
        'today summary',
        'overview',
      ],
      open: (c) => _push(c, const DashboardScreen()),
    ),
    // «مصروفاتي» (Mo1): قيود وميزانية على الجهاز، حمولة حساسة
    // اختيارية في النسخة المشفّرة فقط (قرارها في expenses.dart).
    MoreTool(
      id: 'expenses',
      icon: Icons.account_balance_wallet_rounded,
      color: MoreSunny.sageDeep,
      category: MoreCategory.tools,
      keywords: const [
        'مصروفاتي',
        'مصاريف',
        'مصروف',
        'دخل',
        'ميزانية',
        'فلوس',
        'expenses',
        'expense tracker',
        'income',
        'budget',
        'money',
      ],
      open: (c) => _push(c, const ExpensesScreen()),
    ),
    // «ألبومي الخاص» (G5): ركن معرض يفتح فئته المقفلة مباشرة؛
    // إخفاء داخل التطبيق خلف بصمة الجهاز، لا تشفير (قراره في
    // gallery_private_album.dart).
    MoreTool(
      id: 'private_album',
      icon: Icons.lock_rounded,
      color: MoreSunny.mutedLight,
      category: MoreCategory.tools,
      keywords: const [
        'ألبومي الخاص',
        'صور مخفية',
        'إخفاء صور',
        'ألبوم خاص',
        'قفل الصور',
        'private album',
        'hidden photos',
        'hide photos',
        'photo vault',
      ],
      open: (c) => _push(c, const GalleryScreen(initialCategoryIndex: 12)),
    ),
    // «ماسح المستندات» (Mo2): قص يدوي بأركان ومنظور وتحسين
    // تباين وحفظ PDF، بحزم قائمة وبلا OCR/كشف حواف مُدّعى.
    // بياناته الوصفية تدخل النسخة والملفات لا (قرار موثّق في
    // document_scanner.dart).
    MoreTool(
      id: 'document_scanner',
      icon: Icons.document_scanner_rounded,
      color: MoreSunny.goldDeep,
      category: MoreCategory.tools,
      keywords: const [
        'ماسح',
        'مستندات',
        'مسح',
        'pdf',
        'قص',
        'أوراق',
        'scanner',
        'document scanner',
        'scan',
        'crop',
        'papers',
      ],
      open: (c) => _push(c, const DocumentScannerScreen()),
    ),
    // «صندوق الوارد» (Mo3): مشاركة من تطبيقات أخرى إلى الثعلب
    // وتنظيمها؛ بلا جلب محتوى روابط، وفتح آمن مصنّف كقارئ QR.
    // عناصره النصية تدخل النسخة والصور ملفات لا (قرار موثّق في
    // share_inbox.dart).
    MoreTool(
      id: 'share_inbox',
      icon: Icons.inbox_rounded,
      color: MoreSunny.ember,
      category: MoreCategory.tools,
      parentId: 'sharing',
      keywords: const [
        'صندوق الوارد',
        'مشاركة',
        'لاحقا',
        'روابط محفوظة',
        'وارد',
        'inbox',
        'share',
        'read later',
        'saved links',
        'later',
      ],
      open: (c) => _push(c, const ShareInboxScreen()),
    ),
  ];

  static MoreTool? byId(String id) {
    for (final t in all) {
      if (t.id == id) {
        return t;
      }
    }
    return null;
  }

  static List<MoreTool> get modules => all.where((t) => t.isModule).toList();

  /// أدوات شبكة «المزيد»: غير المدمجة داخل مضيف فقط. المدمجة
  /// ([MoreTool.parentId]) تبقى في [all] للبحث والمفضلة والأخيرة.
  static List<MoreTool> get tools =>
      all.where((t) => !t.isModule && t.isTopLevel).toList();

  /// الأركان المدمجة داخل مضيف بعينه، بترتيب السجل.
  static List<MoreTool> childrenOf(String parentId) =>
      all.where((t) => t.parentId == parentId).toList();
}
