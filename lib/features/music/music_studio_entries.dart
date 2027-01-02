part of 'music_studio_screen.dart';

/// بطاقات الأقسام — اتقصّت من music_studio_screen.dart زي ما هي.
extension _MusicStudioEntries on _MusicStudioScreenState {
  Widget _buildStatsEntry() {
    final l10n = AppLocalizations.of(context);
    final summary = c.listeningSummary;
    return Semantics(
      button: true,
      label: l10n.musicStatsEntrySemantics(
        l10n.musicStatsTitle,
        l10n.musicStatsEntrySub,
      ),
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => _refresh(() => _smart = 'stats'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ThalabPalette.accent(context)
                      .withValues(alpha: _isDark ? 0.20 : 0.10),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: ThalabPalette.accent(context).withValues(alpha: 0.30),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.bar_chart_rounded,
                  color: ThalabPalette.accentIcon(context),
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.musicStatsTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.totalPlays > 0
                            ? '${l10n.musicStatsPlayCount(summary.totalPlays)} • ${formatListenedDuration(l10n, summary.totalListenedSeconds)}'
                            : l10n.musicStatsEntrySub,
                        style: TextStyle(
                          fontSize: 12,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: ThalabPalette.muted(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStats(double bottomPad) {
    ListeningStatRow rowOf(ThalabAudioTrack t) => ListeningStatRow(
      track: t,
      title: c.titleOf(t),
      plays: c.playCounts[t.id] ?? 0,
      listenedSeconds: c.listenedSecondsOf(t),
      lastPlayedMs: c.lastPlayedMsOf(t),
    );
    return ListeningStatsView(
      summary: c.listeningSummary,
      libraryCount: c.tracks.length,
      mostPlayed: c.topTracks.take(10).map(rowOf).toList(),
      recent: c.recentTracks.take(10).map(rowOf).toList(),
      bottomPadding: bottomPad,
      onPlayRow: (rows, index) =>
          c.playList(rows.map((r) => r.track).toList(), index),
      onClear: c.clearListeningStats,
    );
  }

  Widget _buildRadioEntry() {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.musicRadioTitle} — ${l10n.musicRadioEntrySub}',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => _refresh(() => _smart = 'radio'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ThalabPalette.sageDeep.withValues(
                    alpha: _isDark ? 0.24 : 0.12,
                  ),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: ThalabPalette.sageDeep.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.radio_rounded,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.sageDeep,
                  ),
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.musicRadioTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.musicRadioEntrySub,
                        style: TextStyle(
                          fontSize: 12,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: ThalabPalette.muted(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRadio(double bottomPad) {
    return LibraryRadioView(
      tracks: c.tracks,
      favorites: c.favorites,
      playCounts: c.playCounts,
      stats: c.listeningStats,
      recentIds: c.recentIds,
      stations: c.radioStations,
      titleOf: c.titleOf,
      query: _query,
      bottomPadding: bottomPad,
      // الترتيب المعروض هو ترتيب التشغيل نفسه (خلط المحطة حدث
      // عند التوليد)، فلا يعيد المشغّل خلطه من وراء المستخدم.
      onPlay: (queue, index) => c.playList(queue, index, exactOrder: true),
      onToggleFavorite: (id) => c.toggleFavorite(id),
      onSaveStation: c.saveRadioStation,
      onDeleteStation: c.deleteRadioStation,
    );
  }

  Widget _buildShelfEntry() {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.musicShelfTitle} — ${l10n.musicShelfEntrySub}',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => _refresh(() => _smart = 'shelf'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ThalabPalette.accentReadable(context)
                      .withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: ThalabPalette.accentReadable(context)
                    .withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.headphones_rounded,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accentReadable(context),
                  ),
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.musicShelfTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.musicShelfEntrySub,
                        style: TextStyle(
                          fontSize: 12,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: ThalabPalette.muted(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// عنوان مجموعة «مكتبة الموسيقى» داخل تبويب القوائم
  /// (إحصاء/محطة/رف) — تجميع عرض فقط، الشاشات كما هي.
  Widget _buildCornerSectionHeader(IconData icon, String title) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 10),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: ThalabPalette.readable(
                context,
                ThalabPalette.accent(context),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}
