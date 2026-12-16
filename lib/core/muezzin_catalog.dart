/// كتالوج المؤذنين المشهورين: أسماء وبيانات فقط، بلا أي تسجيل.
///
/// لا يوجد تسجيل مرخّص ترخيصًا حرًا موثّقًا لأي مؤذن مشهور (بحث
/// 2026-12-13/14، انظر docs/ADHAN_SOURCES.md)، فلا يُدمج ولا يُنزَّل
/// ولا يُبثّ أي صوت من هذا الكتالوج. اختيار مؤذن من الكتالوج يعني:
/// «هذا الصوت الذي أريده»؛ ويُشغَّل فعليًا فقط إذا ربطه المستخدم
/// بملف استورده بنفسه من جهازه (UserAdhanSound.catalogId)، وإلا
/// يرجع الأذان لتنبيه النظام الافتراضي بصراحة في الواجهة.
/// [streamUrl] مكان محجوز لبث/تنزيل مستقبلي لا يُفعَّل إلا بعد
/// إذن كتابي موثّق لكل تسجيل على حدة.
enum MuezzinSourceKind {
  /// تنبيه النظام الافتراضي (ليس من الكتالوج).
  system,

  /// ملف يستورده المستخدم بنفسه ويربطه بمدخل كتالوج أو وحده.
  userImport,

  /// بث/تنزيل مرخّص مستقبلًا — غير مفعّل حاليًا لأي مدخل.
  licensedStream,
}

class MuezzinCatalogEntry {
  /// معرّف ثابت يُحفظ في prayer_muezzin_X كما هو.
  final String id;
  final String nameAr;
  final String nameEn;
  final String countryAr;
  final String countryEn;

  /// true لتسجيلات أذان فجر مشهورة («الصلاة خير من النوم»):
  /// تظهر في منتقي الفجر فقط، ولا تُنسخ لباقي الصلوات.
  final bool fajrOnly;

  final MuezzinSourceKind sourceKind;

  /// رابط بث مرخّص مستقبلي؛ null لكل المداخل الحالية عمدًا.
  final String? streamUrl;

  const MuezzinCatalogEntry({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.countryAr,
    required this.countryEn,
    this.fajrOnly = false,
    this.sourceKind = MuezzinSourceKind.userImport,
    this.streamUrl,
  });

  String nameFor(bool arabic) => arabic ? nameAr : nameEn;
  String countryFor(bool arabic) => arabic ? countryAr : countryEn;
}

class MuezzinCatalog {
  MuezzinCatalog._();

  static const String idPrefix = 'catalog_';

  static bool isCatalogId(String id) => id.startsWith(idPrefix);

  /// 30 مدخلًا: أفضل 25 مؤذنًا لأي صلاة + 5 تسجيلات فجر فقط.
  static const List<MuezzinCatalogEntry> all = [
    // مصر
    MuezzinCatalogEntry(
        id: 'catalog_abdul_basit',
        nameAr: 'عبد الباسط عبد الصمد',
        nameEn: 'Abdul Basit Abdus Samad',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_mustafa_ismail',
        nameAr: 'مصطفى إسماعيل',
        nameEn: 'Mustafa Ismail',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_husary',
        nameAr: 'محمود خليل الحصري',
        nameEn: 'Mahmoud Khalil Al-Husary',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_minshawi',
        nameAr: 'محمد صديق المنشاوي',
        nameEn: 'Muhammad Siddiq Al-Minshawi',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_tablawi',
        nameAr: 'محمد محمود الطبلاوي',
        nameEn: 'Muhammad Mahmoud Al-Tablawi',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_banna',
        nameAr: 'محمود علي البنا',
        nameEn: 'Mahmoud Ali Al-Banna',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_naqshbandi',
        nameAr: 'سيد النقشبندي',
        nameEn: 'Sayyid Al-Naqshbandi',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_mohamed_omran',
        nameAr: 'محمد عمران',
        nameEn: 'Mohamed Omran',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    // السعودية — الحرمان
    MuezzinCatalogEntry(
        id: 'catalog_ali_mulla',
        nameAr: 'علي أحمد ملا',
        nameEn: 'Ali Ahmed Mulla',
        countryAr: 'السعودية — الحرم المكي',
        countryEn: 'Saudi Arabia — Makkah'),
    MuezzinCatalogEntry(
        id: 'catalog_essam_bukhari',
        nameAr: 'عصام بخاري',
        nameEn: 'Essam Bukhari',
        countryAr: 'السعودية — المسجد النبوي',
        countryEn: 'Saudi Arabia — Madinah'),
    MuezzinCatalogEntry(
        id: 'catalog_ahmad_nahas',
        nameAr: 'أحمد نحاس',
        nameEn: 'Ahmad Nahas',
        countryAr: 'السعودية — الحرم المكي',
        countryEn: 'Saudi Arabia — Makkah'),
    MuezzinCatalogEntry(
        id: 'catalog_farouk_hadrawi',
        nameAr: 'فاروق حضراوي',
        nameEn: 'Farouk Hadrawi',
        countryAr: 'السعودية — الحرم المكي',
        countryEn: 'Saudi Arabia — Makkah'),
    MuezzinCatalogEntry(
        id: 'catalog_naif_faydah',
        nameAr: 'نايف فيده',
        nameEn: 'Naif Faydah',
        countryAr: 'السعودية — المسجد النبوي',
        countryEn: 'Saudi Arabia — Madinah'),
    MuezzinCatalogEntry(
        id: 'catalog_mansour_zahrani',
        nameAr: 'منصور الزهراني',
        nameEn: 'Mansour Al-Zahrani',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia'),
    // الخليج والشام والمغرب
    MuezzinCatalogEntry(
        id: 'catalog_afasy',
        nameAr: 'مشاري راشد العفاسي',
        nameEn: 'Mishary Rashid Alafasy',
        countryAr: 'الكويت',
        countryEn: 'Kuwait'),
    MuezzinCatalogEntry(
        id: 'catalog_bukhatir',
        nameAr: 'أحمد بوخاطر',
        nameEn: 'Ahmed Bukhatir',
        countryAr: 'الإمارات',
        countryEn: 'UAE'),
    MuezzinCatalogEntry(
        id: 'catalog_sabah_fakhry',
        nameAr: 'صباح فخري',
        nameEn: 'Sabah Fakhry',
        countryAr: 'سوريا',
        countryEn: 'Syria'),
    MuezzinCatalogEntry(
        id: 'catalog_tawfiq_munajjed',
        nameAr: 'توفيق المنجد',
        nameEn: 'Tawfiq Al-Munajjed',
        countryAr: 'سوريا',
        countryEn: 'Syria'),
    MuezzinCatalogEntry(
        id: 'catalog_omar_qazabri',
        nameAr: 'عمر القزابري',
        nameEn: 'Omar Al-Qazabri',
        countryAr: 'المغرب',
        countryEn: 'Morocco'),
    MuezzinCatalogEntry(
        id: 'catalog_hamza_majali',
        nameAr: 'حمزة المجالي',
        nameEn: 'Hamza Al-Majali',
        countryAr: 'الأردن',
        countryEn: 'Jordan'),
    MuezzinCatalogEntry(
        id: 'catalog_mohamed_jibreel',
        nameAr: 'محمد جبريل',
        nameEn: 'Mohamed Jibreel',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_ahmed_naina',
        nameAr: 'أحمد نعينع',
        nameEn: 'Ahmed Naina',
        countryAr: 'مصر',
        countryEn: 'Egypt'),
    MuezzinCatalogEntry(
        id: 'catalog_ibrahim_akhdar',
        nameAr: 'إبراهيم الأخضر',
        nameEn: 'Ibrahim Al-Akhdar',
        countryAr: 'السعودية — المسجد النبوي',
        countryEn: 'Saudi Arabia — Madinah'),
    MuezzinCatalogEntry(
        id: 'catalog_ahmad_nafees',
        nameAr: 'أحمد النفيس',
        nameEn: 'Ahmad Al-Nafees',
        countryAr: 'الكويت',
        countryEn: 'Kuwait'),
    MuezzinCatalogEntry(
        id: 'catalog_abdullah_basfar',
        nameAr: 'عبد الله بصفر',
        nameEn: 'Abdullah Basfar',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia'),
    // تسجيلات فجر فقط (تظهر في تخصيص الفجر وحده)
    MuezzinCatalogEntry(
        id: 'catalog_fajr_refaat',
        nameAr: 'محمد رفعت — أذان الفجر',
        nameEn: 'Mohamed Refaat — Fajr adhan',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        fajrOnly: true),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_tobar',
        nameAr: 'نصر الدين طوبار — أذان الفجر',
        nameEn: 'Nasr El-Din Tobar — Fajr adhan',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        fajrOnly: true),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_faisal_numan',
        nameAr: 'فيصل نعمان — أذان فجر المسجد النبوي',
        nameEn: 'Faisal Numan — Madinah Fajr adhan',
        countryAr: 'السعودية — المسجد النبوي',
        countryEn: 'Saudi Arabia — Madinah',
        fajrOnly: true),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_daghreeri',
        nameAr: 'حمد الدغريري — أذان الفجر',
        nameEn: 'Hamad Al-Daghreeri — Fajr adhan',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        fajrOnly: true),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_afasy',
        nameAr: 'مشاري راشد العفاسي — أذان الفجر',
        nameEn: 'Mishary Rashid Alafasy — Fajr adhan',
        countryAr: 'الكويت',
        countryEn: 'Kuwait',
        fajrOnly: true),
  ];

  static MuezzinCatalogEntry? byId(String id) {
    for (final e in all) {
      if (e.id == id) return e;
    }
    return null;
  }

  static List<MuezzinCatalogEntry> get general =>
      all.where((e) => !e.fajrOnly).toList();

  static List<MuezzinCatalogEntry> get fajrOnlyEntries =>
      all.where((e) => e.fajrOnly).toList();

  /// مداخل منتقي صلاة: الفجر يرى الكل، وغيره لا يرى تسجيلات الفجر.
  static List<MuezzinCatalogEntry> forPrayer(String prayerKey) =>
      prayerKey == 'fajr' ? all : general;

  /// هل يجوز نسخ هذا الاختيار لصلاة [prayerKey]؟ (تطبيق على الكل)
  static bool allowedFor(String id, String prayerKey) {
    final e = byId(id);
    if (e == null) return true; // افتراضي/مستورد: لكل الصلوات
    return !e.fajrOnly || prayerKey == 'fajr';
  }
}
