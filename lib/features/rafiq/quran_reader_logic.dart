part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تحميل تفضيلات القارئ، فحص الصفحات المحلية، الزيارات،
/// العلامات، البحث من القارئ، وإتمام الختمة صفحةً صفحة.

extension _QuranReaderLogic on _QuranPageReaderScreenState {
  Future<void> _initReaderPrefs() async {
    Directory? dir;
    try {
      dir = await getApplicationDocumentsDirectory();
    } catch (e) {
      debugPrint('mushaf documents path: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    final askedOffline =
        prefs.getBool('mushaf_asked_offline_download') ?? false;
    if (!mounted) return;
    setState(() {
      _docsPath = dir?.path ?? '';
      _docsPathReady = true;
      // ترحيل «تلقائي» القديم مرة واحدة: يُحسم الآن بحسب سطوع
      // التطبيق الحالي ثم يبقى فاتحًا أو ليليًا صريحًا بعدها.
      final storedTheme = prefs.getString('quran_reader_theme');
      _readerTheme = (storedTheme == 'dark' || storedTheme == 'light')
          ? storedTheme!
          : (prefs.getBool('quran_night_paper') ?? false)
          ? 'dark'
          : Theme.of(context).brightness == Brightness.dark
          ? 'dark'
          : 'light';
      if (storedTheme != _readerTheme) {
        unawaited(prefs.setString('quran_reader_theme', _readerTheme));
      }
      _keepAwake = prefs.getBool('mushaf_keep_awake') ?? false;
      _savedPageBookmarks = {
        for (final raw in prefs.getStringList('quran_bookmarks') ?? const [])
          ?int.tryParse(raw),
      };
      _highlightColorIndex = (prefs.getInt('mushaf_highlight_color') ?? 0)
          .clamp(0, 2);
      // وضع القراءة الغامر: يُفتح بالأدوات ظاهرة أول مرة، وبعدها
      // زي ما المستخدم سابه آخر مرة.
      // الجاهزية لا تُقرأ من العلم: المسح أدناه يفحص الملفات
      // نفسها ويحسمها، فعلم باقٍ فوق تالف لا يخفي الإصلاح.
    });
    if (_keepAwake) unawaited(ScreenAwake.apply(true));
    if (dir != null && !(prefs.getBool('mushaf_legacy_png_cleared') ?? false)) {
      final legacy = Directory('${dir.path}/mushaf_pages');
      try {
        if (await legacy.exists()) await legacy.delete(recursive: true);
      } catch (e) {
        debugPrint('mushaf legacy cleanup: $e');
      }
      await prefs.setBool('mushaf_legacy_png_cleared', true);
      await prefs.setBool('mushaf_offline_downloaded', false);
    }
    final scan = dir == null ? Future<void>.value() : _scanLocalPages(dir.path);
    final verseMarks = await _MushafStore.loadVerseMarks(prefs);
    if (mounted) setState(() => _verseMarks = verseMarks);
    await scan;
    // الحوار بعد فحص الواقع: مكتمل فعليًا بلا علم لا يُسأل،
    // وناقص/تالف بعلم قديم يُسأل ويُصلح.
    if (!askedOffline && !_offlineReady && mounted) {
      await prefs.setBool('mushaf_asked_offline_download', true);
      _showOfflineDownloadDialog();
    }
  }

  /// مسح الصفحات المحلية بفحص بنيوي لكل ملف: التالف/المقطوع
  /// لا يدخل [_localPages] فتُعرض صفحته من الشبكة بدل خطأ
  /// دائم، ولا يُحسب في اكتمال الأوفلاين. الجاهزية والعلم
  /// يُزامنان مع نتيجة الفحص في الاتجاهين.
  Future<void> _scanLocalPages(String docsPath) async {
    var pages = <int>{};
    try {
      // الصفحة المفتوحة أولًا بفحص واحد سريع، ثم المسح
      // الكامل في عزلة خلفية حتى لا يثقل فتح القارئ.
      final current = MushafDownloadEngine.pageFile(docsPath, _currentPage);
      if (await isValidMushafPageFile(current)) {
        pages = {_currentPage};
        if (mounted) setState(() => _localPages = {...pages});
      }
      pages = await compute(scanMushafLocalPagesSync, docsPath);
    } catch (e) {
      debugPrint('mushaf local pages scan: $e');
    }
    final ready = pages.length == 604;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('mushaf_offline_downloaded') != ready) {
      await prefs.setBool('mushaf_offline_downloaded', ready);
    }
    if (mounted) {
      setState(() {
        _localPages = pages;
        _offlineReady = ready;
      });
    }
    // صفحات منزّلة من إصدار سابق بلا مضلعات: تُستكمل في
    // الخلفية حتى يعمل الضغط المطوّل على الآية دون اتصال
    // كما يُنتظر من صفحة منزّلة، بلا تغيير حالة التنزيل.
    if (pages.isNotEmpty) {
      unawaited(MushafDownloadEngine.repairPolygons(docsPath, pages));
    }
  }

  /// إعادة مسح الصفحات المنزّلة بعد تنزيل أو حذف من داخل
  /// القارئ، فتتحدث علامات الصح وحالة «المزيد» فورًا.
  Future<void> _refreshLocalPages() async {
    if (_docsPath.isEmpty) return;
    await _scanLocalPages(_docsPath);
  }

  /// كارت تنزيل المصحف أول مرة: بطاقة واحدة جميلة متكاملة
  /// بلون ورق المصحف، أيقونة هادئة وعنوان وشرح وزرّان
  /// مرتبان، فاتحًا وداكنًا وبخط التطبيق.
  void _showOfflineDownloadDialog() {
    final l10n = AppLocalizations.of(context);
    // المسار الافتراضي مرحلي: جزء الصفحة الحالية أولًا بحجمه
    // الحقيقي الصغير، والكامل خيار ثانٍ بحجمه الحقيقي.
    final pageData = quran.getPageData(_currentPage);
    final juz = quran.getJuzNumber(
      pageData.first['surah'] as int,
      pageData.first['start'] as int,
    );
    final juzRange = mushafJuzPageRange(juz);
    final juzMissing =
        (juzRange.$2 - juzRange.$1 + 1) -
        mushafDownloadedInRange(_localPages, juzRange.$1, juzRange.$2);
    final canStage = widget.onDownloadRangeRequested != null && juzMissing > 0;
    showDialog(
      context: context,
      builder: (ctx) => Theme(
        data: _mushafReaderThemeData(ctx, _isNight),
        child: Dialog(
          backgroundColor: _isNight
              ? ThalabPalette.nightCard
              : kMushafPaperLight,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(
              color: ThalabPalette.gold.withValues(
                alpha: _isNight ? 0.35 : 0.55,
              ),
            ),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          _accent.withValues(alpha: _isNight ? 0.34 : 0.2),
                          _accent.withValues(alpha: _isNight ? 0.16 : 0.08),
                        ],
                      ),
                      border: Border.all(color: _accent.withValues(alpha: 0.4)),
                    ),
                    child: Icon(
                      Icons.download_for_offline_rounded,
                      size: 36,
                      color: _accent,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.mushafOfflineTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _readerInk,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _uiDigits(context, l10n.mushafOfflineBody),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _readerMuted,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 16),
                // معلومتا الحجم الحقيقيتان في بطاقة هادئة
                // واحدة: المسار المرحلي الأخف أولًا، ثم حجم
                // الناقص كاملًا — نص محاذى لجهة البداية
                // يلتفّ بلا كسر، والأحجام كما هي تمامًا.
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: _isNight
                        ? ThalabPalette.nightSoft
                        : const Color(0xFFFFF8EC),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: ThalabPalette.gold.withValues(
                        alpha: _isNight ? 0.3 : 0.45,
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.layers_rounded,
                              size: 17,
                              color: _accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              key: const Key('mushaf_download_dialog_staged'),
                              _uiDigits(
                                context,
                                l10n.mushafDownloadStagedHint(
                                  mushafFormatSize(
                                    l10n,
                                    mushafApproxDownloadBytes(juzMissing),
                                  ),
                                ),
                              ),
                              style: TextStyle(
                                color: _readerMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                height: 1.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.storage_rounded,
                              size: 17,
                              color: _accent,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              key: const Key('mushaf_download_dialog_size'),
                              _uiDigits(
                                context,
                                l10n.mushafDownloadApproxSize(
                                  mushafFormatSize(
                                    l10n,
                                    mushafApproxDownloadBytes(
                                      604 - _localPages.length.clamp(0, 604),
                                    ),
                                  ),
                                ),
                              ),
                              style: TextStyle(
                                color: _readerMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                height: 1.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: ThalabTheme.onAccent,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  onPressed: () {
                    final messenger = ScaffoldMessenger.of(context);
                    Navigator.pop(ctx);
                    messenger.showSnackBar(
                      SnackBar(content: Text(l10n.mushafDownloadStartedBg)),
                    );
                    unawaited(
                      canStage
                          ? _downloadRangeAndReport(
                              messenger,
                              juzRange.$1,
                              juzRange.$2,
                            )
                          : _downloadFullAndReport(messenger),
                    );
                  },
                  icon: const Icon(Icons.download_rounded, size: 20),
                  label: Text(
                    _uiDigits(
                      context,
                      canStage
                          ? l10n.mushafDownloadCurrentJuz(
                              mushafFormatSize(
                                l10n,
                                mushafApproxDownloadBytes(juzMissing),
                              ),
                            )
                          : l10n.mushafDownloadFullOption(
                              mushafFormatSize(
                                l10n,
                                mushafApproxDownloadBytes(
                                  604 - _localPages.length.clamp(0, 604),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
                if (canStage) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('mushaf_download_dialog_full'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _readerInk,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    onPressed: () {
                      final messenger = ScaffoldMessenger.of(context);
                      Navigator.pop(ctx);
                      messenger.showSnackBar(
                        SnackBar(content: Text(l10n.mushafDownloadStartedBg)),
                      );
                      unawaited(_downloadFullAndReport(messenger));
                    },
                    icon: const Icon(Icons.auto_stories_rounded, size: 20),
                    label: Text(
                      _uiDigits(
                        context,
                        l10n.mushafDownloadFullOption(
                          mushafFormatSize(
                            l10n,
                            mushafApproxDownloadBytes(
                              604 - _localPages.length.clamp(0, 604),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: _readerMuted,
                    minimumSize: const Size.fromHeight(48),
                    textStyle: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(l10n.mushafOfflineLater),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// تنزيل كامل من حوار أول مرة مع رسالة نتيجة صادقة،
  /// وإعادة المحاولة تعرض نتيجتها هي الأخرى.
  Future<void> _downloadRangeAndReport(
    ScaffoldMessengerState messenger,
    int fromPage,
    int toPage,
  ) async {
    final request = widget.onDownloadRangeRequested;
    if (request == null) return _downloadFullAndReport(messenger);
    final l10n = AppLocalizations.of(context);
    final result = await request(fromPage, toPage);
    await _refreshLocalPages();
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: result.complete
              ? const Duration(seconds: 4)
              : const Duration(seconds: 10),
          content: Text(_downloadResultMessage(result)),
          action: result.complete
              ? null
              : SnackBarAction(
                  label: l10n.commonRetry,
                  onPressed: () => unawaited(
                    _downloadRangeAndReport(messenger, fromPage, toPage),
                  ),
                ),
        ),
      );
  }

  Future<void> _downloadFullAndReport(ScaffoldMessengerState messenger) async {
    final l10n = AppLocalizations.of(context);
    final result = await widget.onDownloadAllRequested();
    await _refreshLocalPages();
    if (!mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: result.complete
              ? const Duration(seconds: 4)
              : const Duration(seconds: 10),
          content: Text(_downloadResultMessage(result)),
          action: result.complete
              ? null
              : SnackBarAction(
                  label: l10n.commonRetry,
                  onPressed: () => unawaited(_downloadFullAndReport(messenger)),
                ),
        ),
      );
  }

  Future<void> _savePageVisit(int page, {int? surah, int? verse}) {
    _recentWriteQueue = _recentWriteQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('quran_last_page', page);
      await prefs.setBool('quran_is_khatmah_entry', widget.isKhatmahMode);
      final first = quran.getPageData(page).first;
      await _MushafStore.upsertRecent(
        prefs,
        _RecentActivity(
          page: page,
          surah: surah ?? first['surah'] as int,
          verse: verse ?? first['start'] as int,
          kind: widget.isKhatmahMode
              ? _MushafActivityKind.khatma
              : _MushafActivityKind.reading,
          planId: widget.khatmaPlanId,
          updatedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
    return _recentWriteQueue;
  }

  /// انتقال داخل القارئ نفسه (أسهم، بحث، عودة لصفحة الورد):
  /// قفز مباشر للبعيد وانزلاق للجار، وبطاقة الآية إن طُلبت.
  void _goToReaderPage(int page, {int? surah, int? verse}) {
    if (page < 1 || page > 604) return;
    if ((page - _currentPage).abs() == 1) {
      unawaited(
        _pageController.animateToPage(
          page - 1,
          duration: ThalabMotion.navItem,
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      _pageController.jumpToPage(page - 1);
    }
    if (surah != null && verse != null) {
      _selectedVerse = (
        surah,
        verse,
        quran.getVerse(surah, verse, verseEndSymbol: false),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedVerse != null) {
          _openVerseSheet(surah, verse);
        }
      });
    }
  }

  /// خطة الختمة الجارية لهذا القارئ: بالمعرّف الممرَّر إن وُجد،
  /// وإلا أول خطة غير مكتملة — بلا اختراع خطة جديدة هنا.
  /// معرّف صريح لا يوجد (حُذفت خطته) لا يُحتسب لخطة بديلة:
  /// قراءة عادية خير من تقدّم يُنسب لختمة لم يقصدها.
  Future<_KhatmaPlan?> _resolveKhatmaPlan(SharedPreferences prefs) async {
    final plans = await _MushafStore.loadKhatmas(prefs);
    if (plans.isEmpty) return null;
    final wantedId = widget.khatmaPlanId;
    if (wantedId != null && wantedId.isNotEmpty) {
      for (final plan in plans) {
        if (plan.id == wantedId) return plan;
      }
      return null;
    }
    for (final plan in plans) {
      if (!plan.finished) return plan;
    }
    return plans.first;
  }

  Future<void> _loadKhatmaPlan() async {
    final prefs = await SharedPreferences.getInstance();
    final plan = await _resolveKhatmaPlan(prefs);
    if (mounted) {
      setState(() {
        _khatmaPlan = plan;
        _noteKhatmaPage(_currentPage);
      });
    }
  }

  /// تسجيل أبعد صفحة وصلها القارئ بقلب الصفحات يدويًا في
  /// هذه الجلسة، بترتيب تسلسل الختمة لا برقم الصفحة وحده
  /// (الورد قد يلتف بعد ٦٠٤ لبداية المصحف).
  void _noteKhatmaPage(int page) {
    if (!widget.isKhatmahMode) return;
    final plan = _khatmaPlan;
    final furthest = _khatmaFurthestPage;
    if (plan == null || furthest == null) {
      _khatmaFurthestPage = page;
      return;
    }
    final sequence = plan.sequencePages;
    if (sequence.indexOf(page) > sequence.indexOf(furthest)) {
      _khatmaFurthestPage = page;
    }
  }

  /// إتمام ما مرّ به القارئ في ورد اليوم بضغطة صح واحدة:
  /// قلب الصفحات يدويًا بلا صح ثم ضغطها قبل نهاية الورد أو
  /// عندها أو بعدها يحسب كل صفحات الورد حتى أبعد موضع وصله،
  /// فلا صح لكل صفحة ولا رجوع لبداية الورد. عند إتمام الورد
  /// يبقى مكانه، وإلا ينتقل لأول صفحة متبقية بعد ما مرّ به.
  /// قبل الورد فقط تعيد الضغطة لصفحة الورد الحالية بلا احتساب.
  Future<void> _completeKhatmaPage() async {
    if (_khatmaBusy || !widget.isKhatmahMode) return;
    setState(() => _khatmaBusy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final plans = await _MushafStore.loadKhatmas(prefs);
      final current = await _resolveKhatmaPlan(prefs);
      if (current == null) return;
      final index = plans.indexWhere((plan) => plan.id == current.id);
      if (index < 0) return;
      final ward = current.currentWardChunkPages;
      final throughCurrent = current.wardPagesThrough(_currentPage);
      final furthest = _khatmaFurthestPage;
      final throughFurthest = furthest == null
          ? const <int>[]
          : current.wardPagesThrough(furthest);
      final through = throughFurthest.length > throughCurrent.length
          ? throughFurthest
          : throughCurrent;
      final newlyPassed = through
          .where((page) => !current.completedPages.contains(page))
          .toList();
      if (newlyPassed.isEmpty) {
        if (mounted) setState(() => _khatmaPlan = current);
        if (current.isBeforeCurrentWard(_currentPage)) {
          _goToReaderPage(current.currentPage);
        }
        return;
      }
      final completed = {...current.completedPages, ...through};
      final pending = ward.where((page) => !completed.contains(page)).toList();
      final wardDone = pending.isEmpty;
      final now = DateTime.now();
      final today =
          '${now.year}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final updated = current.copyWith(
        completedPages: completed,
        completedWards: wardDone
            ? current.completedWards + 1
            : current.completedWards,
        lastCompletedDate: wardDone ? today : current.lastCompletedDate,
        wardDates: wardDone && !current.wardDates.contains(today)
            ? [...current.wardDates, today]
            : current.wardDates,
      );
      final next = [...plans];
      next[index] = updated;
      await _MushafStore.saveKhatmas(prefs, next, activeId: updated.id);
      if (!mounted) return;
      setState(() {
        _khatmaPlan = updated;
        // موضعه الحالي بداية حساب الورد التالي إن تجاوزه،
        // وأبعد موضع مرّ به يبقى مرجعًا لما لم يُحسب بعد.
        if (wardDone) _khatmaFurthestPage = _currentPage;
      });
      unawaited(Haptics.selectionClick());
      if (wardDone) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                _uiDigits(
                  context,
                  AppLocalizations.of(context).mushafWardCompletedToast,
                ),
              ),
            ),
          );
        return;
      }
      // أول متبقية بعد ما مرّ به، لا بداية الورد أبدًا.
      _goToReaderPage(pending.first);
    } finally {
      if (mounted) setState(() => _khatmaBusy = false);
    }
  }

  Future<bool> _toggleVerseBookmark(int surah, int verse) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await _MushafStore.toggleVerseBookmark(prefs, surah, verse);
    final marks = await _MushafStore.loadVerseMarks(prefs);
    if (mounted) setState(() => _verseMarks = marks);
    return saved;
  }
}
