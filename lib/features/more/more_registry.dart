import 'dart:async';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../core/app_routes.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../music/music_studio_screen.dart';
import 'system/report_problem.dart';
import 'utilities/gis_tools.dart';
import 'utilities/qr_reader_screen.dart';
import 'utilities/qr_screen.dart';
import 'utilities/quick_utilities.dart';
import '../../core/theme.dart';

/// تصنيفات قسم «المزيد».
enum MoreCategory {
  gis('المساحة و GIS', Icons.public_rounded),
  tools('أدوات عامة', Icons.handyman_rounded),
  faith('إسلاميات', Icons.mosque_rounded);

  final String label;
  final IconData icon;
  const MoreCategory(this.label, this.icon);
}

/// عنصر واحد (أداة أو وحدة كبيرة) في سجل «المزيد».
class MoreTool {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final MoreCategory? category; // null = وحدة كبيرة (Bento)
  final List<String> keywords;
  final FutureOr<void> Function(BuildContext context) open;

  const MoreTool({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.open,
    this.category,
    this.keywords = const [],
  });

  bool get isModule => category == null;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return true;
    }
    if (title.toLowerCase().contains(q) || subtitle.toLowerCase().contains(q)) {
      return true;
    }
    return keywords.any((k) => k.toLowerCase().contains(q));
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
      title: 'ركن الطلاب',
      subtitle: 'أهداف، جدول، وحاسبة GPA',
      icon: Icons.school_rounded,
      color: ThalabTheme.foxOrange,
      keywords: const ['دراسة', 'مواد', 'معدل', 'gpa', 'جدول', 'مذاكرة'],
      open: (c) => AppRoutes.push(c, AppRoute.studentHub),
    ),
    MoreTool(
      id: 'focus',
      title: 'واحة التركيز',
      subtitle: 'بومودورو وأصوات محيطية',
      icon: Icons.timer_rounded,
      color: const Color(0xFF0D9488),
      keywords: const ['بومودورو', 'تركيز', 'مؤقت', 'pomodoro', 'timer'],
      open: (c) => AppRoutes.push(c, AppRoute.pomodoro),
    ),
    MoreTool(
      id: 'habits',
      title: 'متتبع العادات',
      subtitle: 'مربوط بالقرآن والأذكار والتركيز',
      icon: Icons.checklist_rounded,
      color: const Color(0xFF2563EB),
      keywords: const ['عادات', 'مهام', 'التزام', 'habit'],
      open: (c) => AppRoutes.push(c, AppRoute.habits),
    ),
    // خزنة واحدة فقط: الملاحظات والحسابات والكبسولات من القديمة + الصور
    // والملفات والمجلدات، كلها تحت رقم سري واحد من 6 أرقام.
    MoreTool(
      id: 'vault',
      title: 'الخزنة',
      subtitle: 'ملاحظات وصور وملفات وكبسولات — رقم سري واحد',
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
      ],
      open: (c) => AppRoutes.push(c, AppRoute.vault2),
    ),

    // ---------- المساحة و GIS ----------
    MoreTool(
      id: 'units',
      title: 'المساحة والوحدات',
      subtitle: 'فدان، قيراط، سهم، هكتار وأكثر',
      icon: Icons.square_foot_rounded,
      color: const Color(0xFF16A34A),
      category: MoreCategory.gis,
      keywords: const [
        'فدان',
        'قيراط',
        'سهم',
        'متر',
        'تحويل',
        'وحدات',
        'مساحة',
      ],
      open: (c) async => QuickUtilitiesSheet.showUnitConverter(c),
    ),
    MoreTool(
      id: 'coords',
      title: 'إحداثيات GIS',
      subtitle: 'درجات عشرية ⇄ درجة/دقيقة/ثانية',
      icon: Icons.explore_rounded,
      color: const Color(0xFF0284C7),
      category: MoreCategory.gis,
      keywords: const [
        'إحداثيات',
        'درجات',
        'خط طول',
        'دائرة عرض',
        'dms',
        'dd',
        'gis',
      ],
      open: (c) async => QuickUtilitiesSheet.showCoordConverter(c),
    ),

    MoreTool(
      id: 'utm',
      title: 'UTM ⇄ إحداثيات',
      subtitle: 'Lat/Lon وUTM على مرجع WGS84',
      icon: Icons.grid_on_rounded,
      color: const Color(0xFF0E7490),
      category: MoreCategory.gis,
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
      title: 'المسافة والاتجاه',
      subtitle: 'سمت، مسافة، واتجاه ربعي',
      icon: Icons.straighten_rounded,
      color: const Color(0xFF9333EA),
      category: MoreCategory.gis,
      keywords: const [
        'سمت',
        'azimuth',
        'bearing',
        'مسافة',
        'اتجاه',
        'traverse',
      ],
      open: (c) async => GisTools.showBearingDistance(c),
    ),
    MoreTool(
      id: 'polygon_area',
      title: 'مساحة قطعة أرض',
      subtitle: 'من الإحداثيات: م² وفدان، مشاريع وتصدير CSV/GPX',
      icon: Icons.crop_square_rounded,
      color: const Color(0xFF65A30D),
      category: MoreCategory.gis,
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
      ],
      open: (c) async => GisTools.showPolygonArea(c),
    ),
    MoreTool(
      id: 'leveling',
      title: 'جدول الميزانية',
      subtitle: 'مناسيب BS/FS بطريقة HI',
      icon: Icons.height_rounded,
      color: const Color(0xFFEA580C),
      category: MoreCategory.gis,
      keywords: const [
        'ميزانية',
        'مناسيب',
        'leveling',
        'bs',
        'fs',
        'منسوب',
        'ارتفاع',
      ],
      open: (c) async => GisTools.showLeveling(c),
    ),
    MoreTool(
      id: 'scale',
      title: 'مقياس الرسم',
      subtitle: 'طول ومساحة الخريطة ⇄ الطبيعة',
      icon: Icons.map_rounded,
      color: const Color(0xFF0891B2),
      category: MoreCategory.gis,
      keywords: const ['مقياس', 'scale', 'خريطة', 'رسم'],
      open: (c) async => GisTools.showScale(c),
    ),

    // ---------- أدوات عامة ----------
    MoreTool(
      id: 'report_problem',
      title: 'بلّغ عن مشكلة',
      subtitle: 'اكتب اللي حصل وابعت السجل معاه',
      icon: Icons.report_problem_rounded,
      color: const Color(0xFFD97706),
      category: MoreCategory.tools,
      keywords: const ['بلاغ', 'مشكلة', 'شكوى', 'report', 'feedback'],
      open: (c) async => showReportProblemSheet(c),
    ),
    MoreTool(
      id: 'error_log',
      title: 'سجل الأخطاء',
      subtitle: 'آخر الأخطاء على الجهاز ومشاركتها',
      icon: Icons.bug_report_rounded,
      color: const Color(0xFFBE123C),
      category: MoreCategory.tools,
      keywords: const ['خطأ', 'أخطاء', 'سجل', 'مشكلة', 'bug', 'error', 'crash'],
      open: (c) => AppRoutes.push(c, AppRoute.errorLog),
    ),
    MoreTool(
      id: 'voice_studio',
      title: 'استوديو الصوت',
      subtitle: 'تسجيل وقص وتصدير',
      icon: Icons.mic_rounded,
      color: const Color(0xFF0D9488),
      category: MoreCategory.tools,
      keywords: const ['تسجيل', 'صوت', 'مسجل', 'recorder'],
      open: (c) => _push(c, const MusicStudioScreen(initialTabIndex: 4)),
    ),
    MoreTool(
      id: 'age',
      title: 'حاسبة العمر',
      subtitle: 'عمرك بالسنة والشهر واليوم',
      icon: Icons.cake_rounded,
      color: const Color(0xFFD97706),
      category: MoreCategory.tools,
      keywords: const ['عمر', 'ميلاد', 'تاريخ'],
      open: (c) async => QuickUtilitiesSheet.showAgeCalculator(c),
    ),
    MoreTool(
      id: 'password',
      title: 'كلمات المرور',
      subtitle: 'مولّد كلمات قوية',
      icon: Icons.password_rounded,
      color: const Color(0xFF7C3AED),
      category: MoreCategory.tools,
      keywords: const ['باسورد', 'password', 'أمان'],
      open: (c) async => QuickUtilitiesSheet.showPasswordGenerator(c),
    ),
    MoreTool(
      id: 'text',
      title: 'محلل النصوص',
      subtitle: 'كلمات وأحرف وزمن القراءة',
      icon: Icons.text_fields_rounded,
      color: const Color(0xFFDB2777),
      category: MoreCategory.tools,
      keywords: const ['نص', 'كلمات', 'أحرف'],
      open: (c) async => QuickUtilitiesSheet.showTextAnalyzer(c),
    ),
    MoreTool(
      id: 'percent',
      title: 'حاسبة النسبة المئوية',
      subtitle: '٪ من قيمة، جزء من كل، ونسبة التغيّر',
      icon: Icons.percent_rounded,
      color: const Color(0xFF0891B2),
      category: MoreCategory.tools,
      keywords: const ['نسبة', 'مئوية', 'خصم', 'percent', '%', 'تغير'],
      open: (c) async => QuickUtilitiesSheet.showPercentCalculator(c),
    ),
    MoreTool(
      id: 'date_diff',
      title: 'فرق التواريخ',
      subtitle: 'الأيام بين تاريخين وإضافة أيام لتاريخ',
      icon: Icons.date_range_rounded,
      color: const Color(0xFF65A30D),
      category: MoreCategory.tools,
      keywords: const ['تاريخ', 'فرق', 'أيام', 'موعد', 'date', 'days'],
      open: (c) async => QuickUtilitiesSheet.showDateDiffCalculator(c),
    ),

    MoreTool(
      id: 'qr',
      title: 'منشئ رمز QR',
      subtitle: 'نص ورابط وواي فاي وجهة اتصال — على جهازك',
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

    MoreTool(
      id: 'qr-reader',
      title: 'قارئ رمز QR',
      subtitle: 'الصق محتوى رمز وحلّله بأمان قبل فتحه',
      icon: Icons.qr_code_scanner_rounded,
      color: const Color(0xFF374151),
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
      title: 'النسخ الاحتياطي',
      subtitle: 'تصدير واستعادة بياناتك (من غير الخزنة)',
      icon: Icons.cloud_sync_rounded,
      color: const Color(0xFF0284C7),
      category: MoreCategory.tools,
      keywords: const ['نسخ', 'احتياطي', 'استعادة', 'backup', 'json', 'تصدير'],
      open: (c) => AppRoutes.push(c, AppRoute.backup),
    ),

    // ---------- إسلاميات ----------
    MoreTool(
      id: 'zakat',
      title: 'حاسبة الزكاة',
      subtitle: 'النصاب والمبلغ المستحق',
      icon: Icons.volunteer_activism_rounded,
      color: const Color(0xFF0F766E),
      category: MoreCategory.faith,
      keywords: const [
        'زكاة',
        'نصاب',
        'ذهب',
        'فضة',
        'مال',
        'zakat',
        'nisab',
        'silver'
      ],
      open: (c) async => QuickUtilitiesSheet.showZakatCalculator(c),
    ),
    MoreTool(
      id: 'adhkar',
      title: 'الأذكار',
      subtitle: 'الصباح والمساء ومختارات من حصن المسلم والمفضلة',
      icon: Icons.auto_stories_rounded,
      color: const Color(0xFFB45309),
      category: MoreCategory.faith,
      keywords: const ['أذكار', 'صباح', 'مساء', 'دعاء', 'حصن', 'مفضلة'],
      open: (c) => AppRoutes.push(c, AppRoute.adhkar),
    ),
    MoreTool(
      id: 'tasbih',
      title: 'السبحة',
      subtitle: 'عدّاد تسبيح بالاهتزاز',
      icon: Icons.fingerprint_rounded,
      color: const Color(0xFF4F46E5),
      category: MoreCategory.faith,
      keywords: const ['تسبيح', 'سبحة', 'ذكر'],
      open: (c) => AppRoutes.push(c, AppRoute.tasbih),
    ),
    MoreTool(
      id: 'qibla',
      title: 'القبلة',
      subtitle: 'بوصلة اتجاه القبلة',
      icon: Icons.navigation_rounded,
      color: const Color(0xFF0369A1),
      category: MoreCategory.faith,
      keywords: const ['قبلة', 'بوصلة', 'اتجاه'],
      open: (c) => AppRoutes.push(c, AppRoute.qibla),
    ),
    MoreTool(
      id: 'quran',
      title: 'ورد القرآن',
      subtitle: 'المصحف والختمة',
      icon: Icons.menu_book_rounded,
      color: const Color(0xFF15803D),
      category: MoreCategory.faith,
      keywords: const ['قرآن', 'مصحف', 'ختمة', 'ورد'],
      open: (c) => AppRoutes.push(c, AppRoute.quran),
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
  static List<MoreTool> get tools => all.where((t) => !t.isModule).toList();
}
