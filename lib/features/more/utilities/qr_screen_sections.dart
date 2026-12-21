part of 'qr_screen.dart';

// جزء من مكتبة qr_screen.dart، فالدوال دي أعضاء في _QrCreateTabState
// وsetState داخلها نداء مشروع.
// ignore_for_file: invalid_use_of_protected_member

/// أقسام تبويب «إنشاء»: المعاينة والأفعال وشريط التخصيص والسجل —
/// نقل حرفي من qr_screen.dart بلا أي تغيير سلوك.
extension _QrCreateSections on _QrCreateTabState {
  Widget _preview(AppLocalizations l10n, QrImage? image, String? payload) {
    final duration = ThalabMotion.effective(context, ThalabMotion.entrance);
    return Center(
      child: Container(
        width: 264,
        height: 264,
        padding: const EdgeInsets.all(ThalabSpacing.xl),
        decoration: moreCornerCardDecoration(
          context,
          accent: MoreCornerColors.qr,
          emphasized: image != null,
        ),
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: ThalabMotion.enter,
          switchOutCurve: ThalabMotion.exit,
          child: image == null
              ? Column(
                  key: const ValueKey('qr-empty'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.qr_code_2_rounded,
                      size: 72,
                      color: ThalabPalette.muted(context),
                    ),
                    const SizedBox(height: ThalabSpacing.xl),
                    Text(
                      l10n.qrPreviewEmpty,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ThalabPalette.muted(context),
                        fontSize: ThalabType.body,
                        height: 1.6,
                      ),
                    ),
                  ],
                )
              : Semantics(
                  key: ValueKey(
                    'qr-${payload.hashCode}-$_colorIndex-$_rounded',
                  ),
                  label: l10n.qrPreviewSemantics(
                    qrDefaultTitle(_kind, payload!),
                  ),
                  image: true,
                  child: ClipRRect(
                    borderRadius: ThalabRadius.mdAll,
                    child: CustomPaint(
                      size: const Size.square(240),
                      painter: QrCodePainter(
                        image: image,
                        foreground: qrForegroundColors[_colorIndex],
                        rounded: _rounded,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _actions(AppLocalizations l10n, bool canAct) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: QrCornerActionCard(
                icon: Icons.share_rounded,
                label: l10n.qrShareImage,
                emphasized: true,
                onTap: canAct ? () => _shareImage(l10n) : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: QrCornerActionCard(
                icon: Icons.photo_library_rounded,
                label: l10n.qrSaveImage,
                onTap: canAct ? () => _saveImage(l10n) : null,
              ),
            ),
          ],
        ),
        moreCornerGap,
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.qr,
          ),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: l10n.qrCopyPayload,
                onPressed: canAct ? () => _copyPayload(l10n) : null,
                icon: const Icon(Icons.copy_rounded),
                color: moreCornerReadable(context, MoreCornerColors.qr),
              ),
              IconButton(
                tooltip: l10n.qrSaveToHistory,
                onPressed: canAct
                    ? () async {
                        Haptics.selectionClick();
                        await _record();
                        _snack(l10n.qrSavedToHistory);
                      }
                    : null,
                icon: const Icon(Icons.bookmark_add_rounded),
                color: moreCornerReadable(context, MoreCornerColors.qr),
              ),
              IconButton(
                tooltip: _currentIsFavorite
                    ? l10n.qrUnfavorite
                    : l10n.qrFavorite,
                onPressed: canAct ? _toggleFavorite : null,
                icon: Icon(
                  _currentIsFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                ),
                color: moreCornerReadable(context, MoreCornerColors.qr),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title, {Widget? trailing}) {
    return Row(
      children: [
        Expanded(child: MoreCornerSectionTitle(title: title)),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _styleSection(AppLocalizations l10n) {
    final colorNames = [
      l10n.qrColorBlack,
      l10n.qrColorNavy,
      l10n.qrColorGreen,
      l10n.qrColorBrown,
      l10n.qrColorPurple,
    ];
    final levelLabels = {
      QrErrorLevel.low: l10n.qrLevelLow,
      QrErrorLevel.medium: l10n.qrLevelMedium,
      QrErrorLevel.quartile: l10n.qrLevelQuartile,
      QrErrorLevel.high: l10n.qrLevelHigh,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.qrStyleTitle),
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.qr,
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.qrModuleSquare)),
                  ButtonSegment(value: true, label: Text(l10n.qrModuleRounded)),
                ],
                selected: {_rounded},
                onSelectionChanged: (s) => setState(() => _rounded = s.first),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              Text(
                l10n.qrColorLabel,
                style: const TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.semibold,
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.xl,
                children: [
                  for (var i = 0; i < qrForegroundColors.length; i++)
                    PressableScale(
                      semanticLabel: colorNames[i],
                      onTap: () {
                        Haptics.selectionClick();
                        setState(() => _colorIndex = i);
                      },
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: qrForegroundColors[i],
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _colorIndex == i
                                ? moreCornerReadable(
                                    context,
                                    MoreCornerColors.qr,
                                  )
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: _colorIndex == i
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: ThalabIconSize.sm,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                l10n.qrStyleHint,
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: ThalabType.captionLg,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              Text(
                l10n.qrErrorLevelLabel,
                style: const TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.semibold,
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.md,
                children: [
                  for (final level in QrErrorLevel.values)
                    ChoiceChip(
                      label: Text(levelLabels[level]!),
                      selected: _level == level,
                      onSelected: (_) => setState(() => _level = level),
                    ),
                ],
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                l10n.qrLevelHint,
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: ThalabType.captionLg,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              Text(
                l10n.qrExportSize,
                style: const TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.semibold,
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.md,
                children: [
                  for (final size in const [1024, 2048])
                    ChoiceChip(
                      label: Text('$size×$size'),
                      selected: _exportSize == size,
                      onSelected: (_) => setState(() => _exportSize = size),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _historySection(AppLocalizations l10n) {
    final favorites = _history.where((e) => e.favorite).toList();
    final rest = _history.where((e) => !e.favorite).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          l10n.qrHistoryTitle,
          trailing: _history.isEmpty
              ? null
              : TextButton.icon(
                  onPressed: () => _clearHistory(l10n),
                  icon: const Icon(Icons.delete_sweep_rounded),
                  label: Text(l10n.qrClearHistory),
                ),
        ),
        const SizedBox(height: ThalabSpacing.xl),
        if (_history.isEmpty)
          Text(
            l10n.qrHistoryEmpty,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.body,
              height: 1.6,
            ),
          ),
        if (favorites.isNotEmpty) ...[
          Text(
            l10n.qrFavoritesTitle,
            style: const TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.semibold,
            ),
          ),
          const SizedBox(height: ThalabSpacing.md),
          for (final entry in favorites) _historyTile(l10n, entry),
          const SizedBox(height: ThalabSpacing.xl),
        ],
        for (final entry in rest) _historyTile(l10n, entry),
      ],
    );
  }

  Widget _historyTile(AppLocalizations l10n, QrHistoryEntry entry) {
    final image = tryBuildQrImage(entry.payload, QrErrorLevel.medium);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        label: entry.title,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(ThalabRadius.card),
            onTap: () => _reuse(entry),
            child: Container(
              decoration: moreCornerCardDecoration(
                context,
                accent: MoreCornerColors.qr,
                emphasized: entry.favorite,
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ThalabPalette.border(context)),
                    ),
                    child: image == null
                        ? const Icon(
                            Icons.qr_code_2_rounded,
                            color: Colors.black54,
                          )
                        : CustomPaint(
                            painter: QrCodePainter(
                              image: image,
                              foreground: qrForegroundColors.first,
                              rounded: false,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: ThalabType.bodyLg,
                            fontWeight: ThalabType.heavy,
                            color: ThalabPalette.text(context),
                          ),
                        ),
                        Text(
                          _kindLabel(l10n, entry.kind),
                          style: TextStyle(
                            fontSize: ThalabType.bodySm,
                            color: ThalabPalette.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: entry.favorite
                        ? l10n.qrUnfavorite
                        : l10n.qrFavorite,
                    onPressed: () => _toggleEntryFavorite(entry),
                    icon: Icon(
                      entry.favorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                    ),
                    color: moreCornerReadable(context, MoreCornerColors.qr),
                  ),
                  IconButton(
                    tooltip: l10n.qrDeleteEntry,
                    onPressed: () => _deleteEntry(entry),
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: ThalabPalette.muted(context),
                  ),
                  const MoreCornerArrow(accent: MoreCornerColors.qr),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
