/// كتالوج المؤذنين: أسماء عربية مرتبة، و18 تسجيلًا رفعها أحمد
/// بنفسه إلى المستودع (2026-12-16) في res/raw وتعمل أوفلاين:
/// 13 مؤذنًا لأي صلاة و5 أذان فجر للفجر فقط لا تظهر في باقي
/// الصلوات ولا تُنسخ إليها. باقي أسماء الكتالوج بلا تسجيل مدمج:
/// تُشغَّل فقط إذا ربطها المستخدم بملف استورده بنفسه
/// (UserAdhanSound.catalogId)، وإلا يرجع الأذان لتنبيه النظام
/// الافتراضي بصراحة في الواجهة. [streamUrl] مكان محجوز لبث
/// مستقبلي لا يُفعَّل إلا بعد إذن كتابي موثّق لكل تسجيل.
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

  /// اسم مورد res/raw بلا امتداد لتسجيل مدمج يعمل أوفلاين،
  /// أو null لمدخل بلا تسجيل مدمج. لازم يطابق خريطة
  /// BUNDLED_ADHAN في AdhanSystem.kt وملفًا فعليًا في res/raw.
  final String? rawName;

  bool get isBundled => rawName != null;

  const MuezzinCatalogEntry({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.countryAr,
    required this.countryEn,
    this.fajrOnly = false,
    this.sourceKind = MuezzinSourceKind.userImport,
    this.streamUrl,
    this.rawName,
  });

  String nameFor(bool arabic) => arabic ? nameAr : nameEn;
  String countryFor(bool arabic) => arabic ? countryAr : countryEn;
}

class MuezzinCatalog {
  MuezzinCatalog._();

  static const String idPrefix = 'catalog_';

  static bool isCatalogId(String id) => id.startsWith(idPrefix);

  /// المداخل كلها: مؤذنون لأي صلاة + تسجيلات فجر فقط.
  /// المدمج منها فعليًا 18 تسجيلًا (13 عامًا + 5 فجر).
  static const List<MuezzinCatalogEntry> all = [
    // مصر
    MuezzinCatalogEntry(
        id: 'catalog_abdul_basit',
        nameAr: 'عبد الباسط عبد الصمد',
        nameEn: 'Abdul Basit Abdus Samad',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        rawName: 'abdul_basit_abdul_samad'),
    MuezzinCatalogEntry(
        id: 'catalog_mustafa_ismail',
        nameAr: 'مصطفى إسماعيل',
        nameEn: 'Mustafa Ismail',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        rawName: 'mustafa_ismail'),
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
        countryEn: 'Egypt',
        rawName: 'muhammad_siddiq_alminshawi'),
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
        nameAr: 'علي بن أحمد ملا',
        nameEn: 'Ali bin Ahmed Al-Mulla',
        countryAr: 'السعودية — الحرم المكي',
        countryEn: 'Saudi Arabia — Makkah',
        rawName: 'ali_bin_ahmed_almulla'),
    MuezzinCatalogEntry(
        id: 'catalog_essam_bukhari',
        nameAr: 'عصام بخاري',
        nameEn: 'Essam Bukhari',
        countryAr: 'السعودية — المسجد النبوي',
        countryEn: 'Saudi Arabia — Madinah',
        rawName: 'essam_bukhari'),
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
        countryEn: 'Kuwait',
        rawName: 'mishary_alafasy'),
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
        countryEn: 'Jordan',
        rawName: 'hamza_almajali'),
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
    // مؤذنون مدمجون أضافهم أحمد (2026-12-16)
    MuezzinCatalogEntry(
        id: 'catalog_ahmed_haddad',
        nameAr: 'أحمد الحداد',
        nameEn: 'Ahmed Al-Haddad',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        rawName: 'ahmed_alhaddad'),
    MuezzinCatalogEntry(
        id: 'catalog_ibrahim_jabr',
        nameAr: 'إبراهيم جبر',
        nameEn: 'Ibrahim Jabr',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        rawName: 'ibrahim_jabr'),
    MuezzinCatalogEntry(
        id: 'catalog_naji_qazzaz',
        nameAr: 'ناجي القزاز',
        nameEn: 'Naji Qazzaz',
        countryAr: 'الأردن',
        countryEn: 'Jordan',
        rawName: 'naji_qazzaz'),
    MuezzinCatalogEntry(
        id: 'catalog_nasser_qatami',
        nameAr: 'ناصر القطامي',
        nameEn: 'Nasser Al-Qatami',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        rawName: 'nasser_alqatami'),
    MuezzinCatalogEntry(
        id: 'catalog_nour_eldin_maghribi',
        nameAr: 'نور الدين حمزة المغربي',
        nameEn: 'Nour El Din Hamza Al-Maghribi',
        countryAr: 'المغرب',
        countryEn: 'Morocco',
        rawName: 'nour_eldin_hamza_almaghribi'),
    MuezzinCatalogEntry(
        id: 'catalog_yasser_dosari',
        nameAr: 'ياسر الدوسري',
        nameEn: 'Yasser Al-Dosari',
        countryAr: 'السعودية — الحرم المكي',
        countryEn: 'Saudi Arabia — Makkah',
        rawName: 'yasser_aldosari'),
    // تسجيلات فجر فقط (تظهر في تخصيص الفجر وحده)
    MuezzinCatalogEntry(
        id: 'catalog_fajr_refaat',
        nameAr: 'محمد رفعت — أذان الفجر',
        nameEn: 'Mohamed Refaat — Fajr adhan',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        fajrOnly: true,
        rawName: 'mohamed_refaat'),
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
        fajrOnly: true,
        rawName: 'hamad_aldaghreeri'),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_afasy',
        nameAr: 'مشاري راشد العفاسي — أذان الفجر',
        nameEn: 'Mishary Rashid Alafasy — Fajr adhan',
        countryAr: 'الكويت',
        countryEn: 'Kuwait',
        fajrOnly: true,
        rawName: 'fajr_mishary_alafasy'),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_mansour_zahrani',
        nameAr: 'منصور الزهراني — أذان الفجر',
        nameEn: 'Mansour Al-Zahrani — Fajr adhan',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        fajrOnly: true,
        rawName: 'alfajr_mansour_alzahrani'),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_islam_sobhi',
        nameAr: 'إسلام صبحي — أذان الفجر',
        nameEn: 'Islam Sobhi — Fajr adhan',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        fajrOnly: true,
        rawName: 'fajr_islam_sobhi'),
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

  /// التسجيلات المدمجة في res/raw وتعمل أوفلاين (18).
  static List<MuezzinCatalogEntry> get bundled =>
      all.where((e) => e.isBundled).toList();

  /// مدمجون يظهرون في منتقي صلاة: الفجر يرى الخمسة الفجرية
  /// زيادة، وباقي الصلوات لا تراها أبدًا.
  static List<MuezzinCatalogEntry> bundledForPrayer(String prayerKey) =>
      bundled.where((e) => !e.fajrOnly || prayerKey == 'fajr').toList();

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
