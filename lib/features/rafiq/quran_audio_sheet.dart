part of 'quran_screen.dart';

// شيت «التلاوة» بوضعين: «آية بآية» (الافتراضي — تشغيل متتابع من الآية
// اللي المستخدم واقف عليها مع تتبّع الآية الحالية) و«السورة كاملة».
// الصوت مش محزَّم — كله من AlQuran Cloud ويُحفظ في مستندات التطبيق
// (QuranAudioStore)، وكاش الآيات في نفس مجلد السور.
// التخصيص (محاكاة ١١): سرعة، تكرار آية/سورة بعدد مرات، وقفة بين
// الآيات، إظهار نص الآية، شريط تقدّم قابل للسحب، تنزيل/حذف مع
// إيقاف تنزيل الآيات — وكلها محفوظة في QuranAudioSettings.
// القرّاء الخمسة من نفس المصدر، والاختيار محفوظ.

/// وضع التشغيل في شيت التلاوة.
enum _QuranAudioMode { ayah, surah }

extension _QuranHomeRecitation on _QuranScreenState {
  /// اختصار التلاوة في رئيسية المصحف بجانب الثلاثة: يفتح شيت
  /// التلاوة نفسه من موضع آخر صفحة قرأها المستخدم.
  Future<void> _openHomeRecitation() async {
    final l10n = AppLocalizations.of(context);
    final first = quran.getPageData(_lastPage).first;
    final surahNum = first['surah'] as int;
    final startVerse = first['start'] as int;
    final isNight = Theme.of(context).brightness == Brightness.dark;
    Haptics.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isNight
          ? ThalabPalette.nightCard
          : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return _QuranAudioSheetBody(
            surahNum: surahNum,
            startVerse: startVerse,
            surahName: quran.getSurahNameArabic(surahNum),
            isNight: isNight,
            l10n: l10n,
            onChanged: () => setSheetState(() {}),
          );
        },
      ),
    );
  }
}

class _QuranAudioSheetBody extends StatefulWidget {
  final int surahNum;
  final int startVerse;
  final String surahName;
  final bool isNight;
  final AppLocalizations l10n;
  final VoidCallback onChanged;

  const _QuranAudioSheetBody({
    required this.surahNum,
    required this.startVerse,
    required this.surahName,
    required this.isNight,
    required this.l10n,
    required this.onChanged,
  });

  @override
  State<_QuranAudioSheetBody> createState() => _QuranAudioSheetBodyState();
}

class _QuranAudioSheetBodyState extends State<_QuranAudioSheetBody> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _busy = false;
  int _received = 0;
  int _total = 0;
  int _cachedBytes = 0;
  Set<int> _downloaded = const {};

  // الوضع الافتراضي: آية بآية — بيشتغل من غير أي تنزيل مسبق.
  // يُستبدل بالوضع المحفوظ عند تحميل الإعدادات.
  _QuranAudioMode _mode = _QuranAudioMode.ayah;
  late int _surah = widget.surahNum.clamp(1, 114);
  int get _ayahCount => quran.getVerseCount(_surah);
  late int _ayah = widget.startVerse.clamp(1, quran.getVerseCount(_surah));

  /// الآية المحمَّلة حاليًا في المشغّل (بالترقيم داخل السورة)، أو null
  /// لو المحمَّل سورة كاملة. بيمنع إعادة تحميل نفس المصدر.
  int? _loadedAyah;
  int? _loadedSurahNum;
  bool _loadedSurah = false;
  bool _advancing = false;
  File? _protectedFile;

  /// إعدادات التخصيص المحفوظة؛ تُحمَّل عند الفتح وتُحفظ عند
  /// كل تغيير، فتفتح التلاوة دائمًا كما تركها المستخدم.
  QuranAudioSettings _settings = const QuranAudioSettings();

  /// مرات تكرار الآية الحالية المتبقية قبل الانتقال لما بعدها.
  int _repeatsLeft = 0;

  /// جيل التشغيل: أي إيقاف/تنقّل/تبديل وضع يلغى أي انتقال
  /// مؤجَّل (وقفة بين الآيات) كان منتظرًا.
  int _playGeneration = 0;

  /// آية بداية الاستماع الحالية: حدّ النطاق (صفحة/سورة/جزء)
  /// يُحسب منها فلا ينزلق مع كل انتقال تلقائي.
  (int, int)? _rangeAnchor;

  /// موضع السحب على شريط التقدّم بالثواني أثناء السحب فقط،
  /// حتى لا يتصارع مع بثّ الموضع.
  double? _dragSeconds;

  void _protectFile(File? file) {
    final old = _protectedFile;
    if (old != null && old.path != file?.path) {
      QuranAudioStore.unprotect(old);
    }
    _protectedFile = file;
    if (file != null) {
      QuranAudioStore.protect(file);
      QuranAudioStore.markUsed(file);
    }
  }

  Set<int> _cachedAyahs = const {};
  bool _ayahDownloading = false;
  bool _ayahDownloadCancelled = false;
  int _ayahDone = 0;

  Color get _ink =>
      widget.isNight ? ThalabPalette.nightText : ThalabPalette.ink;
  Color get _muted =>
      widget.isNight ? const Color(0xFFD8C7B2) : const Color(0xFF6B5B47);
  Color get _softCard => widget.isNight
      ? ThalabPalette.nightSoft.withValues(alpha: 0.35)
      : const Color(0xFFF7EFE1);

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _refresh();
    _player.positionStream.listen((p) {
      if (!mounted || _dragSeconds != null) return;
      setState(() => _position = p);
    });
    _player.durationStream.listen((d) {
      if (!mounted) return;
      setState(() => _duration = d);
    });
    _player.playerStateStream.listen((state) {
      if (!mounted) return;
      final completed = state.processingState == ProcessingState.completed;
      setState(() {
        _playing = state.playing && !completed;
        _duration = _player.duration;
      });
      if (!completed) return;
      if (_mode == _QuranAudioMode.ayah) {
        _onAyahCompleted();
      } else if (_settings.repeat == QuranAudioRepeat.surah) {
        _replayLoaded();
      }
    });
  }

  @override
  void dispose() {
    // الصوت ما يفضلش شغال بعد قفل الشيت، ولا انتقال مؤجَّل يشتغل.
    _playGeneration++;
    _player.stop();
    _protectFile(null);
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final loaded = await QuranAudioSettings.load();
    if (!mounted) return;
    setState(() {
      _settings = loaded;
      _mode = loaded.ayahMode ? _QuranAudioMode.ayah : _QuranAudioMode.surah;
      if (_mode == _QuranAudioMode.surah &&
          quranReciterByEdition(loaded.reciterEdition).surahBitrate == null) {
        _mode = _QuranAudioMode.ayah;
      }
      _resetRepeats();
    });
    await _player.setSpeed(loaded.speed);
    _refresh();
  }

  void _resetRepeats() {
    final times = _settings.repeatAyahTimes;
    _repeatsLeft = times > 0 ? times - 1 : 0;
  }

  /// يطبّق تغيير تخصيص ويحفظه فورًا؛ فشل الحفظ لا يكسر التشغيل.
  void _updateSettings(QuranAudioSettings next) {
    setState(() {
      _settings = next;
      _resetRepeats();
    });
    next.save().catchError((Object e) {
      debugPrint('quran audio settings save: $e');
    });
  }

  void _setSpeed(double speed) {
    Haptics.selectionClick();
    _updateSettings(_settings.copyWith(speed: speed));
    _player.setSpeed(speed);
  }

  /// تبديل الشيخ: يوقف التشغيل الحالي ويحدّث الكاش المعروض
  /// لملفات القارئ الجديد، والاختيار محفوظ.
  void _setReciter(String edition) {
    if (_settings.reciterEdition == edition) return;
    Haptics.selectionClick();
    _playGeneration++;
    _player.stop();
    _protectFile(null);
    // تبديل الشيخ يفرّغ المصدر المحمَّل تمامًا: قبلًا كان
    // _loadedAyah/_loadedSurah يبقيان فتستأنف ضغطة التشغيل
    // صوت الشيخ السابق (العفاسي غالبًا) لكل المشايخ.
    setState(() {
      _loadedAyah = null;
      _loadedSurahNum = null;
      _loadedSurah = false;
      _playing = false;
      _position = Duration.zero;
      _duration = null;
    });
    _updateSettings(_settings.copyWith(reciterEdition: edition));
    if (_mode == _QuranAudioMode.surah &&
        quranReciterByEdition(edition).surahBitrate == null) {
      setState(() => _mode = _QuranAudioMode.ayah);
      _updateSettings(
        _settings.copyWith(
          reciterEdition: edition,
          range: QuranAudioRange.surah,
        ),
      );
    }
    _refresh();
  }

  void _playFailedSnack() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(widget.l10n.quranAudioPlayFailed)));
  }

  /// تشغيل/إيقاف: في وضع الآية نشغّل الآية الحالية، وفي وضع السورة
  /// الملف المنزَّل أولًا وإلا بث من نفس المصدر.
  Future<void> _togglePlay() async {
    try {
      if (_playing) {
        // إيقاف صريح يلغي أي انتقال مؤجَّل بعد وقفة.
        _playGeneration++;
        await _player.pause();
        return;
      }
      // ضغطة تشغيل أثناء وقفة بين الآيات تلغي الانتقال المنتظر.
      _playGeneration++;
      if (_mode == _QuranAudioMode.ayah) {
        if (_loadedAyah == _ayah && _loadedSurahNum == _surah) {
          if (_player.processingState == ProcessingState.completed) {
            await _player.seek(Duration.zero);
          }
          await _player.play();
        } else {
          _rangeAnchor = (_surah, _ayah);
          await _playAyah(_surah, _ayah);
        }
        return;
      }
      if (!_loadedSurah) {
        final file = await QuranAudioStore.fileForSurah(
          _surah,
          edition: _settings.reciterEdition,
        );
        if (await file.exists()) {
          _protectFile(file);
          await _player.setFilePath(file.path);
        } else {
          _protectFile(null);
          await _player.setUrl(
            quranSurahAudioUrl(_surah, edition: _settings.reciterEdition),
          );
        }
        _loadedAyah = null;
        _loadedSurahNum = null;
        _loadedSurah = true;
        await _player.setSpeed(_settings.speed);
      } else if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
    } catch (e) {
      debugPrint('quran audio toggle play: $e');
      _playFailedSnack();
    }
  }

  /// يحمّل آية (من الكاش لو موجودة، وإلا بث) ويشغّلها.
  Future<void> _playAyah(int surah, int verse) async {
    final surahChanged = surah != _surah;
    final global = quranGlobalAyahNumber(surah, verse);
    setState(() {
      _surah = surah;
      _ayah = verse;
      _position = Duration.zero;
      _duration = null;
      _resetRepeats();
    });
    final file = await QuranAudioStore.fileForAyah(
      global,
      edition: _settings.reciterEdition,
    );
    if (await file.exists()) {
      _protectFile(file);
      await _player.setFilePath(file.path);
    } else {
      _protectFile(null);
      await _player.setUrl(
        quranAyahAudioUrl(global, edition: _settings.reciterEdition),
      );
    }
    _loadedAyah = verse;
    _loadedSurahNum = surah;
    _loadedSurah = false;
    await _player.setSpeed(_settings.speed);
    await _player.play();
    // كاش آيات السورة المعروض يتبع السورة الحالية بعد تجاوز حدّها.
    if (surahChanged) _refresh();
  }

  /// إعادة المحمَّل الحالي من أوله (تكرار آية أو سورة).
  Future<void> _replayLoaded() async {
    try {
      await _player.seek(Duration.zero);
      await _player.play();
    } catch (e) {
      debugPrint('quran audio replay: $e');
      _playFailedSnack();
    }
  }

  /// انتهت آية: تكرارها إن طُلب، وإلا الآية التالية (بعد وقفة
  /// اختيارية)، وعند آخر آية إعادة السورة إن طُلب تكرارها.
  Future<void> _onAyahCompleted() async {
    if (_settings.repeat == QuranAudioRepeat.ayah &&
        (_settings.repeatAyahTimes == 0 || _repeatsLeft > 0)) {
      if (_repeatsLeft > 0) _repeatsLeft--;
      await _replayLoaded();
      return;
    }
    final anchor = _rangeAnchor ?? (_surah, _ayah);
    final next = quranAudioNextInRange(
      range: _settings.range,
      anchorSurah: anchor.$1,
      anchorVerse: anchor.$2,
      surah: _surah,
      verse: _ayah,
    );
    if (next == null) {
      // حدّ النطاق (أو آخر آية في المصحف): تكرار السورة
      // يعيد سورة البداية من أولها بدل التوقف الصامت،
      // وغير ذلك يقف عند الحدّ تمامًا.
      if (_settings.range == QuranAudioRange.surah &&
          _settings.repeat == QuranAudioRepeat.surah) {
        _rangeAnchor = (_surah, 1);
        await _advanceTo(_surah, 1);
      }
      return;
    }
    await _advanceTo(next.$1, next.$2);
  }

  (int, int)? _nextVerse(int surah, int verse) => quranNextVerse(surah, verse);

  (int, int)? _previousVerse(int surah, int verse) {
    if (verse > 1) return (surah, verse - 1);
    if (surah <= 1) return null;
    return (surah - 1, quran.getVerseCount(surah - 1));
  }

  /// انتقال تلقائي لآية، مع وقفة ما بين الآيات إن فُعّلت.
  /// أي تدخّل من المستخدم أثناء الوقفة يلغي الانتقال.
  Future<void> _advanceTo(int surah, int verse) async {
    if (_advancing) return;
    _advancing = true;
    final generation = _playGeneration;
    try {
      if (_settings.pauseBetweenAyahs) {
        await Future<void>.delayed(Duration(seconds: _settings.pauseSeconds));
        if (!mounted ||
            generation != _playGeneration ||
            _mode != _QuranAudioMode.ayah) {
          return;
        }
      }
      await _playAyah(surah, verse);
    } catch (e) {
      debugPrint('quran audio advance: $e');
      _playFailedSnack();
    } finally {
      _advancing = false;
    }
  }

  Future<void> _stepAyah(int delta) async {
    final target = delta > 0
        ? _nextVerse(_surah, _ayah)
        : _previousVerse(_surah, _ayah);
    if (target == null) return;
    Haptics.selectionClick();
    _playGeneration++;
    _rangeAnchor = target;
    if (_playing) {
      try {
        await _playAyah(target.$1, target.$2);
        return;
      } catch (e) {
        debugPrint('quran audio step ayah: $e');
        _playFailedSnack();
        return;
      }
    }
    final surahChanged = target.$1 != _surah;
    setState(() {
      _surah = target.$1;
      _ayah = target.$2;
      _position = Duration.zero;
      _duration = null;
      _resetRepeats();
    });
    if (surahChanged) _refresh();
  }

  /// تقديم/تأخير عشر ثوانٍ داخل السورة الكاملة.
  Future<void> _seekBy(int seconds) async {
    // قبل تحميل ملف السورة لا مصدر يُقدَّم أو يُؤخَّر.
    if (!_loadedSurah) return;
    Haptics.selectionClick();
    final duration = _duration;
    var target = _position + Duration(seconds: seconds);
    if (target < Duration.zero) target = Duration.zero;
    if (duration != null && target > duration) target = duration;
    try {
      await _player.seek(target);
    } catch (e) {
      debugPrint('quran audio seek: $e');
    }
  }

  void _setMode(_QuranAudioMode mode) {
    // قارئ بلا ملف سورة عند المصدر (السديس): وضع السورة
    // يُسمع آية بآية بنطاق السورة بدل رابط لا يعمل.
    if (mode == _QuranAudioMode.surah &&
        quranReciterByEdition(_settings.reciterEdition).surahBitrate == null) {
      mode = _QuranAudioMode.ayah;
      _updateSettings(_settings.copyWith(range: QuranAudioRange.surah));
    }
    if (mode == _mode) return;
    Haptics.selectionClick();
    _playGeneration++;
    _player.stop();
    _protectFile(null);
    _loadedAyah = null;
    _loadedSurahNum = null;
    _loadedSurah = false;
    setState(() {
      _mode = mode;
      _position = Duration.zero;
      _duration = null;
      _playing = false;
    });
    _updateSettings(_settings.copyWith(ayahMode: mode == _QuranAudioMode.ayah));
    _refresh();
  }

  String _clock(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    final mm = _uiDigits(context, m.toString().padLeft(2, '0'));
    final ss = _uiDigits(context, s.toString().padLeft(2, '0'));
    return '$mm:$ss';
  }

  String _num(int n) => _uiDigits(context, '$n');

  Future<void> _refresh() async {
    final downloaded = await QuranAudioStore.downloadedSurahs(
      edition: _settings.reciterEdition,
    );
    final bytes = await QuranAudioStore.totalBytes();
    final ayahs = _mode == _QuranAudioMode.ayah
        ? await QuranAudioStore.cachedAyahsOfSurah(
            _surah,
            edition: _settings.reciterEdition,
          )
        : const <int>{};
    if (!mounted) return;
    setState(() {
      _downloaded = downloaded;
      _cachedBytes = bytes;
      _cachedAyahs = ayahs;
    });
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _received = 0;
      _total = 0;
    });
    try {
      await QuranAudioStore.downloadSurah(
        _surah,
        edition: _settings.reciterEdition,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
          });
        },
      );
      await _refresh();
      widget.onChanged();
    } on QuranAudioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(widget.l10n.quranAudioDownloadFailed(e.code))),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// تنزيل آيات السورة واحدة واحدة (المحفوظ بيتخطّى)،
  /// وزر الإيقاف يوقف بين آية وأخرى بلا ملف ناقص.
  Future<void> _downloadAyahs() async {
    if (_ayahDownloading) return;
    setState(() {
      _ayahDownloading = true;
      _ayahDownloadCancelled = false;
      _ayahDone = 0;
    });
    // تثبيت السورة: التشغيل قد يعبر حدّها أثناء التنزيل
    // فلا ينتقل التنزيل لآيات سورة أخرى في منتصفه.
    final downloadSurah = _surah;
    final downloadCount = quran.getVerseCount(downloadSurah);
    try {
      for (var v = 1; v <= downloadCount; v++) {
        if (_ayahDownloadCancelled) break;
        final global = quranGlobalAyahNumber(downloadSurah, v);
        if (!_cachedAyahs.contains(global)) {
          await QuranAudioStore.downloadAyah(
            global,
            edition: _settings.reciterEdition,
          );
        }
        if (!mounted) return;
        setState(() => _ayahDone = v);
      }
      await _refresh();
      widget.onChanged();
    } on QuranAudioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(widget.l10n.quranAudioDownloadFailed(e.code))),
        );
    } catch (e) {
      debugPrint('quran audio download ayahs: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(widget.l10n.quranAudioDownloadFailed('download')),
          ),
        );
    } finally {
      if (mounted) setState(() => _ayahDownloading = false);
    }
  }

  /// تنزيل الآية الحالية وحدها للاستماع دون إنترنت.
  Future<void> _downloadCurrentAyah() async {
    final global = quranGlobalAyahNumber(_surah, _ayah);
    try {
      await QuranAudioStore.downloadAyah(
        global,
        edition: _settings.reciterEdition,
      );
      await _refresh();
      widget.onChanged();
    } on QuranAudioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(widget.l10n.quranAudioDownloadFailed(e.code))),
        );
    }
  }

  /// إيقاف التشغيل ونسيان المصدر المحمَّل قبل حذف ملفه،
  /// فلا يبقى المشغّل ممسكًا بملف محذوف.
  void _stopAndUnload() {
    _playGeneration++;
    _player.stop();
    _protectFile(null);
    _loadedAyah = null;
    _loadedSurahNum = null;
    _loadedSurah = false;
    if (mounted) {
      setState(() {
        _playing = false;
        _position = Duration.zero;
        _duration = null;
      });
    }
  }

  Future<void> _delete(int surah) async {
    if (_loadedSurah && surah == _surah) _stopAndUnload();
    await QuranAudioStore.deleteSurah(surah, edition: _settings.reciterEdition);
    await _refresh();
    widget.onChanged();
  }

  Future<void> _deleteAyahs() async {
    if (_loadedAyah != null) _stopAndUnload();
    await QuranAudioStore.deleteAyahsOfSurah(
      _surah,
      edition: _settings.reciterEdition,
    );
    await _refresh();
    widget.onChanged();
  }

  Future<void> _deleteCurrentAyah() async {
    if (_loadedAyah == _ayah && _loadedSurahNum == _surah) _stopAndUnload();
    final global = quranGlobalAyahNumber(_surah, _ayah);
    await QuranAudioStore.deleteAyah(global, edition: _settings.reciterEdition);
    await _refresh();
    widget.onChanged();
  }

  Future<void> _deleteAll() async {
    _stopAndUnload();
    await QuranAudioStore.deleteAll();
    await _refresh();
    widget.onChanged();
  }

  String _size(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) {
      return '${mb.toStringAsFixed(1)} ${widget.l10n.quranAudioMegabyte}';
    }
    final kb = (bytes / 1024).round();
    return '$kb ${widget.l10n.quranAudioKilobyte}';
  }

  /// زرّ وضع في المبدّل العلوي.
  Widget _modeTab(_QuranAudioMode mode, String label) {
    final active = _mode == mode;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          onTap: () => _setMode(mode),
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active
                  ? (widget.isNight
                        ? ThalabPalette.nightSoft
                        : const Color(0xFFEADFC9))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: active
                    ? _ink.withValues(alpha: 0.28)
                    : _muted.withValues(alpha: 0.22),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: active ? _ink : _muted,
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// حبّة اختيار هادئة للتخصيص (سرعة/تكرار/وقفة).
  Widget _choiceChip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      labelStyle: TextStyle(
        color: selected ? ThalabTheme.onAccent : _ink,
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
      ),
      backgroundColor: _softCard,
      side: BorderSide(color: _ink.withValues(alpha: 0.16)),
      selected: selected,
      selectedColor: ThalabPalette.orange,
      showCheckmark: false,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      onSelected: (_) => onTap(),
    );
  }

  /// اختيار القارئ مرة واحدة فقط في شبكة هادئة من عمودين:
  /// الاسم كامل، والمختار بعلامة واضحة، بلا شريط مكرر فوق
  /// المشغّل وبلا سطر قارئ آخر أسفل الشاشة.
  Widget _reciterPill(String label, bool selected, VoidCallback onTap) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? ThalabPalette.orange : _softCard,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? ThalabPalette.orange
                    : _ink.withValues(alpha: 0.16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Icon(
                    Icons.check_rounded,
                    size: 17,
                    color: ThalabTheme.onAccent,
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? ThalabTheme.onAccent : _ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _customizeLabel(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      text,
      style: TextStyle(color: _ink, fontSize: 13, fontWeight: FontWeight.w900),
    ),
  );

  String _speedLabel(double speed) {
    final text = speed == speed.roundToDouble()
        ? speed.toStringAsFixed(1)
        : '$speed';
    return '${_uiDigits(context, text)}×';
  }

  /// بطاقة التخصيص: سرعة وتكرار ووقفة وإظهار النص، منظمة
  /// في مكان واحد هادئ تحت المشغّل (محاكاة ١١).
  Widget _customizeCard(AppLocalizations l10n) {
    final ayahMode = _mode == _QuranAudioMode.ayah;
    return Container(
      key: const ValueKey('quran_audio_customize_card'),
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
      decoration: BoxDecoration(
        color: _softCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ink.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _customizeLabel(l10n.quranAudioReciterLine('').split(':').first),
          LayoutBuilder(
            builder: (context, constraints) {
              final pillWidth = (constraints.maxWidth - 8) / 2;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final reciter in kQuranReciters)
                    SizedBox(
                      width: pillWidth,
                      child: _reciterPill(
                        Localizations.localeOf(context).languageCode == 'ar'
                            ? reciter.nameAr
                            : reciter.nameEn,
                        _settings.reciterEdition == reciter.edition,
                        () => _setReciter(reciter.edition),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: _ink.withValues(alpha: 0.10)),
          if (ayahMode) ...[
            _customizeLabel(l10n.quranAudioRange),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _choiceChip(
                  l10n.quranAudioRangeVerse,
                  _settings.range == QuranAudioRange.verse,
                  () => _updateSettings(
                    _settings.copyWith(range: QuranAudioRange.verse),
                  ),
                ),
                _choiceChip(
                  l10n.quranAudioRangePage,
                  _settings.range == QuranAudioRange.page,
                  () => _updateSettings(
                    _settings.copyWith(range: QuranAudioRange.page),
                  ),
                ),
                _choiceChip(
                  l10n.quranAudioRangeSurah,
                  _settings.range == QuranAudioRange.surah,
                  () => _updateSettings(
                    _settings.copyWith(range: QuranAudioRange.surah),
                  ),
                ),
                _choiceChip(
                  l10n.quranAudioRangeJuz,
                  _settings.range == QuranAudioRange.juz,
                  () => _updateSettings(
                    _settings.copyWith(range: QuranAudioRange.juz),
                  ),
                ),
              ],
            ),
          ],
          _customizeLabel(l10n.quranAudioSpeed),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final speed in QuranAudioSettings.speeds)
                _choiceChip(
                  _speedLabel(speed),
                  _settings.speed == speed,
                  () => _setSpeed(speed),
                ),
            ],
          ),
          _customizeLabel(l10n.quranAudioRepeat),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _choiceChip(
                l10n.quranAudioRepeatNone,
                _settings.repeat == QuranAudioRepeat.none,
                () => _updateSettings(
                  _settings.copyWith(repeat: QuranAudioRepeat.none),
                ),
              ),
              if (ayahMode)
                _choiceChip(
                  l10n.quranAudioRepeatAyah,
                  _settings.repeat == QuranAudioRepeat.ayah,
                  () => _updateSettings(
                    _settings.copyWith(repeat: QuranAudioRepeat.ayah),
                  ),
                ),
              _choiceChip(
                l10n.quranAudioRepeatSurah,
                _settings.repeat == QuranAudioRepeat.surah,
                () => _updateSettings(
                  _settings.copyWith(repeat: QuranAudioRepeat.surah),
                ),
              ),
            ],
          ),
          if (ayahMode && _settings.repeat == QuranAudioRepeat.ayah) ...[
            _customizeLabel(l10n.quranAudioRepeatTimes),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final times in const [2, 3, 5, 10])
                  _choiceChip(
                    _num(times),
                    _settings.repeatAyahTimes == times,
                    () => _updateSettings(
                      _settings.copyWith(repeatAyahTimes: times),
                    ),
                  ),
                _choiceChip(
                  l10n.quranAudioRepeatForever,
                  _settings.repeatAyahTimes == 0,
                  () => _updateSettings(_settings.copyWith(repeatAyahTimes: 0)),
                ),
              ],
            ),
          ],
          if (ayahMode) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                l10n.quranAudioPauseBetween,
                style: TextStyle(fontSize: 13, color: _ink),
              ),
              activeThumbColor: ThalabPalette.orange,
              value: _settings.pauseBetweenAyahs,
              onChanged: (v) =>
                  _updateSettings(_settings.copyWith(pauseBetweenAyahs: v)),
            ),
            if (_settings.pauseBetweenAyahs)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final seconds in const [1, 2, 3, 5])
                    _choiceChip(
                      _uiDigits(context, l10n.quranAudioPauseSeconds(seconds)),
                      _settings.pauseSeconds == seconds,
                      () => _updateSettings(
                        _settings.copyWith(pauseSeconds: seconds),
                      ),
                    ),
                ],
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(
                l10n.quranAudioShowText,
                style: TextStyle(fontSize: 13, color: _ink),
              ),
              activeThumbColor: ThalabPalette.orange,
              value: _settings.showVerseText,
              onChanged: (v) =>
                  _updateSettings(_settings.copyWith(showVerseText: v)),
            ),
          ],
        ],
      ),
    );
  }

  /// شريط تقدّم قابل للسحب مع الوقت الحالي والمتبقّي؛ قبل
  /// معرفة المدة يظهر مؤشرًا هادئًا بلا قفز.
  Widget _progressBar() {
    final duration = _duration;
    final totalSeconds = duration?.inSeconds.toDouble() ?? 0.0;
    final value = (_dragSeconds ?? _position.inSeconds.toDouble()).clamp(
      0.0,
      totalSeconds > 0 ? totalSeconds : 1.0,
    );
    final remaining = duration == null
        ? null
        : duration - Duration(seconds: value.round());
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: totalSeconds > 0 ? value : 0,
            max: totalSeconds > 0 ? totalSeconds : 1,
            activeColor: ThalabPalette.orange,
            inactiveColor: _ink.withValues(alpha: 0.15),
            onChanged: totalSeconds > 0
                ? (v) => setState(() => _dragSeconds = v)
                : null,
            onChangeEnd: totalSeconds > 0
                ? (v) async {
                    setState(() {
                      _position = Duration(seconds: v.round());
                      _dragSeconds = null;
                    });
                    try {
                      await _player.seek(Duration(seconds: v.round()));
                    } catch (e) {
                      debugPrint('quran audio seek bar: $e');
                    }
                  }
                : null,
          ),
        ),
        Row(
          children: [
            Text(
              _clock(Duration(seconds: value.round())),
              style: TextStyle(color: _muted, fontSize: 11.5),
            ),
            const Spacer(),
            Text(
              remaining == null
                  ? _clock(_position)
                  : '-${_clock(remaining.isNegative ? Duration.zero : remaining)}',
              style: TextStyle(color: _muted, fontSize: 11.5),
            ),
          ],
        ),
      ],
    );
  }

  /// صف المشغّل المميز: زر تشغيل دائري كبير في المنتصف،
  /// وحوله السابق/التالي (آية بآية) أو ∓١٠ ثوانٍ (سورة كاملة).
  Widget _playerRow(AppLocalizations l10n) {
    final ayahMode = _mode == _QuranAudioMode.ayah;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: ayahMode ? l10n.quranAudioAyahPrev : l10n.quranAudioBack,
          onPressed: ayahMode
              ? (_previousVerse(_surah, _ayah) != null
                    ? () => _stepAyah(-1)
                    : null)
              : () => _seekBy(-10),
          icon: Icon(
            ayahMode ? Icons.skip_previous_rounded : Icons.replay_10_rounded,
            color: _ink,
            size: 28,
          ),
        ),
        const SizedBox(width: 14),
        Semantics(
          button: true,
          label: _playing ? l10n.quranAudioPause : l10n.quranAudioPlay,
          child: Material(
            color: ThalabPalette.orange,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _togglePlay,
              child: SizedBox(
                width: 64,
                height: 64,
                child: Icon(
                  _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: ThalabTheme.onAccent,
                  size: 34,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        IconButton(
          tooltip: ayahMode ? l10n.quranAudioAyahNext : l10n.quranAudioForward,
          onPressed: ayahMode
              ? (_nextVerse(_surah, _ayah) != null ? () => _stepAyah(1) : null)
              : () => _seekBy(10),
          icon: Icon(
            ayahMode ? Icons.skip_next_rounded : Icons.forward_10_rounded,
            color: _ink,
            size: 28,
          ),
        ),
      ],
    );
  }

  /// محتوى الآية الحالية داخل لوحة المشغّل الواحدة: مرجع
  /// ونص قابل للإخفاء، والتقدّم وأزرار التشغيل تحتها في
  /// اللوحة نفسها بلا بطاقات متداخلة.
  Widget _ayahContent(AppLocalizations l10n) {
    final verseText = quran.getVerse(_surah, _ayah, verseEndSymbol: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.quranAudioAyahLine(_num(_ayah), _num(_ayahCount)),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _ink,
            fontSize: 12.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        if (_settings.showVerseText) ...[
          const SizedBox(height: 6),
          // نص الآية بخط المصحف العثماني كاملًا بلا قصّ،
          // فحروفه وتشكيله يظهران كما في المصحف لا بخط الواجهة.
          Text(
            verseText,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: GoogleFonts.amiriQuran(
              color: _ink,
              fontSize: 20,
              height: 2.0,
            ),
          ),
        ],
      ],
    );
  }

  /// بطاقة «دون اتصال» الواحدة: التنزيل والحذف والمحفوظ
  /// ومصدر الصوت في مكان واحد، بدل أزرار مبعثرة وبطاقة
  /// قارئ مكررة في آخر الشاشة.
  Widget _offlineCard(
    AppLocalizations l10n, {
    required bool ayahMode,
    required bool isDownloaded,
    required double? progress,
    required int cachedAyahCount,
    required bool currentCached,
  }) {
    return Container(
      key: const ValueKey('quran_audio_offline_card'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: _softCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ink.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.download_done_rounded, size: 19, color: _ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.quranAudioCachedTotal(_size(_cachedBytes)),
                  style: TextStyle(
                    color: _ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_cachedBytes > 0)
                TextButton(
                  onPressed: _deleteAll,
                  child: Text(l10n.quranAudioDeleteAll),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (ayahMode) ...[
            if (_ayahDownloading) ...[
              LinearProgressIndicator(
                value: _ayahCount > 0
                    ? (_ayahDone / _ayahCount).clamp(0.0, 1.0)
                    : null,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.quranAudioAyahDownloading(
                  _num(_ayahDone),
                  _num(_ayahCount),
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: () => setState(() => _ayahDownloadCancelled = true),
                icon: const Icon(Icons.stop_rounded, size: 18),
                label: Text(l10n.quranAudioStopDownload),
              ),
            ] else ...[
              Text(
                l10n.quranAudioAyahCached(
                  _num(cachedAyahCount),
                  _num(_ayahCount),
                ),
                style: TextStyle(color: _muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (cachedAyahCount < _ayahCount)
                FilledButton.icon(
                  onPressed: _downloadAyahs,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text(l10n.quranAudioAyahDownload),
                ),
              if (cachedAyahCount > 0) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _deleteAyahs,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(l10n.quranAudioAyahDelete),
                ),
              ],
              const SizedBox(height: 2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: currentCached
                      ? _deleteCurrentAyah
                      : _downloadCurrentAyah,
                  icon: Icon(
                    currentCached
                        ? Icons.delete_outline_rounded
                        : Icons.download_rounded,
                    size: 16,
                  ),
                  label: Text(
                    currentCached
                        ? l10n.quranAudioAyahDeleteCurrent
                        : l10n.quranAudioAyahDownloadCurrent,
                  ),
                ),
              ),
            ],
          ] else if (_busy) ...[
            LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 8),
            Text(
              progress == null
                  ? l10n.quranAudioDownloadingUnknown
                  : l10n.quranAudioDownloadingPercent(
                      _uiDigits(context, '${(progress * 100).round()}'),
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ] else if (isDownloaded)
            OutlinedButton.icon(
              onPressed: () => _delete(_surah),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(l10n.quranAudioDeleteSurah),
            )
          else
            FilledButton.icon(
              onPressed: _download,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(l10n.quranAudioDownloadSurah),
            ),
          const SizedBox(height: 10),
          Divider(height: 1, color: _ink.withValues(alpha: 0.10)),
          const SizedBox(height: 8),
          Text(
            l10n.quranAudioNote,
            style: TextStyle(color: _muted, fontSize: 11.5, height: 1.7),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final isDownloaded = _downloaded.contains(_surah);
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;
    final ayahMode = _mode == _QuranAudioMode.ayah;
    final cachedAyahCount = ayahMode ? _cachedAyahs.length : 0;
    final currentGlobal = quranGlobalAyahNumber(_surah, _ayah);
    final currentCached = _cachedAyahs.contains(currentGlobal);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.quranAudioTitle,
                            style: TextStyle(
                              color: _ink,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ayahMode
                                ? l10n.quranAudioSurahLineAyah(
                                    quran.getSurahNameArabic(_surah),
                                  )
                                : l10n.quranAudioSurahLine(
                                    quran.getSurahNameArabic(_surah),
                                  ),
                            style: TextStyle(color: _muted, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _softCard,
                        shape: BoxShape.circle,
                        border: Border.all(color: _ink.withValues(alpha: 0.10)),
                      ),
                      child: Icon(
                        Icons.headphones_rounded,
                        color: _ink,
                        size: 21,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // لوحة مشغّل واحدة متكاملة: الوضع والمحتوى
                // والتقدّم والتشغيل، بلا قارئ مكرر فوقها.
                Container(
                  key: const ValueKey('quran_audio_player_panel'),
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: _softCard,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _ink.withValues(alpha: 0.12)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          _modeTab(
                            _QuranAudioMode.ayah,
                            l10n.quranAudioModeAyah,
                          ),
                          const SizedBox(width: 8),
                          _modeTab(
                            _QuranAudioMode.surah,
                            l10n.quranAudioModeSurah,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (ayahMode)
                        _ayahContent(l10n)
                      else
                        Text(
                          quran.getSurahNameArabic(_surah),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      const SizedBox(height: 4),
                      _progressBar(),
                      const SizedBox(height: 4),
                      _playerRow(l10n),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _customizeCard(l10n),
                const SizedBox(height: 12),
                _offlineCard(
                  l10n,
                  ayahMode: ayahMode,
                  isDownloaded: isDownloaded,
                  progress: progress,
                  cachedAyahCount: cachedAyahCount,
                  currentCached: currentCached,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
