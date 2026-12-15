part of 'music_studio_screen.dart';

/// بطاقات الأقسام — اتقصّت من music_studio_screen.dart زي ما هي.
extension _MusicStudioEntries on _MusicStudioScreenState {
  Widget _buildStatsEntry() {
    final l10n = AppLocalizations.of(context);
    final summary = c.listeningSummary;
    return Semantics(
      button: true,
      label: l10n.musicStatsEntrySemantics(
          l10n.musicStatsTitle, l10n.musicStatsEntrySub),
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => _refresh(() => _smart = 'stats'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  MusicSunny.orange.withValues(alpha: _isDark ? 0.20 : 0.10),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border:
                  Border.all(color: MusicSunny.orange.withValues(alpha: 0.30)),
            ),
            child: Row(
              children: [
                Icon(Icons.bar_chart_rounded,
                    color: MusicSunny.orange, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.musicStatsTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(
                        summary.totalPlays > 0
                            ? '${l10n.musicStatsPlayCount(summary.totalPlays)} • ${formatListenedDuration(l10n, summary.totalListenedSeconds)}'
                            : l10n.musicStatsEntrySub,
                        style: TextStyle(
                            fontSize: 12, color: MusicSunny.muted(context)),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded,
                    color: MusicSunny.muted(context)),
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
                  MusicSunny.sageDeep.withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: MusicSunny.sageDeep.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.radio_rounded,
                    color: MusicSunny.readable(context, MusicSunny.sageDeep),
                    size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.musicRadioTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(l10n.musicRadioEntrySub,
                          style: TextStyle(
                              fontSize: 12, color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded,
                    color: MusicSunny.muted(context)),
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
                  MusicSunny.ember.withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border:
                  Border.all(color: MusicSunny.ember.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.headphones_rounded,
                    color: MusicSunny.readable(context, MusicSunny.ember),
                    size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.musicShelfTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(l10n.musicShelfEntrySub,
                          style: TextStyle(
                              fontSize: 12, color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded,
                    color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRingtoneEntry() {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.ringtoneTitle} — ${l10n.ringtoneEntrySub}',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
                builder: (_) => const RingtoneMakerScreen()),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  MusicSunny.goldDeep.withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: MusicSunny.goldDeep.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.ring_volume_rounded,
                    color: MusicSunny.readable(context, MusicSunny.goldDeep),
                    size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.ringtoneTitle,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(l10n.ringtoneEntrySub,
                          style: TextStyle(
                              fontSize: 12, color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded,
                    color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCornerEntry({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: '$title — $subtitle',
      child: ExcludeSemantics(
        child: PressableScale(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: ThalabTouch.min),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: _isDark ? 0.24 : 0.12),
                  _cardBg,
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(icon,
                    color: MusicSunny.readable(context, color), size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w900, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(subtitle,
                          style: TextStyle(
                              fontSize: ThalabType.captionLg,
                              color: MusicSunny.muted(context))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_left_rounded,
                    color: MusicSunny.muted(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPracticeEntry() {
    final l10n = AppLocalizations.of(context);
    return _buildCornerEntry(
      icon: Icons.repeat_rounded,
      title: l10n.practiceTitle,
      subtitle: l10n.practiceEntrySub,
      color: MusicSunny.sageDeep,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PracticeStudioScreen()),
      ),
    );
  }

  /// عنوان مجموعة أركان داخل تبويب القوائم (دمج تنقّل Task C):
  /// «مكتبة الموسيقى» (إحصاء/محطة/رف) و«استوديو الصوت»
  /// (تدريب/تفريغ/قص/نغمات) — تجميع عرض فقط، الشاشات كما هي.
  Widget _buildCornerSectionHeader(IconData icon, String title) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 10),
        child: Row(
          children: [
            Icon(icon,
                size: 18,
                color: MusicSunny.readable(context, MusicSunny.orange)),
            const SizedBox(width: 8),
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          ],
        ),
      ),
    );
  }

  /// مدخل «قص وتحرير» داخل استوديو الصوت: القص نفسه يعمل على مقطع
  /// بعينه (من قائمة المقطع أو تسجيلاته)، فالمدخل يفتح تبويب
  /// التسجيلات حيث يعيش إجراء القص لكل تسجيل — بلا شاشة قص بلا مقطع.
  Widget _buildTrimmerEntry() {
    final l10n = AppLocalizations.of(context);
    return _buildCornerEntry(
      icon: Icons.content_cut_rounded,
      title: l10n.trimmerTitle,
      subtitle: l10n.musicRecorderSub,
      color: MusicSunny.ember,
      onTap: () => _refresh(() {
        _tab = 4;
        _smart = null;
        _playlist = null;
      }),
    );
  }

  Widget _buildTranscriptEntry() {
    final l10n = AppLocalizations.of(context);
    return _buildCornerEntry(
      icon: Icons.subtitles_rounded,
      title: l10n.transcriptTitle,
      subtitle: l10n.transcriptEntrySub,
      color: MusicSunny.goldDeep,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const TranscriptDeskScreen()),
      ),
    );
  }
}
