// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/ui_kit.dart';
import 'adhkar_reader_screen.dart';

/// قسم أذكار من الهب: المفتاح للحفظ، والعنوان، والأيقونة، واللون، والأذكار نفسها.
class AdhkarCategory {
  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<DhikrItem> items;

  const AdhkarCategory({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.items,
  });
}

/// كل الأقسام. الأسماء الحسنى بتتحوّل لنفس شكل الذكر عشان تتقري بنفس الشاشة.
List<AdhkarCategory> adhkarCategories() {
  final names = AdhkarRepository.namesOfAllah
      .map((a) => DhikrItem(
            text: '${a.name}\n${a.meaning}',
            reference: 'الاسم ${a.number}',
            count: 1,
            category: 'الأسماء الحسنى',
          ))
      .toList();
  return [
    AdhkarCategory(
      key: 'sabah',
      title: 'أذكار الصباح',
      subtitle: 'اذكر الله في صباحك',
      icon: Icons.wb_sunny_rounded,
      color: const Color(0xFFD97706),
      items: AdhkarRepository.morningAdhkar,
    ),
    AdhkarCategory(
      key: 'masaa',
      title: 'أذكار المساء',
      subtitle: 'ادعُ الله في مساءك',
      icon: Icons.nights_stay_rounded,
      color: const Color(0xFF9A3412),
      items: AdhkarRepository.eveningAdhkar,
    ),
    AdhkarCategory(
      key: 'istiqaz',
      title: 'أذكار الاستيقاظ',
      subtitle: 'ابدأ يومك بذكره',
      icon: Icons.wb_twilight_rounded,
      color: const Color(0xFFE8793A),
      items: AdhkarRepository.wakingUpAdhkar,
    ),
    AdhkarCategory(
      key: 'nawm',
      title: 'أذكار النوم',
      subtitle: 'نم على ذكره',
      icon: Icons.bedtime_rounded,
      color: const Color(0xFF4F46E5),
      items: AdhkarRepository.sleepAdhkar,
    ),
    AdhkarCategory(
      key: 'salah',
      title: 'أذكار الصلاة',
      subtitle: 'أتمم صلاتك بذكره',
      icon: Icons.self_improvement_rounded,
      color: const Color(0xFF1E7E6C),
      items: AdhkarRepository.afterPrayerAdhkar,
    ),
    AdhkarCategory(
      key: 'asma',
      title: 'الأسماء الحسنى',
      subtitle: 'تعرّف على أسمائه',
      icon: Icons.auto_awesome_rounded,
      color: const Color(0xFFBE185D),
      items: names,
    ),
    AdhkarCategory(
      key: 'ruqyah',
      title: 'الرقية الشرعية',
      subtitle: 'استشفِ بكتابه',
      icon: Icons.menu_book_rounded,
      color: const Color(0xFF0F766E),
      items: AdhkarRepository.ruqyahAdhkar,
    ),
  ];
}

/// أذكار الوقت الحالي: الصباح بعد الفجر، ثم أذكار الصلاة ظهرًا، ثم المساء،
/// ثم أذكار النوم. مكان واحد يستخدمه مركز الأذكار والرئيسية.
AdhkarCategory adhkarCategoryForNow([DateTime? at]) {
  final h = (at ?? DateTime.now()).hour;
  final key = (h >= 4 && h < 12)
      ? 'sabah'
      : (h >= 12 && h < 15)
          ? 'salah'
          : (h >= 15 && h < 20)
              ? 'masaa'
              : 'nawm';
  return adhkarCategories().firstWhere((c) => c.key == key);
}

class AdhkarHubScreen extends StatefulWidget {
  const AdhkarHubScreen({super.key});

  @override
  State<AdhkarHubScreen> createState() => _AdhkarHubScreenState();
}

class _AdhkarHubScreenState extends State<AdhkarHubScreen> {
  Map<String, int> _done = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _dateKey {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final m = <String, int>{};
    for (final c in adhkarCategories()) {
      m[c.key] = p.getInt('adhkar_v2_${c.key}_$_dateKey') ?? 0;
    }
    if (!mounted) return;
    setState(() => _done = m);
  }

  Future<void> _open(AdhkarCategory c) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => AdhkarReaderScreen(
          title: c.title,
          categoryKey: c.key,
          items: c.items,
          accent: c.color,
        ),
      ),
    );
    _load();
  }

  /// بانر متغيّر حسب الوقت: صباح بعد الفجر، ظهر، مساء، ثم النوم.
  AdhkarCategory _bannerCategory() => adhkarCategoryForNow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cats = adhkarCategories();
    final banner = _bannerCategory();
    final grid = cats.where((c) => c.key != 'masaa').toList();
    final total = cats.fold<int>(0, (s, c) => s + c.items.length);
    final q = _query.trim();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الأذكار',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${cats.length} أقسام · $total ذكرًا',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
                const BackButton(),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث في الأذكار أو الأدعية أو الأبواب...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: theme.cardColor,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (q.isNotEmpty)
              ..._searchResults(cats, q)
            else ...[
              _bannerCard(banner),
              const SizedBox(height: 14),
              for (var r = 0; r < (grid.length / 2).ceil(); r++) ...[
                if (r > 0) const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _tile(grid[r * 2], 0)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: r * 2 + 1 < grid.length
                            ? _tile(grid[r * 2 + 1], 1)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _bannerCard(AdhkarCategory c) {
    final done = _done[c.key] ?? 0;
    return FadeSlideIn(
      child: PressableScale(
        onTap: () => _open(c),
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [c.color, c.color.withValues(alpha: 0.55)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Stack(
            children: [
              PositionedDirectional(
                start: -14,
                bottom: -18,
                child: Icon(c.icon,
                    size: 130,
                    color: ThalabPalette.on(c.color).withValues(alpha: 0.16)),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color:
                              ThalabPalette.on(c.color).withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(c.icon,
                            color: ThalabPalette.on(c.color), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: ThalabPalette.on(c.color),
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.subtitle,
                    style: TextStyle(
                        color:
                            ThalabPalette.on(c.color).withValues(alpha: 0.88),
                        fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: ThalabPalette.on(c.color).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'الآن · $done من ${c.items.length}',
                      style: TextStyle(
                          color: ThalabPalette.on(c.color),
                          fontSize: 12,
                          fontWeight: FontWeight.w800),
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

  Widget _tile(AdhkarCategory c, int index) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final done = _done[c.key] ?? 0;
    final complete = done >= c.items.length && c.items.isNotEmpty;
    return FadeSlideIn(
      delay: Duration(milliseconds: 120 + index * 80),
      child: ThalabPressable(
        onTap: () => _open(c),
        child: Container(
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            // نفس لغة الكارت الجديدة: تدرّج من لون القسم على السطح، حد
            // شعري بلونه، وظل بنيته — بس هنا محتاجين Clip للشكل المائي.
            gradient: LinearGradient(
              colors: [
                Color.alphaBlend(
                    c.color.withValues(alpha: isDark ? 0.26 : 0.16),
                    theme.cardColor),
                Color.alphaBlend(
                    c.color.withValues(alpha: isDark ? 0.07 : 0.04),
                    theme.cardColor),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(ThalabRadius.card),
            border:
                Border.all(color: c.color.withValues(alpha: 0.32), width: 1.2),
            boxShadow: ThalabShadow.signature(c.color, dark: isDark),
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: c.color.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(c.icon, color: c.color, size: 20),
                      ),
                      const Spacer(),
                      if (complete)
                        Icon(Icons.check_circle_rounded,
                            color: c.color, size: 20),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: c.color,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$done من ${c.items.length}',
                    style: TextStyle(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.72),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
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

  List<Widget> _searchResults(List<AdhkarCategory> cats, String q) {
    final out = <Widget>[];
    for (final c in cats) {
      for (final it in c.items) {
        if (it.text.contains(q) ||
            it.reference.contains(q) ||
            it.subChapter.contains(q)) {
          out.add(Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PressableScale(
              onTap: () => _open(c),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.color.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.title,
                      style: TextStyle(
                          color: c.color,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      it.text.replaceAll(RegExp(r'\\n|\n'), ' '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.6),
                    ),
                  ],
                ),
              ),
            ),
          ));
        }
      }
    }
    if (out.isEmpty) {
      out.add(const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('ما فيش نتيجة للبحث')),
      ));
    }
    return out;
  }
}
