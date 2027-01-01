import 'error_log.dart';

/// AUD-07: منسق تشغيل واحد لكل مشغلات just_audio في التطبيق.
///
/// الجرد الحي: الموسيقى (`MusicController`)، التلاوات
/// (`RecitationsController`)، الإذاعة (`ReligiousRadioPlayer`)،
/// قاصّ الصوت، معاينة المسجل،
/// والآية الفورية في المصحف (`verse` — مقعدها محجوز هنا
/// وتسجيلها في مسار سماع الآية نفسه، لا في هذه الوحدة).
/// قبل المنسق كان التنسيق جزئيًا: التلاوة توقف الموسيقى
/// صراحة والموسيقى تخطف جلسة الوسائط فتوقف التلاوة نفسها،
/// لكن القاصّ والمعاينة يبدآن فوق التلاوة، وبدء
/// الموسيقى/التلاوة لا يوقفهما.
///
/// القاعدة الموثقة:
/// - آخر بادئ يفوز: كل بدء صوت يطالب بالمنسق أولًا
///   (`claim`) فيُوقف مؤقتًا كل مالك مسجل آخر.
/// - الإيقاف مؤقت لا إيقاف كامل: الموضع يبقى، ولا استئناف
///   تلقائي للمُزاح — يرجع بضغطة المستخدم وحده. واجب كل
///   مالك في موقفه المسجل أن يلغي أي استئناف/نية تشغيل
///   معلّقة عنده (استئناف أذان/انقطاع التلاوة، نية تحميل
///   الموسيقى) حتى لا يرجع صوته فوق البادئ الأحدث.
/// - الاستمرارات التلقائية (تكرار مقطع، التالي، حلقة
///   القاصّ، آية تالية) ترث مطالبة صاحبها ولا تتجاوز
///   مالكًا أحدث أزاحه: تفحص `activeOwner` قبل أن تكمل.
/// - `activeOwner` آخر مطالب، لا يعني أنه يشتغل الآن:
///   الإيقاف اليدوي لا يحرره، حتى لا ترجع استمرارة معلّقة
///   لمُزاح لمجرد أن المستخدم أوقف البادئ الأحدث.
/// - جلسة الوسائط الواحدة (إشعار/قفل/سماعة) تبقى كما هي
///   بملكية `AudioChannelHub` لمشغلات الصوت المسجلة؛
///   المنسق يوقف الصوت ولا يمس الجلسة، واستئناف الأذان
///   يبقى بيد متحكم التلاوات وحده (AUD-12).
enum AudioPlaybackOwner {
  music,
  recitations,
  radio,
  trimmer,
  recorderPreview,
  verse,
}

/// موقف مالك عند إزاحته: إيقاف مؤقت وإلغاء المعلّق عنده.
typedef AudioPlaybackPauser = Future<void> Function();

class AudioPlaybackCoordinator {
  AudioPlaybackCoordinator();

  static final AudioPlaybackCoordinator instance = AudioPlaybackCoordinator();

  final Map<AudioPlaybackOwner, AudioPlaybackPauser> _pausers =
      <AudioPlaybackOwner, AudioPlaybackPauser>{};
  AudioPlaybackOwner? _activeOwner;

  /// آخر مالك طالب بالتشغيل (انظر القاعدة أعلاه).
  AudioPlaybackOwner? get activeOwner => _activeOwner;

  /// تسجيل موقف مالك حي: المتحكمات المفردة مرة عند إنشائها،
  /// وشاشات القاصّ/المعاينة عند فتحها وإلغاؤه عند إغلاقها.
  void register(AudioPlaybackOwner owner, AudioPlaybackPauser pauser) {
    _pausers[owner] = pauser;
  }

  /// إلغاء تسجيل بنفس مرجع الموقف المسجل وحده، حتى لا
  /// تلغي شاشة أُغلقت تسجيل شاشة أحدث من نفس النوع.
  void unregister(AudioPlaybackOwner owner, AudioPlaybackPauser pauser) {
    if (_pausers[owner] == pauser) _pausers.remove(owner);
  }

  /// مطالبة بالتشغيل قبل أول صوت: يوقف كل مالك آخر مسجل.
  /// يرجع `false` إن طالب مالك أحدث أثناء الإيقاف، فلا
  /// يبدأ المطالب الأقدم فوقه. فشل إيقاف مالك يُسجَّل ولا
  /// يكسر بدء المطالب ولا يمنع إيقاف الباقين.
  Future<bool> claim(AudioPlaybackOwner owner) async {
    _activeOwner = owner;
    for (final entry in List.of(_pausers.entries)) {
      if (entry.key == owner) continue;
      try {
        await entry.value();
      } catch (e) {
        ErrorLog.recordSwallowed(
          e,
          where: 'audio-coordinator:pause-${entry.key.name}',
        );
      }
      if (_activeOwner != owner) return false;
    }
    return _activeOwner == owner;
  }
}
