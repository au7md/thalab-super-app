// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/adhkar_data.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';

/// حصن المسلم: الأذكار مجمّعة حسب الباب، مع بحث وتكبير وتصغير للنص.
class HisnScreen extends StatefulWidget {
  const HisnScreen({super.key});

  @override
  State<HisnScreen> createState() => _HisnScreenState();
}

class _HisnScreenState extends State<HisnScreen> {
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
    final q = _query.trim();
    final chapters = _chapters();
    final visible = <MapEntry<String, List<DhikrItem>>>[];
    for (final c in chapters) {
      final items = q.isEmpty
          ? c.value
          : c.value
              .where((it) =>
                  it.text.contains(q) ||
                  it.reference.contains(q) ||
                  c.key.contains(q))
              .toList();
      if (items.isNotEmpty) visible.add(MapEntry(c.key, items));
    }
    final total = AdhkarRepository.hisnAlMuslimAdhkar.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(ThalabSpace.x4, 0, ThalabSpace.x4, 40),
          children: [
            const ThalabScreenHeader(title: 'حصن المسلم'),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${chapters.length} باب · $total ذكرًا',
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkSecondary(context),
                    ),
                  ),
                ),
                _fontButton(Icons.remove_rounded,
                    () => setState(() => _font = (_font - 2).clamp(16, 34))),
                const SizedBox(width: 8),
                _fontButton(Icons.add_rounded,
                    () => setState(() => _font = (_font + 2).clamp(16, 34))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              style:
                  ThalabType.body.copyWith(color: ThalabPalette.ink(context)),
              decoration: InputDecoration(
                hintText: 'ابحث في الأذكار أو الأبواب...',
                hintStyle: ThalabType.body.copyWith(
                  color: ThalabPalette.inkTertiary(context),
                ),
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: ThalabPalette.surfaceSunken(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.pill),
                  borderSide: BorderSide(color: ThalabPalette.line(context)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.pill),
                  borderSide: BorderSide(color: ThalabPalette.line(context)),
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
      ),
    );
  }

  Widget _fontButton(IconData icon, VoidCallback onTap) {
    final hue = DomainHue.hisn.of(context);
    return Material(
      color: ThalabPalette.surfaceSunken(context),
      shape: CircleBorder(side: BorderSide(color: ThalabPalette.line(context))),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: hue),
        ),
      ),
    );
  }

  Widget _chapterHeader(String name, int count) {
    final hue = DomainHue.hisn.of(context);
    return Padding(
      padding:
          const EdgeInsets.only(top: ThalabSpace.x2, bottom: ThalabSpace.x2),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: hue,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: ThalabSpace.x2),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ThalabType.h2.copyWith(
                fontSize: 15,
                color: ThalabPalette.ink(context),
              ),
            ),
          ),
          ThalabPill(text: '$count', color: hue),
        ],
      ),
    );
  }

  Widget _hisnCard(DhikrItem it) {
    final hue = DomainHue.hisn.of(context);
    final paras = it.text
        .split(RegExp(r'(\\n|\n)'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpace.x2),
      child: ThalabCard(
        kind: CardKind.hisn,
        padding: const EdgeInsets.fromLTRB(
          ThalabSpace.x4,
          ThalabSpace.x3,
          ThalabSpace.x4,
          ThalabSpace.x3,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ThalabPill(
                text: '${it.count} ${it.count == 1 ? 'مرة' : 'مرات'}',
                color: hue,
              ),
            ),
            const SizedBox(height: ThalabSpace.x2),
            for (var p = 0; p < paras.length; p++) ...[
              if (p > 0)
                Divider(height: 18, color: ThalabPalette.line(context)),
              Text(
                paras[p],
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: GoogleFonts.amiri(
                  fontSize: _font,
                  height: 1.9,
                  color: ThalabPalette.ink(context),
                ),
              ),
            ],
            const SizedBox(height: ThalabSpace.x2),
            Text(
              it.reference,
              textAlign: TextAlign.end,
              style: ThalabType.caption.copyWith(
                color: ThalabPalette.inkTertiary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
