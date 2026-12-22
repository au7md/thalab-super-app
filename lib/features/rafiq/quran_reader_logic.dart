part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// تحميل تفضيلات القارئ، فحص الصفحات المحلية، الزيارات، العلامات، وإتمام الورد.
/// اتقصّ من quran_reader.dart زي ما هو، بلا أي تغيير.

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
      // وضع القراءة الغامر: يُفتح بالأدوات ظاهرة أول مرة، وبعدها
      // زي ما المستخدم سابه آخر مرة.
      _chromeVisible = prefs.getBool('mushaf_chrome_visible') ?? true;
      // الجاهزية لا تُقرأ من العلم: المسح أدناه يفحص الملفات
      // نفسها ويحسمها، فعلم باقٍ فوق تالف لا يخفي الإصلاح.
      _bookmarks = (prefs.getStringList('quran_bookmarks') ?? []).toSet();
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

  void _showOfflineDownloadDialog() {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (ctx) => Theme(
        data: _mushafReaderThemeData(ctx, _isNight),
        child: AlertDialog(
          backgroundColor: _isNight
              ? ThalabPalette.nightCard
              : const Color(0xFFFFFDF8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Icon(Icons.download_for_offline_rounded, color: _accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.mushafOfflineTitle,
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ],
          ),
          content: Text(
            l10n.mushafOfflineBody,
            style: const TextStyle(height: 1.5, fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.mushafOfflineLater),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: ThalabTheme.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                widget.onDownloadAllRequested();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.mushafDownloadStartedBg)),
                );
              },
              child: Text(l10n.mushafDownloadNow),
            ),
          ],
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

  Future<void> _toggleBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _currentPage.toString();
    setState(() {
      if (_bookmarks.contains(key)) {
        _bookmarks.remove(key);
      } else {
        _bookmarks.add(key);
      }
    });
    await prefs.setStringList('quran_bookmarks', _bookmarks.toList());
  }

  /// إتمام الصفحة في وضع الختمة: تُعلَّم منجزة في الخطة فعلًا،
  /// وإذا اكتمل بها ورد اليوم يُسجَّل تاريخه، ثم تنتقل للتالية.
  Future<bool> _toggleVerseBookmark(int surah, int verse) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await _MushafStore.toggleVerseBookmark(prefs, surah, verse);
    final marks = await _MushafStore.loadVerseMarks(prefs);
    if (mounted) setState(() => _verseMarks = marks);
    return saved;
  }
}
