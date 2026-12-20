/// كتالوج المؤذنين: 14 تسجيلًا فقط، رفعها أحمد بنفسه إلى
/// المستودع في res/raw وتعمل أوفلاين: 12 مؤذنًا عامًا لباقي
/// الصلوات، و2 أذان فجر للفجر فقط (إسلام صبحي ومشاري
/// العفاسي — فجر). قرار أحمد (2026-12-20): منتقي الفجر يعرض
/// مؤذنَي الفجر فقط ولا يعرض العامين أبدًا، ومنتقي باقي
/// الصلوات يعرض العامين فقط ولا يعرض مؤذنَي الفجر أبدًا؛
/// تنبيه النظام وصوت المستخدم الخاص خياران إضافيان في كل
/// منتقي كما كانا. لا نسخ بين المجموعتين.
/// مداخل بلا تسجيل مدمج حُذفت نهائيًا (2026-12-16):
/// كانت أسماء لا تُشغَّل إلا بربط ملف مستورد، والاستيراد الحر
/// باسم المستخدم يغطي الحاجة بلا كتالوج ميت. اختيار محفوظ
/// لمدخل محذوف يُهاجَر عند الجدولة (AdhanSounds.
/// migrateRemovedSelections): لملفه المستورد إن وُجد مربوطًا،
/// وإلا لتنبيه النظام الافتراضي بصراحة. [streamUrl] مكان
/// محجوز لبث مستقبلي لا يُفعَّل إلا بعد إذن كتابي موثّق.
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

  /// true لتسجيلات أذان الفجر («الصلاة خير من النوم»): تظهر
  /// في منتقي الفجر وحده، والعامون (false) لا يظهرون في
  /// منتقي الفجر أصلًا — مجموعتان منفصلتان تمامًا.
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

  /// المداخل كلها مدمجة فعليًا: 12 لأي صلاة + 2 فجر فقط.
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
    // الخليج والشام والمغرب
    MuezzinCatalogEntry(
        id: 'catalog_afasy',
        nameAr: 'مشاري راشد العفاسي',
        nameEn: 'Mishary Rashid Alafasy',
        countryAr: 'الكويت',
        countryEn: 'Kuwait',
        rawName: 'mishary_alafasy'),
    MuezzinCatalogEntry(
        id: 'catalog_hamza_majali',
        nameAr: 'حمزة المجالي',
        nameEn: 'Hamza Al-Majali',
        countryAr: 'الأردن',
        countryEn: 'Jordan',
        rawName: 'hamza_almajali'),
    MuezzinCatalogEntry(
        id: 'catalog_ahmed_haddad',
        nameAr: 'أحمد الحداد',
        nameEn: 'Ahmed Al-Haddad',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        rawName: 'ahmed_alhaddad'),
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
    // مؤذنون عامون لباقي الصلوات (لا يظهرون في منتقي الفجر)
    MuezzinCatalogEntry(
        id: 'catalog_fajr_refaat',
        nameAr: 'محمد رفعت',
        nameEn: 'Mohamed Refaat',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        rawName: 'mohamed_refaat'),
    MuezzinCatalogEntry(
        id: 'catalog_fajr_daghreeri',
        nameAr: 'حمد الدغريري',
        nameEn: 'Hamad Al-Daghreeri',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        rawName: 'hamad_aldaghreeri'),
    // مؤذن فجر فقط (fajrOnly): منتقي الفجر وحده
    MuezzinCatalogEntry(
        id: 'catalog_fajr_islam_sobhi',
        nameAr: 'إسلام صبحي — أذان الفجر',
        nameEn: 'Islam Sobhi — Fajr adhan',
        countryAr: 'مصر',
        countryEn: 'Egypt',
        fajrOnly: true,
        rawName: 'fajr_islam_sobhi'),
    // مؤذن فجر فقط (fajrOnly): منتقي الفجر وحده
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
        nameAr: 'منصور الزهراني',
        nameEn: 'Mansour Al-Zahrani',
        countryAr: 'السعودية',
        countryEn: 'Saudi Arabia',
        rawName: 'alfajr_mansour_alzahrani'),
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

  /// التسجيلات المدمجة في res/raw وتعمل أوفلاين (14).
  static List<MuezzinCatalogEntry> get bundled =>
      all.where((e) => e.isBundled).toList();

  /// مدمجون يظهرون في منتقي صلاة: الفجر يرى مؤذنَي الفجر
  /// فقط (إسلام صبحي ومشاري العفاسي — فجر) ولا يرى أي عام،
  /// وباقي الصلوات ترى العامين فقط ولا ترى مؤذنَي الفجر.
  static List<MuezzinCatalogEntry> bundledForPrayer(String prayerKey) =>
      bundled.where((e) => e.fajrOnly == (prayerKey == 'fajr')).toList();

  /// مداخل منتقي صلاة بنفس الفصل التام بين المجموعتين.
  static List<MuezzinCatalogEntry> forPrayer(String prayerKey) =>
      prayerKey == 'fajr' ? fajrOnlyEntries : general;

  /// هل يجوز هذا الاختيار لصلاة [prayerKey]؟ (منتقي/نسخ على
  /// الكل/جدولة): مؤذن فجر للفجر فقط، ومؤذن عام لغير الفجر
  /// فقط. تنبيه النظام والصوت المستورد (خارج الكتالوج)
  /// يجوزان لكل الصلوات كما كانا.
  static bool allowedFor(String id, String prayerKey) {
    final e = byId(id);
    if (e == null) return true; // افتراضي/مستورد: لكل الصلوات
    return e.fajrOnly == (prayerKey == 'fajr');
  }
}
