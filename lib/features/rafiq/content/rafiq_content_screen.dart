// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran/quran.dart' as quran;
import 'package:share_plus/share_plus.dart';

import '../../../l10n/app_localizations.dart';
import '../../../core/design/thalab_design.dart';
import 'rafiq_content_data.dart';

/// ألوان مجموعات قواعد التجويد (دليل + تلوين النصي).
Color tajweedRuleColor(String rule) {
  if (rule.startsWith('madd')) return const Color(0xFFB91C1C);
  if (rule.startsWith('idghaam')) return const Color(0xFF15803D);
  if (rule.startsWith('ikhfa')) return const Color(0xFF0369A1);
  return switch (rule) {
    'ghunnah' => const Color(0xFF16A34A),
    'iqlab' => const Color(0xFF7C3AED),
    'qalqalah' => const Color(0xFFD97706),
    'hamzat_wasl' || 'lam_shamsiyyah' || 'silent' => const Color(0xFF9CA3AF),
    _ => const Color(0xFFB83A18),
  };
}

/// يلوّن نص آية بمواضع التجويد؛ المواضع خارج النص تُتجاهل بصراحة.
List<TextSpan> tajweedSpans(
  String text,
  List<TajweedSpan> spans,
  TextStyle base, {
  TapGestureRecognizer? recognizer,
}) {
  final valid = spans
      .where((s) => s.start >= 0 && s.end <= text.length && s.end > s.start)
      .toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final out = <TextSpan>[];
  var cursor = 0;
  for (final s in valid) {
    if (s.start < cursor) continue;
    if (s.start > cursor) {
      out.add(TextSpan(
        text: text.substring(cursor, s.start),
        style: base,
        recognizer: recognizer,
      ));
    }
    out.add(TextSpan(
      text: text.substring(s.start, s.end),
      style: base.copyWith(
        color: tajweedRuleColor(s.rule),
        fontWeight: FontWeight.bold,
      ),
      recognizer: recognizer,
    ));
    cursor = s.end;
  }
  if (cursor < text.length) {
    out.add(TextSpan(
      text: text.substring(cursor),
      style: base,
      recognizer: recognizer,
    ));
  }
  return out;
}

Future<(String?, String?)> _verseContent(int surah, int verse) async => (
      await RafiqContentData.tafsirOf(surah, verse),
      await RafiqContentData.gharibOf(surah, verse),
    );

class RafiqContentScreen extends StatefulWidget {
  final int initialTab;
  const RafiqContentScreen({super.key, this.initialTab = 0});

  @override
  State<RafiqContentScreen> createState() => _RafiqContentScreenState();
}

class _RafiqContentScreenState extends State<RafiqContentScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 4, vsync: this, initialIndex: widget.initialTab);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(
        backgroundColor: RafiqV6.purple,
        foregroundColor: Colors.white,
        title: Text(l10n.rafiqContentTitle),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: RafiqV6.gold,
          tabs: [
            Tab(text: l10n.rafiqTileTafsir),
            Tab(text: l10n.rafiqTileReciters),
            Tab(text: l10n.rafiqTileHadith),
            Tab(text: l10n.tajweedTitle),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _TafsirTab(),
          _RecitersTab(),
          _HadithTab(),
          _TajweedTab(),
        ],
      ),
    );
  }
}

Widget _sourceCard(BuildContext context, String text, String badge) {
  return Card(
    color: const Color(0xFFFFE3CC).withValues(alpha: 0.55),
    child: ListTile(
      leading: const Icon(Icons.verified_rounded, color: RafiqV6.purple),
      title: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.5)),
      trailing: Chip(label: Text(badge, style: const TextStyle(fontSize: 11))),
    ),
  );
}

class _TafsirTab extends StatefulWidget {
  const _TafsirTab();
  @override
  State<_TafsirTab> createState() => _TafsirTabState();
}

class _TafsirTabState extends State<_TafsirTab> {
  int _surah = 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = quran.getVerseCount(_surah);
    return V6Entrance(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sourceCard(
              context, l10n.tafsirMoyassarSource, l10n.contentOfflineBadge),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _surah,
            decoration: InputDecoration(
              labelText: l10n.tafsirMoyassarTitle,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (var s = 1; s <= 114; s++)
                DropdownMenuItem(
                  value: s,
                  child: Text('$s. ${quran.getSurahNameArabic(s)}'),
                ),
            ],
            onChanged: (v) => setState(() => _surah = v ?? 1),
          ),
          const SizedBox(height: 12),
          for (var v = 1; v <= count; v++)
            Card(
              child: ExpansionTile(
                title: Text(
                  quran.getVerse(_surah, v, verseEndSymbol: false),
                  style: GoogleFonts.amiriQuran(fontSize: 19, height: 1.9),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${quran.getSurahNameArabic(_surah)} • $v'),
                children: [
                  FutureBuilder<(String?, String?)>(
                    future: _verseContent(_surah, v),
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        );
                      }
                      final (tafsir, gharib) = snap.data!;
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.tafsirMoyassarTitle,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: RafiqV6.purple)),
                            Text(tafsir ?? '—',
                                style: const TextStyle(height: 1.7)),
                            const SizedBox(height: 10),
                            Text(l10n.gharibSerajTitle,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: RafiqV6.purple)),
                            Text(gharib ?? '—',
                                style: const TextStyle(height: 1.7)),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RecitersTab extends StatefulWidget {
  const _RecitersTab();
  @override
  State<_RecitersTab> createState() => _RecitersTabState();
}

class _RecitersTabState extends State<_RecitersTab> {
  final AudioPlayer _player = AudioPlayer();
  Reciter? _selected;
  int _surah = 1;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    loadSelectedReciter().then((r) {
      if (mounted) setState(() => _selected = r);
    });
    _player.playerStateStream.listen((s) {
      if (mounted) setState(() => _playing = s.playing);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _playSurah(Reciter reciter) async {
    final l10n = AppLocalizations.of(context);
    try {
      final count = quran.getVerseCount(_surah);
      await _player.setAudioSource(
        ConcatenatingAudioSource(children: [
          for (var v = 1; v <= count; v++)
            AudioSource.uri(Uri.parse(ayahAudioUrl(reciter, _surah, v))),
        ]),
      );
      await _player.play();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.verseListenFailed)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return V6Entrance(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sourceCard(context, l10n.recitersSource, l10n.contentStreamingBadge),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _surah,
            decoration: InputDecoration(
              labelText: l10n.reciterPlaySurah,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (var s = 1; s <= 114; s++)
                DropdownMenuItem(
                  value: s,
                  child: Text('$s. ${quran.getSurahNameArabic(s)}'),
                ),
            ],
            onChanged: (v) => setState(() => _surah = v ?? 1),
          ),
          const SizedBox(height: 8),
          Text(l10n.reciterDefault,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: RafiqV6.purple)),
          for (final r in rafiqReciters)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: _selected?.edition == r.edition
                      ? RafiqV6.purple
                      : const Color(0xFFFFE3CC),
                  child: Icon(Icons.person_rounded,
                      color: _selected?.edition == r.edition
                          ? Colors.white
                          : RafiqV6.purple),
                ),
                title: Text(isAr ? r.nameAr : r.nameEn),
                subtitle: Text(r.edition),
                trailing: IconButton(
                  tooltip: l10n.reciterPlaySurah,
                  icon: Icon(_playing && _selected?.edition == r.edition
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_fill_rounded),
                  color: RafiqV6.purple,
                  onPressed: () async {
                    if (_playing && _selected?.edition == r.edition) {
                      await _player.pause();
                      return;
                    }
                    setState(() => _selected = r);
                    await saveSelectedReciter(r);
                    await _playSurah(r);
                  },
                ),
                onTap: () async {
                  setState(() => _selected = r);
                  await saveSelectedReciter(r);
                },
              ),
            ),
        ],
      ),
    );
  }
}

String _normalize(String s) => s
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه');

class _HadithTab extends StatefulWidget {
  const _HadithTab();
  @override
  State<_HadithTab> createState() => _HadithTabState();
}

class _HadithTabState extends State<_HadithTab> {
  int _collection = 0;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final asset = _collection == 0
        ? 'assets/content/hadith_nawawi.json'
        : 'assets/content/hadith_qudsi.json';
    return V6Entrance(
      child: FutureBuilder<List<HadithEntry>>(
        future: RafiqContentData.hadithCollection(asset),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = snap.data!;
          final q = _normalize(_query.trim());
          final items = q.isEmpty
              ? all
              : all.where((h) => _normalize(h.text).contains(q)).toList();
          final dayIndex =
              DateTime.now().difference(DateTime(2026)).inDays.abs() %
                  all.length;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _sourceCard(context, l10n.hadithSource, l10n.contentOfflineBadge),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 0, label: Text(l10n.hadithNawawiTitle)),
                  ButtonSegment(value: 1, label: Text(l10n.hadithQudsiTitle)),
                ],
                selected: {_collection},
                onSelectionChanged: (s) =>
                    setState(() => _collection = s.first),
              ),
              const SizedBox(height: 12),
              Card(
                color: RafiqV6.navy,
                child: ListTile(
                  title: Text(l10n.hadithOfDay,
                      style: const TextStyle(
                          color: RafiqV6.gold, fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    all[dayIndex].text,
                    style: const TextStyle(color: Colors.white, height: 1.7),
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  hintText: l10n.hadithSearchHint,
                  prefixIcon: const Icon(Icons.search_rounded),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 12),
              for (final h in items)
                Card(
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFFFE3CC),
                      child: Text('${h.number}',
                          style: const TextStyle(color: RafiqV6.purple)),
                    ),
                    title: Text(h.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(height: 1.6)),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(h.text, style: const TextStyle(height: 1.8)),
                            Row(
                              children: [
                                IconButton(
                                  tooltip: l10n.commonCopy,
                                  icon: const Icon(Icons.copy_rounded),
                                  onPressed: () => Clipboard.setData(
                                      ClipboardData(text: h.text)),
                                ),
                                IconButton(
                                  tooltip: l10n.commonShare,
                                  icon: const Icon(Icons.share_rounded),
                                  onPressed: () => Share.share(h.text),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TajweedTab extends StatelessWidget {
  const _TajweedTab();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return V6Entrance(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sourceCard(context, l10n.tajweedSource, l10n.contentOfflineBadge),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FutureBuilder<List<TajweedSpan>>(
                future: RafiqContentData.tajweedOf(1, 1),
                builder: (context, snap) {
                  final text = quran.getVerse(1, 1, verseEndSymbol: false);
                  final base =
                      GoogleFonts.amiriQuran(fontSize: 26, height: 2.1);
                  return RichText(
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    text: TextSpan(
                      children: tajweedSpans(text, snap.data ?? const [], base),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(l10n.tajweedToggle, style: const TextStyle(height: 1.6)),
          const SizedBox(height: 12),
          for (final e in tajweedRuleNames.entries)
            ListTile(
              leading: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: tajweedRuleColor(e.key),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              title: Text(isAr ? e.value.$1 : e.value.$2),
              subtitle: Text(e.key),
            ),
          const SizedBox(height: 16),
          Text(l10n.contentSourcesTitle,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: RafiqV6.purple)),
          Text(
            '${l10n.tafsirMoyassarSource}\n\n${l10n.gharibSerajSource}\n\n'
            '${l10n.recitersSource}\n\n${l10n.hadithSource}\n\n'
            '${l10n.tajweedSource}',
            style: const TextStyle(height: 1.7),
          ),
        ],
      ),
    );
  }
}

/// ورقة تفسير آية ومعاني كلماتها الغريبة + استماع حقيقي.
class VerseContentSheet extends StatefulWidget {
  final int surah;
  final int verse;
  final String verseText;
  const VerseContentSheet({
    super.key,
    required this.surah,
    required this.verse,
    required this.verseText,
  });

  @override
  State<VerseContentSheet> createState() => _VerseContentSheetState();
}

class _VerseContentSheetState extends State<VerseContentSheet> {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    final l10n = AppLocalizations.of(context);
    try {
      if (_playing) {
        await _player.pause();
        setState(() => _playing = false);
        return;
      }
      final reciter = await loadSelectedReciter();
      await _player.setUrl(ayahAudioUrl(reciter, widget.surah, widget.verse));
      setState(() => _playing = true);
      await _player.play();
      if (mounted) setState(() => _playing = false);
    } catch (_) {
      if (mounted) {
        setState(() => _playing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.verseListenFailed)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, controller) => Material(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        color: RafiqV6.background(context),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          children: [
            Text(l10n.verseContentTitle,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: RafiqV6.purple)),
            const SizedBox(height: 12),
            Text(widget.verseText,
                style: GoogleFonts.amiriQuran(fontSize: 24, height: 2),
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Center(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: RafiqV6.purpleLight),
                onPressed: _togglePlay,
                icon: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(l10n.verseToolbarListen),
              ),
            ),
            const SizedBox(height: 16),
            FutureBuilder<(String?, String?)>(
              future: _verseContent(widget.surah, widget.verse),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final (tafsir, gharib) = snap.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.tafsirMoyassarTitle,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: RafiqV6.purple)),
                    Text(tafsir ?? '—', style: const TextStyle(height: 1.8)),
                    const SizedBox(height: 14),
                    Text(l10n.gharibSerajTitle,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: RafiqV6.purple)),
                    Text(gharib ?? '—', style: const TextStyle(height: 1.8)),
                    const SizedBox(height: 14),
                    _sourceCard(context, l10n.tafsirMoyassarSource,
                        l10n.contentOfflineBadge),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
