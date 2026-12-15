import 'dart:async';


// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../core/app_routes.dart';
import '../../core/arabic_text.dart';
import '../../l10n/app_localizations.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'utilities/qr_screen.dart';
import 'utilities/quick_utilities.dart';
import '../../core/theme.dart';

/// تصنيفات قسم «المزيد»؛ الاسم بلغة الواجهة من [labelFor].
enum MoreCategory {
  gis(Icons.public_rounded),
  tools(Icons.handyman_rounded),
  faith(Icons.mosque_rounded);

  final IconData icon;
  const MoreCategory(this.icon);

  String labelFor(AppLocalizations l10n) => switch (this) {
        MoreCategory.gis => l10n.moreCategoryGis,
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
    this.keywords = const [],
  })  : _titleOverride = title,
        _subtitleOverride = subtitle;

  bool get isModule => category == null;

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
      id: 'focus',
      icon: Icons.timer_rounded,
      color: const Color(0xFF0D9488),
      keywords: const ['بومودورو', 'تركيز', 'مؤقت', 'pomodoro', 'timer'],
      open: (c) => AppRoutes.push(c, AppRoute.pomodoro),
    ),
    MoreTool(
      id: 'habits',
      icon: Icons.checklist_rounded,
      color: const Color(0xFF2563EB),
      keywords: const ['عادات', 'مهام', 'التزام', 'habit', 'habits', 'tasks'],
      open: (c) => AppRoutes.push(c, AppRoute.habits),
    ),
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
      id: 'vault',
      icon: Icons.enhanced_encryption_rounded,
      color: const Color(0xFF6D28D9),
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
    MoreTool(
      id: 'age',
      icon: Icons.cake_rounded,
      color: const Color(0xFFD97706),
      category: MoreCategory.tools,
      keywords: const ['عمر', 'ميلاد', 'تاريخ', 'age', 'birthday', 'birth'],
      open: (c) async => QuickUtilitiesSheet.showAgeCalculator(c),
    ),
    MoreTool(
      id: 'password',
      icon: Icons.password_rounded,
      color: const Color(0xFF7C3AED),
      category: MoreCategory.tools,
      keywords: const ['باسورد', 'password', 'أمان', 'generator', 'security'],
      open: (c) async => QuickUtilitiesSheet.showPasswordGenerator(c),
    ),
    MoreTool(
      id: 'qr',
      icon: Icons.qr_code_2_rounded,
      color: const Color(0xFF111827),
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


    // ---------- إسلاميات ----------
    // ألبومات المعرض الذكية (G1): ركن معرض، لكنه يدخل السجل مثل
    // أركان رفيق أعلاه فيصل للبحث الشامل والمفضلة/الأخيرة، ويفتح
    // المعرض على فئته مباشرة.
    // «دفتر دعائي» (R5): ركن رفيق يدخل السجل فيصل للبحث الشامل
    // والمفضلة/الأخيرة كأركان رفيق أعلاه.
    // «أدويتي» (Mo4): تذكير فقط بلا أي نصيحة طبية.
    // قصصي (G3): ركن معرض يدخل السجل فيصل للبحث الشامل
    // والمفضلة/الأخيرة، ويفتح شاشته مباشرة.
    // صانع النغمات (Mu3): ركن موسيقى يدخل السجل كذلك.
    // استوديو التدريب (Mu1): ركن موسيقى يدخل السجل فيصل للبحث
    // الشامل والمفضلة/الأخيرة، ويفتح شاشته مباشرة.
    // مكتب التفريغ اليدوي (Mu5): تفريغ بيد المستخدم صراحة،
    // بلا تفريغ تلقائي مدّعى.
    // «لوحتي» (Mo5): بلاطات حالة حية قراءة فقط من الأقسام الأربعة
    // بترتيب المستخدم؛ تدخل السجل فيصلها البحث الشامل والمفضلة/
    // الأخيرة، وترتيب بلاطاتها يدخل النسخة الاحتياطية (قرار موثّق
    // في dashboard_tiles.dart).
    // «مصروفاتي» (Mo1): قيود وميزانية على الجهاز، حمولة حساسة
    // اختيارية في النسخة المشفّرة فقط (قرارها في expenses.dart).
    // «ألبومي الخاص» (G5): ركن معرض يفتح فئته المقفلة مباشرة؛
    // إخفاء داخل التطبيق خلف بصمة الجهاز، لا تشفير (قراره في
    // gallery_private_album.dart).
    // «ماسح المستندات» (Mo2): قص يدوي بأركان ومنظور وتحسين
    // تباين وحفظ PDF، بحزم قائمة وبلا OCR/كشف حواف مُدّعى.
    // بياناته الوصفية تدخل النسخة والملفات لا (قرار موثّق في
    // document_scanner.dart).
    // «صندوق الوارد» (Mo3): مشاركة من تطبيقات أخرى إلى الثعلب
    // وتنظيمها؛ بلا جلب محتوى روابط، وفتح آمن مصنّف كقارئ QR.
    // عناصره النصية تدخل النسخة والصور ملفات لا (قرار موثّق في
    // share_inbox.dart).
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
  static List<MoreTool> get tools => all.where((t) => !t.isModule).toList();
}
