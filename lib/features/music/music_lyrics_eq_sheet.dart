import 'dart:async';
import 'dart:convert';
import 'dart:io';

// material_ui migration is blocked: see the note in lib/main.dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:just_audio/just_audio.dart' show AndroidEqualizerParameters;

import '../../l10n/app_localizations.dart';
// إعادة استخدام منتقي ملفات النظام الموجود أصلًا (SAF بلا صلاحية تخزين)
// بدل إضافة حزمة أو قناة جديدة لاختيار ملف كلمات واحد.
import '../more/vault2/vault2_picker.dart';
import 'eq_logic.dart';
import 'lyrics_logic.dart';
import 'music_controller.dart';
import 'music_models.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';

RoundedRectangleBorder _sheetShape() => const RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
);

Widget _handle(BuildContext context) => Center(
  child: Container(
    width: 42,
    height: 4,
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? ThalabPalette.borderDark
          : ThalabPalette.borderLight,
      borderRadius: BorderRadius.circular(4),
    ),
  ),
);

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

// =====================================================================
// الكلمات
// =====================================================================
Future<void> showLyricsSheet(BuildContext context, ThalabAudioTrack track) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (_) => _LyricsSheet(track: track),
  );
}

class _LyricsSheet extends StatefulWidget {
  final ThalabAudioTrack track;
  const _LyricsSheet({required this.track});

  @override
  State<_LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends State<_LyricsSheet> {
  final MusicController c = MusicController.instance;
  List<GlobalKey> _lineKeys = <GlobalKey>[];
  int _lastActive = -2;
  bool _busy = false;

  /// ملف كلمات بجوار المقطع وُجد فعلًا وقُرئ بنجاح (لا يُعرض إلا حينها).
  ({String name, String text})? _sibling;

  @override
  void initState() {
    super.initState();
    if (c.lyricsOf(widget.track) == null) {
      unawaited(_checkSibling());
    }
  }

  Future<void> _checkSibling() async {
    for (final path in siblingLyricsPaths(widget.track.path)) {
      try {
        final file = File(path);
        if (!await file.exists()) continue;
        if (await file.length() > maxLyricsFileBytes) continue;
        // UTF-8 صارم: ملف بترميز آخر لا نعرضه مشوّهًا ولا نرفقه صامتًا.
        final text = utf8.decode(await file.readAsBytes());
        if (validateLyricsText(text) != null) continue;
        if (!mounted) return;
        setState(() => _sibling = (name: path.split('/').last, text: text));
        return;
      } catch (e) {
        ErrorLog.instance.record(
          'music: sibling lyrics file unreadable',
          StackTrace.current,
          kind: 'music',
          where: 'music:lyrics-sibling-read',
          errorType: '${e.runtimeType}',
        );
        // غير قابل للقراءة (صلاحيات/ترميز): كأنه غير موجود، بلا وعود.
      }
    }
  }

  Future<void> _attachFromFile() async {
    final l = AppLocalizations.of(context);
    setState(() => _busy = true);
    List<Vault2PickedFile> picked = const <Vault2PickedFile>[];
    try {
      picked = await Vault2Picker.pick(
        imagesOnly: false,
        multiple: false,
        maxBytes: maxLyricsFileBytes,
      );
      if (picked.isEmpty || !mounted) return;
      final file = picked.first;
      if (!isLyricsFileName(file.name)) {
        _snack(context, l.musicLyricsInvalidFile);
        return;
      }
      if (file.size > maxLyricsFileBytes) {
        _snack(context, l.musicLyricsTooLarge);
        return;
      }
      final String text;
      try {
        text = utf8.decode(await File(file.path).readAsBytes());
      } catch (e) {
        ErrorLog.instance.record(
          'lyrics: read picked file failed',
          StackTrace.current,
          kind: 'media',
          where: 'music:lyrics-load',
          errorType: '${e.runtimeType}',
        );
        if (mounted) _snack(context, l.musicLyricsUnreadable);
        return;
      }
      await _save(text, sourceName: file.name);
    } on Vault2PickerException catch (e) {
      if (mounted) _snack(context, e.message);
    } finally {
      await Vault2Picker.cleanup(picked);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String text, {String sourceName = ''}) async {
    final l = AppLocalizations.of(context);
    final error = await c.setLyrics(widget.track, text, sourceName: sourceName);
    if (!mounted) return;
    if (error == null) {
      setState(() => _sibling = null);
      _snack(context, l.musicLyricsSaved);
    } else {
      _snack(
        context,
        error == 'tooLarge' ? l.musicLyricsTooLarge : l.musicLyricsEmptyText,
      );
    }
  }

  Future<void> _pasteOrEdit({String initial = ''}) async {
    final l = AppLocalizations.of(context);
    final ctrl = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(initial.isEmpty ? l.musicLyricsPaste : l.musicLyricsEdit),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            minLines: 8,
            maxLines: 14,
            decoration: InputDecoration(
              hintText: l.musicLyricsPasteHint,
              border: const OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(l.commonSave),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null || !mounted) return;
    await _save(result);
  }

  Future<void> _remove() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.musicLyricsRemoveTitle),
        content: Text(l.musicLyricsRemoveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.commonDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await c.removeLyrics(widget.track);
    if (!mounted) return;
    _snack(context, l.musicLyricsRemoved);
    unawaited(_checkSibling());
  }

  void _maybeScrollToActive(int active) {
    if (active == _lastActive || active < 0 || active >= _lineKeys.length) {
      _lastActive = active;
      return;
    }
    _lastActive = active;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _lineKeys[active].currentContext;
      if (ctx == null || !mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.4,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final stored = c.lyricsOf(widget.track);
        final parsed = stored == null ? null : parseLyrics(stored.text);
        final isCurrent = c.current?.id == widget.track.id;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (context, sheetScroll) {
            // تمرير الورقة والأسطر واحد: نستخدم متحكم الورقة للسحب،
            // وensureVisible يعمل على أي Scrollable أب.
            return ListView(
              controller: sheetScroll,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              children: [
                _handle(context),
                Row(
                  children: [
                    Icon(
                      Icons.lyrics_rounded,
                      color: ThalabPalette.accent(context),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.musicLyrics,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l.commonClose,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Text(
                  c.titleOf(widget.track),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),
                if (parsed == null) ..._emptyBody(l),
                if (parsed != null && stored != null)
                  ..._lyricsBody(l, stored, parsed, isCurrent),
                const SizedBox(height: 16),
                Text(
                  l.musicLyricsBackupNote,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 11.5,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _emptyBody(AppLocalizations l) {
    return <Widget>[
      const SizedBox(height: 12),
      Icon(
        Icons.lyrics_outlined,
        size: 52,
        color: ThalabPalette.accent(context).withValues(alpha: 0.7),
      ),
      const SizedBox(height: 12),
      Text(
        l.musicLyricsEmptyTitle,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5),
      ),
      const SizedBox(height: 8),
      Text(
        l.musicLyricsEmptyBody,
        textAlign: TextAlign.center,
        style: TextStyle(color: ThalabPalette.muted(context), height: 1.6),
      ),
      if (_sibling != null) ...[
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ThalabPalette.accent(context).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text(
                l.musicLyricsSiblingFound(_sibling!.name),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.accent(context),
                  foregroundColor: ThalabPalette.onAccent(context),
                ),
                onPressed: _busy
                    ? null
                    : () => _save(_sibling!.text, sourceName: _sibling!.name),
                icon: const Icon(Icons.attach_file_rounded),
                label: Text(l.musicLyricsSiblingAttach),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 18),
      ..._attachButtons(l),
    ];
  }

  List<Widget> _attachButtons(AppLocalizations l, {bool replace = false}) {
    return <Widget>[
      FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: ThalabPalette.accent(context),
          foregroundColor: ThalabPalette.onAccent(context),
        ),
        onPressed: _busy ? null : _attachFromFile,
        icon: const Icon(Icons.folder_open_rounded),
        label: Text(replace ? l.musicLyricsReplace : l.musicLyricsFromFile),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _pasteOrEdit(),
        icon: const Icon(Icons.content_paste_rounded),
        label: Text(l.musicLyricsPaste),
      ),
    ];
  }

  List<Widget> _lyricsBody(
    AppLocalizations l,
    TrackLyrics stored,
    ParsedLyrics parsed,
    bool isCurrent,
  ) {
    if (_lineKeys.length != parsed.lines.length) {
      _lineKeys = List<GlobalKey>.generate(
        parsed.lines.length,
        (_) => GlobalKey(),
      );
      _lastActive = -2;
    }
    final meta = <String>[
      if (parsed.title != null) parsed.title!,
      if (parsed.artist != null) parsed.artist!,
    ].join(' • ');
    return <Widget>[
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          Chip(
            avatar: Icon(
              parsed.synced ? Icons.sync_rounded : Icons.notes_rounded,
              size: 16,
            ),
            label: Text(
              parsed.synced ? l.musicLyricsSynced : l.musicLyricsPlain,
            ),
            visualDensity: VisualDensity.compact,
          ),
          if (stored.sourceName.isNotEmpty)
            Chip(
              avatar: const Icon(Icons.description_outlined, size: 16),
              label: Text(l.musicLyricsSourceFile(stored.sourceName)),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
      if (meta.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          meta,
          style: TextStyle(color: ThalabPalette.muted(context), fontSize: 12),
        ),
      ],
      const SizedBox(height: 6),
      Text(
        parsed.synced
            ? (isCurrent ? l.musicLyricsTapSeek : l.musicLyricsPlayToFollow)
            : l.musicLyricsPlain,
        style: TextStyle(color: ThalabPalette.muted(context), fontSize: 11.5),
      ),
      const SizedBox(height: 10),
      if (parsed.synced && isCurrent)
        ValueListenableBuilder<Duration>(
          valueListenable: c.position,
          builder: (context, pos, _) =>
              _linesList(l, parsed, activeLyricIndex(parsed.lines, pos), true),
        )
      else
        _linesList(l, parsed, -1, isCurrent),
      const SizedBox(height: 18),
      ..._attachButtons(l, replace: true),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _pasteOrEdit(initial: stored.text),
        icon: const Icon(Icons.edit_rounded),
        label: Text(l.musicLyricsEdit),
      ),
      const SizedBox(height: 10),
      TextButton.icon(
        onPressed: _busy ? null : _remove,
        icon: Icon(
          Icons.delete_outline_rounded,
          color: ThalabPalette.readable(
            context,
            ThalabPalette.accentReadable(context),
          ),
        ),
        label: Text(
          l.musicLyricsRemove,
          style: TextStyle(
            color: ThalabPalette.readable(
              context,
              ThalabPalette.accentReadable(context),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _linesList(
    AppLocalizations l,
    ParsedLyrics parsed,
    int active,
    bool isCurrent,
  ) {
    _maybeScrollToActive(active);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < parsed.lines.length; i++)
          _lineTile(l, parsed.lines[i], i, i == active, isCurrent),
      ],
    );
  }

  Widget _lineTile(
    AppLocalizations l,
    LyricLine line,
    int index,
    bool isActive,
    bool isCurrent,
  ) {
    if (line.text.isEmpty && !line.isTimed) {
      return const SizedBox(height: 14);
    }
    // سطر موقّت فارغ = فاصل موسيقي في ملف المستخدم.
    final display = line.text.isEmpty ? '· · ·' : line.text;
    final canSeek = line.isTimed && isCurrent;
    final tile = Container(
      key: _lineKeys[index],
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isActive
            ? ThalabPalette.accent(context).withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // مؤشر غير لوني للسطر الحالي (لا لون فقط).
          SizedBox(
            width: 22,
            child: isActive
                ? Icon(
                    Icons.play_arrow_rounded,
                    size: 18,
                    color: ThalabPalette.accent(context),
                  )
                : null,
          ),
          Expanded(
            child: Text(
              display,
              style: TextStyle(
                fontSize: isActive ? 17 : 15,
                fontWeight: isActive ? FontWeight.w900 : FontWeight.w500,
                color: isActive ? null : ThalabPalette.muted(context),
                height: 1.55,
              ),
            ),
          ),
          if (line.isTimed)
            Text(
              fmtClockSeconds(line.time!.inSeconds),
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
    return Semantics(
      container: true,
      button: canSeek,
      selected: isActive,
      label: isActive
          ? l.musicLyricsCurrentLine(display)
          : (line.isTimed
                ? l.musicLyricsLineSemantics(
                    display,
                    fmtClockSeconds(line.time!.inSeconds),
                  )
                : display),
      child: canSeek
          ? InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => c.seek(line.time!),
              child: ExcludeSemantics(child: tile),
            )
          : ExcludeSemantics(child: tile),
    );
  }
}

// =====================================================================
// المعادل الصوتي
// =====================================================================
Future<void> showEqualizerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: _sheetShape(),
    builder: (_) => const _EqualizerSheet(),
  );
}

class _EqualizerSheet extends StatefulWidget {
  const _EqualizerSheet();

  @override
  State<_EqualizerSheet> createState() => _EqualizerSheetState();
}

class _EqualizerSheetState extends State<_EqualizerSheet> {
  final MusicController c = MusicController.instance;
  Future<AndroidEqualizerParameters>? _paramsFuture;
  List<double>? _gains;

  @override
  void initState() {
    super.initState();
    _loadParams();
  }

  void _loadParams() {
    if (!c.eqSupported) return;
    // معلمات الجهاز تصل بعد أول تحميل مقطع؛ مهلة صادقة بدل دوران أبدي
    // إن رفض الجهاز التأثير أو لم يُحمَّل مقطع بعد.
    _paramsFuture = c.equalizer.parameters.timeout(
      const Duration(seconds: 8),
      onTimeout: () => throw TimeoutException('equalizer parameters'),
    );
  }

  String _presetLabel(AppLocalizations l, EqPreset p) => switch (p) {
    EqPreset.flat => l.musicEqPresetFlat,
    EqPreset.bass => l.musicEqPresetBass,
    EqPreset.treble => l.musicEqPresetTreble,
    EqPreset.vocal => l.musicEqPresetVocal,
    EqPreset.soft => l.musicEqPresetSoft,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _handle(context),
              Row(
                children: [
                  Icon(
                    Icons.equalizer_rounded,
                    color: ThalabPalette.accent(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l.musicEq,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l.commonClose,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l.musicEqNote,
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 12),
              if (!c.eqSupported || c.eqAvailable == false)
                _unavailable(l)
              else
                FutureBuilder<AndroidEqualizerParameters>(
                  future: _paramsFuture,
                  builder: (context, snap) {
                    if (snap.hasError) return _waiting(l);
                    final params = snap.data;
                    if (params == null || params.bands.isEmpty) {
                      return _waiting(l);
                    }
                    return _controls(l, params);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _unavailable(AppLocalizations l) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      children: [
        Icon(
          Icons.equalizer_rounded,
          size: 44,
          color: ThalabPalette.muted(context),
        ),
        const SizedBox(height: 10),
        Text(l.musicEqUnavailable, textAlign: TextAlign.center),
      ],
    ),
  );

  Widget _waiting(AppLocalizations l) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Column(
      children: [
        CircularProgressIndicator(color: ThalabPalette.accent(context)),
        const SizedBox(height: 14),
        Text(
          l.musicEqWaiting,
          textAlign: TextAlign.center,
          style: TextStyle(color: ThalabPalette.muted(context), height: 1.6),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => setState(_loadParams),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l.musicEqRetry),
        ),
      ],
    ),
  );

  Widget _controls(AppLocalizations l, AndroidEqualizerParameters params) {
    final gains = _gains ??= <double>[for (final b in params.bands) b.gain];
    // إن تغيّر عدد النطاقات (لا يحدث داخل جلسة) أعد المزامنة من الجهاز.
    if (gains.length != params.bands.length) {
      _gains = <double>[for (final b in params.bands) b.gain];
    }
    final currentGains = _gains!;
    final freqs = <double>[for (final b in params.bands) b.centerFrequency];
    final enabled = c.eqSettings.enabled;
    final divisions = ((params.maxDecibels - params.minDecibels) * 2)
        .round()
        .clamp(1, 200);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            l.musicEqEnable,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          value: enabled,
          onChanged: (v) => unawaited(c.setEqEnabled(v)),
        ),
        if (!enabled)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l.musicEqOffHint,
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: 12,
              ),
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in EqPreset.values)
              ChoiceChip(
                label: Text(_presetLabel(l, preset)),
                selected:
                    enabled &&
                    eqMatchesPreset(
                      preset,
                      currentGains,
                      freqs,
                      minDb: params.minDecibels,
                      maxDb: params.maxDecibels,
                    ),
                onSelected: (_) async {
                  await c.applyEqPreset(params, preset);
                  if (!mounted) return;
                  setState(() {
                    _gains = <double>[for (final b in params.bands) b.gain];
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < params.bands.length; i++)
          Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  formatEqFrequency(freqs[i]),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Slider(
                    min: params.minDecibels,
                    max: params.maxDecibels,
                    divisions: divisions,
                    value: currentGains[i]
                        .clamp(params.minDecibels, params.maxDecibels)
                        .toDouble(),
                    label: formatEqGain(currentGains[i]),
                    semanticFormatterCallback: (v) => l.musicEqBandSemantics(
                      formatEqFrequency(freqs[i]),
                      formatEqGain(v),
                    ),
                    activeColor: ThalabPalette.accent(context),
                    onChanged: enabled
                        ? (v) {
                            setState(() => currentGains[i] = v);
                            unawaited(c.setEqBandGain(params, i, v));
                          }
                        : null,
                    onChangeEnd: enabled
                        ? (v) => unawaited(
                            c.setEqBandGain(params, i, v, persist: true),
                          )
                        : null,
                  ),
                ),
              ),
              SizedBox(
                width: 68,
                child: Text(
                  formatEqGain(currentGains[i]),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ThalabPalette.muted(context),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            await c.applyEqPreset(params, EqPreset.flat);
            if (!mounted) return;
            setState(() {
              _gains = <double>[for (final b in params.bands) b.gain];
            });
          },
          icon: const Icon(Icons.restart_alt_rounded),
          label: Text(l.musicEqReset),
        ),
      ],
    );
  }
}
