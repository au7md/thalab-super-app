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
    final pages = <int>{};
    try {
      final dir = Directory('$docsPath/$kMushafPagesDirName');
      if (await dir.exists()) {
        final candidates = <int, File>{};
        await for (final entry in dir.list()) {
          if (entry is! File) continue;
          final name = entry.path.split('/').last;
          final match = RegExp(r'^page_(\d+)\.webp$').firstMatch(name);
          if (match == null) continue;
          final page = int.parse(match.group(1)!);
          if (page >= 1 && page <= 604) candidates[page] = entry;
        }
        // الصفحة المفتوحة أولًا: تظهر محلية فور تحققها بدل
        // انتظار مسح ٦٠٤ ملفات أو بدء تحميل شبكة بلا داعٍ.
        final current = candidates[_currentPage];
        if (current != null && await isValidMushafPageFile(current)) {
          pages.add(_currentPage);
          if (mounted) setState(() => _localPages = {...pages});
        }
        final numbers = candidates.keys.toList();
        for (var from = 0; from < numbers.length; from += 32) {
          final batch = numbers.sublist(
            from,
            (from + 32).clamp(0, numbers.length),
          );
          final results = await Future.wait([
            for (final page in batch) isValidMushafPageFile(candidates[page]!),
          ]);
          for (var i = 0; i < batch.length; i++) {
            if (results[i]) pages.add(batch[i]);
          }
        }
      }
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
  }

  /// كارت تنزيل المصحف أول مرة: بطاقة واحدة جميلة متكاملة
  /// بلون ورق المصحف، أيقونة هادئة وعنوان وشرح وزرّان
  /// مرتبان، فاتحًا وداكنًا وبخط التطبيق.
  void _showOfflineDownloadDialog() {
    final l10n = AppLocalizations.of(context);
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _accent.withValues(alpha: _isNight ? 0.22 : 0.12),
                      border: Border.all(
                        color: _accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Icon(
                      Icons.download_for_offline_rounded,
                      size: 32,
                      color: _accent,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.mushafOfflineTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _readerInk,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    height: 1.4,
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
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: ThalabTheme.onAccent,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    widget.onDownloadAllRequested();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.mushafDownloadStartedBg)),
                    );
                  },
                  icon: const Icon(Icons.download_rounded, size: 20),
                  label: Text(l10n.mushafDownloadNow),
                ),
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
  Future<_KhatmaPlan?> _resolveKhatmaPlan(SharedPreferences prefs) async {
    final plans = await _MushafStore.loadKhatmas(prefs);
    if (plans.isEmpty) return null;
    for (final plan in plans) {
      if (plan.id == widget.khatmaPlanId) return plan;
    }
    for (final plan in plans) {
      if (!plan.finished) return plan;
    }
    return plans.first;
  }

  Future<void> _loadKhatmaPlan() async {
    final prefs = await SharedPreferences.getInstance();
    final plan = await _resolveKhatmaPlan(prefs);
    if (mounted) setState(() => _khatmaPlan = plan);
  }

  /// إتمام الصفحة الحالية في وضع الختمة: تُعلَّم منجزة فعلًا في
  /// الخطة ويُحسب التقدم، ثم تنتقل لصفحة الورد التالية. إن
  /// كانت آخر صفحة متبقية في الورد يُختم الورد كله (عدّاده
  /// وتاريخه، بنفس حقول شاشة الختمة) وتظهر تهنئة هادئة وتبقى
  /// مكانك. صفحة خارج الورد لا تُعلَّم أبدًا من هنا.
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
      if (!ward.contains(_currentPage) ||
          current.completedPages.contains(_currentPage)) {
        if (mounted) setState(() => _khatmaPlan = current);
        return;
      }
      final completed = {...current.completedPages, _currentPage};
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
      setState(() => _khatmaPlan = updated);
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
      // التالية في الورد بعد الحالية، وإلا أول متبقية فيه.
      final after = pending.where((page) => page > _currentPage);
      _goToReaderPage(after.isEmpty ? pending.first : after.first);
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
