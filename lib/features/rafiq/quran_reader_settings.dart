part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// إعدادات المصحف ظاهرة داخل «المزيد» (الوضع الليلي، إبقاء
/// الشاشة، التنزيل) وتنزيل نطاق جزء أو سورة.

extension _QuranReaderSettings on _QuranPageReaderScreenState {
  /// محتوى إعدادات المصحف ظاهرًا داخل «المزيد» نفسه: مظهر
  /// الصفحة وإبقاء الشاشة وعلامة الصفحة ومشاركتها وتنزيلها،
  /// مرتبًا ومتكاملًا بلا صفحة إعدادات منفصلة.
  Widget _readerMoreSettings(BuildContext sheetContext, VoidCallback refresh) {
    final l10n = AppLocalizations.of(context);
    final border = _isNight ? const Color(0xFF4A3A2A) : const Color(0xFFE3D5B8);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: _isNight ? ThalabPalette.nightCard : const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.mushafPageAppearance,
            style: TextStyle(color: _readerInk, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              foregroundColor: _readerInk,
              backgroundColor: _isNight
                  ? ThalabPalette.nightSoft
                  : const Color(0xFFFFF3DC),
              selectedBackgroundColor: _isNight
                  ? const Color(0xFF96653A)
                  : ThalabPalette.orange,
              selectedForegroundColor: _isNight
                  ? const Color(0xFFFFF6EA)
                  : ThalabTheme.onAccent,
              side: BorderSide(color: border),
            ),
            segments: [
              ButtonSegment(
                value: 'light',
                label: Text(l10n.mushafAppearanceLight),
                icon: const Icon(Icons.light_mode_rounded),
              ),
              ButtonSegment(
                value: 'dark',
                label: Text(l10n.mushafAppearanceDark),
                icon: const Icon(Icons.dark_mode_rounded),
              ),
            ],
            selected: {_readerTheme},
            onSelectionChanged: (sel) async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('quran_reader_theme', sel.first);
              if (!mounted) return;
              setState(() => _readerTheme = sel.first);
              refresh();
            },
          ),
          Divider(color: border.withValues(alpha: 0.7), height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.mushafKeepAwake,
                  style: TextStyle(
                    color: _readerInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              LabelledSwitch(
                label: l10n.mushafKeepAwake,
                activeThumbColor: ThalabPalette.orange,
                value: _keepAwake,
                onChanged: (value) async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('mushaf_keep_awake', value);
                  if (!mounted) return;
                  setState(() => _keepAwake = value);
                  refresh();
                  unawaited(ScreenAwake.apply(value));
                },
              ),
            ],
          ),
          Divider(color: border.withValues(alpha: 0.7), height: 18),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.mushafHighlightColor,
                    style: TextStyle(
                      color: _readerInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                for (var i = 0; i < 3; i++)
                  Semantics(
                    button: true,
                    selected: _highlightColorIndex == i,
                    label: l10n.mushafHighlightColor,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setInt('mushaf_highlight_color', i);
                        if (!mounted) return;
                        setState(() => _highlightColorIndex = i);
                        refresh();
                      },
                      child: Container(
                        width: 38,
                        height: 38,
                        margin: const EdgeInsetsDirectional.only(start: 8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const [
                            Color(0xFFE58A3C),
                            Color(0xFF7DBB9B),
                            Color(0xFFD7A3B5),
                          ][i],
                          border: Border.all(
                            color: _highlightColorIndex == i
                                ? _readerInk
                                : (_isNight
                                      ? ThalabPalette.nightSoft
                                      : Colors.white),
                            width: _highlightColorIndex == i ? 3 : 2,
                          ),
                        ),
                        child: _highlightColorIndex == i
                            ? const Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// حفظ الصفحة الحالية كعلامة في نفس مخزن الصفحات المحفوظة
  /// الذي تعرضه «علاماتي»، أو إزالتها إن كانت محفوظة.
  Future<void> _toggleCurrentPageBookmark() async {
    final l10n = AppLocalizations.of(context);
    final prefs = await SharedPreferences.getInstance();
    final raw = <String>[
      ...(prefs.getStringList('quran_bookmarks') ?? const []),
    ];
    final saved = raw.contains('$_currentPage');
    if (saved) {
      raw.remove('$_currentPage');
    } else {
      raw.add('$_currentPage');
    }
    await prefs.setStringList('quran_bookmarks', raw);
    if (!mounted) return;
    setState(() {
      _savedPageBookmarks = {for (final entry in raw) ?int.tryParse(entry)};
    });
    thalabToast(
      context,
      saved ? l10n.mushafPageBookmarkRemoved : l10n.mushafPageBookmarkSaved,
    );
  }

  /// مشاركة الصفحة الحالية صورة كما هي: المحلية إن وُجدت،
  /// وإلا تُجلب مرة واحدة لملف مؤقت ثم تُشارك، بلا نص بديل.
  Future<void> _shareCurrentPageImage() async {
    final l10n = AppLocalizations.of(context);
    File? tempFile;
    try {
      File? file;
      if (_localPages.contains(_currentPage) && _docsPath.isNotEmpty) {
        final local = File(
          '$_docsPath/$kMushafPagesDirName/page_$_currentPage.webp',
        );
        if (await local.exists()) file = local;
      }
      if (file == null) {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 10);
        try {
          final request = await client
              .getUrl(Uri.parse(_mushafPageUrl(_currentPage)))
              .timeout(const Duration(seconds: 15));
          final response = await request.close().timeout(
            const Duration(seconds: 20),
          );
          if (response.statusCode != 200) {
            await response.drain<void>();
            throw const FileSystemException('mushaf page share download');
          }
          final bytes = <int>[];
          await for (final chunk in response.timeout(
            const Duration(seconds: 20),
          )) {
            bytes.addAll(chunk);
            if (bytes.length > kMushafPageMaxBytes) {
              throw const FileSystemException('mushaf page share too large');
            }
          }
          if (!isMushafWebpHeader(bytes)) {
            throw const FileSystemException('mushaf page share not webp');
          }
          final temp = await getTemporaryDirectory();
          file = File('${temp.path}/thalab_mushaf_page_$_currentPage.webp');
          tempFile = file;
          await file.writeAsBytes(bytes, flush: true);
        } finally {
          client.close(force: true);
        }
      }
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/webp')]);
    } catch (e) {
      debugPrint('mushaf page share: $e');
      if (mounted) thalabToast(context, l10n.mushafSharePageFailed);
    } finally {
      // المؤقت وحده يُحذف (اسم لكل صفحة: بلا حذف يتراكم حتى
      // ٦٠٤ ملفات)؛ الصفحة المنزّلة في المستندات لا تُمسّ.
      try {
        if (tempFile != null && await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (e) {
        debugPrint('mushaf page temp delete: $e');
      }
    }
  }

  /// تفسير الصفحة آية آية في بطاقة هادئة واحدة، بمصدره فقط
  /// وأيقونة نسخ صغيرة لكل آية، بلا أزرار مشاركة أو حقوق.
  Future<void> _openPageTafsirSheet() async {
    final l10n = AppLocalizations.of(context);
    final verses = <(int, int)>[
      for (final segment in quran.getPageData(_currentPage))
        for (
          var verse = segment['start'] as int;
          verse <= (segment['end'] as int);
          verse++
        )
          (segment['surah'] as int, verse),
    ];
    final texts = await Future.wait([
      for (final verse in verses) loadTafsirText(_docsPath, verse.$1, verse.$2),
    ]);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _isNight
          ? ThalabPalette.nightCard
          : const Color(0xFFFFFDF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.86,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.mushafTafsirPage,
                  style: TextStyle(
                    color: _readerInk,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _uiDigits(context, '$_currentPage'),
                  style: TextStyle(color: _readerMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: verses.length,
                    separatorBuilder: (_, _) => Divider(
                      color: _readerMuted.withValues(alpha: 0.22),
                      height: 24,
                    ),
                    itemBuilder: (_, index) {
                      final verse = verses[index];
                      final text = texts[index] ?? l10n.mushafTafsirLoadFailed;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _uiDigits(
                                    context,
                                    l10n.mushafVerseRef(
                                      quran.getSurahNameArabic(verse.$1),
                                      verse.$2,
                                    ),
                                  ),
                                  style: TextStyle(
                                    color: _readerInk,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.verseToolbarCopy,
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: text),
                                  );
                                  if (sheetContext.mounted) {
                                    thalabToast(
                                      sheetContext,
                                      l10n.verseCopiedToast,
                                    );
                                  }
                                },
                                icon: Icon(
                                  Icons.copy_rounded,
                                  size: 18,
                                  color: _readerMuted,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            text,
                            style: TextStyle(
                              color: _readerInk,
                              fontSize: 14.5,
                              height: 1.95,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.mushafTafsirRights,
                  style: TextStyle(
                    color: _readerMuted,
                    fontSize: 11,
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// رسالة نتيجة تنزيل صادقة بنطاقها: الكامل وحده يُقال عنه
  /// «المصحف كاملًا»، والسورة/الجزء يُقال نطاقه، والنقص يُعدّ.
  String _downloadResultMessage(MushafDownloadResult result) {
    return _uiDigits(
      context,
      mushafDownloadResultMessage(
        AppLocalizations.of(context),
        result,
        localPages: _localPages.length,
      ),
    );
  }

  /// تأكيد حذف صفحات منزّلة ثم حذفها فعلًا وتحديث الحالة.
  Future<bool> _confirmDeleteDownloaded({
    required List<int> pages,
    required String title,
  }) async {
    if (pages.isEmpty || _docsPath.isEmpty) return false;
    // حذف أثناء جولة تنزيل من سطح آخر سباق على الملفات نفسها:
    // المحرك قد يعيد كتابة صفحة حُذفت للتو أو يحذف الحذفُ
    // صفحة اكتملت للتو. الانتظار لانتهاء الجولة هو السلوك
    // الوحيد الصادق، ويُفحص قبل الحوار وبعده.
    if (MushafDownloadEngine.status.value?.running ?? false) return false;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Theme(
        data: _mushafReaderThemeData(dialogContext, _isNight),
        child: AlertDialog(
          backgroundColor: _isNight
              ? ThalabPalette.nightCard
              : const Color(0xFFFFFDF8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            _uiDigits(context, '${l10n.commonDelete} • $title'),
            style: TextStyle(color: _readerInk, fontWeight: FontWeight.w900),
          ),
          content: Text(
            _uiDigits(context, l10n.mushafPagesRange(pages.first, pages.last)),
            style: TextStyle(color: _readerMuted, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: ThalabPalette.ember,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.commonDelete),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return false;
    if (MushafDownloadEngine.status.value?.running ?? false) return false;
    final deleted = await MushafDownloadEngine.deletePages(_docsPath, pages);
    await _refreshLocalPages();
    if (mounted) {
      // نجاح كامل وحده يحمل علامة الصح؛ الحذف الجزئي يُعدّ
      // كما هو فلا يُعلن اكتمال ما بقي منه صفحات.
      thalabToast(
        context,
        deleted >= pages.toSet().length
            ? '${l10n.commonDelete} ✓'
            : _uiDigits(
                context,
                '${l10n.commonDelete}: $deleted/${pages.toSet().length}',
              ),
      );
    }
    return true;
  }

  /// بطاقة التنزيل في «المزيد»: حالة حقيقية بعدد الصفحات
  /// المنزّلة وتقدمها، وثلاثة اختيارات (كامل/جزء/سورة) ما لم
  /// يكتمل المصحف؛ عند الاكتمال تختفي الاختيارات الزائدة
  /// وتبقى الحالة وعلامة الصح والحذف فقط. التنزيل يجري هنا
  /// بتقدمه، والاستكمال يتخطى الموجود، والفشل يبقى نقصًا
  /// ظاهرًا قابلًا لإعادة المحاولة لا اكتمالًا مدّعى.
  Widget _downloadChoicesCard(BuildContext sheetContext) {
    final l10n = AppLocalizations.of(context);
    // الحالة من المحرك لا من عمر اللوحة: إعادة فتح «المزيد»
    // أثناء جولة أو بعدها تُظهر التقدم/النتيجة كما هي.
    final engineStatus = MushafDownloadEngine.status.value;
    var busy = engineStatus?.running ?? false;
    var done = engineStatus?.done ?? 0;
    var total = engineStatus?.total ?? 0;
    MushafDownloadResult? lastResult = busy ? null : engineStatus?.result;
    VoidCallback? retryLast;
    return StatefulBuilder(
      builder: (cardContext, setCardState) {
        // تقدم حي من المحرك حتى لو بدأت الجولة من سطح آخر أو
        // أُعيد فتح اللوحة أثناءها؛ المحلي احتياط لبدء هذه
        // البطاقة نفسها قبل أن يلتقطه المحرك.
        return ValueListenableBuilder<MushafDownloadStatus?>(
          valueListenable: MushafDownloadEngine.status,
          builder: (context, status, _) {
            final engineRunning = status?.running ?? false;
            final effectiveBusy = busy || engineRunning;
            final effectiveDone = engineRunning ? status!.done : done;
            final effectiveTotal = engineRunning ? status!.total : total;
            final effectiveResult =
                lastResult ?? (engineRunning ? null : status?.result);
            final pageData = quran.getPageData(_currentPage);
            final firstSurah = pageData.first['surah'] as int;
            final firstVerse = pageData.first['start'] as int;
            final juz = quran.getJuzNumber(firstSurah, firstVerse);
            final downloadedCount = _localPages.length.clamp(0, 604);
            final full = downloadedCount >= 604;
            final border = _isNight
                ? const Color(0xFF4A3A2A)
                : const Color(0xFFE3D5B8);
            final cardColor = _isNight
                ? ThalabPalette.nightCard
                : const Color(0xFFFFFDF8);

            Future<void> runDownload(
              Future<MushafDownloadResult> Function(
                void Function(int, int) onProgress,
              )
              start,
              int rangeTotal,
            ) async {
              if (busy) return;
              setCardState(() {
                busy = true;
                done = 0;
                total = rangeTotal;
                lastResult = null;
              });
              final result = await start((d, t) {
                if (cardContext.mounted) {
                  setCardState(() {
                    done = d;
                    total = t;
                  });
                }
              });
              await _refreshLocalPages();
              if (!cardContext.mounted || !mounted) return;
              // النتيجة داخل البطاقة نفسها: رسالة أسفل الشاشة
              // كانت تختبئ خلف لوحة «المزيد» فلا تُرى ولا تُضغط
              // إعادة محاولتها.
              setCardState(() {
                busy = false;
                lastResult = result;
                retryLast = result.complete
                    ? null
                    : () => unawaited(runDownload(start, rangeTotal));
              });
            }

            // بلاطة اختيار هادئة: أيقونة في دائرة، واسم
            // ووصف يلتفّان على سطرين عند الحاجة بدل تصغير
            // الخط بـFittedBox حتى لا يُقرأ. الأساسية
            // مميزة بإطار وحشوة دافئة لا بكتلة صاخبة.
            Widget choice({
              required Key key,
              required IconData icon,
              required String title,
              required String subtitle,
              required VoidCallback onTap,
              bool primary = false,
              bool downloaded = false,
            }) {
              final tileInk = _readerInk;
              return Expanded(
                child: Material(
                  color: primary
                      ? ThalabPalette.orange.withValues(
                          alpha: _isNight ? 0.2 : 0.13,
                        )
                      : (_isNight
                            ? ThalabPalette.nightSoft
                            : const Color(0xFFFFF8EC)),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    key: key,
                    borderRadius: BorderRadius.circular(18),
                    onTap: effectiveBusy ? null : onTap,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 112),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: primary
                              ? ThalabPalette.orange.withValues(alpha: 0.65)
                              : border,
                          width: primary ? 1.6 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: primary
                                      ? ThalabPalette.orange
                                      : _accent.withValues(
                                          alpha: _isNight ? 0.24 : 0.13,
                                        ),
                                ),
                                child: Icon(
                                  icon,
                                  size: 21,
                                  color: primary
                                      ? ThalabTheme.onAccent
                                      : _accent,
                                ),
                              ),
                              if (downloaded)
                                PositionedDirectional(
                                  end: -7,
                                  top: -5,
                                  child: Container(
                                    key: Key('${key.toString()}_check'),
                                    width: 18,
                                    height: 18,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: ThalabPalette.sageDeep,
                                    ),
                                    child: const Icon(
                                      Icons.check_rounded,
                                      size: 12,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            title,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: tileInk,
                              fontSize: 13,
                              height: 1.3,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _readerMuted,
                              fontSize: 11,
                              height: 1.4,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            final juzRange = mushafJuzPageRange(juz);
            final surahRange = mushafSurahPageRange(firstSurah);
            final juzDownloaded = mushafRangeDownloaded(
              _localPages,
              juzRange.$1,
              juzRange.$2,
            );
            final surahDownloaded = mushafRangeDownloaded(
              _localPages,
              surahRange.$1,
              surahRange.$2,
            );
            String rangeSubtitle((int, int) range, String name) {
              final have = mushafDownloadedInRange(
                _localPages,
                range.$1,
                range.$2,
              );
              final count = range.$2 - range.$1 + 1;
              // حجم المرحلة الحقيقي للناقص منها ظاهر قبل الضغط،
              // فالتنزيل المرحلي هو المسار الافتراضي المعلن.
              final size = mushafFormatSize(
                l10n,
                mushafApproxDownloadBytes(count - have),
              );
              if (have == count) return name;
              if (have == 0) return _uiDigits(context, '$name • $size');
              return _uiDigits(context, '$name • $have/$count • $size');
            }

            // كارت التنزيل بتصميم هادئ منظم: رأس بأيقونة
            // وعنوان وحبة عدد الصفحات، وسطرا معلومات
            // (الحجم الحقيقي للناقص، والمسار المرحلي)
            // بأيقونتين ونص محاذى لجهة البداية يلتفّ بلا
            // كسر، ثم شريط تقدم واضح. المنطق والأحجام
            // المعروضة كما هي تمامًا.
            Widget infoRow(IconData icon, Widget text) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, size: 16, color: _accent),
                ),
                const SizedBox(width: 7),
                Expanded(child: text),
              ],
            );
            final infoStyle = TextStyle(
              color: _readerMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.55,
            );
            return Container(
              key: const Key('mushaf_download_card'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          color:
                              (full
                                      ? ThalabPalette.sageDeep
                                      : ThalabPalette.orange)
                                  .withValues(alpha: _isNight ? 0.28 : 0.14),
                          border: Border.all(
                            color:
                                (full
                                        ? ThalabPalette.sageDeep
                                        : ThalabPalette.orange)
                                    .withValues(alpha: 0.4),
                          ),
                        ),
                        child: Icon(
                          full
                              ? Icons.check_rounded
                              : Icons.download_for_offline_rounded,
                          size: 24,
                          color: full ? ThalabPalette.sageDeep : _accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          full
                              ? l10n.mushafDownloadComplete
                              : l10n.mushafDownloadByPart,
                          style: TextStyle(
                            color: _readerInk,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            height: 1.4,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: ThalabPalette.orange.withValues(
                            alpha: _isNight ? 0.22 : 0.13,
                          ),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          _uiDigits(context, '$downloadedCount / 604'),
                          style: TextStyle(
                            color: _readerInk,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      if (downloadedCount > 0)
                        IconButton(
                          key: const Key('mushaf_download_delete'),
                          tooltip: l10n.commonDelete,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: effectiveBusy
                              ? null
                              : () async {
                                  final pages = _localPages.toList()..sort();
                                  if (await _confirmDeleteDownloaded(
                                        pages: pages,
                                        title: _uiDigits(
                                          context,
                                          '$downloadedCount / 604',
                                        ),
                                      ) &&
                                      cardContext.mounted) {
                                    setCardState(() {});
                                  }
                                },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: _readerMuted,
                          ),
                        ),
                    ],
                  ),
                  if (!full) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: _isNight
                            ? ThalabPalette.nightSoft
                            : const Color(0xFFFFF8EC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        children: [
                          infoRow(
                            Icons.storage_rounded,
                            Text(
                              key: const Key('mushaf_download_approx_size'),
                              _uiDigits(
                                context,
                                l10n.mushafDownloadApproxSize(
                                  mushafFormatSize(
                                    l10n,
                                    mushafApproxDownloadBytes(
                                      604 - downloadedCount,
                                    ),
                                  ),
                                ),
                              ),
                              style: infoStyle,
                            ),
                          ),
                          const SizedBox(height: 7),
                          infoRow(
                            Icons.layers_rounded,
                            Text(
                              key: const Key('mushaf_download_staged_hint'),
                              _uiDigits(
                                context,
                                l10n.mushafDownloadStagedHint(
                                  mushafFormatSize(
                                    l10n,
                                    mushafApproxDownloadBytes(20),
                                  ),
                                ),
                              ),
                              style: infoStyle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: effectiveBusy && effectiveTotal > 0
                          ? effectiveDone / effectiveTotal
                          : downloadedCount / 604,
                      minHeight: 8,
                      color: full
                          ? ThalabPalette.sageDeep
                          : ThalabPalette.orange,
                      backgroundColor: border.withValues(alpha: 0.55),
                    ),
                  ),
                  if (effectiveBusy) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            _uiDigits(
                              context,
                              '${l10n.mushafDownloadStartedOffline} • '
                              '$effectiveDone / $effectiveTotal',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _readerMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const Key('mushaf_download_cancel'),
                          onPressed: MushafDownloadEngine.cancelDownloads,
                          child: Text(l10n.commonCancel),
                        ),
                      ],
                    ),
                  ],
                  if (effectiveResult != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      key: const Key('mushaf_download_result'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (effectiveResult.complete
                                    ? ThalabPalette.sageDeep
                                    : ThalabPalette.ember)
                                .withValues(alpha: _isNight ? 0.24 : 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            effectiveResult.complete
                                ? Icons.check_circle_rounded
                                : Icons.error_outline_rounded,
                            size: 19,
                            color: effectiveResult.complete
                                ? ThalabPalette.sageDeep
                                : ThalabPalette.ember,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _downloadResultMessage(effectiveResult),
                              style: TextStyle(
                                color: _readerInk,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                height: 1.45,
                              ),
                            ),
                          ),
                          if (retryLast != null)
                            TextButton(
                              onPressed: effectiveBusy ? null : retryLast,
                              child: Text(l10n.commonRetry),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (!full) ...[
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        choice(
                          key: const Key('mushaf_download_surah'),
                          icon: Icons.bookmark_rounded,
                          title: l10n.mushafSurahTab,
                          subtitle: rangeSubtitle(
                            surahRange,
                            quran.getSurahNameArabic(firstSurah),
                          ),
                          downloaded: surahDownloaded,
                          primary: true,
                          onTap: () => _openDownloadRangeSheet(bySurah: true),
                        ),
                        const SizedBox(width: 8),
                        choice(
                          key: const Key('mushaf_download_juz'),
                          icon: Icons.menu_book_rounded,
                          title: l10n.mushafJuzTab,
                          subtitle: rangeSubtitle(
                            juzRange,
                            _uiDigits(context, l10n.mushafJuzTitle(juz)),
                          ),
                          downloaded: juzDownloaded,
                          onTap: () => _openDownloadRangeSheet(bySurah: false),
                        ),
                        const SizedBox(width: 8),
                        choice(
                          key: const Key('mushaf_download_full'),
                          icon: Icons.auto_stories_rounded,
                          title: l10n.mushafDownloadAllPages
                              .split('(')
                              .first
                              .trim(),
                          subtitle: _uiDigits(
                            context,
                            '${604 - downloadedCount} • '
                            '${mushafFormatSize(l10n, mushafApproxDownloadBytes(604 - downloadedCount))}',
                          ),
                          onTap: () => unawaited(
                            runDownload(
                              (onProgress) => widget.onDownloadAllRequested(
                                onProgress: onProgress,
                              ),
                              604,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// تنزيل جزء أو سورة: كل صف بحالته الحقيقية — علامة صح
  /// للمنزّل كاملًا، وعدد الصفحات للجزئي، وأيقونة تنزيل أو
  /// إعادة محاولة للناقص — والتنزيل يجري في القائمة نفسها
  /// بتقدمه فتظهر الصح عند اكتماله، مع حذف النطاق المنزّل.
  void _openDownloadRangeSheet({bool bySurah = false}) {
    final l10n = AppLocalizations.of(context);
    var busyRange = '';
    var done = 0;
    var total = 0;
    // نتيجة آخر جولة من المحرك: إغلاق القائمة وإعادة فتحها
    // لا يمحوها.
    MushafDownloadResult? lastResult =
        MushafDownloadEngine.status.value?.result;
    VoidCallback? retryLast;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _isNight ? ThalabPalette.night : ThalabPalette.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => Theme(
        data: _mushafReaderThemeData(sheetContext, _isNight),
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            final items = bySurah
                ? [for (var s = 1; s <= 114; s++) s]
                : [for (var j = 1; j <= 30; j++) j];
            final border = _isNight
                ? const Color(0xFF4A3A2A)
                : const Color(0xFFE3D5B8);

            Future<void> download(int n, (int, int) range) async {
              final request = widget.onDownloadRangeRequested;
              if (request == null || busyRange.isNotEmpty) return;
              setSheetState(() {
                busyRange = '${bySurah ? 's' : 'j'}$n';
                done = 0;
                total = range.$2 - range.$1 + 1;
                lastResult = null;
              });
              final result = await request(
                range.$1,
                range.$2,
                onProgress: (d, t) {
                  if (sheetContext.mounted) {
                    setSheetState(() {
                      done = d;
                      total = t;
                    });
                  }
                },
              );
              await _refreshLocalPages();
              if (!sheetContext.mounted) return;
              setSheetState(() {
                busyRange = '';
                lastResult = result;
                retryLast = result.complete
                    ? null
                    : () => unawaited(download(n, range));
              });
            }

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.78,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.mushafDownloadByPart,
                              style: TextStyle(
                                color: _readerInk,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          Text(
                            _uiDigits(
                              context,
                              '${_localPages.length.clamp(0, 604)} / 604',
                            ),
                            style: TextStyle(
                              color: _readerMuted,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _isNight
                              ? ThalabPalette.nightSoft
                              : const Color(0xFFFFF3DC),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          children: [
                            for (final surahTab in [false, true])
                              Expanded(
                                child: Material(
                                  color: bySurah == surahTab
                                      ? (_isNight
                                            ? const Color(0xFF96653A)
                                            : ThalabPalette.orange)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(99),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(99),
                                    onTap: busyRange.isEmpty
                                        ? () => setSheetState(
                                            () => bySurah = surahTab,
                                          )
                                        : null,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 9,
                                      ),
                                      child: Text(
                                        surahTab
                                            ? l10n.mushafSurahTab
                                            : l10n.mushafJuzTab,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: bySurah == surahTab
                                              ? (_isNight
                                                    ? const Color(0xFFFFF6EA)
                                                    : ThalabTheme.onAccent)
                                              : _readerInk,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (busyRange.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 2),
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: total > 0 ? done / total : null,
                                minHeight: 6,
                                color: ThalabPalette.orange,
                                backgroundColor: border.withValues(alpha: 0.55),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _uiDigits(context, '$done / $total'),
                                  style: TextStyle(
                                    color: _readerMuted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                TextButton(
                                  key: const Key(
                                    'mushaf_download_range_cancel',
                                  ),
                                  onPressed:
                                      MushafDownloadEngine.cancelDownloads,
                                  child: Text(l10n.commonCancel),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    if (lastResult != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 2),
                        child: Container(
                          key: const Key('mushaf_download_range_result'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (lastResult!.complete
                                        ? ThalabPalette.sageDeep
                                        : ThalabPalette.ember)
                                    .withValues(alpha: _isNight ? 0.24 : 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                lastResult!.complete
                                    ? Icons.check_circle_rounded
                                    : Icons.error_outline_rounded,
                                size: 19,
                                color: lastResult!.complete
                                    ? ThalabPalette.sageDeep
                                    : ThalabPalette.ember,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _downloadResultMessage(lastResult!),
                                  style: TextStyle(
                                    color: _readerInk,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                              if (retryLast != null)
                                TextButton(
                                  onPressed: busyRange.isEmpty
                                      ? retryLast
                                      : null,
                                  child: Text(l10n.commonRetry),
                                ),
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 7),
                        itemBuilder: (context, index) {
                          final n = items[index];
                          final range = bySurah
                              ? mushafSurahPageRange(n)
                              : mushafJuzPageRange(n);
                          final count = range.$2 - range.$1 + 1;
                          final have = mushafDownloadedInRange(
                            _localPages,
                            range.$1,
                            range.$2,
                          );
                          final downloaded = have == count;
                          final partial = have > 0 && !downloaded;
                          final title = bySurah
                              ? quran.getSurahNameArabic(n)
                              : _uiDigits(context, l10n.mushafJuzOrdinal('$n'));
                          final rowKey = bySurah
                              ? 'mushaf_download_surah_$n'
                              : 'mushaf_download_juz_$n';
                          return Material(
                            color: _isNight
                                ? ThalabPalette.nightCard
                                : const Color(0xFFFFFDF8),
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              key: Key(rowKey),
                              borderRadius: BorderRadius.circular(16),
                              onTap: downloaded || busyRange.isNotEmpty
                                  ? null
                                  : () => unawaited(download(n, range)),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: border),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _isNight
                                            ? ThalabPalette.nightSoft
                                            : const Color(0xFFFFF3DC),
                                      ),
                                      child: Text(
                                        _uiDigits(context, n),
                                        style: TextStyle(
                                          color: _readerInk,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 11),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: _readerInk,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          Text(
                                            _uiDigits(
                                              context,
                                              partial
                                                  ? '${l10n.mushafPagesRange(range.$1, range.$2)} • $have/$count'
                                                  : l10n.mushafPagesRange(
                                                      range.$1,
                                                      range.$2,
                                                    ),
                                            ),
                                            style: TextStyle(
                                              color: _readerMuted,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (downloaded)
                                      Container(
                                        key: Key('${rowKey}_check'),
                                        width: 28,
                                        height: 28,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: ThalabPalette.sageDeep,
                                        ),
                                        child: const Icon(
                                          Icons.check_rounded,
                                          size: 17,
                                          color: Colors.white,
                                        ),
                                      )
                                    else
                                      Icon(
                                        partial
                                            ? Icons.refresh_rounded
                                            : Icons.download_rounded,
                                        color: _accent,
                                      ),
                                    if (have > 0)
                                      IconButton(
                                        key: Key('${rowKey}_delete'),
                                        tooltip: l10n.commonDelete,
                                        onPressed: busyRange.isNotEmpty
                                            ? null
                                            : () async {
                                                final pages = [
                                                  for (
                                                    var page = range.$1;
                                                    page <= range.$2;
                                                    page++
                                                  )
                                                    if (_localPages.contains(
                                                      page,
                                                    ))
                                                      page,
                                                ];
                                                if (await _confirmDeleteDownloaded(
                                                      pages: pages,
                                                      title: title,
                                                    ) &&
                                                    sheetContext.mounted) {
                                                  setSheetState(() {});
                                                }
                                              },
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 20,
                                          color: _readerMuted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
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
        ),
      ),
    );
  }
}
