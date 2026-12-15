// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design_tokens.dart';
import '../../core/motion.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'gallery_filter.dart';
import 'gallery_grouping.dart';
import 'gallery_organize.dart';
import 'gallery_smart_albums.dart';
import 'gallery_sunny.dart';

/// ملخص قواعد الألبوم بلغة الواجهة، ليعرف المستخدم دائمًا لماذا
/// ظهر عنصر هنا — القواعد صريحة لا صندوق أسود. يُستخدم على بطاقة
/// الألبوم ورأسه، ويفصل بين أجزائه «•».
String smartAlbumRuleSummary(
  AppLocalizations l10n,
  SmartAlbumRule rule, {
  DateTime? now,
}) {
  final parts = <String>[
    switch (rule.type) {
      SmartAlbumType.image => l10n.galleryFilterImages,
      SmartAlbumType.video => l10n.galleryFilterVideos,
      SmartAlbumType.all => '',
    },
    if (rule.favoritesOnly) l10n.galleryFilterFavorites,
    if (rule.tags.isNotEmpty)
      rule.tags.map((t) => '#$t').join(rule.matchAllTags ? ' + ' : ' / '),
    if (rule.folderContains.trim().isNotEmpty)
      '${l10n.gallerySmartFolderLabel}: ${rule.folderContains.trim()}',
    if (rule.nameContains.trim().isNotEmpty)
      '${l10n.gallerySmartNameContainsLabel}: ${rule.nameContains.trim()}',
    if (rule.dateFrom != null)
      l10n.gallerySmartDateFrom(galleryDayMonthLabel(l10n, rule.dateFrom!,
          now: now ?? DateTime.now())),
    if (rule.dateTo != null)
      l10n.gallerySmartDateTo(galleryDayMonthLabel(l10n, rule.dateTo!,
          now: now ?? DateTime.now())),
    switch (rule.orientation) {
      GalleryOrientationFilter.portrait => l10n.galleryFilterPortrait,
      GalleryOrientationFilter.landscape => l10n.galleryFilterLandscape,
      GalleryOrientationFilter.square => l10n.galleryFilterSquare,
      GalleryOrientationFilter.all => '',
    },
    if (rule.minDurationSeconds > 0)
      '${l10n.gallerySmartMinDurationLabel}: '
          '${_durationLabel(l10n, rule.minDurationSeconds)}',
    if (rule.minPixels > 0)
      '${l10n.gallerySmartMinSizeLabel}: '
          '${l10n.gallerySmartSizeMp(_mpLabel(rule.minPixels))}',
    switch (rule.location) {
      SmartAlbumLocation.withLocation => l10n.gallerySmartLocationWith,
      SmartAlbumLocation.withoutLocation => l10n.gallerySmartLocationWithout,
      SmartAlbumLocation.any => '',
    },
    switch (rule.source) {
      SmartAlbumSource.screenshot => l10n.gallerySmartSourceScreenshot,
      SmartAlbumSource.thalabEdit => l10n.gallerySmartSourceThalab,
      SmartAlbumSource.any => '',
    },
  ].where((p) => p.isNotEmpty).toList();
  return parts.join(' • ');
}

String _durationLabel(AppLocalizations l10n, int seconds) =>
    seconds >= 60 && seconds % 60 == 0
        ? l10n.gallerySmartDurationMinutes('${seconds ~/ 60}')
        : l10n.gallerySmartDurationSeconds('$seconds');

String _mpLabel(int pixels) {
  final mp = pixels / 1000000;
  return mp == mp.roundToDouble() ? '${mp.round()}' : mp.toStringAsFixed(1);
}

/// ورقة إنشاء/تحرير ألبوم ذكي. ترجع القاعدة المحفوظة أو null عند
/// الإلغاء؛ الحفظ الفعلي في التخزين مسؤولية الشاشة. [countMatches]
/// يعاين عدد المطابقات في المحمّل الحالي قبل الحفظ حتى لا يُنشأ
/// ألبوم فارغ أو شامل بالخطأ، و[loadedCount] يجعل المعاينة صادقة
/// عن حدودها (المحمّل لا المكتبة كلها إن لم تكتمل).
Future<SmartAlbumRule?> showSmartAlbumEditor(
  BuildContext context, {
  SmartAlbumRule? existing,
  required int Function(SmartAlbumRule draft) countMatches,
  required int loadedCount,
}) {
  return showModalBottomSheet<SmartAlbumRule>(
    context: context,
    isScrollControlled: true,
    backgroundColor: GallerySunny.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(ThalabRadius.sheet)),
    ),
    builder: (_) => _SmartAlbumEditor(
      existing: existing,
      countMatches: countMatches,
      loadedCount: loadedCount,
    ),
  );
}

class _SmartAlbumEditor extends StatefulWidget {
  final SmartAlbumRule? existing;
  final int Function(SmartAlbumRule draft) countMatches;
  final int loadedCount;

  const _SmartAlbumEditor({
    required this.existing,
    required this.countMatches,
    required this.loadedCount,
  });

  @override
  State<_SmartAlbumEditor> createState() => _SmartAlbumEditorState();
}

class _SmartAlbumEditorState extends State<_SmartAlbumEditor> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _tagsCtrl;
  late final TextEditingController _folderCtrl;
  late final TextEditingController _nameContainsCtrl;
  late SmartAlbumType _type;
  late bool _favoritesOnly;
  late bool _matchAllTags;
  late DateTime? _dateFrom;
  late DateTime? _dateTo;
  late GalleryOrientationFilter _orientation;
  late int _minDurationSeconds;
  late int _minPixels;
  late SmartAlbumLocation _location;
  late SmartAlbumSource _source;
  String? _error;

  static const List<int> _durationPresets = [0, 30, 60, 300, 900];
  static const List<int> _pixelPresets = [0, 2000000, 8000000, 20000000];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _tagsCtrl = TextEditingController(text: e?.tags.join(', ') ?? '');
    _folderCtrl = TextEditingController(text: e?.folderContains ?? '');
    _nameContainsCtrl = TextEditingController(text: e?.nameContains ?? '');
    _type = e?.type ?? SmartAlbumType.all;
    _favoritesOnly = e?.favoritesOnly ?? false;
    _matchAllTags = e?.matchAllTags ?? true;
    _dateFrom = e?.dateFrom;
    _dateTo = e?.dateTo;
    _orientation = e?.orientation ?? GalleryOrientationFilter.all;
    _minDurationSeconds = e?.minDurationSeconds ?? 0;
    _minPixels = e?.minPixels ?? 0;
    _location = e?.location ?? SmartAlbumLocation.any;
    _source = e?.source ?? SmartAlbumSource.any;
    for (final c in [_nameCtrl, _tagsCtrl, _folderCtrl, _nameContainsCtrl]) {
      c.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    for (final c in [_nameCtrl, _tagsCtrl, _folderCtrl, _nameContainsCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() => _error = null);
  }

  SmartAlbumRule get _draft => SmartAlbumRule(
        id: widget.existing?.id ?? 'draft',
        name: _nameCtrl.text.trim(),
        type: _type,
        favoritesOnly: _favoritesOnly,
        tags: parseGalleryTagsInput(_tagsCtrl.text)
            .take(smartAlbumTagsMax)
            .toList(),
        matchAllTags: _matchAllTags,
        folderContains: _folderCtrl.text.trim(),
        nameContains: _nameContainsCtrl.text.trim(),
        dateFrom: _dateFrom,
        dateTo: _dateTo,
        orientation: _orientation,
        minDurationSeconds: _minDurationSeconds,
        minPixels: _minPixels,
        location: _location,
        source: _source,
      );

  void _save() {
    final l10n = AppLocalizations.of(context);
    final draft = _draft;
    if (draft.name.isEmpty) {
      setState(() => _error = l10n.gallerySmartNameRequired);
      return;
    }
    if (!draft.hasRules) {
      setState(() => _error = l10n.gallerySmartRuleRequired);
      return;
    }
    Navigator.of(context).pop(
      widget.existing == null
          ? SmartAlbumRule(
              id: newSmartAlbumId(),
              name: draft.name,
              type: draft.type,
              favoritesOnly: draft.favoritesOnly,
              tags: draft.tags,
              matchAllTags: draft.matchAllTags,
              folderContains: draft.folderContains,
              nameContains: draft.nameContains,
              dateFrom: draft.dateFrom,
              dateTo: draft.dateTo,
              orientation: draft.orientation,
              minDurationSeconds: draft.minDurationSeconds,
              minPixels: draft.minPixels,
              location: draft.location,
              source: draft.source,
            )
          : draft,
    );
  }

  Future<void> _pickDate({required bool from}) async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      helpText:
          from ? l10n.gallerySmartDatePickFrom : l10n.gallerySmartDatePickTo,
      initialDate: (from ? _dateFrom : _dateTo) ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _error = null;
      if (from) {
        _dateFrom = picked;
        if (_dateTo != null && _dateTo!.isBefore(picked)) _dateTo = picked;
      } else {
        _dateTo = picked;
        if (_dateFrom != null && _dateFrom!.isAfter(picked)) {
          _dateFrom = picked;
        }
      }
    });
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(
            top: ThalabSpacing.huge, bottom: ThalabSpacing.md),
        child: Semantics(
          header: true,
          child: Text(
            text,
            style: const TextStyle(
                fontSize: ThalabType.bodyLg, fontWeight: ThalabType.heavy),
          ),
        ),
      );

  Widget _chips<T>(
    List<(T, String)> options,
    T selected,
    ValueChanged<T> onPick,
  ) {
    return Wrap(
      spacing: ThalabSpacing.md,
      runSpacing: ThalabSpacing.md,
      children: [
        for (final (value, label) in options)
          Semantics(
            button: true,
            selected: value == selected,
            label: label,
            child: AnimatedContainer(
              duration: ThalabMotion.effective(context, ThalabMotion.press),
              curve: ThalabMotion.enter,
              child: ChoiceChip(
                label: Text(label),
                selected: value == selected,
                showCheckmark: false,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                labelStyle: TextStyle(
                  fontSize: ThalabType.bodySm,
                  fontWeight: ThalabType.bold,
                  color: value == selected ? GallerySunny.ink : null,
                ),
                selectedColor: GallerySunny.orange,
                onSelected: (_) => setState(() {
                  _error = null;
                  onPick(value);
                }),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = _draft;
    final matches = widget.countMatches(draft);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            ThalabSpacing.xxxl,
            ThalabSpacing.xxl,
            ThalabSpacing.xxxl,
            bottom + ThalabSpacing.xxxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded,
                        color: GallerySunny.readable(context, GallerySunny.orange), size: ThalabIconSize.md),
                    const SizedBox(width: ThalabSpacing.md),
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? l10n.gallerySmartCreate
                            : l10n.gallerySmartEditTitle,
                        style: const TextStyle(
                            fontSize: ThalabType.title,
                            fontWeight: ThalabType.heavy),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                l10n.gallerySmartHeaderNote,
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5),
              ),
              _sectionLabel(l10n.gallerySmartNameLabel),
              TextField(
                controller: _nameCtrl,
                maxLength: smartAlbumNameMaxLength,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: l10n.gallerySmartNameHint,
                  counterText: '',
                  prefixIcon: const Icon(Icons.photo_album_rounded),
                ),
              ),
              _sectionLabel(l10n.gallerySmartRulesTitle),
              Text(l10n.gallerySmartTypeLabel,
                  style: const TextStyle(
                      fontSize: ThalabType.body,
                      fontWeight: ThalabType.semibold)),
              const SizedBox(height: ThalabSpacing.md),
              _chips<SmartAlbumType>(
                [
                  (SmartAlbumType.all, l10n.galleryFilterAll),
                  (SmartAlbumType.image, l10n.galleryFilterImages),
                  (SmartAlbumType.video, l10n.galleryFilterVideos),
                ],
                _type,
                (v) => _type = v,
              ),
              Semantics(
                label: l10n.galleryFilterFavorites,
                toggled: _favoritesOnly,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.galleryFilterFavorites),
                  secondary: Icon(Icons.favorite_rounded,
                      color: thalabDangerOnSurface(
                          isDark:
                              Theme.of(context).brightness == Brightness.dark)),
                  value: _favoritesOnly,
                  onChanged: (v) => setState(() {
                    _error = null;
                    _favoritesOnly = v;
                  }),
                ),
              ),
              _sectionLabel(l10n.gallerySmartTagsLabel),
              TextField(
                controller: _tagsCtrl,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: l10n.gallerySmartTagsHint,
                  prefixIcon: const Icon(Icons.sell_rounded),
                ),
              ),
              if (draft.tags.length > 1) ...[
                const SizedBox(height: ThalabSpacing.md),
                _chips<bool>(
                  [
                    (true, l10n.gallerySmartMatchAllTags),
                    (false, l10n.gallerySmartMatchAnyTag),
                  ],
                  _matchAllTags,
                  (v) => _matchAllTags = v,
                ),
              ],
              _sectionLabel(l10n.gallerySmartFolderLabel),
              TextField(
                controller: _folderCtrl,
                maxLength: smartAlbumTextRuleMaxLength,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: l10n.gallerySmartFolderHint,
                  counterText: '',
                  prefixIcon: const Icon(Icons.folder_rounded),
                ),
              ),
              _sectionLabel(l10n.gallerySmartNameContainsLabel),
              TextField(
                controller: _nameContainsCtrl,
                maxLength: smartAlbumTextRuleMaxLength,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  counterText: '',
                  prefixIcon: Icon(Icons.text_fields_rounded),
                ),
              ),
              _sectionLabel(l10n.gallerySmartDateLabel),
              Wrap(
                spacing: ThalabSpacing.md,
                runSpacing: ThalabSpacing.md,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickDate(from: true),
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text(_dateFrom == null
                        ? l10n.gallerySmartDatePickFrom
                        : l10n.gallerySmartDateFrom(galleryDayMonthLabel(
                            l10n, _dateFrom!,
                            now: DateTime.now()))),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickDate(from: false),
                    icon: const Icon(Icons.event_rounded),
                    label: Text(_dateTo == null
                        ? l10n.gallerySmartDatePickTo
                        : l10n.gallerySmartDateTo(galleryDayMonthLabel(
                            l10n, _dateTo!,
                            now: DateTime.now()))),
                  ),
                  if (_dateFrom != null || _dateTo != null)
                    TextButton.icon(
                      onPressed: () => setState(() {
                        _error = null;
                        _dateFrom = null;
                        _dateTo = null;
                      }),
                      icon: const Icon(Icons.clear_rounded),
                      label: Text(l10n.gallerySmartDateClear),
                    ),
                ],
              ),
              _sectionLabel(l10n.gallerySmartOrientationLabel),
              _chips<GalleryOrientationFilter>(
                [
                  (GalleryOrientationFilter.all, l10n.galleryFilterAll),
                  (
                    GalleryOrientationFilter.portrait,
                    l10n.galleryFilterPortrait
                  ),
                  (
                    GalleryOrientationFilter.landscape,
                    l10n.galleryFilterLandscape
                  ),
                  (GalleryOrientationFilter.square, l10n.galleryFilterSquare),
                ],
                _orientation,
                (v) => _orientation = v,
              ),
              _sectionLabel(l10n.gallerySmartMinDurationLabel),
              _chips<int>(
                [
                  for (final s in _durationPresets)
                    (
                      s,
                      s == 0
                          ? l10n.gallerySmartDurationAny
                          : _durationLabel(l10n, s)
                    ),
                ],
                _durationPresets.contains(_minDurationSeconds)
                    ? _minDurationSeconds
                    : -1,
                (v) => _minDurationSeconds = v,
              ),
              _sectionLabel(l10n.gallerySmartMinSizeLabel),
              _chips<int>(
                [
                  for (final p in _pixelPresets)
                    (
                      p,
                      p == 0
                          ? l10n.gallerySmartSizeAny
                          : l10n.gallerySmartSizeMp(_mpLabel(p))
                    ),
                ],
                _pixelPresets.contains(_minPixels) ? _minPixels : -1,
                (v) => _minPixels = v,
              ),
              _sectionLabel(l10n.gallerySmartLocationLabel),
              _chips<SmartAlbumLocation>(
                [
                  (SmartAlbumLocation.any, l10n.gallerySmartLocationAny),
                  (
                    SmartAlbumLocation.withLocation,
                    l10n.gallerySmartLocationWith
                  ),
                  (
                    SmartAlbumLocation.withoutLocation,
                    l10n.gallerySmartLocationWithout
                  ),
                ],
                _location,
                (v) => _location = v,
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                l10n.gallerySmartLocationNote,
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5),
              ),
              _sectionLabel(l10n.gallerySmartSourceLabel),
              _chips<SmartAlbumSource>(
                [
                  (SmartAlbumSource.any, l10n.gallerySmartSourceAny),
                  (
                    SmartAlbumSource.screenshot,
                    l10n.gallerySmartSourceScreenshot
                  ),
                  (SmartAlbumSource.thalabEdit, l10n.gallerySmartSourceThalab),
                ],
                _source,
                (v) => _source = v,
              ),
              const SizedBox(height: ThalabSpacing.huge),
              AnimatedSwitcher(
                duration: ThalabMotion.effective(context, ThalabMotion.navItem),
                switchInCurve: ThalabMotion.enter,
                switchOutCurve: ThalabMotion.exit,
                child: Semantics(
                  key: ValueKey(matches),
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded,
                          size: ThalabIconSize.sm,
                          color: GallerySunny.orange),
                      const SizedBox(width: ThalabSpacing.md),
                      Expanded(
                        child: Text(
                          l10n.gallerySmartPreview(
                              '$matches', '${widget.loadedCount}'),
                          style: const TextStyle(
                              fontSize: ThalabType.body,
                              fontWeight: ThalabType.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                l10n.gallerySmartBackupNote,
                style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.captionLg,
                    height: 1.5),
              ),
              if (_error != null) ...[
                const SizedBox(height: ThalabSpacing.md),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                        color: thalabDangerOnSurface(
                            isDark: Theme.of(context).brightness ==
                                Brightness.dark),
                        fontSize: ThalabType.body,
                        fontWeight: ThalabType.bold),
                  ),
                ),
              ],
              const SizedBox(height: ThalabSpacing.huge),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.commonCancel),
                    ),
                  ),
                  const SizedBox(width: ThalabSpacing.md),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(l10n.commonSave),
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
}
