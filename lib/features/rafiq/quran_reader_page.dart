part of 'quran_screen.dart';

// جزء من نفس مكتبة quran_screen.dart، فالدوال دي أعضاء في
// _QuranPageReaderScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// صفحة المصحف المصوّرة: التحميل والاحتياط وإعادة المحاولة.
/// اتقصّت من quran_reader.dart زي ما هي، بلا أي تغيير.

extension _QuranReaderPage on _QuranPageReaderScreenState {
  Widget _buildImageMushafPage(int pageNum) {
    final localFile = _docsPath.isNotEmpty && _localPages.contains(pageNum)
        ? File('$_docsPath/$kMushafPagesDirName/page_$pageNum.webp')
        : null;
    // فكّ الصورة بعرض الشاشة الفعلي لا بكامل دقتها: PageView
    // يبني الجارتين أيضًا، فالذاكرة ووقت الفكّ يتضاعفان ثلاثًا.
    final cacheWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .ceil();
    return RepaintBoundary(
      child: InteractiveViewer(
        transformationController: _pageTransform,
        minScale: 1.0,
        maxScale: 3.0,
        child: _MushafPageImage(
          key: ValueKey('mushaf-$pageNum-$_imgRetry'),
          pageNum: pageNum,
          localFile: localFile,
          imageUrl: _mushafPageUrl(pageNum),
          cacheWidth: cacheWidth,
          isNight: _isNight,
          accent: _accent,
          onRetry: () => setState(() => _imgRetry++),
          onLocalPageCorrupt: () {
            // ملف محلي فشل فكّه رغم سلامة بنيته: يخرج من
            // المحلي ومن اكتمال الأوفلاين، فتُعرض الصفحة من
            // الشبكة ويظهر تنزيل الإصلاح في الإعدادات.
            if (!mounted) return;
            setState(() {
              _localPages = {..._localPages}..remove(pageNum);
              _offlineReady = false;
            });
            // عزل التالف بامتداد آخر (لا حذف): بقاؤه باسمه
            // يجعل فحص التنزيل البنيوي يعدّه سليمًا فلا يُعاد
            // تنزيله أبدًا، وعزله يجعل الإصلاح يجلب بديلًا.
            unawaited(() async {
              try {
                final corrupt = File(
                  '$_docsPath/$kMushafPagesDirName/page_$pageNum.webp',
                );
                if (await corrupt.exists()) {
                  await corrupt.rename('${corrupt.path}.corrupt');
                }
              } catch (e) {
                debugPrint('mushaf corrupt page quarantine: $e');
              }
            }());
            unawaited(
              SharedPreferences.getInstance().then(
                (prefs) => prefs.setBool('mushaf_offline_downloaded', false),
              ),
            );
          },
          onDownloadAll: () {
            Navigator.pop(context);
            widget.onDownloadAllRequested();
          },
        ),
      ),
    );
  }
}

/// صورة صفحة مصوّرة واحدة تملأ منطقة القراءة: هامش ٦px فقط،
/// تمدد رأسي بسقف ٦٪، وباقي المساحة امتداد إطار بلون الورق
/// (انظر mushaf_page_fill). نسبة أبعاد الصورة الحقيقية تُقرأ
/// من الصورة نفسها عند فكّها — لا تخمين — وقبل معرفتها
/// (تحميل/خطأ) تملأ المنطقة كما كانت.
class _MushafPageImage extends StatefulWidget {
  final int pageNum;
  final File? localFile;
  final String imageUrl;
  final int cacheWidth;
  final bool isNight;
  final Color accent;
  final VoidCallback onRetry;
  final VoidCallback onDownloadAll;

  /// الملف المحلي موجود بنيويًا لكن فكّ صورته فشل (فساد
  /// داخل بيانات الصورة): يُبلَّغ الأب لإسقاطه من المحلي.
  final VoidCallback? onLocalPageCorrupt;

  const _MushafPageImage({
    super.key,
    required this.pageNum,
    required this.localFile,
    required this.imageUrl,
    required this.cacheWidth,
    required this.isNight,
    required this.accent,
    required this.onRetry,
    required this.onDownloadAll,
    this.onLocalPageCorrupt,
  });

  @override
  State<_MushafPageImage> createState() => _MushafPageImageState();
}

class _MushafPageImageState extends State<_MushafPageImage> {
  double? _aspectRatio;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  /// المحلي فشل فكّه: هذه الصفحة تُعرض من الشبكة بدل
  /// إعادة محاولة نفس الملف التالف عند كل إعادة بناء.
  bool _localFailed = false;

  ImageProvider get _provider {
    final ImageProvider<Object> base;
    if (widget.localFile != null && !_localFailed) {
      base = FileImage(widget.localFile!);
    } else {
      base = NetworkImage(widget.imageUrl);
    }
    return ResizeImage(base, width: widget.cacheWidth);
  }

  @override
  void initState() {
    super.initState();
    _resolveAspect();
  }

  @override
  void didUpdateWidget(_MushafPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNum != widget.pageNum ||
        oldWidget.localFile?.path != widget.localFile?.path) {
      // صفحة/ملف مختلف (منه ملف أُصلح وعاد محليًا): جرّب
      // المحلي من جديد بدل حمل فشل صفحة سابقة.
      _localFailed = false;
      _aspectRatio = null;
    }
    if (oldWidget.localFile?.path != widget.localFile?.path ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.cacheWidth != widget.cacheWidth) {
      _resolveAspect();
    }
  }

  @override
  void dispose() {
    _detachListener();
    super.dispose();
  }

  void _detachListener() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  /// يقرأ أبعاد الصورة المفكوكة نفسها التي يعرضها [Image]
  /// (نفس مفتاح الذاكرة المؤقتة، فلا فكّ ولا تنزيل مكرر).
  void _resolveAspect() {
    _detachListener();
    final stream = _provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        final aspect = info.image.width / info.image.height;
        if (mounted && aspect != _aspectRatio) {
          setState(() => _aspectRatio = aspect);
        }
      },
      onError: (_, __) {
        // خطأ شبكة تعرضه واجهة الصورة (errorBuilder) مع
        // إعادة محاولة. أما فشل فكّ ملف محلي فهو فساد ملف:
        // ارجع للشبكة فورًا وأبلغ الأب، بدل خطأ دائم يعيد
        // تجربة نفس التالف كل مرة.
        if (widget.localFile != null && !_localFailed && mounted) {
          _localFailed = true;
          unawaited(FileImage(widget.localFile!).evict());
          widget.onLocalPageCorrupt?.call();
          if (mounted) {
            setState(() {});
            _resolveAspect();
          }
        }
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // صورة ممسوحة لا نص فيها لقارئ الشاشة: تسمية الصفحة على
    // الأقل، وآياتها تُقرأ من شريط أرقام الآيات أسفلها.
    Widget imageWidget = Image(
      image: _provider,
      // الملء الرأسي المحدود بسقف ٦٪ يحدث في صندوق الملء؛
      // قبل معرفة نسبة الأبعاد contain بلا قصّ أي حرف.
      fit: _aspectRatio == null ? BoxFit.contain : BoxFit.fill,
      width: double.infinity,
      height: double.infinity,
      semanticLabel: l10n.mushafPageOf(widget.pageNum),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        // هيكل عظمي بلون الورق بدل دائرة دوّارة في ورقة فاضية:
        // العين تستقر على شكل الصفحة قبل ما تظهر، ومافيش قفزة
        // تخطيط لما تحل الصورة.
        return _MushafPageSkeleton(isNight: widget.isNight);
      },
      errorBuilder: (_, __, ___) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_off_rounded, size: 46, color: widget.accent),
              const SizedBox(height: 12),
              Text(
                l10n.mushafPageImageError,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.6,
                  color: thalabMuted(context),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.accent,
                  foregroundColor: ThalabTheme.onAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: widget.onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l10n.commonRetry),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: widget.onDownloadAll,
                icon: const Icon(Icons.download_for_offline_rounded),
                label: Text(l10n.mushafDownloadAllPages),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.isNight) {
      // ليليًا: عكس إضاءة دافئ واحد لكل القنوات (لا عكس لوني
      // لكل قناة على حدة كان يقلب ذهبي الإطار أزرق ويذيب حدّ
      // الصفحة واسم السورة في الآيات). الإطار الأصلي وعنوان
      // السورة يبقيان خطوطًا فاتحة واضحة فوق ورق ليلي دافئ،
      // والحروف عاجية هادئة. نهارًا لا فلتر أصلًا: الصفحة
      // المصوّرة بإطارها وألوانها الأصلية كما هي بلا غسل.
      const r = -0.275, g = -0.540, b = -0.105;
      imageWidget = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          r,
          g,
          b,
          0,
          260,
          r,
          g,
          b,
          0,
          247,
          r,
          g,
          b,
          0,
          235,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: imageWidget,
      );
    }

    // الصفحة تملأ المساحة بين الشريط العلوي وشريط الآيات
    // بهامش ٦ فقط؛ امتداد الإطار بلون الورق نفسه لون الشاشة
    // فلا تظهر حدود ولا فراغ ضائع أعلى الصفحة أو أسفلها.
    return MushafPageFillView(
      imageAspectRatio: _aspectRatio,
      // امتداد الورق أغمق/أدفأ قليلًا من خلفية الشاشة وحدّ
      // ذهبي هادئ حول الصفحة نفسها، فيظهر إطار الصفحة الأصلي
      // وحدّها بوضوح دون قصّ أي حرف منها.
      paperColor: widget.isNight
          ? const Color(0xFF211912)
          : const Color(0xFFF3E9D2),
      frameBorderColor: widget.isNight
          ? const Color(0xFF9A7B45)
          : const Color(0xFFB9975B),
      child: imageWidget,
    );
  }
}

/// هيكل عظمي لصفحة قيد التحميل: إطار الورق نفسه بأسطر رمادية
/// هادئة، بلا حركة مستمرة (الصفحة بتوصل عادة في أقل من ثانية).
class _MushafPageSkeleton extends StatelessWidget {
  final bool isNight;

  const _MushafPageSkeleton({required this.isNight});

  @override
  Widget build(BuildContext context) {
    final paper = isNight ? const Color(0xFF211912) : const Color(0xFFF3E9D2);
    final line = isNight ? const Color(0xFF3A2C1E) : const Color(0xFFE7D9BE);
    // أطوال غير متساوية حتى يُقرأ كهيئة أسطر لا كشبكة.
    const widths = <double>[0.92, 0.86, 0.95, 0.78, 0.9, 0.88, 0.94, 0.72];
    return Container(
      color: paper,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in widths)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: w,
                child: Container(
                  height: 9,
                  decoration: BoxDecoration(
                    color: line,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
