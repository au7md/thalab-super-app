// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/adhkar_data.dart';
import '../../core/ui_kit.dart';

/// حصن المسلم: مجمّع حسب الأبواب، مع بحث وتكبير وتصغير للنص.
class HisnScreen extends StatefulWidget {
  const HisnScreen({super.key});

  @override
  State<HisnScreen> createState() => _HisnScreenState();
}

class _HisnScreenState extends State<HisnScreen> {
  static const Color _brown = Color(0xFF9A4A12);
  String _query = '';
  double _font = 20;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim();

    // تجميع حسب الباب مع الحفاظ على الترتيب الأصلي
    final groups = <String, List<DhikrItem>>{};
    for (final it in AdhkarRepository.hisnAlMuslimAdhkar) {
      final key = it.subChapter.isEmpty ? 'عام' : it.subChapter;
      final matches = q.isEmpty ||
          it.text.contains(q) ||
          it.reference.contains(q) ||
          key.contains(q);
      if (matches) groups.putIfAbsent(key, () => <DhikrItem>[]).add(it);
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('حصن المسلم'),
        actions: [
          IconButton(
            tooltip: 'تصغير الخط',
            icon: const Icon(Icons.text_decrease_rounded),
            onPressed: () => setState(() => _font = (_font - 2).clamp(16, 34)),
          ),
          IconButton(
            tooltip: 'تكبير الخط',
            icon: const Icon(Icons.text_increase_rounded),
            onPressed: () => setState(() => _font = (_font + 2).clamp(16, 34)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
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
          if (groups.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('ما فيش نتيجة للبحث')),
            ),
          for (final entry in groups.entries) ...[
            FadeSlideIn(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                child: Row(
                  children: [
                    Container(width: 4, height: 18, color: _brown),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.key,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                    ),
                    Text(
                      '${entry.value.length}',
                      style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.55)),
                    ),
                  ],
                ),
              ),
            ),
            for (final it in entry.value) _hisnCard(it),
          ],
        ],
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
    return FadeSlideIn(
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _brown.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: _brown.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${it.count} ${it.count == 1 ? 'مرة' : 'مرات'}',
                    style: const TextStyle(color: _brown, fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var p = 0; p < paras.length; p++) ...[
              if (p > 0)
                Divider(height: 18, color: _brown.withValues(alpha: 0.15)),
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
      ),
    );
  }
}
