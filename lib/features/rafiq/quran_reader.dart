part of 'quran_screen.dart';

// قارئ المصحف بالمحاكاة المعتمدة: كبسولتا السورة والجزء
// ورجوع أعلى، وقاعدة عائمة أسفل فيها صح الختمة والنجمة
// والاستماع وترس الإعدادات ورقم الصفحة، وكلها عملية.

/// بدايات الأحزاب الستين (سورة، آية) بتقسيم المصحف المدني
/// القياسي — كل حزب نصف جزء، فالأحزاب الفردية بدايات أجزاء.
/// الحزب المعروض حزب أول آية في الصفحة، كما الجزء في الأعلى.
const List<(int, int)> _mushafHizbStarts = [
  (1, 1), (2, 75), (2, 142), (2, 203), (2, 253), (3, 15), //
  (3, 93), (3, 171), (4, 24), (4, 88), (4, 148), (5, 27), //
  (5, 82), (6, 36), (6, 111), (7, 1), (7, 88), (7, 171), //
  (8, 41), (9, 34), (9, 93), (10, 26), (11, 6), (11, 84), //
  (12, 53), (13, 19), (15, 1), (16, 51), (17, 1), (17, 99), //
  (18, 75), (20, 1), (21, 1), (22, 1), (23, 1), (24, 21), //
  (25, 21), (26, 111), (27, 56), (28, 51), (29, 46), (31, 22), //
  (33, 31), (34, 24), (36, 28), (37, 145), (39, 32), (40, 41), //
  (41, 47), (43, 24), (46, 1), (48, 18), (51, 31), (55, 1), //
  (58, 1), (62, 1), (67, 1), (72, 1), (78, 1), (87, 1),
];

int _mushafHizbNumber(int surah, int verse) {
  var hizb = 1;
  for (var i = 0; i < _mushafHizbStarts.length; i++) {
    final start = _mushafHizbStarts[i];
    if (surah > start.$1 || (surah == start.$1 && verse >= start.$2)) {
      hizb = i + 1;
    } else {
      break;
    }
  }
  return hizb;
}

/// ثيم قارئ المصحف وحده: وضع المصحف (فاتح/ليلي) مستقل عن ثيم
/// التطبيق، فكل ما داخل القارئ وأوراقه وحواراته وقوائمه يأخذ
/// سطوعه وألوانه من هذا الثيم لا من ثيم التطبيق — وإلا ظهرت
/// القوائم والأرقام بحبر فاتح فوق ورق ليلي أو العكس فلا تُقرأ.
ThemeData _mushafReaderThemeData(BuildContext context, bool isNight) {
  final base = Theme.of(context);
  final ink = isNight ? ThalabPalette.nightText : ThalabPalette.ink;
  final card = isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8);
  final bg = isNight ? ThalabPalette.night : ThalabPalette.ivory;
  final border = isNight ? const Color(0xFF4A3A2A) : const Color(0xFFE3D5B8);
  final scheme = isNight
      ? ColorScheme.dark(
          primary: ThalabPalette.orange,
          onPrimary: ThalabTheme.onAccent,
          secondary: ThalabPalette.peach,
          surface: card,
          onSurface: ink,
          surfaceContainerHighest: ThalabPalette.nightSoft,
          onSurfaceVariant: const Color(0xFFD8C7B2),
          outline: border,
          outlineVariant: border,
        )
      : ColorScheme.light(
          primary: ThalabPalette.orange,
          onPrimary: ThalabTheme.onAccent,
          secondary: ThalabPalette.ember,
          surface: card,
          onSurface: ink,
          surfaceContainerHighest: const Color(0xFFFFF3DC),
          onSurfaceVariant: const Color(0xFF6B5B47),
          outline: border,
          outlineVariant: border,
        );
  return base.copyWith(
    brightness: isNight ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    canvasColor: card,
    cardColor: card,
    dividerColor: border,
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    iconTheme: base.iconTheme.copyWith(color: ink),
    popupMenuTheme: PopupMenuThemeData(
      color: card,
      textStyle: TextStyle(color: ink, fontWeight: FontWeight.w700),
      iconColor: ink,
    ),
    listTileTheme: ListTileThemeData(textColor: ink, iconColor: ink),
  );
}

/// تلاوة واحدة قابلة للاختيار من المصحف نفسه: إصدارها
/// المحفوظ، واسمها المعروض، وسورها المتاحة فعلًا، وقاعدة
/// ملفات سورتها الكاملة إن كانت جلسة كتالوج (مجوّد/نادر/
/// مرتل المنشاوي) لا مرتل التسعة.
class MushafRecitationOption {
  final String edition;
  final String labelAr;
  final String labelEn;

  /// السور المتاحة في هذه التلاوة؛ null يعني المصحف كله.
  final List<int>? surahs;

  /// قاعدة ملف السورة الكاملة الموثقة في كتالوج التلاوات
  /// لجلسات المجالس، وnull لمرتل التسعة (رابط آية مباشر).
  final String? surahBaseUrl;

  const MushafRecitationOption({
    required this.edition,
    required this.labelAr,
    required this.labelEn,
    this.surahs,
    this.surahBaseUrl,
  });

  bool get isMajlisSession => surahBaseUrl != null;

  bool coversSurah(int surah) => surahs == null || surahs!.contains(surah);

  /// كود التلاوة الرسمي عند mp3quran من قاعدة ملفات
  /// الجلسة (…/audio/الاسم/rN/ ← الاسم/rN) لخدمة
  /// توقيتات الآيات، كما في كتالوج التلاوات نفسه.
  String? get timingsCode {
    final base = surahBaseUrl;
    if (base == null) return null;
    final match = RegExp(r'/audio/([^/]+)/(r\d+)/$').firstMatch(base);
    if (match == null) return null;
    return '${match.group(1)}/${match.group(2)}';
  }

  String surahUrl(int surah) =>
      '$surahBaseUrl${surah.toString().padLeft(3, '0')}.mp3';
}

/// شيخ واحد بكل تلاواته كما في قسم التلاوات: صورة دائرية
/// موثقة إن وُجدت، وإلا بديل حرفي، وتلاواته للاختيار.
class MushafSheikhOption {
  final String nameAr;
  final String nameEn;
  final String? photoAsset;
  final List<MushafRecitationOption> recitations;

  const MushafSheikhOption({
    required this.nameAr,
    required this.nameEn,
    required this.photoAsset,
    required this.recitations,
  });
}

/// جلسات كتالوج التلاوات العشر (recitations_catalog.dart)
/// بنفس الإصدارات والقواعد والتغطية، مكررة هنا لأن ملف
/// القارئ جزء من مكتبة quran_screen التي لا تستورد
/// الكتالوج، واختبار التكافؤ يمنع انحراف النسختين.
const List<
  ({
    String edition,
    String nameAr,
    String nameEn,
    String styleAr,
    String labelEn,
    String baseUrl,
    List<int>? surahs,
  })
>
_mushafMajlisSessions = [
  (
    edition: 'mp3quran.majlis.minshawi-murattal',
    nameAr: 'محمد صديق المنشاوي',
    nameEn: 'Mohamed Siddiq Al-Minshawi',
    styleAr: 'المصحف المرتل كاملًا',
    labelEn: 'Complete murattal mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.minshawi-mujawwad',
    nameAr: 'محمد صديق المنشاوي',
    nameEn: 'Mohamed Siddiq Al-Minshawi',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.minshawi-1387',
    nameAr: 'محمد صديق المنشاوي',
    nameEn: 'Mohamed Siddiq Al-Minshawi',
    styleAr: 'تسجيل عام 1387هـ/1967م',
    labelEn: '1387 AH recording',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-minshawi/r4/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.husary-mujawwad',
    nameAr: 'محمود خليل الحصري',
    nameEn: 'Mahmoud Khalil Al-Husary',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-husary/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.abdulbasit-mujawwad',
    nameAr: 'عبد الباسط عبد الصمد',
    nameEn: 'Abdul Basit Abdul Samad',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r1/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.mustafa-ismail-mujawwad',
    nameAr: 'مصطفى إسماعيل',
    nameEn: 'Mustafa Ismail',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/mustafa-ismail/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.banna-mujawwad',
    nameAr: 'محمود علي البنا',
    nameEn: 'Mahmoud Ali Al-Banna',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/mahmoud-banna/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.tablawi-mujawwad',
    nameAr: 'محمد محمود الطبلاوي',
    nameEn: 'Mohamed Mahmoud Al-Tablawi',
    styleAr: 'المصحف المجوّد',
    labelEn: 'Mujawwad mushaf',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-tablawi/r2/',
    surahs: null,
  ),
  (
    edition: 'mp3quran.majlis.refaat-mujawwad',
    nameAr: 'محمد رفعت',
    nameEn: 'Mohamed Refaat',
    styleAr: 'تلاوات مجوّدة · 30 سورة',
    labelEn: 'Mujawwad recitations · 30 surahs',
    baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-refaat/r1/',
    surahs: [
      1, 10, 11, 12, 17, 18, 19, 20, 48, 54, 55, 56, 69, 72, 73, //
      75, 76, 77, 78, 79, 81, 82, 83, 85, 86, 87, 88, 89, 96, 98, 100,
    ],
  ),
  (
    edition: 'mp3quran.majlis.sayyad-mujawwad',
    nameAr: 'شعبان الصياد',
    nameEn: 'Shaban Al-Sayyad',
    styleAr: 'تلاوات مجوّدة · 65 سورة',
    labelEn: 'Mujawwad recitations · 65 surahs',
    baseUrl: 'https://cdn.mp3quran.net/audio/shaban-sayyad/r1/',
    surahs: [
      1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, //
      18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32,
      33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47,
      48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62,
      63, 64, 65,
    ],
  ),
];

MushafRecitationOption _mushafSessionOption(
  ({
    String edition,
    String nameAr,
    String nameEn,
    String styleAr,
    String labelEn,
    String baseUrl,
    List<int>? surahs,
  })
  session,
) => MushafRecitationOption(
  edition: session.edition,
  labelAr: session.styleAr,
  labelEn: session.labelEn,
  surahs: session.surahs,
  surahBaseUrl: session.baseUrl,
);

/// كل شيوخ قسم التلاوات للاختيار من المصحف: مرتل التسعة
/// أولًا بتلاواتهم المكررة من الكتالوج، ثم شيوخ المجالس
/// وحدهم — ١٥ شيخًا و١٩ تلاوة، بنفس ترتيب القسم نفسه.
List<MushafSheikhOption> get kMushafSheikhOptions {
  final out = <MushafSheikhOption>[];
  for (final reciter in kQuranReciters) {
    out.add(
      MushafSheikhOption(
        nameAr: reciter.nameAr,
        nameEn: reciter.nameEn,
        photoAsset: reciter.photoAsset,
        recitations: [
          MushafRecitationOption(
            edition: reciter.edition,
            labelAr: 'المصحف المرتل كاملًا',
            labelEn: 'Complete murattal mushaf',
          ),
          for (final session in _mushafMajlisSessions.where(
            (s) => s.nameAr == reciter.nameAr,
          ))
            _mushafSessionOption(session),
        ],
      ),
    );
  }
  final seen = out.map((s) => s.nameAr).toSet();
  for (final session in _mushafMajlisSessions) {
    if (!seen.add(session.nameAr)) continue;
    out.add(
      MushafSheikhOption(
        nameAr: session.nameAr,
        nameEn: session.nameEn,
        // لا صورة موثقة لشيوخ المجالس وحدهم في أصول
        // التطبيق، فيُعرض البديل الحرفي كما في القسم.
        photoAsset: null,
        recitations: [
          for (final s in _mushafMajlisSessions.where(
            (s) => s.nameAr == session.nameAr,
          ))
            _mushafSessionOption(s),
        ],
      ),
    );
  }
  return out;
}

/// تلاوة إصدار محفوظ وشيخها، أو null لإصدار غير معروف.
(MushafSheikhOption, MushafRecitationOption)? mushafSheikhRecitationForEdition(
  String edition,
) {
  for (final sheikh in kMushafSheikhOptions) {
    for (final recitation in sheikh.recitations) {
      if (recitation.edition == edition) return (sheikh, recitation);
    }
  }
  return null;
}

class QuranPageReaderScreen extends StatefulWidget {
  final int initialPage;
  final bool isKhatmahMode;
  final String? khatmaPlanId;
  final int? focusSurah;
  final int? focusVerse;

  /// تنزيل المصحف كاملًا مع تقدم حقيقي ونتيجة صادقة.
  final Future<MushafDownloadResult> Function({
    void Function(int done, int total)? onProgress,
  })
  onDownloadAllRequested;

  /// تنزيل نطاق صفحات (جزء أو سورة) — null يعني غير متاح.
  final Future<MushafDownloadResult> Function(
    int fromPage,
    int toPage, {
    void Function(int done, int total)? onProgress,
  })?
  onDownloadRangeRequested;

  const QuranPageReaderScreen({
    super.key,
    required this.initialPage,
    this.isKhatmahMode = false,
    this.khatmaPlanId,
    this.focusSurah,
    this.focusVerse,
    required this.onDownloadAllRequested,
    this.onDownloadRangeRequested,
  });

  @override
  State<QuranPageReaderScreen> createState() => _QuranPageReaderScreenState();
}

class _QuranPageReaderScreenState extends State<QuranPageReaderScreen>
    with WidgetsBindingObserver {
  late final PageController _pageController;

  late int _currentPage;

  // فاتح/ليلي فقط — لا «تلقائي» في إعدادات المصحف.
  String _readerTheme = 'light';

  bool _keepAwake = false;

  /// لون تظليل الآية المختار في «المزيد» (برتقالي/أخضر/وردي).
  int _highlightColorIndex = 0;

  Map<String, _VerseMark> _verseMarks = {};

  /// الصفحات المحفوظة كعلامات، لحالة أيقونة «حفظ الصفحة»
  /// في «المزيد» (ممتلئة إن كانت الصفحة محفوظة فعلًا).
  Set<int> _savedPageBookmarks = const {};

  String _docsPath = '';

  /// حُسم مسار مستندات الجهاز (قد يكون فارغًا عند فشله):
  /// قبلها لا تجلب الصفحات مضلعاتها من الشبكة فوق نسخ محفوظة.
  bool _docsPathReady = false;

  /// الصفحات المنزّلة محليًا، تُمسح مرة واحدة عند الفتح بدل
  /// existsSync متزامن على خيط الواجهة داخل بناء كل صفحة.
  Set<int> _localPages = const {};

  (int, int, String)? _selectedVerse;

  /// بطاقة الآية مفتوحة: شريط الاختصارات يختفي خلفها حتى لا
  /// تتكرر الأفعال نفسها مرتين على الشاشة.
  bool _verseSheetOpen = false;

  Future<void> _recentWriteQueue = Future<void>.value();

  bool _offlineReady = false;

  /// خطة الختمة الحالية في وضع الختمة، لمعرفة صفحات ورد اليوم
  /// وآخرها؛ تُحمَّل عند الفتح وتُحدَّث بعد كل إتمام من هنا.
  _KhatmaPlan? _khatmaPlan;

  /// إتمام صفحة جارٍ حفظه: الزر معطّل حتى لا يُحسب مرتين.
  bool _khatmaBusy = false;
  bool _showKhatmaToast = false;
  Timer? _khatmaToastTimer;

  /// أبعد صفحة وصلها القارئ في هذه الجلسة بقلب الصفحات
  /// يدويًا: ضغطة صح تحسب كل ما مرّ به حتى هنا ولو رجع
  /// قبلها، فلا صح لكل صفحة ولا رجوع لبداية الورد.
  int? _khatmaFurthestPage;

  /// مشغّل الاستماع الفوري داخل القارئ: ضغطة «استماع» تشغّل
  /// الآية مباشرة بصوت الشيخ المحفوظ، بلا دخول شيت التلاوة،
  /// وشريط تحكمه يحل محل شريط الاختصارات السفلي. الانقطاع
  /// بيد القارئ وحده (`handleInterruptions: false` كما
  /// التلاوات AUD-12): الافتراضي كان يستأنف وحده بعد الأذان
  /// خلاف قرار أحمد أن الأذان يوقف الآية نهائيًا (R-06).
  final AudioPlayer _instantPlayer = AudioPlayer(handleInterruptions: false);
  (int, int)? _instantVerse;
  String _instantReciterName = '';
  bool _instantPlaying = false;
  bool _instantLoading = false;
  Duration _instantPosition = Duration.zero;
  Duration? _instantDuration;
  // موضع سحب شريط التقدّم أثناء السحب فقط، حتى لا يتصارع
  // مع بثّ الموضع ولا يُطلب seek مع كل حركة.
  double? _instantDragMs;
  File? _instantProtectedFile;

  /// آية بداية الاستماع الفوري: حدّ النطاق المحفوظ
  /// (آية/صفحة/سورة/جزء) يُحسب منها، فالمشغّل الفوري
  /// يلتزم بنفس نطاق شيت التلاوة ويعبر حدود السور داخل
  /// الصفحة/الجزء ويقف عند حدّ النطاق.
  (int, int)? _instantAnchor;

  /// إعدادات التلاوة كما قُرئت آخر مرة، وطبعة الشيخ
  /// المحمَّلة فعليًا في المشغّل: تغيير الشيخ من
  /// الإعدادات يُكتشف بهما فيُعاد تحميل الآية بصوته.
  QuranAudioSettings _instantSettings = const QuranAudioSettings();
  String? _instantLoadedEdition;
  (int, int)? _instantLoadedVerse;
  int _instantRepeatsLeft = 0;

  /// مقطع الآية داخل ملف سورة كاملة لتلاوة مجلس (مجوّد/
  /// نادر/مرتل المنشاوي): لا رابط آية موثق لهذه الجلسات،
  /// فيُشغَّل ملف السورة من الكتالوج نفسه ويُقفز لبداية
  /// الآية بتوقيتات mp3quran الرسمية ويُوقف عند نهايتها،
  /// فالصوت صوت الشيخ المختار فعلًا لا بديل عنه. null
  /// لمرتل التسعة (ملف آية مباشر). الموضع والمدة المعروضان
  /// والمسحوبان داخل المقطع لا داخل ملف السورة كله.
  int? _instantSegmentStartMs;
  int? _instantSegmentEndMs;

  /// مفتاح مصدر المجلس المحمَّل (إصدار|سورة) حتى تنتقل
  /// الآيات داخل السورة نفسها بقفزة موضع بلا إعادة تحميل
  /// ملف السورة كل آية.
  String? _instantLoadedSourceKey;

  /// انتهاء مقطع جارٍ معالجته: مواضع لاحقة بعد حدّ الآية
  /// لا تعيد إطلاق الانتهاء نفسه.
  bool _instantSegmentCompleting = false;

  /// جيل التشغيل الفوري: إيقاف/تنقّل/إغلاق يلغي أي
  /// انتقال مؤجَّل (وقفة بين الآيات).
  int _instantGeneration = 0;

  /// تنسيق التشغيل المركزي (R-06): مالك واحد في
  /// AudioChannelHub — الآية تملكه عند بدئها فيقف غيرها،
  /// وبدء صوتيات/تلاوات يوقفها مؤقتًا بلا استئناف تلقائي.
  final AudioChannelHub _playbackHub = AudioChannelHub.instance;
  StreamSubscription<String?>? _instantOwnerSub;
  StreamSubscription<String>? _instantIntentSub;
  StreamSubscription<AudioInterruptionEvent>? _instantInterruptionSub;
  StreamSubscription<void>? _instantNoisySub;
  Timer? _instantAdhanTimer;

  /// أوقفها غيرها أو انقطاع جهاز: لا استئناف تلقائي بأي
  /// مسار (عودة من إعدادات التلاوات مثلًا) إلا بضغطة صريحة.
  bool _instantAutoResumeBlocked = false;

  bool get _isNight => _readerTheme == 'dark';

  Color get _accent =>
      _isNight ? const Color(0xFFFFB27A) : const Color(0xFFB83A18);

  // ألوان القارئ صريحة بوضعه هو: سياق build خارج غلاف ثيم
  // القارئ، فالاعتماد على سطوع السياق وحده كان يخفي القوائم
  // والأرقام ليلًا عند اختلاف ثيم التطبيق عن وضع المصحف.
  Color get _readerInk =>
      _isNight ? ThalabPalette.nightText : ThalabPalette.ink;

  Color get _readerMuted =>
      _isNight ? const Color(0xFFD8C7B2) : const Color(0xFF6B5B47);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentPage = widget.initialPage.clamp(1, 604);
    _pageController = PageController(initialPage: _currentPage - 1);
    if (widget.focusSurah != null && widget.focusVerse != null) {
      _selectedVerse = (
        widget.focusSurah!,
        widget.focusVerse!,
        quran.getVerse(
          widget.focusSurah!,
          widget.focusVerse!,
          verseEndSymbol: false,
        ),
      );
    }
    _instantPlayer.positionStream.listen((position) {
      if (_instantVerse == null) return;
      // حدّ مقطع آية المجلس: الوقوف عنده فورًا ثم نفس
      // قواعد انتهاء الآية (تكرار/تالية/حدّ النطاق)، فلا
      // يسرّب صوت الآية التالية فوق قرار الانتقال.
      final segmentEnd = _instantSegmentEndMs;
      if (segmentEnd != null &&
          !_instantSegmentCompleting &&
          _instantLoadedVerse == _instantVerse &&
          _instantPlayer.playing &&
          position.inMilliseconds >= segmentEnd - 60) {
        _instantSegmentCompleting = true;
        unawaited(() async {
          await _instantPlayer.pause();
          await _onInstantCompleted();
        }());
        return;
      }
      if (mounted && _instantDragMs == null) {
        final segmentStart = _instantSegmentStartMs;
        setState(
          () => _instantPosition = segmentStart == null
              ? position
              : Duration(
                  milliseconds: (position.inMilliseconds - segmentStart).clamp(
                    0,
                    1 << 31,
                  ),
                ),
        );
      }
    });
    _instantPlayer.durationStream.listen((duration) {
      if (mounted && _instantVerse != null && _instantSegmentEndMs == null) {
        setState(() => _instantDuration = duration);
      }
    });
    _instantPlayer.playerStateStream.listen((state) {
      if (!mounted || _instantVerse == null) return;
      final completed = state.processingState == ProcessingState.completed;
      setState(() {
        _instantPlaying = state.playing && !completed;
        _instantLoading =
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering;
      });
      if (completed) unawaited(_onInstantCompleted());
    });
    _hookInstantCoordination();
    _initReaderPrefs();
    if (widget.isKhatmahMode) unawaited(_loadKhatmaPlan());
    if (_selectedVerse != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedVerse != null) {
          _openVerseSheet(_selectedVerse!.$1, _selectedVerse!.$2);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // علم اليقظة للنافذة كلها: يطفأ في الخلفية حتى لا يبقى
    // عالقًا، ويعود عند الرجوع إن كان مفعّلًا والقارئ ظاهرًا
    // (كنمط القبلة نفسه).
    if (state == AppLifecycleState.resumed) {
      if (_keepAwake && (ModalRoute.of(context)?.isCurrent ?? true)) {
        unawaited(ScreenAwake.apply(true));
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(ScreenAwake.apply(false));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _instantGeneration++;
    _instantAdhanTimer?.cancel();
    _khatmaToastTimer?.cancel();
    unawaited(_instantOwnerSub?.cancel());
    unawaited(_instantIntentSub?.cancel());
    unawaited(_instantInterruptionSub?.cancel());
    unawaited(_instantNoisySub?.cancel());
    AudioPlaybackCoordinator.instance.unregister(
      AudioPlaybackOwner.verse,
      _pauseInstantForOther,
    );
    _playbackHub.releaseMedia('verse');
    unawaited(ScreenAwake.apply(false));
    unawaited(_instantPlayer.stop());
    if (_instantProtectedFile != null) {
      QuranAudioStore.unprotect(_instantProtectedFile!);
    }
    _instantPlayer.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pageData = quran.getPageData(_currentPage);
    final firstSurah = pageData.first['surah'] as int;
    final firstVerse = pageData.first['start'] as int;
    final juzNumber = quran.getJuzNumber(firstSurah, firstVerse);
    // خلفية الصفحة والشاشة لون ورق واحد متناسق فاتحًا وليليًا،
    // فلا تظهر الصفحة كبطاقة غريبة فوق خلفية مختلفة.
    final paperBg = _isNight ? const Color(0xFF171512) : kMushafPaperLight;

    return Theme(
      data: _mushafReaderThemeData(context, _isNight),
      child: Scaffold(
        backgroundColor: paperBg,
        body: SafeArea(
          child: Column(
            children: [
              _buildReaderHeader(firstSurah, firstVerse, juzNumber),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: 604,
                        onPageChanged: (index) {
                          setState(() {
                            _currentPage = index + 1;
                            _selectedVerse = null;
                            _noteKhatmaPage(index + 1);
                          });
                          _savePageVisit(index + 1);
                        },
                        itemBuilder: (_, index) =>
                            _buildScannedMushafPage(index + 1),
                      ),
                    ),
                    // لا شريط سفلي دائم يلوّث الصفحة: كارت المشغّل
                    // المظلّل يظهر فوق أسفلها عند الاستماع فقط.
                    if (_instantVerse != null)
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: _buildInstantPlayerCard(),
                      ),
                    if (_showKhatmaToast)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 18,
                        child: Center(child: _buildKhatmaToast()),
                      ),
                  ],
                ),
              ),
              _buildReaderBottomDock(),
            ],
          ),
        ),
      ),
    );
  }

  /// شريط علوي صغير: رجوع بسهم لليمين داخل دائرة شفافة،
  /// وكبسولتا جزء وسورة صغيرتان بالتشكيل، بلا شريط كبير.
  Widget _buildReaderHeader(int firstSurah, int firstVerse, int juzNumber) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final ink = _isNight ? const Color(0xFFF4EAD8) : _readerInk;
    final glass = (_isNight ? Colors.white : Colors.white).withValues(
      alpha: _isNight ? 0.08 : 0.38,
    );
    final border = (_isNight ? Colors.white : const Color(0xFF745B37))
        .withValues(alpha: _isNight ? 0.14 : 0.18);
    Widget pill(String text, String label, VoidCallback onTap, Key key) =>
        Semantics(
          button: true,
          label: label,
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(99),
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Center(
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: glass,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    _uiDigits(context, text),
                    maxLines: 1,
                    style: TextStyle(
                      color: ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: MaterialLocalizations.of(context).backButtonTooltip,
            child: InkWell(
              key: const Key('mushaf_reader_back'),
              customBorder: const CircleBorder(),
              onTap: () => Navigator.maybePop(context),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: glass,
                      shape: BoxShape.circle,
                      border: Border.all(color: border),
                    ),
                    // السهم لليمين دائمًا كما طلب أحمد، لا ينعكس
                    // مع اتجاه الواجهة.
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
          pill(
            isArabic
                ? mushafVocalizedJuzTitle(juzNumber)
                : l10n.mushafJuzTitle(juzNumber),
            l10n.mushafJuzTitle(juzNumber),
            () => _openIndexSheet(juz: true),
            const Key('mushaf_juz_pill'),
          ),
          const Spacer(),
          pill(
            isArabic
                ? mushafVocalizedSurahTitle(firstSurah)
                : l10n.mushafSurahTitle(quran.getSurahNameEnglish(firstSurah)),
            l10n.mushafSurahTitle(
              isArabic
                  ? quran.getSurahNameArabic(firstSurah)
                  : quran.getSurahNameEnglish(firstSurah),
            ),
            () => _openIndexSheet(juz: false),
            const Key('mushaf_surah_pill'),
          ),
        ],
      ),
    );
  }

  Widget _buildKhatmaToast() {
    return Container(
      key: const Key('mushaf_khatma_toast'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF9B7BF7),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Text(
        AppLocalizations.of(context).mushafICompletedPage,
        style: const TextStyle(
          color: Color(0xFF121212),
          fontSize: 14,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  void _flashKhatmaToast() {
    _khatmaToastTimer?.cancel();
    setState(() => _showKhatmaToast = true);
    _khatmaToastTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _showKhatmaToast = false);
    });
  }

  /// الفكرة ٥: أزرار عائمة منفصلة صغيرة، كلها بنفس الحجم
  /// تمامًا بما فيها رقم الصفحة وصح الختمة، مرفوعة عن الحافة
  /// في دوائر شفافة هادية بلا كبسولة جامعة.
  Widget _buildReaderBottomDock() {
    final l10n = AppLocalizations.of(context);
    final ink = _isNight ? const Color(0xFFF4EAD8) : _readerInk;
    final glass = (_isNight ? const Color(0xFF2A2621) : const Color(0xFFFDF8EC))
        .withValues(alpha: 0.72);
    final border = (_isNight ? Colors.white : const Color(0xFF745B37))
        .withValues(alpha: _isNight ? 0.16 : 0.20);
    Widget circle({
      required Key key,
      required String label,
      required VoidCallback onTap,
      required Widget child,
      bool selected = false,
    }) => Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: key,
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: glass,
                shape: BoxShape.circle,
                border: Border.all(color: border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: _isNight ? 0.35 : 0.14,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
    Widget iconButton({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      bool selected = false,
    }) => circle(
      key: key,
      label: label,
      onTap: onTap,
      selected: selected,
      child: Icon(
        icon,
        size: 20,
        color: selected ? const Color(0xFF9B7BF7) : ink,
      ),
    );
    final saved = _savedPageBookmarks.contains(_currentPage);
    final shortcut = _shortcutVerse();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            circle(
              key: const Key('mushaf_page_number_button'),
              label:
                  '${l10n.mushafGoToPageTitle} • ${l10n.mushafHizbTitle(_mushafHizbNumber(shortcut.$1, shortcut.$2))}',
              onTap: _openGoToPage,
              child: Text(
                key: const Key('mushaf_page_number_circle'),
                _uiDigits(context, '$_currentPage'),
                maxLines: 1,
                style: TextStyle(
                  color: ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(width: 7),
            iconButton(
              key: const Key('mushaf_more_lines'),
              icon: Icons.settings_rounded,
              label: l10n.mushafSettingsTitle,
              onTap: _openReaderMore,
            ),
            const SizedBox(width: 7),
            iconButton(
              key: const Key('mushaf_dock_listen'),
              icon: _instantPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              label: l10n.recitationsListen,
              selected: _instantVerse != null,
              onTap: () {
                if (_instantPlaying) {
                  unawaited(_instantPlayer.pause());
                } else if (_instantVerse != null) {
                  unawaited(_resumeInstantPlayback());
                } else {
                  final verse = _shortcutVerse();
                  unawaited(_playVerseInstant(verse.$1, verse.$2));
                }
              },
            ),
            const SizedBox(width: 7),
            iconButton(
              key: const Key('mushaf_dock_bookmark'),
              icon: saved ? Icons.star_rounded : Icons.star_border_rounded,
              label: l10n.mushafSavePageBookmark,
              selected: saved,
              onTap: () => unawaited(_toggleCurrentPageBookmark()),
            ),
            if (widget.isKhatmahMode && _khatmaPlan != null) ...[
              const SizedBox(width: 7),
              _khatmaCheckCircle(_khatmaPlan!),
            ],
          ],
        ),
      ),
    );
  }

  /// دائرة صح الختمة بجانب رقم الصفحة: صغيرة، حولها شريط
  /// دائري يكتمل مع تقدم الورد (بما مرّ به القارئ يدويًا قبل
  /// الصح)، وضغطتها تحسب كل الصفحات التي مرّ بها حتى أبعد
  /// موضع وصله — قبل نهاية الورد أو عندها أو بعدها — بلا
  /// رجوع لبدايته وبلا صح لكل صفحة. قبل الورد فقط تعيد إليه.
  Widget _khatmaCheckCircle(_KhatmaPlan plan) {
    final l10n = AppLocalizations.of(context);
    final ward = plan.currentWardChunkPages;
    final pending = ward
        .where((page) => !plan.completedPages.contains(page))
        .toList();
    final furthest = _khatmaFurthestPage;
    final throughCurrent = plan.wardPagesThrough(_currentPage);
    final throughFurthest = furthest == null
        ? const <int>[]
        : plan.wardPagesThrough(furthest);
    final through = throughFurthest.length > throughCurrent.length
        ? throughFurthest
        : throughCurrent;
    final newlyPassed = through.where(pending.contains).toList();
    final canComplete = newlyPassed.isNotEmpty;
    final completesWard = canComplete && newlyPassed.length == pending.length;
    final beforeWard = !canComplete && plan.isBeforeCurrentWard(_currentPage);
    final label = plan.finished
        ? l10n.mushafKhatmaFinishedTitle
        : canComplete
        ? (completesWard ? l10n.mushafCompleteWard : l10n.mushafICompletedPage)
        : _uiDigits(context, l10n.mushafKhatmaContinueWard(plan.currentPage));
    final done = ward.where(plan.completedPages.contains).length;
    final total = ward.isEmpty ? plan.pagesPerDay : ward.length;
    // الشريط يعكس ما مرّ به فعلًا: المنجز المحفوظ وما قلبه
    // يدويًا في طريقه للصح، فيكتمل تدريجيًا مع تقدم الورد.
    final shownDone = (done + newlyPassed.length).clamp(0, total);
    final progress = total <= 0 ? 0.0 : shownDone / total;
    final ringColor = const Color(0xFF9B7BF7);
    return Tooltip(
      message: plan.finished
          ? label
          : '$label • ${_uiDigits(context, l10n.mushafKhatmaWardProgress(shownDone, total, total - shownDone))}',
      child: Semantics(
        button: true,
        enabled: !plan.finished && !_khatmaBusy,
        label: label,
        child: InkWell(
          key: const Key('mushaf_khatma_check'),
          customBorder: const CircleBorder(),
          onTap: plan.finished || _khatmaBusy
              ? null
              : canComplete
              ? () {
                  _flashKhatmaToast();
                  unawaited(_completeKhatmaPage());
                }
              : beforeWard
              ? () => _goToReaderPage(plan.currentPage)
              : () => unawaited(_completeKhatmaPage()),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: SizedBox(
                key: const Key('mushaf_khatma_progress_ring'),
                width: 44,
                height: 44,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: plan.finished ? 1 : progress,
                      strokeWidth: 2.6,
                      strokeCap: StrokeCap.round,
                      color: ringColor.withValues(alpha: _isNight ? 0.95 : 0.8),
                      backgroundColor: ringColor.withValues(
                        alpha: _isNight ? 0.22 : 0.16,
                      ),
                    ),
                    Center(
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              (_isNight
                                      ? const Color(0xFF2A2621)
                                      : const Color(0xFFEEE8FF))
                                  .withValues(alpha: 0.72),
                        ),
                        child: Icon(
                          canComplete || plan.finished
                              ? Icons.check_rounded
                              : Icons.menu_book_rounded,
                          size: 20,
                          color: ringColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  (int, int) _shortcutVerse() {
    final pageData = quran.getPageData(_currentPage);
    final selected = _selectedVerse;
    if (selected != null) {
      for (final segment in pageData) {
        if (segment['surah'] == selected.$1 &&
            selected.$2 >= (segment['start'] as int) &&
            selected.$2 <= (segment['end'] as int)) {
          return (selected.$1, selected.$2);
        }
      }
    }
    return (pageData.first['surah'] as int, pageData.first['start'] as int);
  }

  /// «المزيد» بلا تلاوة نهائيًا (لها ركنها الخاص): بلاطات
  /// الصفحة، ثم محتوى إعدادات المصحف ظاهرًا كله في اللوحة
  /// نفسها مرتبًا — لا صفحة إعدادات منفصلة وبلا بحث.
  void _openReaderMore() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _isNight ? kMushafPaperNight : kMushafPaperLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: StatefulBuilder(
          builder: (context, setSheetState) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.86,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _readerMuted.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // «المزيد»: عنوان وسياق الصفحة، ثم ثلاث
                    // أدوات دائرية موزعة بتناسق على العرض كله
                    // (حُذفت دائرة حفظ الصفحة كعلامة بطلب
                    // أحمد؛ العلامة باقية في قاعدة القارئ).
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            l10n.navMore,
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _isNight
                                ? ThalabPalette.nightSoft
                                : const Color(0xFFFFF3DC),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: _isNight
                                  ? const Color(0xFF4A3A2A)
                                  : const Color(0xFFE3D5B8),
                            ),
                          ),
                          child: Text(
                            _uiDigits(
                              context,
                              '${Localizations.localeOf(context).languageCode == 'ar' ? quran.getSurahNameArabic(_shortcutVerse().$1) : quran.getSurahNameEnglish(_shortcutVerse().$1)}'
                              ' · ${l10n.mushafJuzTitle(quran.getJuzNumber(_shortcutVerse().$1, _shortcutVerse().$2))}'
                              ' · $_currentPage',
                            ),
                            style: TextStyle(
                              color: _readerMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _moreSectionLabel(l10n.mushafMoreTools),
                    Container(
                      padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
                      decoration: BoxDecoration(
                        color: _isNight
                            ? ThalabPalette.nightCard
                            : const Color(0xFFFFFDF8),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isNight
                              ? const Color(0xFF4A3A2A)
                              : const Color(0xFFE3D5B8),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _moreIconAction(
                            key: const Key('mushaf_more_search'),
                            icon: Icons.search_rounded,
                            color: ThalabPalette.sageDeep,
                            label: l10n.mushafSearchShort,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _openReaderSearch();
                            },
                          ),
                          _moreIconAction(
                            key: const Key('mushaf_more_share_page'),
                            icon: Icons.ios_share_rounded,
                            color: ThalabPalette.goldDeep,
                            label: l10n.mushafSharePageTooltip,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              unawaited(_shareCurrentPageImage());
                            },
                          ),
                          _moreIconAction(
                            key: const Key('mushaf_more_tafsir_page'),
                            icon: Icons.menu_book_rounded,
                            color: ThalabPalette.ember,
                            label: l10n.mushafTafsirPage,
                            onTap: () {
                              Navigator.pop(sheetContext);
                              unawaited(_openPageTafsirSheet());
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    _moreSectionLabel(l10n.mushafDownloadByPart),
                    _downloadChoicesCard(sheetContext),
                    const SizedBox(height: 18),
                    _moreSectionLabel(l10n.mushafSettingsTitle),
                    _readerMoreSettings(
                      sheetContext,
                      () => setSheetState(() {}),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _moreIconAction({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool selected = false,
    Color? color,
  }) {
    final actionColor = color ?? _accent;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Haptics.selectionClick();
            onTap();
          },
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: actionColor.withValues(
                        alpha: _isNight ? 0.24 : 0.13,
                      ),
                      border: Border.all(
                        color: actionColor.withValues(alpha: 0.38),
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 25,
                      color: _isNight
                          ? Color.lerp(actionColor, Colors.white, 0.35)
                          : actionColor,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _readerInk,
                      fontSize: 11.5,
                      height: 1.25,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _moreSectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 3,
            decoration: BoxDecoration(
              color: ThalabPalette.orange.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: TextStyle(
              color: _readerMuted,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  /// بحث المصحف من «المزيد»: نفس بحث الرئيسية، والنتيجة تنتقل
  /// داخل القارئ نفسه لصفحتها وتظلّل الآية إن وجدت.
  void _openReaderSearch() {
    showSearch(
      context: context,
      delegate: _QuranSmartSearchDelegate(
        l10n: AppLocalizations.of(context),
        onSelectMatch: (match) {
          if (match.page >= 1 && match.page <= 604) {
            _pageController.jumpToPage(match.page - 1);
          }
          final verseNum = match.verseNum;
          setState(() {
            _currentPage = match.page.clamp(1, 604);
            _selectedVerse = verseNum == null
                ? null
                : (
                    match.surahNum,
                    verseNum,
                    quran.getVerse(
                      match.surahNum,
                      verseNum,
                      verseEndSymbol: false,
                    ),
                  );
          });
          _savePageVisit(
            match.page.clamp(1, 604),
            surah: match.surahNum,
            verse: verseNum,
          );
        },
      ),
    );
  }

  /// ربط تنسيق التشغيل المركزي مرة واحدة عند فتح القارئ
  /// (R-06): ملكية أو نية صوتيات/تلاوات توقف الآية مؤقتًا،
  /// وانقطاع الجهاز يوقفه بيد القارئ فلا استئناف خفي.
  void _hookInstantCoordination() {
    // مقعد الآية في منسق التشغيل الواحد (AUD-07): أي بدء
    // آخر (صوتيات/تلاوات/قاصّ/معاينة) يوقفها مؤقتًا بلا
    // استئناف تلقائي، وبدؤها هي يطالب فيوقف الباقين.
    AudioPlaybackCoordinator.instance.register(
      AudioPlaybackOwner.verse,
      _pauseInstantForOther,
    );
    _instantOwnerSub = _playbackHub.mediaOwnerChanges.listen((owner) {
      if (verseOtherPlaybackAction(owner) ==
          VersePlaybackAction.pauseNoResume) {
        unawaited(_pauseInstantForOther());
      }
    });
    _instantIntentSub = _playbackHub.playbackIntents.listen((owner) {
      if (verseOtherPlaybackAction(owner) ==
          VersePlaybackAction.pauseNoResume) {
        unawaited(_pauseInstantForOther());
      }
    });
    unawaited(_hookInstantAudioSession());
  }

  Future<void> _hookInstantAudioSession() async {
    try {
      final session = await AudioSession.instance;
      if (!mounted) return;
      _instantInterruptionSub = session.interruptionEventStream.listen(
        (event) => unawaited(_onInstantInterruption(event)),
      );
      _instantNoisySub = session.becomingNoisyEventStream.listen(
        (_) => unawaited(_pauseInstantForOther()),
      );
    } catch (e) {
      // غياب الجلسة (اختبار/منصة أخرى): مسح الأذان الدوري
      // يبقى حارس الإيقاف النهائي، ولا استئناف وهمي يُخترع.
      ErrorLog.instance.record(
        'mushaf instant audio session unavailable',
        StackTrace.current,
        kind: 'quran',
        where: 'mushaf:instant-audio-session',
        errorType: '${e.runtimeType}',
      );
    }
  }

  Future<bool> _instantAdhanActive() async =>
      (await RafiqNotificationsService.instance.adhanState())['active'] == true;

  /// مسح أذان احتياطي ما دام كارت الآية حاضرًا (جارية أو
  /// موقوفة مؤقتًا): الأذان ينهيها نهائيًا ولو فات حدث
  /// الانقطاع أو بدأ صامتًا ثم علا صوته.
  void _syncInstantAdhanWatch() {
    if (_instantVerse != null && _instantAdhanTimer == null) {
      _instantAdhanTimer = Timer.periodic(
        const Duration(seconds: 4),
        (_) => unawaited(_checkInstantAdhan()),
      );
    } else if (_instantVerse == null) {
      _instantAdhanTimer?.cancel();
      _khatmaToastTimer?.cancel();
      _instantAdhanTimer = null;
    }
  }

  Future<void> _checkInstantAdhan() async {
    if (_instantVerse == null) return;
    if (await _instantAdhanActive()) {
      await _stopInstantListen(clear: true);
    }
  }

  /// صوتيات أو تلاوات بدأت (أو فصلت سماعة): الآية تقف
  /// مؤقتًا ويبقى كارتها وموضعها، ولا تستأنف وحدها أبدًا —
  /// الاستئناف بضغطة صريحة تملك التشغيل من جديد (R-06).
  /// إبطال الجيل يلغي تحميلًا أو وقفة آيات أو تكرارًا معلّقًا
  /// فلا يخرج صوتها بعد قصد أحدث.
  Future<void> _pauseInstantForOther() async {
    if (_instantVerse == null) return;
    _instantAutoResumeBlocked = true;
    _instantGeneration++;
    _playbackHub.releaseMedia('verse');
    await _instantPlayer.pause();
    if (mounted && _instantVerse != null) {
      setState(() {
        _instantPlaying = false;
        _instantLoading = false;
      });
    }
  }

  /// انقطاع جهاز (أذان/مكالمة/تطبيق آخر): إيقاف فوري أولًا
  /// فلا تعلو الآية فوقه أثناء فحص الأذان، ثم القرار: أذان
  /// نشط إيقاف نهائي يزيل الكارت، وغيره مؤقت بلا استئناف
  /// وحده عند عودة التركيز (R-06).
  Future<void> _onInstantInterruption(AudioInterruptionEvent event) async {
    if (_instantVerse == null || !event.begin) return;
    final kind = switch (event.type) {
      AudioInterruptionType.pause => PlaybackInterruptionKind.pause,
      AudioInterruptionType.duck => PlaybackInterruptionKind.duck,
      AudioInterruptionType.unknown => PlaybackInterruptionKind.unknown,
    };
    if (kind == PlaybackInterruptionKind.duck) return;
    _instantAutoResumeBlocked = true;
    final generation = ++_instantGeneration;
    _playbackHub.releaseMedia('verse');
    await _instantPlayer.pause();
    final action = verseInterruptionAction(
      begin: true,
      kind: kind,
      adhanActive: await _instantAdhanActive(),
      versePresent: _instantVerse != null,
    );
    if (action == VersePlaybackAction.stopFinal) {
      await _stopInstantListen(clear: true);
    } else if (generation == _instantGeneration &&
        mounted &&
        _instantVerse != null) {
      setState(() {
        _instantPlaying = false;
        _instantLoading = false;
      });
    }
  }

  Future<void> _stopInstantListen({bool clear = false}) async {
    _instantGeneration++;
    _playbackHub.releaseMedia('verse');
    _instantLoadedSourceKey = null;
    await _instantPlayer.stop();
    if (_instantProtectedFile != null) {
      QuranAudioStore.unprotect(_instantProtectedFile!);
      _instantProtectedFile = null;
    }
    if (clear) {
      _instantAutoResumeBlocked = false;
      if (mounted) {
        setState(() {
          _instantVerse = null;
          _instantAnchor = null;
          _instantLoadedEdition = null;
          _instantLoadedVerse = null;
          _instantSegmentStartMs = null;
          _instantSegmentEndMs = null;
          _instantSegmentCompleting = false;
          _instantPlaying = false;
          _instantLoading = false;
          _instantPosition = Duration.zero;
          _instantDuration = null;
        });
      } else {
        _instantVerse = null;
      }
      _syncInstantAdhanWatch();
    }
  }

  /// إعدادات الاستماع مع استرجاع الإصدار المحفوظ الخام:
  /// تحميل الإعدادات يطبّع أي إصدار خارج قائمتي المرتل
  /// والمجالس القديمة لأول قارئ، ومرتل المنشاوي من
  /// الكتالوج ليس فيهما، فبدون الاسترجاع يضيع اختيار
  /// المستخدم بصمت ويُشغَّل صوت شيخ آخر باسم آخر.
  Future<QuranAudioSettings> _loadInstantSettings() async {
    final settings = await QuranAudioSettings.load();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('quran_audio_reciter');
    if (raw != null &&
        raw != settings.reciterEdition &&
        mushafSheikhRecitationForEdition(raw) != null) {
      return settings.copyWith(reciterEdition: raw);
    }
    return settings;
  }

  /// اسم الشيخ المعروض في كارت المشغّل، مع اسم تلاوته
  /// إن لم تكن مرتل التسعة حتى يرى المستخدم اختياره كما هو.
  String _instantDisplayName(String edition) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final found = mushafSheikhRecitationForEdition(edition);
    if (found == null) {
      final reciter = quranReciterByEdition(edition);
      return arabic ? reciter.nameAr : reciter.nameEn;
    }
    final (sheikh, recitation) = found;
    final name = arabic ? sheikh.nameAr : sheikh.nameEn;
    if (!recitation.isMajlisSession) return name;
    final label = arabic ? recitation.labelAr : recitation.labelEn;
    return '$name · $label';
  }

  /// توقيتات آيات سورة لتلاوة مجلس من خدمة mp3quran
  /// الرسمية نفسها التي يزامن بها قسم التلاوات، بكاش
  /// الملف نفسه وحدوده (تغطية كاملة فقط، عمر ٣٠ يومًا،
  /// والمنتهي الكامل احتياط عند فشل التجديد). فارغة إن
  /// تعذّرت، فيجرّب التشغيل رابط آية الخدمة نفسها بدلًا
  /// من تشغيل السورة من أولها فوق آية أخرى.
  Future<List<QuranAyahTiming>> _loadMajlisTimings(
    MushafRecitationOption recitation,
    int surah,
  ) async {
    final code = recitation.timingsCode;
    if (code == null) return const [];
    final maxVerse = quran.getVerseCount(surah);
    File? cacheFile;
    var stale = const <QuranAyahTiming>[];
    try {
      final dir = await QuranAudioStore.dir();
      cacheFile = File(
        '${dir.path}/'
        '${quranTimingsCacheFileName(recitation.edition, surah)}',
      );
      if (await cacheFile.exists()) {
        final cached = parseQuranAyahTimings(
          await cacheFile.readAsString(),
          maxVerse: maxVerse,
        );
        if (cached.isNotEmpty) {
          if (quranTimingsCacheFresh(
            (await cacheFile.stat()).modified,
            DateTime.now(),
          )) {
            return cached;
          }
          stale = cached;
        }
      }
    } catch (e) {
      debugPrint('mushaf majlis timings cache: $e');
    }
    try {
      final url =
          'https://api.mp3quran.net/v4/recitations/$code'
          '/surahs/$surah/ayah-timings';
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10);
      try {
        final request = await client
            .getUrl(Uri.parse(url))
            .timeout(const Duration(seconds: 15));
        final response = await request.close().timeout(
          const Duration(seconds: 20),
        );
        if (response.statusCode != 200) {
          await response.drain<void>();
          return stale;
        }
        final chunks = <int>[];
        await for (final chunk in response) {
          chunks.addAll(chunk);
          if (chunks.length > 1024 * 1024) return stale;
        }
        final text = utf8.decode(chunks);
        final timings = parseQuranAyahTimings(text, maxVerse: maxVerse);
        if (timings.isEmpty) return stale;
        if (cacheFile != null) {
          try {
            final tmp = File('${cacheFile.path}.part');
            await tmp.writeAsString(text, flush: true);
            await tmp.rename(cacheFile.path);
          } catch (e) {
            debugPrint('mushaf majlis timings cache write: $e');
          }
        }
        return timings;
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      debugPrint('mushaf majlis timings fetch: $e');
      return stale;
    }
  }

  /// استماع فوري: يشغّل الآية الآن بصوت الشيخ المحفوظ فعلًا
  /// (رابط وكاش طبعة الشيخ نفسه)، بلا فتح شيت التلاوة.
  Future<void> _playVerseInstant(
    int rawSurah,
    int rawVerse, {
    bool resetAnchor = true,
    bool autoplay = true,
  }) async {
    // حدود صارمة: سورة 1..114 وآية داخل عدد آياتها، فلا يصل
    // رقم آية عالمي خارج المصحف لأي رابط أو ملف كاش.
    final surah = rawSurah.clamp(1, 114);
    final verse = rawVerse.clamp(1, quran.getVerseCount(surah));
    // جيل جديد لكل نقل: حدث انتهاء الآية السابقة أو تحميلها
    // المتأخر لا يتقدم بالآية الحالية خطوة ثانية (١ ← ٣)،
    // وبدء صوت آخر أو أذان أثناء التحميل يبطل هذا البدء عند
    // أول فحص بعد انتظاره فلا يخرج فوق قصد أحدث (R-06).
    final generation = ++_instantGeneration;
    _instantLoadedVerse = null;
    if (autoplay) _instantAutoResumeBlocked = false;
    Haptics.selectionClick();
    if (resetAnchor) _instantAnchor = (surah, verse);
    // تثبيت الآية والحالة فورًا قبل أي انتظار، فلا يقرأ
    // السابق/التالي السريع آية قديمة ويقفز خطأ.
    if (mounted) {
      setState(() {
        _instantVerse = (surah, verse);
        _instantLoading = true;
        _instantPosition = Duration.zero;
        _instantDuration = null;
        _instantDragMs = null;
      });
    }
    _syncInstantAdhanWatch();
    final l10n = AppLocalizations.of(context);
    try {
      if (autoplay) {
        // الأذان يوقف سماع الآية نهائيًا: بدء أثناء أذان
        // نشط (ولو صامتًا منتظرًا) لا يخرج فوقه أصلًا.
        if (await _instantAdhanActive()) {
          if (generation == _instantGeneration) {
            await _stopInstantListen(clear: true);
          }
          return;
        }
        if (!mounted || generation != _instantGeneration) return;
        // ملكية التشغيل قبل التحميل وأول صوت: الصوتيات
        // والتلاوات تقف ويلغى استئنافها المعلّق الآن، فلا
        // تداخل أثناء تحميل الآية ولا استئناف وحده بعدها.
        // مطالبة منسق AUD-07 توقف القاصّ والمعاينة أيضًا،
        // وإزاحة أثناءها تبطل هذا البدء بجيله فلا يخرج فوق
        // قصد أحدث.
        _playbackHub.claimMedia('verse');
        final stillActive = await AudioPlaybackCoordinator.instance.claim(
          AudioPlaybackOwner.verse,
        );
        if (!stillActive || generation != _instantGeneration) return;
      }
      final settings = await _loadInstantSettings();
      if (!mounted || generation != _instantGeneration) return;
      _instantSettings = settings;
      final times = settings.repeatAyahTimes;
      _instantRepeatsLeft = times > 0 ? times - 1 : 0;
      final found = mushafSheikhRecitationForEdition(settings.reciterEdition);
      final recitation = found?.$2;
      final global = quranGlobalAyahNumber(surah, verse);
      setState(() {
        _instantVerse = (surah, verse);
        _selectedVerse = (
          surah,
          verse,
          quran.getVerse(surah, verse, verseEndSymbol: false),
        );
        _instantReciterName = _instantDisplayName(settings.reciterEdition);
        _instantLoading = true;
        _instantPosition = Duration.zero;
        _instantDuration = null;
      });
      // تلاوة جزئية (رفعت ٣٠ سورة، الصياد ٦٥) لا تشمل
      // هذه السورة: رسالة صريحة ووقوف، لا صوت شيخ آخر
      // ولا اسم ميت يبدو شغالًا وهو لا يعمل.
      if (recitation != null && !recitation.coversSurah(surah)) {
        _instantSegmentStartMs = null;
        _instantSegmentEndMs = null;
        _instantLoadedSourceKey = null;
        await _instantPlayer.pause();
        if (!mounted || generation != _instantGeneration) return;
        _playbackHub.releaseMedia('verse');
        final arabic = Localizations.localeOf(context).languageCode == 'ar';
        setState(() {
          _instantLoading = false;
          _instantPlaying = false;
        });
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                arabic
                    ? 'تلاوة ${found!.$1.nameAr} لا تشمل سورة '
                          '${quran.getSurahNameArabic(surah)}، اختر شيخًا آخر لهذه السورة'
                    : "${found!.$1.nameEn}'s recitation does not include "
                          'surah ${quran.getSurahName(surah)}; choose another sheikh for it',
              ),
            ),
          );
        return;
      }
      if (recitation != null && recitation.isMajlisSession) {
        // جلسة مجلس: ملف السورة الكاملة من الكتالوج
        // الموثق (أو منزّله المحلي) ومقطع الآية بتوقيتات
        // الخدمة الرسمية. تعذّرت التوقيتات: رابط آية
        // الخدمة نفسها بكود الجلسة، وفشله رسالة فشل
        // صادقة من catch تحت لا تشغيل لآية أخرى.
        final timings = await _loadMajlisTimings(recitation, surah);
        if (!mounted || generation != _instantGeneration) return;
        QuranAyahTiming? timing;
        for (final row in timings) {
          if (row.verse == verse) timing = row;
        }
        if (timing == null) {
          _instantSegmentStartMs = null;
          _instantSegmentEndMs = null;
          _instantLoadedSourceKey = null;
          await _instantPlayer.stop();
          if (generation != _instantGeneration) return;
          if (_instantProtectedFile != null) {
            QuranAudioStore.unprotect(_instantProtectedFile!);
            _instantProtectedFile = null;
          }
          await _instantPlayer.setUrl(
            'https://api.mp3quran.net/v4/recitations/'
            '${recitation.timingsCode}/surahs/$surah/clip?ayah=$verse',
          );
        } else {
          _instantSegmentStartMs = timing.startMs;
          _instantSegmentEndMs = timing.endMs;
          _instantSegmentCompleting = false;
          if (mounted) {
            setState(
              () => _instantDuration = Duration(
                milliseconds: timing!.endMs - timing.startMs,
              ),
            );
          }
          final sourceKey = '${recitation.edition}|$surah';
          if (_instantLoadedSourceKey != sourceKey) {
            await _instantPlayer.stop();
            if (generation != _instantGeneration) return;
            if (_instantProtectedFile != null) {
              QuranAudioStore.unprotect(_instantProtectedFile!);
              _instantProtectedFile = null;
            }
            final surahFile = await QuranAudioStore.fileForSurah(
              surah,
              edition: recitation.edition,
            );
            if (!mounted || generation != _instantGeneration) return;
            if (await QuranAudioStore.isDownloaded(
              surah,
              edition: recitation.edition,
            )) {
              _instantProtectedFile = surahFile;
              QuranAudioStore.protect(surahFile);
              QuranAudioStore.markUsed(surahFile);
              await _instantPlayer.setFilePath(surahFile.path);
            } else {
              await _instantPlayer.setUrl(recitation.surahUrl(surah));
            }
            if (generation != _instantGeneration) return;
            _instantLoadedSourceKey = sourceKey;
          }
          await _instantPlayer.seek(Duration(milliseconds: timing.startMs));
          if (generation != _instantGeneration) return;
        }
      } else {
        _instantSegmentStartMs = null;
        _instantSegmentEndMs = null;
        _instantLoadedSourceKey = null;
        final file = await QuranAudioStore.fileForAyah(
          global,
          edition: settings.reciterEdition,
        );
        if (!mounted || generation != _instantGeneration) return;
        await _instantPlayer.stop();
        if (generation != _instantGeneration) return;
        if (_instantProtectedFile != null) {
          QuranAudioStore.unprotect(_instantProtectedFile!);
          _instantProtectedFile = null;
        }
        if (await file.exists()) {
          if (generation != _instantGeneration) return;
          _instantProtectedFile = file;
          QuranAudioStore.protect(file);
          QuranAudioStore.markUsed(file);
          await _instantPlayer.setFilePath(file.path);
        } else {
          if (generation != _instantGeneration) return;
          await _instantPlayer.setUrl(
            quranMp3QuranAyahUrl(
                  surah,
                  verse,
                  edition: settings.reciterEdition,
                ) ??
                quranAyahAudioUrl(global, edition: settings.reciterEdition),
          );
        }
      }
      if (generation != _instantGeneration) return;
      _instantLoadedEdition = settings.reciterEdition;
      _instantLoadedVerse = (surah, verse);
      await _instantPlayer.setSpeed(settings.speed);
      if (generation != _instantGeneration) return;
      if (autoplay) {
        // أذان بدأ أثناء التحميل ولم يصل حدث انقطاعه بعد:
        // فحص أخير قبل أول صوت، وإيقاف نهائي إن نشط.
        if (await _instantAdhanActive()) {
          if (generation == _instantGeneration) {
            await _stopInstantListen(clear: true);
          }
          return;
        }
        if (generation != _instantGeneration) return;
        await _instantPlayer.play();
      } else if (mounted) {
        // تحميل صامت بعد تغيير الشيخ أثناء الإيقاف: الكارت
        // يعرض الشيخ الجديد والضغطة التالية تشغّل صوته هو،
        // بلا ملكية تشغيل ولا إيقاف لصوت آخر ما دام صامتًا.
        setState(() {
          _instantLoading = false;
          _instantPlaying = false;
        });
      }
    } catch (e) {
      debugPrint('mushaf instant listen: $e');
      // فشل بدء أبطله قصد أحدث لا يحرر ملكية غيره ولا
      // يعرض رسالة عن آية لم تعد مطلوبة.
      if (!mounted || generation != _instantGeneration) return;
      if (autoplay) _playbackHub.releaseMedia('verse');
      setState(() {
        _instantLoading = false;
        _instantPlaying = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.quranAudioPlayFailed)));
    }
  }

  /// انتهت آية في المشغّل الفوري: نفس قواعد شيت التلاوة —
  /// تكرار الآية إن طُلب، وإلا التالية داخل النطاق المحفوظ
  /// (عابرةً حدود السور في الصفحة/الجزء) بعد وقفة اختيارية،
  /// والوقوف عند حدّ النطاق، وتكرار السورة يعيدها من أولها.
  Future<void> _onInstantCompleted() async {
    final current = _instantVerse;
    // انتهاء يصل أثناء نقل يدوي يخص الآية السابقة لا الحالية:
    // لا تقدم إلا لآية محمّلة فعلًا هي نفسها المعروضة.
    if (current == null || _instantLoadedVerse != current) return;
    _instantLoadedVerse = null;
    // صوت آخر أو انقطاع أوقفها عند حد الانتهاء: لا تكرار
    // ولا انتقال تلقائي فوقه (R-06).
    if (_instantAutoResumeBlocked) {
      _playbackHub.releaseMedia('verse');
      return;
    }
    // استمرار تلقائي يرث مطالبة الآية وحدها (AUD-07):
    // اكتمال وصل بعد إزاحتها بمشغّل أحدث لا يكرر ولا
    // ينتقل فوقه.
    final activeOwner = AudioPlaybackCoordinator.instance.activeOwner;
    if (activeOwner != null && activeOwner != AudioPlaybackOwner.verse) {
      _playbackHub.releaseMedia('verse');
      return;
    }
    final generation = _instantGeneration;
    final settings = _instantSettings;
    if (settings.repeat == QuranAudioRepeat.ayah &&
        (settings.repeatAyahTimes == 0 || _instantRepeatsLeft > 0)) {
      if (_instantRepeatsLeft > 0) _instantRepeatsLeft--;
      try {
        // أذان بدأ عند حد الانتهاء: إيقاف نهائي لا تكرار فوقه.
        if (await _instantAdhanActive()) {
          if (generation == _instantGeneration) {
            await _stopInstantListen(clear: true);
          }
          return;
        }
        if (generation != _instantGeneration) return;
        await _instantPlayer.seek(
          Duration(milliseconds: _instantSegmentStartMs ?? 0),
        );
        if (generation != _instantGeneration) return;
        _instantSegmentCompleting = false;
        _instantLoadedVerse = current;
        await _instantPlayer.play();
      } catch (e) {
        debugPrint('mushaf instant repeat: $e');
      }
      return;
    }
    final anchor = _instantAnchor ?? current;
    final next = quranAudioNextInRange(
      range: settings.range,
      anchorSurah: anchor.$1,
      anchorVerse: anchor.$2,
      surah: current.$1,
      verse: current.$2,
    );
    if (next == null) {
      if (settings.range == QuranAudioRange.surah &&
          settings.repeat == QuranAudioRepeat.surah) {
        await _advanceInstantTo(current.$1, 1, resetAnchor: true);
      } else {
        // حد النطاق: الملكية تُحرَّر فتعود أفعال السماعة
        // لصاحب إشعارها، والكارت يبقى للتشغيل بضغطة.
        _playbackHub.releaseMedia('verse');
      }
      return;
    }
    await _advanceInstantTo(next.$1, next.$2);
  }

  /// انتقال تلقائي في المشغّل الفوري مع وقفة ما بين
  /// الآيات إن فُعّلت؛ أي تدخّل أثناء الوقفة يلغيه،
  /// والصفحة تتبع الآية عند عبور حدّها.
  Future<void> _advanceInstantTo(
    int surah,
    int verse, {
    bool resetAnchor = false,
  }) async {
    final generation = _instantGeneration;
    if (_instantSettings.pauseBetweenAyahs) {
      await Future<void>.delayed(
        Duration(seconds: _instantSettings.pauseSeconds),
      );
      if (!mounted || generation != _instantGeneration) return;
    }
    final page = quran.getPageNumber(surah, verse);
    if (page != _currentPage) _pageController.jumpToPage(page - 1);
    await _playVerseInstant(surah, verse, resetAnchor: resetAnchor);
  }

  String _instantClock(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return _uiDigits(context, '$m:$sec');
  }

  Future<void> _stepInstantVerse(int delta) async {
    final current = _instantVerse;
    if (current == null) return;
    var surah = current.$1;
    var verse = current.$2 + delta;
    if (verse < 1) {
      if (surah == 1) return;
      surah--;
      verse = quran.getVerseCount(surah);
    } else if (verse > quran.getVerseCount(surah)) {
      if (surah == 114) return;
      surah++;
      verse = 1;
    }
    final page = quran.getPageNumber(surah, verse);
    if (page != _currentPage) _pageController.jumpToPage(page - 1);
    await _playVerseInstant(surah, verse);
  }

  /// اختيار الشيخ والتلاوة من المصحف: قائمة قسم التلاوات
  /// نفسها — ١٥ شيخًا بصورهم الدائرية (أو بديل حرفي لمن
  /// لا صورة موثقة له) و١٩ تلاوة بعلامة اختيار وبحث —
  /// بدل قائمة الأسماء النصية القديمة. تلاوة جزئية لا
  /// تشمل سورة الآية الحالية معطّلة بسببها صراحة، فلا
  /// اسم ميت. الاختيار يُحفظ ويُشغَّل فورًا بصوته.
  Future<void> _chooseInstantReciter() async {
    final settings = await _loadInstantSettings();
    if (!mounted) return;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final currentSurah = _instantVerse?.$1;
    final sheikhs = kMushafSheikhOptions;
    final recitationCount = sheikhs.fold<int>(
      0,
      (sum, sheikh) => sum + sheikh.recitations.length,
    );
    String normalize(String input) => input
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ـ', '')
        .toLowerCase()
        .trim();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _isNight ? ThalabPalette.night : ThalabPalette.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        var query = '';
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final needle = normalize(query);
            final visible = sheikhs.where((sheikh) {
              if (needle.isEmpty) return true;
              return normalize(sheikh.nameAr).contains(needle) ||
                  normalize(sheikh.nameEn).contains(needle) ||
                  sheikh.recitations.any(
                    (r) =>
                        normalize(r.labelAr).contains(needle) ||
                        normalize(r.labelEn).contains(needle),
                  );
            }).toList();
            return SizedBox(
              key: const Key('mushaf_reciter_picker'),
              height: MediaQuery.sizeOf(sheetContext).height * 0.88,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            arabic
                                ? 'اختر الشيخ والتلاوة'
                                : 'Choose sheikh and recitation',
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: AppLocalizations.of(context).commonClose,
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: Icon(Icons.close_rounded, color: _readerInk),
                        ),
                      ],
                    ),
                    Text(
                      arabic
                          ? '${sheikhs.length} شيخًا · $recitationCount تلاوة من قسم التلاوات'
                          : '${sheikhs.length} sheikhs · $recitationCount recitations',
                      style: TextStyle(
                        color: _readerMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('mushaf_reciter_search'),
                      onChanged: (value) => setSheetState(() => query = value),
                      style: TextStyle(color: _readerInk),
                      decoration: InputDecoration(
                        hintText: arabic
                            ? 'ابحث عن شيخ أو تلاوة…'
                            : 'Search a sheikh or recitation…',
                        hintStyle: TextStyle(color: _readerMuted),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: _readerMuted,
                        ),
                        filled: true,
                        fillColor: _isNight
                            ? ThalabPalette.nightCard
                            : const Color(0xFFFFFDF8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: _accent.withValues(alpha: 0.35),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: _accent.withValues(alpha: 0.35),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: _accent, width: 1.6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: visible.isEmpty
                          ? Center(
                              child: Text(
                                arabic
                                    ? 'لا يوجد شيخ بهذا الاسم'
                                    : 'No sheikh with this name',
                                style: TextStyle(
                                  color: _readerMuted,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            )
                          : ListView.separated(
                              itemCount: visible.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (itemContext, index) {
                                final sheikh = visible[index];
                                final selectedSheikh = sheikh.recitations.any(
                                  (r) => r.edition == settings.reciterEdition,
                                );
                                final name = arabic
                                    ? sheikh.nameAr
                                    : sheikh.nameEn;
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: _isNight
                                        ? ThalabPalette.nightCard
                                        : const Color(0xFFFFFDF8),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: selectedSheikh
                                          ? _accent
                                          : _accent.withValues(alpha: 0.22),
                                      width: selectedSheikh ? 1.8 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          _mushafSheikhAvatar(sheikh, name),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              arabic
                                                  ? 'الشيخ $name'
                                                  : 'Sheikh $name',
                                              style: TextStyle(
                                                color: _readerInk,
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ),
                                          if (selectedSheikh)
                                            Icon(
                                              Icons.check_circle_rounded,
                                              color: _accent,
                                              size: 24,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          for (final recitation
                                              in sheikh.recitations)
                                            _mushafRecitationChip(
                                              sheetContext,
                                              recitation,
                                              selected:
                                                  recitation.edition ==
                                                  settings.reciterEdition,
                                              enabled:
                                                  currentSurah == null ||
                                                  recitation.coversSurah(
                                                    currentSurah,
                                                  ),
                                              arabic: arabic,
                                            ),
                                        ],
                                      ),
                                      if (currentSurah != null &&
                                          sheikh.recitations.any(
                                            (r) => !r.coversSurah(currentSurah),
                                          )) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          arabic
                                              ? 'التلاوة المعطّلة لا تشمل سورة ${quran.getSurahNameArabic(currentSurah)}'
                                              : 'The disabled recitation does not include surah ${quran.getSurahName(currentSurah)}',
                                          style: TextStyle(
                                            color: _readerMuted,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (chosen == null || chosen == settings.reciterEdition) return;
    await settings.copyWith(reciterEdition: chosen).save();
    _instantSettings = settings.copyWith(reciterEdition: chosen);
    final verse = _instantVerse;
    if (verse != null) {
      // كان شغالًا يكمل بصوت الشيخ الجديد، وكان واقفًا
      // يُحمَّل صوته صامتًا فلا يفاجئ المستخدم بتشغيل.
      await _playVerseInstant(
        verse.$1,
        verse.$2,
        resetAnchor: false,
        autoplay: _instantPlaying,
      );
    } else if (mounted) {
      setState(() => _instantReciterName = _instantDisplayName(chosen));
    }
  }

  /// صورة الشيخ دائرة مظبوطة، أو أول حرف من اسمه داخل
  /// دائرة هادئة لمن لا صورة موثقة له — لا صورة مخترعة.
  Widget _mushafSheikhAvatar(MushafSheikhOption sheikh, String name) {
    final fallback = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _accent.withValues(alpha: _isNight ? 0.28 : 0.16),
        border: Border.all(color: _accent.withValues(alpha: 0.45)),
      ),
      child: Text(
        name.trim().isEmpty ? '؟' : name.trim().substring(0, 1),
        style: TextStyle(
          color: _accent,
          fontSize: 20,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
    final asset = sheikh.photoAsset;
    if (asset == null) return fallback;
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _accent.withValues(alpha: 0.45), width: 1.4),
      ),
      child: ClipOval(
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }

  /// اختيار تلاوة واحدة لشيخ: حبة باسمها وعلامة صح عند
  /// اختيارها، ومعطّلة بشكلها وسببها تحت البطاقة إن
  /// كانت جزئية ولا تشمل سورة الآية الحالية.
  Widget _mushafRecitationChip(
    BuildContext sheetContext,
    MushafRecitationOption recitation, {
    required bool selected,
    required bool enabled,
    required bool arabic,
  }) {
    final label = arabic ? recitation.labelAr : recitation.labelEn;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: InkWell(
        key: Key('mushaf_reciter_option_${recitation.edition}'),
        borderRadius: BorderRadius.circular(99),
        onTap: enabled
            ? () => Navigator.pop(sheetContext, recitation.edition)
            : null,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? _accent.withValues(alpha: _isNight ? 0.32 : 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: enabled
                  ? _accent.withValues(alpha: selected ? 0.9 : 0.4)
                  : _readerMuted.withValues(alpha: 0.35),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: 16, color: _accent),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: enabled
                        ? _readerInk
                        : _readerMuted.withValues(alpha: 0.75),
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// استئناف صريح بضغطة أو عودة إعدادات لم يبدأ فيها صوت
  /// آخر: فحص أذان وملكية تشغيل قبل أول صوت، وتحميل جديد
  /// إن أُلغي تحميل الآية المعروضة أثناء إيقافها فلا يُشغَّل
  /// مصدر آية سابقة فوق اسمها (R-06).
  Future<void> _resumeInstantPlayback() async {
    final verse = _instantVerse;
    if (verse == null) return;
    if (_instantLoadedVerse != verse ||
        _instantLoadedEdition != _instantSettings.reciterEdition) {
      await _playVerseInstant(verse.$1, verse.$2, resetAnchor: false);
      return;
    }
    final generation = ++_instantGeneration;
    _instantAutoResumeBlocked = false;
    if (await _instantAdhanActive()) {
      if (generation == _instantGeneration) {
        await _stopInstantListen(clear: true);
      }
      return;
    }
    if (generation != _instantGeneration) return;
    _playbackHub.claimMedia('verse');
    final stillActive = await AudioPlaybackCoordinator.instance.claim(
      AudioPlaybackOwner.verse,
    );
    if (!stillActive || generation != _instantGeneration) return;
    if (_instantPlayer.processingState == ProcessingState.completed) {
      await _instantPlayer.seek(
        Duration(milliseconds: _instantSegmentStartMs ?? 0),
      );
      _instantSegmentCompleting = false;
      if (generation != _instantGeneration) return;
      _instantLoadedVerse = verse;
    }
    await _instantPlayer.play();
  }

  Future<void> _openInstantRecitationSettings() async {
    final wasPlaying = _instantPlaying;
    final loadedEdition = _instantLoadedEdition;
    _instantGeneration++;
    _playbackHub.releaseMedia('verse');
    await _instantPlayer.pause();
    if (!mounted) return;
    // وصول واحد فقط للتلاوة: ركن التلاوات الجديد نفسه،
    // بلا شيت قديم ولا حالة مشغّل مكررة.
    await Navigator.of(context)
        .push(ThalabPageRoute<void>(builder: (_) => const RecitationsScreen()));
    if (!mounted || _instantVerse == null) return;
    final settings = await _loadInstantSettings();
    if (!mounted || _instantVerse == null) return;
    _instantSettings = settings;
    setState(() {
      _instantReciterName = _instantDisplayName(settings.reciterEdition);
    });
    // بدأت تلاوة أو صوتيات داخل شاشة الإعدادات أو أوقفها
    // انقطاع: العودة لا تستأنف الآية وحدها فوقها (R-06)؛
    // بلا صوت آخر تبقى استمرارية ما كان جاريًا كما كانت.
    final resumeAllowed = wasPlaying && !_instantAutoResumeBlocked;
    if (settings.reciterEdition != loadedEdition) {
      final current = _instantVerse!;
      await _playVerseInstant(
        current.$1,
        current.$2,
        resetAnchor: false,
        autoplay: resumeAllowed,
      );
    } else {
      await _instantPlayer.setSpeed(settings.speed);
      if (resumeAllowed) await _resumeInstantPlayback();
    }
  }

  /// كارت المشغّل رقم ١ «الأصل المظلّل» بلون أخف: زجاج داكن
  /// شفاف بلمسة بنفسجية هادئة فوق الصفحة، الشيخ قابل للاختيار
  /// من اسمه، تقدم ووقت، سابق/تشغيل/تالي وإعدادات وإغلاق.
  Widget _buildInstantPlayerCard() {
    final l10n = AppLocalizations.of(context);
    final duration = _instantDuration;
    final total = duration?.inMilliseconds.toDouble() ?? 0;
    final value = (_instantDragMs ?? _instantPosition.inMilliseconds.toDouble())
        .clamp(0.0, total > 0 ? total : 1.0);
    const violet = Color(0xFFB9A7E6);
    return ClipRRect(
      key: const Key('mushaf_instant_player_card'),
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: BoxDecoration(
            color: const Color(0xFF2A2733).withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: violet.withValues(alpha: 0.28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: _instantReciterName,
                      child: InkWell(
                        key: const Key('mushaf_player_reciter'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => unawaited(_chooseInstantReciter()),
                        child: ExcludeSemantics(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    _instantReciterName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: violet,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: l10n.commonClose,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => unawaited(_stopInstantListen(clear: true)),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: violet.withValues(alpha: 0.24),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // الوقت المنقضي في جهة البداية والمدة الكلية
              // في جهة النهاية، في الاتجاهين.
              Row(
                children: [
                  Text(
                    _instantClock(Duration(milliseconds: value.round())),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 14,
                        ),
                      ),
                      child: Slider(
                        value: total > 0 ? value : 0,
                        max: total > 0 ? total : 1,
                        activeColor: violet,
                        inactiveColor: Colors.white.withValues(alpha: 0.28),
                        onChanged: total > 0
                            ? (v) => setState(() => _instantDragMs = v)
                            : null,
                        onChangeEnd: total > 0
                            ? (v) {
                                final target = v.clamp(0.0, total);
                                setState(() {
                                  _instantPosition = Duration(
                                    milliseconds: target.round(),
                                  );
                                  _instantDragMs = null;
                                });
                                unawaited(
                                  _instantPlayer.seek(
                                    Duration(
                                      milliseconds:
                                          target.round() +
                                          (_instantSegmentStartMs ?? 0),
                                    ),
                                  ),
                                );
                              }
                            : null,
                      ),
                    ),
                  ),
                  Text(
                    _instantClock(duration ?? Duration.zero),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: l10n.quranAudioAyahPrev,
                    onPressed:
                        (_instantVerse != null &&
                            !(_instantVerse!.$1 == 1 && _instantVerse!.$2 == 1))
                        ? () => unawaited(_stepInstantVerse(-1))
                        : null,
                    icon: const Icon(
                      Icons.skip_previous_rounded,
                      color: violet,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 18),
                  Semantics(
                    button: true,
                    label: _instantPlaying
                        ? l10n.quranAudioPause
                        : l10n.quranAudioPlay,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () async {
                        if (_instantPlaying) {
                          _instantGeneration++;
                          _playbackHub.releaseMedia('verse');
                          await _instantPlayer.pause();
                        } else {
                          await _resumeInstantPlayback();
                        }
                      },
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: _instantLoading
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: violet,
                                ),
                              )
                            : Icon(
                                _instantPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: violet,
                                size: 38,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  IconButton(
                    tooltip: l10n.quranAudioAyahNext,
                    onPressed:
                        (_instantVerse != null &&
                            !(_instantVerse!.$1 == 114 &&
                                _instantVerse!.$2 == quran.getVerseCount(114)))
                        ? () => unawaited(_stepInstantVerse(1))
                        : null,
                    icon: const Icon(
                      Icons.skip_next_rounded,
                      color: violet,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 18),
                  IconButton(
                    tooltip: l10n.mushafSettingsTitle,
                    onPressed: () =>
                        unawaited(_openInstantRecitationSettings()),
                    icon: const Icon(
                      Icons.settings_rounded,
                      color: violet,
                      size: 26,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
