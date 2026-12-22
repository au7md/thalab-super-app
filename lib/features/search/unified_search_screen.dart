// شاشة البحث الشامل — مسار مستقل.
//
// مفيش تاب ولا أيقونة هنا عن قصد: مكان الدخول قرار المستخدم. الشاشة
// جاهزة إن الربط يبقى سطر واحد (`AppRoutes.push(context, AppRoute.search)`
// أو زرار في أي شاشة).
//
// قواعد ظاهرة للمستخدم:
// - البحث في: الآيات، الأذكار، الملاحظات، الأدوات والأقسام.
// - الملاحظات بتظهر بس لو الجيب مفتوح في الذاكرة؛ الشاشة **مابتفتحش**
//   الجيب ولا بتطلب PIN، فمفيش فك تشفير من ورا المستخدم.
// - «آخر ما بحثت» محلي على الجهاز وبيتمسح بزرار.

import 'dart:async';

// material_ui migration is blocked: google_fonts and flutter_localizations
// still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/app_routes.dart';
import '../../core/search_history.dart';
import '../../core/theme.dart';
import '../../core/unified_search.dart';
import '../../core/vault2_models.dart';
import '../../core/vault2_store.dart';
import '../../l10n/app_localizations.dart';
import '../more/more_registry.dart';
import '../rafiq/quran_screen.dart';
import 'unified_search_controller.dart';

class UnifiedSearchScreen extends StatefulWidget {
  const UnifiedSearchScreen({super.key});

  @override
  State<UnifiedSearchScreen> createState() => _UnifiedSearchScreenState();
}

class _UnifiedSearchScreenState extends State<UnifiedSearchScreen> {
  static const Duration _debounce = Duration(milliseconds: 220);

  final UnifiedSearchController _controller = UnifiedSearchController();
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();

  Timer? _timer;
  UnifiedSearchResults? _results;
  List<String> _recent = const <String>[];
  UnifiedSearchKind? _expanded;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    // بعد أول إطار: الترجمة والـTheme محتاجين الـcontext يكون جاهز.
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    final l10n = AppLocalizations.of(context);
    final store = Vault2Store.instance;
    // الملاحظات بتروح للبحث بس لو الجيب مفتوح أصلًا — بلا فتح ولا PIN.
    final items = store.unlocked ? store.items : const <Vault2Item>[];
    _controller.ensureLoaded(
      l10n: l10n,
      vaultItems: items,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );
    final recent = await SearchHistory.load();
    if (!mounted) return;
    setState(() {
      _recent = recent;
      _ready = true;
    });
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _timer?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      setState(() {
        _results = null;
        _expanded = null;
      });
      return;
    }
    _timer = Timer(_debounce, () => _run(query, remember: false));
  }

  Future<void> _run(String query, {required bool remember}) async {
    final limits = _expanded == null
        ? null
        : <UnifiedSearchKind, int>{_expanded!: 50};
    final results = _controller.search(query, limits: limits);
    if (!mounted) return;
    setState(() => _results = results);
    if (!remember) return;
    final recent = await SearchHistory.remember(query);
    if (!mounted) return;
    setState(() => _recent = recent);
  }

  void _submit(String value) {
    final query = value.trim();
    if (query.isEmpty) return;
    _timer?.cancel();
    _run(query, remember: true);
  }

  void _useRecent(String query) {
    _input.text = query;
    _input.selection = TextSelection.collapsed(offset: query.length);
    _run(query, remember: true);
  }

  Future<void> _clearRecent() async {
    await SearchHistory.clear();
    if (!mounted) return;
    setState(() => _recent = const <String>[]);
  }

  Future<void> _openHit(UnifiedSearchHit hit) async {
    switch (hit.doc.kind) {
      case UnifiedSearchKind.ayah:
        final parts = hit.doc.id.split(':');
        if (parts.length != 2) return;
        final surah = int.tryParse(parts[0]);
        final verse = int.tryParse(parts[1]);
        if (surah == null || verse == null) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                QuranScreen(initialSurah: surah, initialVerse: verse),
          ),
        );
      case UnifiedSearchKind.tool:
        final match = MoreRegistry.all.where((t) => t.id == hit.doc.id);
        if (match.isEmpty) return;
        await match.first.open(context);
      case UnifiedSearchKind.note:
        await AppRoutes.push(context, AppRoute.vault2);
      case UnifiedSearchKind.dhikr:
        await AppRoutes.push(context, AppRoute.adhkar);
    }
  }

  String _groupTitle(AppLocalizations l10n, UnifiedSearchKind kind) =>
      switch (kind) {
        UnifiedSearchKind.ayah => l10n.searchGroupAyahs,
        UnifiedSearchKind.dhikr => l10n.searchGroupAdhkar,
        UnifiedSearchKind.note => l10n.searchGroupNotes,
        UnifiedSearchKind.tool => l10n.searchGroupTools,
      };

  String _digits(int value) => String.fromCharCodes(
    '$value'.codeUnits.map(
      (c) => (c >= 0x30 && c <= 0x39) ? c + 0x660 - 0x30 : c,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final query = _input.text.trim();
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l10n.commonBack,
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      focusNode: _focus,
                      textInputAction: TextInputAction.search,
                      onChanged: _onChanged,
                      onSubmitted: _submit,
                      decoration: InputDecoration(
                        hintText: l10n.searchHint,
                        isDense: true,
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: l10n.commonClose,
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _input.clear();
                                  _onChanged('');
                                },
                              ),
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: !_ready
                  ? const Center(child: CircularProgressIndicator())
                  : query.isEmpty
                  ? _buildRecent(l10n, theme)
                  : _buildResults(l10n, theme, query),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecent(AppLocalizations l10n, ThemeData theme) {
    if (_recent.isEmpty) return const SizedBox.shrink();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.searchRecentTitle,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.ink.withValues(alpha: 0.65),
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                textStyle: theme.textTheme.labelLarge,
              ),
              onPressed: _clearRecent,
              child: Text(l10n.searchRecentClear),
            ),
          ],
        ),
        for (final entry in _recent)
          ListTile(
            dense: true,
            leading: const Icon(Icons.history_rounded, size: 18),
            // خط التطبيق صريحًا: listTileTheme في الثيم بيحدد حجم ووزن
            // بلا عائلة خط، فالعنوان بياخد خط المنصة.
            title: Text(entry, style: theme.textTheme.bodyLarge),
            onTap: () => _useRecent(entry),
          ),
      ],
    );
  }

  Widget _buildResults(AppLocalizations l10n, ThemeData theme, String query) {
    final results = _results;
    if (results == null) return const SizedBox.shrink();
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 42,
                color: ThalabPalette.ink.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.searchEmptyTitle,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.searchEmptyHint,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: ThalabPalette.ink.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final byKind = <UnifiedSearchKind, List<UnifiedSearchHit>>{};
    for (final hit in results.hits) {
      byKind.putIfAbsent(hit.doc.kind, () => <UnifiedSearchHit>[]).add(hit);
    }

    final children = <Widget>[];
    for (final kind in UnifiedSearchKind.values) {
      final hits = byKind[kind];
      if (hits == null || hits.isEmpty) continue;
      final total = results.totalOf(kind);
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _groupTitle(l10n, kind),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (total > hits.length && _expanded != kind)
                TextButton(
                  // خط التطبيق صريحًا: زرار النص الافتراضي بياخد خط
                  // المنصة، والخط ده مش ضامن حروف عربية على كل جهاز.
                  style: TextButton.styleFrom(
                    textStyle: theme.textTheme.labelLarge,
                  ),
                  onPressed: () {
                    setState(() => _expanded = kind);
                    _run(query, remember: false);
                  },
                  child: Text(
                    '${l10n.searchSeeAll} '
                    '${l10n.searchGroupCount(_digits(total))}',
                  ),
                )
              else if (total > hits.length)
                Text(
                  l10n.searchGroupCount(_digits(total)),
                  style: TextStyle(
                    fontSize: 12,
                    color: ThalabPalette.ink.withValues(alpha: 0.55),
                  ),
                ),
            ],
          ),
        ),
      );
      for (final hit in hits) {
        children.add(_hitTile(l10n, theme, hit));
      }
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: children,
    );
  }

  Widget _hitTile(
    AppLocalizations l10n,
    ThemeData theme,
    UnifiedSearchHit hit,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Material(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openHit(hit),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hit.doc.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (hit.snippet.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  _snippet(hit),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _snippet(UnifiedSearchHit hit) {
    final text = hit.snippet;
    final match = hit.snippetMatch;
    // نص الآية بخط القرآن المستخدم في شاشات المصحف، ونص الذكر بخط
    // Amiri: الاتنين فيهم علامات وقف قرآنية مش في خط الواجهة.
    final base = switch (hit.doc.kind) {
      UnifiedSearchKind.ayah => GoogleFonts.amiriQuran(
        fontSize: 17,
        height: 2.0,
      ),
      UnifiedSearchKind.dhikr => GoogleFonts.amiri(fontSize: 14, height: 1.95),
      _ => const TextStyle(fontSize: 12.5, height: 1.8),
    };
    if (match == null ||
        match.start < 0 ||
        match.end > text.length ||
        match.start >= match.end) {
      return Text(text, style: base);
    }
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: text.substring(0, match.start)),
          TextSpan(
            text: text.substring(match.start, match.end),
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          TextSpan(text: text.substring(match.end)),
        ],
      ),
    );
  }
}
