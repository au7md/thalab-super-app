// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/adhkar_data.dart';
import '../../core/ui_kit.dart';

/// مختارات من حصن المسلم (أبواب يومية مختارة، لا الكتاب كاملًا):
/// الأذكار مجمّعة حسب الباب، مع بحث وتكبير وتصغير للنص.
class HisnScreen extends StatefulWidget {
  const HisnScreen({super.key});

  @override
  State<HisnScreen> createState() => _HisnScreenState();
}

class _HisnScreenState extends State<HisnScreen> {
  static const Color _brown = Color(0xFF9A4A12);
  static const Color _gold = Color(0xFFD97706);
  String _query = '';
  double _font = 20;

  /// الأذكار اللي من غير اسم باب بتتبع آخر باب اتذكر قبلها (الترتيب الأصلي للحصن).
  List<MapEntry<String, List<DhikrItem>>> _chapters() {
    final chapters = <String, List<DhikrItem>>{};
    var current = 'مقدمة';
    for (final it in AdhkarRepository.hisnAlMuslimAdhkar) {
      if (it.subChapter.isNotEmpty) current = it.subChapter;
      chapters.putIfAbsent(current, () => <DhikrItem>[]).add(it);
    }
    return chapters.entries.toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim();
    final chapters = _chapters();
    final visible = <MapEntry<String, List<DhikrItem>>>[];
    for (final c in chapters) {
      final items = q.isEmpty
          ? c.value
          : c.value
              .where((it) => it.text.contains(q) || it.reference.contains(q) || c.key.contains(q))
              .toList();
      if (items.isNotEmpty) visible.add(MapEntry(c.key, items));
    }
    final total = AdhkarRepository.hisnAlMuslimAdhkar.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('مختارات من حصن المسلم')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${chapters.length} باب · $total ذكرًا',
                  style: TextStyle(fontSize: 12.5, color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
                ),
              ),
              _fontButton(Icons.remove_rounded, () => setState(() => _font = (_font - 2).clamp(16, 34))),
              const SizedBox(width: 8),
              _fontButton(Icons.add_rounded, () => setState(() => _font = (_font + 2).clamp(16, 34))),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث في الأذكار أو الأبواب...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: theme.cardColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('ما فيش نتيجة للبحث')),
            ),
          for (final c in visible) ...[
            _chapterHeader(c.key, c.value.length),
            for (final it in c.value) _hisnCard(it),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _fontButton(IconData icon, VoidCallback onTap) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardColor,
      shape: const CircleBorder(side: BorderSide(color: Color(0x33D97706))),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: _gold),
        ),
      ),
    );
  }

  Widget _chapterHeader(String name, int count) {
    final theme = Theme.of(context);
    return FadeSlideIn(
      child: Container(
        margin: const EdgeInsets.only(top: 6, bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [_gold.withValues(alpha: 0.22), theme.cardColor],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _gold.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 22,
              decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: _gold.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: const TextStyle(color: _brown, fontWeight: FontWeight.w900, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hisnCard(DhikrItem it) {
    final theme = Theme.of(context);
    final paras = it.text
        .split(RegExp(r'(\\n|\n)'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: _brown.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${it.count} ${it.count == 1 ? 'مرة' : 'مرات'}',
                style: const TextStyle(color: _brown, fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var p = 0; p < paras.length; p++) ...[
            if (p > 0)
              Divider(height: 18, color: _gold.withValues(alpha: 0.2)),
            Text(
              paras[p],
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: GoogleFonts.amiri(fontSize: _font, height: 1.9),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            it.reference,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
