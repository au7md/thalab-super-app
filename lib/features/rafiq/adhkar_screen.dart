// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/haptics.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/fox_mascot.dart';
import '../../core/theme.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/ui_kit.dart';
import '../../core/adhkar_data.dart';

class AdhkarScreen extends StatefulWidget {
  final int initialTabIndex;
  const AdhkarScreen({super.key, this.initialTabIndex = 0});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  late int _selectedTab;
  final Map<String, int> _progress = {};
  Set<String> _favoriteKeys = {};
  final PageController _pageController = PageController(viewportFraction: 0.93);
  final TextEditingController _searchController = TextEditingController();
  int _currentCardIndex = 0;
  String _searchQuery = '';
  String _selectedSubChapter = 'الكل';

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _innerBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor =>
      _isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder;
  Color get _textColor =>
      _isDark ? ThalabTheme.darkTextPrimary : ThalabTheme.darkSlate;

  static const List<String> _tabs = [
    'الصباح',
    'المساء',
    'بعد الصلاة',
    'النوم',
    'الاستيقاظ',
    'حصن المسلم',
    'الرقية',
    'الأسماء الحسنى',
    'المفضلة',
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex.clamp(0, _tabs.length - 1);
    _loadSavedState();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  String get _todayDateKey {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  Future<void> _loadSavedState() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDate = prefs.getString('adhkar_progress_date');
    final favs = prefs.getStringList('adhkar_favorites') ?? [];

    setState(() {
      _favoriteKeys = favs.toSet();
    });

    if (savedDate == _todayDateKey) {
      final savedPairs = prefs.getStringList('adhkar_progress_items') ?? [];
      final restored = <String, int>{};
      for (final entry in savedPairs) {
        final sep = entry.lastIndexOf(':');
        if (sep > 0) {
          final k = entry.substring(0, sep);
          final v = int.tryParse(entry.substring(sep + 1)) ?? 0;
          restored[k] = v;
        }
      }
      if (mounted) {
        setState(() {
          _progress
            ..clear()
            ..addAll(restored);
        });
      }
    } else {
      await prefs.setString('adhkar_progress_date', _todayDateKey);
      await prefs.setStringList('adhkar_progress_items', []);
      await prefs.setInt('adhkar_completed_today', 0);
    }
  }

  Future<void> _persistProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('adhkar_progress_date', _todayDateKey);
    final encoded =
        _progress.entries.map((e) => '${e.key}:${e.value}').toList();
    await prefs.setStringList('adhkar_progress_items', encoded);
    final totalDone = _progress.values.where((v) => v > 0).length;
    await prefs.setInt('adhkar_completed_today', totalDone);
  }

  Future<void> _toggleFavorite(String text) async {
    Haptics.selectionClick();
    final id = text.hashCode.toString();
    setState(() {
      if (_favoriteKeys.contains(id)) {
        _favoriteKeys.remove(id);
      } else {
        _favoriteKeys.add(id);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('adhkar_favorites', _favoriteKeys.toList());
  }

  List<DhikrItem> get _allAdhkarCombined => [
        ...AdhkarRepository.morningAdhkar,
        ...AdhkarRepository.eveningAdhkar,
        ...AdhkarRepository.afterPrayerAdhkar,
        ...AdhkarRepository.sleepAdhkar,
        ...AdhkarRepository.wakingUpAdhkar,
        ...AdhkarRepository.hisnAlMuslimAdhkar,
        ...AdhkarRepository.ruqyahAdhkar,
      ];

  List<DhikrItem> _rawListForTab(int tab) {
    switch (tab) {
      case 0:
        return AdhkarRepository.morningAdhkar;
      case 1:
        return AdhkarRepository.eveningAdhkar;
      case 2:
        return AdhkarRepository.afterPrayerAdhkar;
      case 3:
        return AdhkarRepository.sleepAdhkar;
      case 4:
        return AdhkarRepository.wakingUpAdhkar;
      case 5:
        return AdhkarRepository.hisnAlMuslimAdhkar;
      case 6:
        return AdhkarRepository.ruqyahAdhkar;
      case 8:
        return _allAdhkarCombined
            .where((d) => _favoriteKeys.contains(d.text.hashCode.toString()))
            .toList();
      default:
        return const [];
    }
  }

  List<String> _hisnSubChapters() {
    final chapters = <String>{'الكل'};
    for (final item in AdhkarRepository.hisnAlMuslimAdhkar) {
      if (item.subChapter.isNotEmpty) {
        chapters.add(item.subChapter);
      }
    }
    return chapters.toList();
  }

  String _normalize(String input) {
    return input
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .trim();
  }

  List<DhikrItem> get _filteredAdhkar {
    final list = _rawListForTab(_selectedTab);
    final q = _normalize(_searchQuery);

    return list.where((item) {
      if (_selectedTab == 5 &&
          _selectedSubChapter != 'الكل' &&
          item.subChapter != _selectedSubChapter) {
        return false;
      }
      if (q.isEmpty) return true;
      return _normalize(item.text).contains(q) ||
          _normalize(item.reference).contains(q) ||
          _normalize(item.subChapter).contains(q) ||
          _normalize(item.category).contains(q);
    }).toList();
  }

  String _keyFor(int tab, String text) => '$tab-${text.hashCode}';

  void _onTapDhikr(DhikrItem item, int index, int totalCount) {
    final key = _keyFor(_selectedTab, item.text);
    final current = _progress[key] ?? 0;
    if (current >= item.count) return;

    final next = current + 1;
    setState(() => _progress[key] = next);
    _persistProgress();

    if (next == item.count) {
      Haptics.mediumImpact();
      if (index + 1 < totalCount) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted && _pageController.hasClients) {
            _pageController.animateToPage(
              index + 1,
              duration: const Duration(milliseconds: 340),
              curve: Curves.easeOutCubic,
            );
          }
        });
      }
    } else {
      Haptics.selectionClick();
    }
  }

  void _resetTabProgress() {
    Haptics.mediumImpact();
    setState(() {
      _progress.removeWhere((k, _) => k.startsWith('$_selectedTab-'));
      _currentCardIndex = 0;
    });
    _persistProgress();
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  void _showNameDetailSheet(dynamic item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: ThalabPalette.scrim(context),
      builder: (ctx) => AdhkarNameSheet(
        name: item.name as String,
        meaning: item.meaning as String,
        onDone: () => Navigator.pop(ctx),
        onCopied: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم نسخ الاسم ومعناه')),
          );
        },
      ),
    );
  }

  /// المجموعة الحالية: أذكار اليوم (0-4) أو المكتبة (5-8).
  bool get _inDailyGroup => _selectedTab <= 4;

  List<int> _groupTabs() =>
      _inDailyGroup ? const [0, 1, 2, 3, 4] : const [5, 6, 7, 8];

  void _selectTab(int idx) {
    setState(() {
      _selectedTab = idx;
      _currentCardIndex = 0;
      _searchQuery = '';
      _searchController.clear();
      _selectedSubChapter = 'الكل';
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isNamesTab = _selectedTab == 7;
    final items = _filteredAdhkar;

    int completedCount = 0;
    for (int i = 0; i < items.length; i++) {
      final key = _keyFor(_selectedTab, items[i].text);
      if ((_progress[key] ?? 0) >= items[i].count) {
        completedCount++;
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(isNamesTab ? 'أسماء الله الحسنى' : 'الأذكار وحصن المسلم'),
        actions: [
          if (!isNamesTab)
            IconButton(
              tooltip: 'تصفير عداد القسم',
              icon: Icon(Icons.refresh_rounded, color: ThalabTheme.foxOrange),
              onPressed: _resetTabProgress,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: ThalabTheme.foxOrange,
                  selectedForegroundColor:
                      ThalabPalette.on(ThalabTheme.foxOrange),
                ),
                segments: const [
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('أذكار اليوم',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    icon: Icon(Icons.wb_sunny_outlined),
                  ),
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('المكتبة',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    icon: Icon(Icons.auto_stories_outlined),
                  ),
                ],
                selected: {_inDailyGroup},
                onSelectionChanged: (sel) => _selectTab(sel.first ? 0 : 5),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _groupTabs().length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final idx = _groupTabs()[i];
                final selected = _selectedTab == idx;
                return ChoiceChip(
                  label: Text(
                    idx == 8 ? 'المفضلة (${_favoriteKeys.length})' : _tabs[idx],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: selected
                          ? ThalabPalette.on(ThalabTheme.foxOrange)
                          : _textColor,
                    ),
                  ),
                  selected: selected,
                  selectedColor: ThalabTheme.foxOrange,
                  backgroundColor: _cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: selected ? ThalabTheme.foxOrange : _borderColor,
                    ),
                  ),
                  onSelected: (_) => _selectTab(idx),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: TextField(
              controller: _searchController,
              onChanged: (v) {
                setState(() {
                  _searchQuery = v;
                  _currentCardIndex = 0;
                });
                if (_pageController.hasClients) {
                  _pageController.jumpToPage(0);
                }
              },
              decoration: InputDecoration(
                hintText: isNamesTab
                    ? 'ابحث باسم من أسماء الله أو معناه...'
                    : 'ابحث في الأذكار أو الأدعية أو الأبواب...',
                hintStyle:
                    TextStyle(fontSize: 12.5, color: thalabMuted(context)),
                prefixIcon:
                    Icon(Icons.search_rounded, color: ThalabTheme.foxOrange),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                            _currentCardIndex = 0;
                          });
                        },
                      )
                    : null,
                filled: true,
                fillColor: _cardBg,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 0, horizontal: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: _borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide(color: _borderColor),
                ),
              ),
            ),
          ),
          if (_selectedTab == 5)
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                scrollDirection: Axis.horizontal,
                itemCount: _hisnSubChapters().length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final chapter = _hisnSubChapters()[i];
                  final isSubSelected = _selectedSubChapter == chapter;
                  return FilterChip(
                    label: Text(
                      chapter,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isSubSelected
                            ? ThalabPalette.on(ThalabTheme.foxOrangeLight)
                            : _textColor,
                      ),
                    ),
                    selected: isSubSelected,
                    selectedColor: ThalabTheme.foxOrangeLight,
                    backgroundColor: _cardBg,
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() {
                        _selectedSubChapter = chapter;
                        _currentCardIndex = 0;
                      });
                      if (_pageController.hasClients) {
                        _pageController.jumpToPage(0);
                      }
                    },
                  );
                },
              ),
            ),
          if (isNamesTab)
            Expanded(child: _buildNamesOfAllahGrid())
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      ThalabTheme.foxOrange.withValues(alpha: 0.18),
                      _cardBg,
                    ],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: ThalabTheme.foxOrange.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    FoxMascot(
                      size: 44,
                      mood: (items.isNotEmpty && completedCount == items.length)
                          ? FoxMood.happy
                          : FoxMood.praying,
                      showBadge: false,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (items.isNotEmpty && completedCount == items.length)
                                ? 'أحسنت، أتممت هذا القسم'
                                : 'المنجز اليوم $completedCount من ${items.length}',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: 0,
                                end: items.isEmpty
                                    ? 0.0
                                    : completedCount / items.length,
                              ),
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, __) => LinearProgressIndicator(
                                value: v,
                                minHeight: 7,
                                backgroundColor: _borderColor,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                    ThalabTheme.foxOrange),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: ThalabTheme.foxOrange.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        items.isEmpty
                            ? '0/0'
                            : '${_currentCardIndex + 1}/${items.length}',
                        style: TextStyle(
                          fontSize: 12,
                          color: ThalabTheme.foxOrange,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _selectedTab == 8
                              ? 'لم تُضف أي أذكار للمفضلة بعد — اضغط على أيقونة القلب لحفظ الذكر'
                              : 'لا توجد نتائج مطابقة لبحثك',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: thalabMuted(context), fontSize: 14),
                        ),
                      ),
                    )
                  : PageView.builder(
                      controller: _pageController,
                      itemCount: items.length,
                      onPageChanged: (idx) =>
                          setState(() => _currentCardIndex = idx),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final key = _keyFor(_selectedTab, item.text);
                        final currentCount = _progress[key] ?? 0;
                        final remaining =
                            (item.count - currentCount).clamp(0, item.count);
                        final isDone = remaining == 0;
                        final isFav = _favoriteKeys
                            .contains(item.text.hashCode.toString());

                        return Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 18),
                          child: GestureDetector(
                            onTap: () => _onTapDhikr(item, index, items.length),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: isDone
                                    ? (_isDark
                                        ? const Color(0xFF162B22)
                                        : const Color(0xFFF1F9F4))
                                    : _cardBg,
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: isDone
                                      ? const Color(0xFF2E9E6B)
                                      : _borderColor,
                                  width: 1.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                        alpha: _isDark ? 0.18 : 0.04),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: ThalabTheme.foxOrange
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: Text(
                                            item.subChapter.isNotEmpty
                                                ? item.subChapter
                                                : item.category,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: ThalabTheme.foxOrange,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: isFav
                                                ? 'إزالة من المفضلة'
                                                : 'إضافة للمفضلة',
                                            icon: Icon(
                                              isFav
                                                  ? Icons.favorite_rounded
                                                  : Icons
                                                      .favorite_border_rounded,
                                              size: 20,
                                              color: isFav
                                                  ? Colors.redAccent
                                                  : thalabMuted(context),
                                            ),
                                            onPressed: () =>
                                                _toggleFavorite(item.text),
                                          ),
                                          IconButton(
                                            tooltip: 'مشاركة الذكر',
                                            icon: Icon(Icons.share_rounded,
                                                size: 19,
                                                color: thalabMuted(context)),
                                            onPressed: () {
                                              Share.share(
                                                '${item.text}\n\n(${item.reference}) — تطبيق الثعلب',
                                              );
                                            },
                                          ),
                                          IconButton(
                                            tooltip: 'نسخ الذكر',
                                            icon: Icon(Icons.copy_rounded,
                                                size: 19,
                                                color: thalabMuted(context)),
                                            onPressed: () {
                                              Clipboard.setData(ClipboardData(
                                                  text: item.text));
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                      'تم نسخ الذكر بنجاح'),
                                                  duration:
                                                      Duration(seconds: 1),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Expanded(
                                    child: SingleChildScrollView(
                                      physics: const BouncingScrollPhysics(),
                                      child: Column(
                                        children: [
                                          Text(
                                            item.text,
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.amiri(
                                              fontSize: 22,
                                              height: 2.0,
                                              fontWeight: FontWeight.w700,
                                              color: _textColor,
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 14, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: _innerBg,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: Text(
                                              item.reference,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 12,
                                                height: 1.5,
                                                color: thalabMuted(context),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      if (index > 0)
                                        IconButton(
                                          tooltip: 'السابق',
                                          icon: Icon(
                                              Icons.arrow_back_ios_new_rounded,
                                              color: ThalabTheme.foxOrange),
                                          onPressed: () {
                                            _pageController.previousPage(
                                              duration: const Duration(
                                                  milliseconds: 280),
                                              curve: Curves.easeOut,
                                            );
                                          },
                                        ),
                                      Expanded(
                                        child: Container(
                                          constraints: const BoxConstraints(
                                              minHeight: 66),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: isDone
                                                  ? const [
                                                      Color(0xFF2E9E6B),
                                                      Color(0xFF238558)
                                                    ]
                                                  : [
                                                      ThalabTheme.foxOrange,
                                                      ThalabTheme.foxOrangeLight
                                                    ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(22),
                                            boxShadow: [
                                              BoxShadow(
                                                color: (isDone
                                                        ? const Color(
                                                            0xFF2E9E6B)
                                                        : ThalabTheme.foxOrange)
                                                    .withValues(alpha: 0.28),
                                                blurRadius: 14,
                                                offset: const Offset(0, 6),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            children: [
                                              SizedBox(
                                                width: 46,
                                                height: 46,
                                                child: Stack(
                                                  alignment: Alignment.center,
                                                  children: [
                                                    TweenAnimationBuilder<
                                                        double>(
                                                      tween: Tween<double>(
                                                        begin: 0,
                                                        end: item.count == 0
                                                            ? 0.0
                                                            : currentCount /
                                                                item.count,
                                                      ),
                                                      duration: const Duration(
                                                          milliseconds: 260),
                                                      curve: Curves.easeOut,
                                                      builder: (_, v, __) =>
                                                          CircularProgressIndicator(
                                                        value: v,
                                                        strokeWidth: 4,
                                                        backgroundColor: Colors
                                                            .white
                                                            .withValues(
                                                                alpha: 0.25),
                                                        valueColor:
                                                            const AlwaysStoppedAnimation<
                                                                    Color>(
                                                                Colors.white),
                                                      ),
                                                    ),
                                                    Text(
                                                      '$currentCount',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        fontSize: 14,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      isDone
                                                          ? 'اكتمل الذكر'
                                                          : 'اضغط للتسبيح',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      isDone
                                                          ? 'بارك الله فيك'
                                                          : 'المتبقي: $remaining من ${item.count}',
                                                      style: TextStyle(
                                                        color: Colors.white
                                                            .withValues(
                                                                alpha: 0.88),
                                                        fontSize: 11.5,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Icon(
                                                isDone
                                                    ? Icons.check_circle_rounded
                                                    : Icons.touch_app_rounded,
                                                color: Colors.white,
                                                size: 22,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (index + 1 < items.length)
                                        IconButton(
                                          tooltip: 'التالي',
                                          icon: Icon(
                                              Icons.arrow_forward_ios_rounded,
                                              color: ThalabTheme.foxOrange),
                                          onPressed: () {
                                            _pageController.nextPage(
                                              duration: const Duration(
                                                  milliseconds: 280),
                                              curve: Curves.easeOut,
                                            );
                                          },
                                        ),
                                    ],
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
        ],
      ),
    );
  }

  Widget _buildNamesOfAllahGrid() {
    final q = _normalize(_searchQuery);
    final filtered = AdhkarRepository.namesOfAllah.where((n) {
      if (q.isEmpty) return true;
      return _normalize(n.name).contains(q) ||
          _normalize(n.meaning).contains(q);
    }).toList();

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      itemCount: filtered.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.25,
      ),
      itemBuilder: (context, index) {
        final item = filtered[index];
        return InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _showNameDetailSheet(item),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _borderColor, width: 1.4),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  item.name,
                  style: GoogleFonts.amiri(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: ThalabTheme.foxOrange,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.meaning,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: thalabMuted(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// شيت اسم من أسماء الله الحسنى: الاسم، معناه، ونسخ/مشاركة.
class AdhkarNameSheet extends StatelessWidget {
  final String name;
  final String meaning;
  final VoidCallback onDone;
  final VoidCallback onCopied;
  const AdhkarNameSheet({
    super.key,
    required this.name,
    required this.meaning,
    required this.onDone,
    required this.onCopied,
  });

  @override
  Widget build(BuildContext context) {
    final accent = ThalabPalette.accent(context);
    return ThalabSheet(
      title: 'من أسماء الله الحسنى',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            decoration: BoxDecoration(
              color: ThalabPalette.accentSoft(context),
              borderRadius: BorderRadius.circular(ThalabRadius.pill),
            ),
            child: Text(
              name,
              style: GoogleFonts.amiri(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: ThalabPalette.accentInk(context),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            meaning,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 15.5,
                height: 1.7,
                fontWeight: FontWeight.w600,
                color: ThalabPalette.ink(context)),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    side: BorderSide(color: ThalabPalette.lineStrong(context)),
                    foregroundColor: ThalabPalette.accentInk(context),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(ThalabRadius.inner)),
                  ),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '$name: $meaning'));
                    onDone();
                    onCopied();
                  },
                  icon: Icon(Icons.copy_rounded, color: accent),
                  label: const Text('نسخ',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: ThalabPalette.on(accent),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(ThalabRadius.inner)),
                  ),
                  onPressed: () {
                    onDone();
                    Share.share('من أسماء الله الحسنى: $name\n$meaning');
                  },
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('مشاركة',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
