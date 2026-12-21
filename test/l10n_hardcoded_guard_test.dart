// حارس التوطين (U0): يمنع رجوع عربية صلبة في واجهة الملفات
// المستخرجة إلى ARB (الأساس المشترك + سجل/مركز «المزيد» + البحث
// الشامل + الخزنة U2 + المواقيت U3 + المصحف U4 + رفيق U5 +
// المعرض U7). أي نص
// الشامل + الخزنة U2 + المواقيت U3 + المصحف U4 + رفيق U5:
// هجري/رمضان/أذكار/قبلة/سبحة/رئيسية رفيق + إشعارات U6). أي نص
// واجهة جديد يروح ARB عربي+إنجليزي معًا. الخزنة القديمة حُذفت
// نهائيًا (جيب الثعلب السري بدلها) فلا ملف خارج القائمة.
//
// قائمة السماح المقصودة فقط:
// - كلمات بحث سجل «المزيد» (keywords): عربية وإنجليزية بالتصميم
//   حتى يعمل البحث باللغتين مهما كانت لغة الواجهة.
// - نمط تنقيح سجل الأخطاء: أسماء الحقول الحساسة العربية التي
//   تُحذف من النصوص المسجلة، لا نص واجهة.
// - أسماء المدن/البلدان العربية في بيانات المدن الأوفلاين (U3):
//   بيانات قانونية تُحفظ كما هي، ولها أسماء إنجليزية للعرض/البحث.
// - قيمتا `saved_loc_mode` المخزّنتان تاريخيًا (U3): قيم تخزين
//   لا نصوص واجهة، تغييرها يكسر قراءة البيانات القديمة.
// - تطبيع بحث المصحف وأرقامه المشرقية: حروف تُقارن/تُحوَّل، لا
//   نص واجهة. أسماء السور ونص الآيات يأتيان من بيانات المصحف.
// - مدن القبلة السريعة العربية (U5): تسميات قانونية تُحفظ كما هي،
//   ولها أسماء إنجليزية للعرض — نفس نمط مدن الأوفلاين في U3.
// - أذكار السبحة الافتراضية وبادئة البسملة في قارئ الأذكار (U5):
//   نصوص دينية تبقى عربية في الواجهتين، والبسملة كشف لا عرض.
// - نمط تسمية GPS المحفوظة في resolveLocationLabel (U5): يطابق
//   تسميات مخزّنة قديمة ليعيد صياغتها بلغة الواجهة، لا نص واجهة.
// - كلمات بحث المعرض ثنائية اللغة (gallery_filter): شهور ونوع/
//   اتجاه/مفضلة/لقطة/اليوم عربي+إنجليزي بالتصميم حتى يعمل البحث
//   باللغتين مهما كانت لغة الواجهة، وكشف لقطات الشاشة من عنوان
//   الملف («لقطة»)، وفواصل الوسوم ولاحقة «نسخة» في gallery_organize
//   (تطبيع أسماء ملفات، لا نص واجهة).
// المحتوى الديني (نصوص الأذكار وعناوين أقسامها وأسماء السور)
// خارج هذه الملفات أصلًا ولا يُترجم؛ يأتي من ملفات بياناته.

import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/locale_controller.dart';
import 'package:thalab_app/core/locale_format.dart';
import 'package:thalab_app/core/vault2_models.dart';
import 'package:thalab_app/core/vault2_search.dart';
import 'package:thalab_app/features/more/vault2/vault2_helpers.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// الملفات المستخرجة بالكامل في U0+U1+U2؛ تُضاف إليها ملفات كل
import 'package:adhan/adhan.dart';
import 'package:thalab_app/core/location_places.dart';
import 'package:thalab_app/features/rafiq/prayer_times_ui.dart';

import 'support/lib_source.dart';

/// الملفات المستخرجة بالكامل؛ تُضاف إليها ملفات كل
/// وحدة توطين لاحقة عند استخراجها.
const _extractedFiles = [
  'lib/core/locale_format.dart',
  'lib/core/ui_kit.dart',
  'lib/core/theme.dart',
  'lib/core/prayer_settings.dart',
  'lib/core/prayer_calc.dart',
  'lib/core/adhan_sounds.dart',
  'lib/core/error_log.dart',
  'lib/core/thalab_hub_service.dart',
  'lib/core/hub_service_backup.dart',
  'lib/core/hub_service_load.dart',
  'lib/core/hub_service_progress.dart',
  'lib/main.dart',
  'lib/widgets/floating_nav_bar.dart',
  'lib/widgets/quick_actions_sheet.dart',
  'lib/features/more/more_registry.dart',
  'lib/features/more/more_hub_screen.dart',
  'lib/features/more/more_hub_widgets.dart',
  'lib/features/more/sadaqah_screen.dart',
  'lib/features/more/quick_notes_screen.dart',
  // G4: لوحاتي موطّنة من اليوم الأول.
  'lib/features/media/gallery_collage.dart',
  'lib/features/media/gallery_collage_screen.dart',
  // جيب الثعلب السري (القديمة محذوفة): شاشة وأجزاؤها + مساعدات +
  // منتقي + نماذج/مخزن/بحث.
  'lib/features/more/vault2/vault2_screen.dart',
  'lib/features/more/vault2/vault2_lock_part.dart',
  'lib/features/more/vault2/vault2_lock_view_part.dart',
  'lib/features/more/vault2/vault2_browse_part.dart',
  'lib/features/more/vault2/vault2_actions_part.dart',
  'lib/features/more/vault2/vault2_lists_part.dart',
  'lib/features/more/vault2/vault2_helpers.dart',
  'lib/features/more/vault2/vault2_picker.dart',
  'lib/core/vault2_models.dart',
  'lib/core/vault2_store.dart',
  'lib/core/vault2_search.dart',
  'lib/core/vault2_crypto.dart',
  // U3: مواقيت الصلاة والموقع والمدن.
  'lib/features/rafiq/prayer_times_screen.dart',
  'lib/features/rafiq/prayer_times_location.dart',
  'lib/features/rafiq/prayer_times_cards.dart',
  'lib/features/rafiq/prayer_times_prayer_card.dart',
  'lib/features/rafiq/prayer_times_settings_sheet.dart',
  'lib/features/rafiq/prayer_times_widget_prefs.dart',
  'lib/features/rafiq/prayer_times_nawafil.dart',
  'lib/features/rafiq/prayer_times_ui.dart',
  'lib/features/rafiq/prayer_location_sheet.dart',
  'lib/core/location_places.dart',
  // U4: المصحف وقارئه وبحثه.
  'lib/features/rafiq/quran_screen.dart',
  'lib/features/rafiq/quran_reader.dart',
  'lib/features/rafiq/quran_reader_logic.dart',
  'lib/features/rafiq/quran_reader_verse_sheet.dart',
  'lib/features/rafiq/quran_reader_share.dart',
  'lib/features/rafiq/quran_reader_index.dart',
  'lib/features/rafiq/quran_reader_settings.dart',
  'lib/features/rafiq/quran_reader_page.dart',
  'lib/features/rafiq/quran_reader_search.dart',
  'lib/features/rafiq/quran_khatma.dart',
  'lib/features/rafiq/quran_reader_marks.dart',
  'lib/features/rafiq/quran_mushaf_data.dart',
  // U5: الهجري ورمضان والأذكار والقبلة والسبحة ورئيسية رفيق.
  'lib/features/rafiq/hijri_events_screen.dart',
  'lib/features/rafiq/hijri_logic.dart',
  'lib/features/rafiq/hijri_settings.dart',
  'lib/features/rafiq/hijri_day_details.dart',
  'lib/features/rafiq/hijri_events_list.dart',
  'lib/features/rafiq/hijri_calendar_tab.dart',
  'lib/features/rafiq/hijri_converter.dart',
  'lib/features/rafiq/ramadan_mode_screen.dart',
  'lib/features/rafiq/ramadan_logic.dart',
  'lib/features/rafiq/ramadan_gate.dart',
  'lib/features/rafiq/ramadan_full.dart',
  'lib/features/rafiq/ramadan_crescent.dart',
  'lib/features/rafiq/ramadan_day.dart',
  'lib/features/rafiq/ramadan_khatma.dart',
  'lib/features/rafiq/ramadan_lastten.dart',
  'lib/features/rafiq/ramadan_timetable.dart',
  'lib/features/rafiq/adhkar_hub_screen.dart',
  'lib/features/rafiq/adhkar_reader_screen.dart',
  'lib/features/rafiq/qibla_screen.dart',
  'lib/features/rafiq/tasbih_screen.dart',
  'lib/features/rafiq/rafiqi_screen.dart',
  'lib/features/rafiq/adhkar_scene.dart',
  'lib/features/rafiq/rafiq_tab.dart',
  'lib/features/rafiq/rafiq_tab_logic.dart',
  'lib/features/rafiq/rafiq_tab_doors.dart',
  'lib/features/rafiq/rafiq_tab_rail.dart',
  'lib/features/rafiq/rafiq_tab_painters.dart',
  // U7: المعرض كاملًا (شاشة/عارض/محرر صورة/استوديو فيديو/سلة/
  // تجميع/فلترة/تنظيم/مكررات/مصغّرات).
  'lib/features/media/gallery_screen.dart',
  'lib/features/media/gallery_screen_appbar.dart',
  'lib/features/media/gallery_screen_chrome.dart',
  'lib/features/media/gallery_screen_data.dart',
  'lib/features/media/gallery_screen_load.dart',
  'lib/features/media/gallery_screen_organize.dart',
  'lib/features/media/gallery_screen_selection.dart',
  'lib/features/media/gallery_screen_sheets.dart',
  'lib/features/media/gallery_screen_sections.dart',
  'lib/features/media/media_viewer_screen.dart',
  'lib/features/media/media_viewer_actions.dart',
  'lib/features/media/media_viewer_chrome.dart',
  'lib/features/media/media_viewer_crop_frame.dart',
  'lib/features/media/media_viewer_video_page.dart',
  'lib/features/media/media_viewer_zoom_page.dart',
  'lib/features/media/photo_editor_screen.dart',
  'lib/features/media/photo_editor_draw.dart',
  'lib/features/media/photo_editor_painters.dart',
  'lib/features/media/photo_editor_preview.dart',
  'lib/features/media/photo_editor_save.dart',
  'lib/features/media/photo_editor_text_dialog.dart',
  'lib/features/media/photo_editor_tools.dart',
  'lib/features/media/photo_editor_logic.dart',
  'lib/features/media/pro_video_studio.dart',
  'lib/features/media/video_studio_logic.dart',
  'lib/features/media/gallery_trash_screen.dart',
  'lib/features/media/gallery_trash.dart',
  'lib/features/media/gallery_grid.dart',
  'lib/features/media/gallery_grouping.dart',
  'lib/features/media/gallery_filter.dart',
  'lib/features/media/gallery_organize.dart',
  'lib/features/media/gallery_dupes.dart',
  'lib/features/media/media_file_info.dart',
  'lib/features/media/media_thumb_cache.dart',
  'lib/features/media/media_events.dart',
  // Mu4: محطة مكتبتي وُلدت موطّنة من اليوم الأول.
  'lib/features/music/library_radio.dart',
  'lib/features/music/library_radio_view.dart',
  // U6: إشعارات رفيق ومركزها (أسماء المؤذنين من كتالوج الأذان).
  'lib/core/rafiq_notifications_service.dart',
  'lib/core/rafiq_notifications_platform.dart',
  'lib/core/rafiq_notifications_resync.dart',
  'lib/core/rafiq_notifications_schedule.dart',
  'lib/core/rafiq_notifications_native.dart',
  'lib/core/rafiq_notifications_sync.dart',
  'lib/core/rafiq_notifications_extras.dart',
  'lib/core/rafiq_notifications_capsule.dart',
  'lib/core/rafiq_notifications_restore.dart',
  'lib/features/rafiq/notifications_hub_screen.dart',
  'lib/features/rafiq/notifications_hub_load.dart',
  'lib/features/rafiq/notifications_hub_sounds.dart',
  'lib/features/rafiq/notifications_hub_widgets.dart',
  'lib/features/rafiq/notifications_hub_status.dart',
  'lib/features/rafiq/notifications_hub_prayers.dart',
  'lib/features/rafiq/notifications_hub_prayer_sheet.dart',
  'lib/features/rafiq/notifications_hub_reminders.dart',
  'lib/features/rafiq/notifications_hub_quiet.dart',
  // U8أ: أوراق الموسيقى والاستوديو والمشغّل الكامل.
  'lib/features/music/music_sheets.dart',
  'lib/features/music/music_sheets_track_menu.dart',
  'lib/features/music/music_sheets_trimmer.dart',
  'lib/features/music/music_sheets_rename.dart',
  'lib/features/music/music_sheets_track_info.dart',
  'lib/features/music/music_sheets_playlist.dart',
  'lib/features/music/music_sheets_sleep_relax.dart',
  'lib/features/music/music_sheets_queue.dart',
  'lib/features/music/music_sheets_player.dart',
  'lib/features/music/music_studio_screen.dart',
  'lib/features/music/music_studio_build.dart',
  'lib/features/music/music_studio_data.dart',
  'lib/features/music/music_studio_entries.dart',
  'lib/features/music/music_studio_lists.dart',
  'lib/features/music/music_studio_player.dart',
  'lib/features/music/music_studio_widgets.dart',
  // U8ب: المسجل والنماذج والمتحكم والقاصّ (انظر قائمة السماح).
  'lib/features/music/voice_recorder_screen.dart',
  'lib/features/music/music_models.dart',
  'lib/features/music/music_controller.dart',
  'lib/features/music/music_controller_eq.dart',
  'lib/features/music/music_controller_library.dart',
  'lib/features/music/music_controller_playback.dart',
  'lib/features/music/music_controller_queue.dart',
  'lib/features/music/music_controller_playlists.dart',
  'lib/features/music/music_controller_longshelf.dart',
  'lib/features/music/music_controller_tracks.dart',
  'lib/features/music/music_controller_sleep.dart',
  'lib/features/music/music_controller_stats.dart',
  'lib/features/music/music_controller_media.dart',
  'lib/features/music/m3u_playlist.dart',
  'lib/features/music/audio_trimmer_screen.dart',
  'lib/features/music/audio_trim_logic.dart',
  'lib/features/music/audio_channel_hub.dart',
  // U9أ: الأدوات السريعة (رموز وحدات ثابتة والعرض من ARB).
  'lib/features/more/utilities/quick_tool_bodies.dart',
  'lib/features/more/utilities/quick_tool_bodies_text.dart',
  'lib/features/more/utilities/quick_tools_math.dart',
  'lib/features/more/utilities/quick_utilities.dart',
  // U9ب: الملف الشخصي والتراخيص والنسخ الاحتياطي.
  'lib/features/more/system/profile_and_settings.dart',
  'lib/features/more/licenses_screen.dart',
  'lib/features/more/backup/backup_screen.dart',
  'lib/core/backup_crypto.dart',
  // U10: المشترك المتبقي (ملاحظات إصدار من ARB، وملفات بيانات/تطبيع/
  // كلمات بحث مقصودة بقائمة السماح أدناه).
  'lib/core/release_notes.dart',
  'lib/core/study_habits_logic.dart',
  'lib/core/arabic_text.dart',
  'lib/core/user_gender.dart',
  'lib/core/settings_map.dart',
  'lib/features/more/more_registry.dart',
];

/// سلاسل عربية مسموحة حرفيًا (انظر الترويسة).
const _allowlistedLiterals = {
  // مطابقة محتوى السور الثلاث في adhkar_reader_screen.dart:
  // كشف ديني لا نص عرض (الأسماء المعروضة من ARB).
  'قُلْ هُوَ اللَّهُ أَحَدٌ',
  'الْفَلَقِ',
  'النَّاسِ',
  // نمط تنقيح الحقول الحساسة في error_log.dart.
  r'(الرقم السري|كلمة المرور|كلمة السر|رمز التحقق|رمز الدخول)(\s*[:=]?\s*)[^\s،,;]+',
  // قيمتا saved_loc_mode المخزّنتان في location_places.dart.
  'GPS مباشر',
  'أوفلاين',
  // أسماء مدن/بلدان بيانات الأوفلاين في prayer_times_ui.dart.
  'القاهرة',
  'مصر',
  'الجيزة',
  'الإسكندرية',
  'القليوبية (بنها)',
  'الشرقية (الزقازيق)',
  'الدقهلية (المنصورة)',
  'الغربية (طنطا)',
  'المنوفية (شبين الكوم)',
  'البحيرة (دمنهور)',
  'كفر الشيخ',
  'دمياط',
  'بورسعيد',
  'الإسماعيلية',
  'السويس',
  'الفيوم',
  'بني سويف',
  'المنيا',
  'أسيوط',
  'سوهاج',
  'قنا',
  'الأقصر',
  'أسوان',
  'البحر الأحمر (الغردقة)',
  'الوادي الجديد (الخارجة)',
  'مطروح (مرسى مطروح)',
  'شمال سيناء (العريش)',
  'جنوب سيناء (الطور)',
  'مكة المكرمة',
  'السعودية',
  'المدينة المنورة',
  'الرياض',
  'دبي',
  'الإمارات',
  'عمّان',
  'الأردن',
  'الكويت',
  'الدوحة',
  'قطر',
  // وسوم الخزنة القديمة: قيم تخزين عربية في بيانات الملاحظات نفسها،
  // العرض بيتترجم عبر _tagLabel (مرحلة التنظيف).
  'الكل', 'شخصي', 'حسابات', 'دراسة',
  // تطبيع بحث المصحف: فروق همزات/تاء مربوطة تُطوى للمقارنة فقط.
  'أ', 'إ', 'آ', 'ا', 'ى', 'ي', 'ة', 'ه', 'ؤ', 'و', 'ئ',
  // الأرقام المشرقية (تحويل أرقام الآيات) ونطاقها في حقل الانتقال.
  '٠١٢٣٤٥٦٧٨٩',
  '[٠-٩]',
  // مدن القبلة السريعة: تسميات عربية قانونية للحفظ (U5).
  'القاهرة، مصر',
  'الإسكندرية، مصر',
  'الجيزة، مصر',
  'المنصورة، مصر',
  'طنطا، مصر',
  'الزقازيق، مصر',
  'أسيوط، مصر',
  'أسوان، مصر',
  'مكة المكرمة، السعودية',
  'المدينة المنورة، السعودية',
  'الرياض، السعودية',
  'دبي، الإمارات',
  // أذكار السبحة الافتراضية: نصوص دينية تبقى عربية (U5).
  'سُبْحَانَ اللَّهِ',
  'الْحَمْدُ لِلَّهِ',
  'اللَّهُ أَكْبَرُ',
  'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
  'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ',
  'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
  'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
  'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
  // بادئة البسملة لكشفها في قارئ الأذكار، لا نص عرض (U5).
  'بِسْمِ',
  // نمط مطابقة تسمية GPS المحفوظة في prayer_times_ui (U5).
  r'^(?:موقعك الحالي|Your current location) \(([^)]+)\)$',
  // كلمات بحث المعرض ثنائية اللغة في gallery_filter.dart.
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  'لقطة',
  'فيديو مقطع video',
  'صورة صور image photo',
  'طولية عمودية portrait',
  'عرضية أفقية landscape',
  'مربعة square',
  'مفضلة favorite',
  'لقطة شاشة screenshot',
  'تعديلات الثعلب thalab',
  'اليوم today',
  'أمس yesterday',
  // فواصل الوسوم ولاحقة النسخة في gallery_organize.dart.
  r'[,،;؛\n]',
  r'[\s_\-]+(copy|نسخه|نسخة)[\s_\-]*\d*\s*$',
  // تطبيع بحث الموسيقى/M3U: حروف تُطوى للمقارنة فقط (U8ب).
  '[إأآٱ]', 'ٱ',
  // بادئة/بديل اسم ملف التسجيل على القرص: ثابتة عمدًا لأن مفاتيح
  // الفصول والعناوين مشتقة من اسم الملف (U8ب).
  'تسجيل_',
  'تسجيل',
  // مطابقة رسالة خطأ النظام الأصلي في القاصّ، لا نص واجهة (U8ب).
  'غير AAC',
  // علامات ترقيم تقسيم الجمل في محلل النصوص، لا نص واجهة (U9أ).
  r'[.!؟?!۔\n]+',
  // أرقام مشرقية/فارسية وفواصل عربية تُقرأ من إدخال المستخدم (U10).
  '۰۱۲۳۴۵۶۷۸۹', '٫', '٬',
  // أسماء أيام قديمة مخزّنة في الجداول تُرحَّل لرموز ثابتة (U10).
  'السبت', 'الأحد', 'الإثنين', 'الاثنين', 'الثلاثاء', 'الأربعاء',
  'الخميس', 'الجمعة',
  // قيمتا الجنس المخزّنتان تاريخيًا (U10).
  'ذكر', 'أنثى',
};

final _arabic = RegExp(r'[\u0600-\u06FF]');

class _Literal {
  final int offset;
  final String content;
  const _Literal(this.offset, this.content);
}

/// يستخرج محتويات السلاسل النصية من كود Dart متخطيًا التعليقات،
/// مع التعامل مع السلاسل الخام والثلاثية والتداخل ${...}.
List<_Literal> _stringLiterals(String src) {
  final out = <_Literal>[];
  var i = 0;

  bool isQuote(int at) => at < src.length && (src[at] == "'" || src[at] == '"');

  void scanCode({bool inInterpolation = false}) {
    var braceDepth = 0;
    while (i < src.length) {
      final c = src[i];
      if (c == '/' && i + 1 < src.length && src[i + 1] == '/') {
        while (i < src.length && src[i] != '\n') {
          i++;
        }
        continue;
      }
      if (c == '/' && i + 1 < src.length && src[i + 1] == '*') {
        var depth = 1;
        i += 2;
        while (i < src.length && depth > 0) {
          if (src.startsWith('/*', i)) {
            depth++;
            i += 2;
          } else if (src.startsWith('*/', i)) {
            depth--;
            i += 2;
          } else {
            i++;
          }
        }
        continue;
      }
      if (inInterpolation && c == '{') braceDepth++;
      if (inInterpolation && c == '}') {
        if (braceDepth == 0) {
          i++;
          return;
        }
        braceDepth--;
      }
      final raw = c == 'r' && isQuote(i + 1);
      if (raw || isQuote(i)) {
        final start = i;
        if (raw) i++;
        final quote = src[i];
        final triple = src.startsWith(quote * 3, i);
        i += triple ? 3 : 1;
        final buf = StringBuffer();
        while (i < src.length) {
          if (!raw && src[i] == r'\') {
            if (i + 1 < src.length) buf.write(src.substring(i, i + 2));
            i += 2;
            continue;
          }
          if (!raw && src.startsWith(r'${', i)) {
            i += 2;
            scanCode(inInterpolation: true);
            continue;
          }
          if (triple ? src.startsWith(quote * 3, i) : src[i] == quote) {
            i += triple ? 3 : 1;
            break;
          }
          buf.write(src[i]);
          i++;
        }
        out.add(_Literal(start, buf.toString()));
        continue;
      }
      i++;
    }
  }

  scanCode();
  return out;
}

/// مديات كتل `keywords: const [...]` (كلمات بحث ثنائية اللغة).
List<(int, int)> _keywordRanges(String src) {
  final ranges = <(int, int)>[];
  for (final m in RegExp(r'keywords:\s*(?:const\s*)?\[').allMatches(src)) {
    var depth = 1;
    var i = m.end;
    while (i < src.length && depth > 0) {
      if (src[i] == '[') depth++;
      if (src[i] == ']') depth--;
      i++;
    }
    ranges.add((m.start, i));
  }
  return ranges;
}

void main() {
  group('حارس العربية الصلبة في الملفات المستخرجة (U0-U8أ+R2+G1)', () {
    for (final path in _extractedFiles) {
      test(path, () {
        // المكتبات المقسّمة تُقرأ مع أجزائها؛ الباقي كما هو حتى لا يتغيّر
        // نطاق الحارس على ملفات خارج هذا التغيير.
        const _split = {
          'lib/features/music/voice_recorder_screen.dart',
          'lib/features/music/audio_trimmer_screen.dart',
        };
        final src = _split.contains(path)
            ? libSource(path)
            : File(path).readAsStringSync();
        final ranges = _keywordRanges(src);
        bool inKeywords(int offset) =>
            ranges.any((r) => offset >= r.$1 && offset < r.$2);
        final violations = [
          for (final lit in _stringLiterals(src))
            if (_arabic.hasMatch(lit.content) &&
                !inKeywords(lit.offset) &&
                !_allowlistedLiterals.contains(lit.content))
              lit.content,
        ];
        expect(
          violations,
          isEmpty,
          reason: 'نص عربي صلب في $path — انقله إلى ARB (ar+en): $violations',
        );
      });
    }

    test('مطابقة مفاتيح ARB عربي/إنجليزي بلا قيم فارغة', () {
      Map<String, dynamic> load(String p) =>
          jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
      final ar = load('lib/l10n/app_ar.arb');
      final en = load('lib/l10n/app_en.arb');
      Set<String> keys(Map<String, dynamic> d) =>
          d.keys.where((k) => !k.startsWith('@')).toSet();
      expect(keys(ar), keys(en));
      for (final k in keys(ar)) {
        expect((ar[k] as String).trim(), isNotEmpty, reason: 'ar/$k');
        expect((en[k] as String).trim(), isNotEmpty, reason: 'en/$k');
      }
    });
  });

  group('سجل المزيد ثنائي اللغة', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));

    test('كل أداة لها عنوان ووصف باللغتين، والعربي كما كان', () {
      for (final t in MoreRegistry.all) {
        expect(t.titleFor(ar).trim(), isNotEmpty, reason: t.id);
        expect(t.subtitleFor(ar).trim(), isNotEmpty, reason: t.id);
        expect(t.titleFor(en).trim(), isNotEmpty, reason: t.id);
        expect(t.subtitleFor(en).trim(), isNotEmpty, reason: t.id);
        expect(_arabic.hasMatch(t.titleFor(en)), isFalse, reason: t.id);
        expect(_arabic.hasMatch(t.subtitleFor(en)), isFalse, reason: t.id);
      }
      expect(MoreRegistry.byId('vault')!.titleFor(ar), 'جيب الثعلب السري');
      expect(MoreRegistry.byId('vault')!.titleFor(en), 'The Fox Secret Pocket');
    });
  });

  group('مساعدات التاريخ المشتركة', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));

    test('أسماء الأيام والشهور والتحية باللغتين', () {
      expect(LocaleFormat.weekdayName(ar, DateTime.friday), 'الجمعة');
      expect(LocaleFormat.weekdayName(en, DateTime.friday), 'Friday');
      expect(LocaleFormat.monthName(ar, 1), 'يناير');
      expect(LocaleFormat.monthName(en, 1), 'January');
      expect(LocaleFormat.hijriMonthName(ar, 9), 'رمضان');
      expect(LocaleFormat.hijriMonthName(en, 9), 'Ramadan');
      expect(LocaleFormat.greeting(ar, 9), 'صباح الخير');
      expect(LocaleFormat.greeting(en, 20), 'Good evening');
    });

    test('سطر التاريخ العربي مطابق للصيغة الأصلية', () {
      // 2026-12-13 أحد.
      final line = LocaleFormat.dateLine(
        ar,
        date: DateTime(2026, 12, 13),
        hijriDay: 3,
        hijriMonth: 7,
        hijriYear: 1448,
      );
      expect(line, 'الأحد 13 ديسمبر  •  3 رجب 1448 هـ');
    });
  });

  group('الخزنة الموحّدة (U2)', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));

    test('العربي مطابق للنصوص الأصلية والإنجليزي بلا عربية', () {
      expect(ar.vaultTitle, 'جيب الثعلب السري');
      expect(ar.vaultWipeTitle, 'مسح الخزنة؟');
      expect(ar.vaultPinReenter, 'أعد إدخال الرقم للتأكيد');
      expect(ar.vaultWrongPinAttempts(3), 'الرقم غير صحيح (3 محاولات متبقية)');
      expect(
        ar.vaultDeleteBody('سرّي'),
        '«سرّي» هيتحذف نهائياً. لا يمكن التراجع.',
      );
      expect(en.vaultTitle, 'Fox Secret Pocket');
      expect(en.vaultWrongPinAttempts(1), 'Wrong PIN (1 attempt left)');
      expect(en.vaultWrongPinAttempts(3), 'Wrong PIN (3 attempts left)');
      expect(en.vaultImportedCount(2), '2 files encrypted and saved ✓');
      for (final text in [
        en.vaultWipeBody,
        en.vaultEmptyNotesSub,
        en.vaultLockedError,
        en.vaultPickerUnavailable,
      ]) {
        expect(_arabic.hasMatch(text), isFalse, reason: text);
      }
    });

    test('وسوم الملاحظات رموز ثابتة وتسمياتها باللغتين', () {
      expect(vaultTagCode('حسابات'), vaultTagAccountsCode);
      expect(vaultTagCode('Accounts'), vaultTagAccountsCode);
      expect(vaultTagCode('personal'), vaultTagPersonalCode);
      expect(vaultTagCode('وسم حر'), 'وسم حر');
      expect(vaultTagLabel(ar, vaultTagStudyCode), 'دراسة');
      expect(vaultTagLabel(en, 'دراسة'), 'Study');
      expect(vaultTagLabel(en, 'وسم حر'), 'وسم حر');
    });

    test('بحث الخزنة بالوسم يعمل بالعربية والإنجليزية والرمز', () {
      const item = Vault2Item(
        id: 'n1',
        kind: Vault2Kind.note,
        name: 'note',
        addedAtMs: 1,
        text: 'body',
        tag: vaultTagAccountsCode,
      );
      for (final q in ['حسابات', 'accounts', 'Accounts']) {
        expect(vaultItemMatches(item, q, nowMs: 2), isTrue, reason: q);
      }
      const legacy = Vault2Item(
        id: 'n2',
        kind: Vault2Kind.note,
        name: 'note',
        addedAtMs: 1,
        tag: 'دراسة',
      );
      expect(vaultItemMatches(legacy, 'study', nowMs: 2), isTrue);
      expect(vaultItemMatches(legacy, 'دراسة', nowMs: 2), isTrue);
    });

    test('حجم الملف وقاعدة الرقم يتبعان لغة الواجهة', () {
      final controller = LocaleController.instance;
      final before = controller.locale.value;
      addTearDown(() => controller.locale.value = before);
      controller.locale.value = LocaleController.arabic;
      expect(vault2SizeLabel(512), '512 بايت');
      expect(vault2SizeLabel(2048), '2.0 ك.ب');
      expect(Vault2Pin.ruleHint(), '6 أرقام، وتجنّب رقم مكرّر بالكامل');
      controller.locale.value = LocaleController.english;
      expect(vault2SizeLabel(512), '512 B');
      expect(vault2SizeLabel(3 * 1024 * 1024), '3.0 MB');
      expect(_arabic.hasMatch(Vault2Pin.ruleHint()), isFalse);
    });
  });

  group('مواقيت ومدن U3', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));

    test('كل مدينة لها اسم إنجليزي، والعربي القانوني كما كان', () {
      expect(offlineCityPresets, hasLength(34));
      for (final c in offlineCityPresets) {
        expect(c.nameEn.trim(), isNotEmpty, reason: c.name);
        expect(c.countryEn.trim(), isNotEmpty, reason: c.name);
        expect(_arabic.hasMatch(c.labelFor(en)), isFalse, reason: c.name);
        expect(c.labelFor(ar), c.labelAr, reason: c.name);
      }
      expect(offlineCityPresets.first.labelAr, 'القاهرة، مصر');
      expect(offlineCityPresets.first.labelFor(en), 'Cairo, Egypt');
    });

    test('تسمية الموقع المحفوظة تُعرض بلغة الواجهة دون تغيير الحفظ', () {
      expect(resolveLocationLabel(ar, 'القاهرة، مصر'), 'القاهرة، مصر');
      expect(resolveLocationLabel(en, 'القاهرة، مصر'), 'Cairo, Egypt');
      // اسم مدينة وحده (تسمية القبلة القديمة) ولاحقة إحداثيات GPS.
      expect(resolveLocationLabel(en, 'مكة المكرمة'), 'Makkah, Saudi Arabia');
      expect(
        resolveLocationLabel(en, 'القاهرة، مصر (30.04, 31.24)'),
        'Cairo, Egypt (30.04, 31.24)',
      );
      // تسمية مستخدم لا تطابق مدينة معروفة تبقى كما هي.
      expect(resolveLocationLabel(en, 'بيتي'), 'بيتي');
    });

    test('أسماء الصلوات والوقت باللغتين، والعربي كما كان', () {
      expect(localizedPrayerName(ar, Prayer.fajr), 'الفجر');
      expect(localizedPrayerName(en, Prayer.fajr), 'Fajr');
      expect(localizedPrayerName(en, Prayer.maghrib), 'Maghrib');
      expect(formatPrayerTime(ar, DateTime(2026, 1, 1, 5, 30)), '5:30 ص');
      expect(formatPrayerTime(en, DateTime(2026, 1, 1, 17, 30)), '5:30 PM');
      expect(prayerTheme(ar, Prayer.fajr).periodBadge, 'نسائم الفجر');
      expect(prayerTheme(en, Prayer.fajr).periodBadge, 'Dawn breeze');
    });

    test('بحث المدن يعمل بالإنجليزية أيضًا', () {
      final cairo = offlineCityPresets.first;
      expect(
        cityMatchesQuery(
          cairo.name,
          cairo.country,
          'cairo',
          nameEn: cairo.nameEn,
          countryEn: cairo.countryEn,
        ),
        isTrue,
      );
      expect(
        cityMatchesQuery(
          cairo.name,
          cairo.country,
          'egypt',
          nameEn: cairo.nameEn,
          countryEn: cairo.countryEn,
        ),
        isTrue,
      );
      expect(
        cityMatchesQuery(
          cairo.name,
          cairo.country,
          'doha',
          nameEn: cairo.nameEn,
          countryEn: cairo.countryEn,
        ),
        isFalse,
      );
    });
  });
}
