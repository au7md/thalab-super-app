// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/motion.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'listening_stats.dart';
import 'music_models.dart';

/// صف مقطع واحد في الإحصاءات: المقطع وعدّه ووقته وآخر استماعة له.
class ListeningStatRow {
  final ThalabAudioTrack track;
  final String title;
  final int plays;
  final double listenedSeconds;
  final int? lastPlayedMs;

  const ListeningStatRow({
    required this.track,
    required this.title,
    required this.plays,
    required this.listenedSeconds,
    required this.lastPlayedMs,
  });
}

/// مدة استماع بصيغة موطّنة مختصرة: «٢ س ٥ د» / «٤٥ د» / «٣٠ ث».
String formatListenedDuration(AppLocalizations l10n, double seconds) {
  final total = seconds.round();
  if (total < 60) return l10n.musicStatsDurationS(total);
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  if (h > 0) return l10n.musicStatsDurationHM(h, m);
  return l10n.musicStatsDurationM(m);
}

/// آخر استماعة: اليوم/أمس أو تاريخ، بلا ادّعاء دقة لا نملكها
/// (المقاطع القديمة قبل هذه الوحدة لا وقت آخر استماعة لها).
String formatLastPlayed(AppLocalizations l10n, int? ms, {DateTime? now}) {
  if (ms == null || ms <= 0) return l10n.musicStatsNever;
  final at = DateTime.fromMillisecondsSinceEpoch(ms);
  final today = now ?? DateTime.now();
  final day = DateTime(at.year, at.month, at.day);
  final todayDay = DateTime(today.year, today.month, today.day);
  final diff = todayDay.difference(day).inDays;
  if (diff == 0) return l10n.musicStatsToday;
  if (diff == 1) return l10n.musicStatsYesterday;
  String two(int v) => v.toString().padLeft(2, '0');
  return '${at.year}/${two(at.month)}/${two(at.day)}';
}

/// عرض إحصاء الاستماع: ملخّص، الأكثر استماعًا بشريط نسبي، آخر ما
/// استُمع إليه، شرح كيف يُحسب، ومسح صريح. البيانات تأتي جاهزة من
/// المتحكم حتى يُختبر العرض وحده بلغتين وبتقليل الحركة.
class ListeningStatsView extends StatelessWidget {
  final ListeningSummary summary;
  final int libraryCount;
  final List<ListeningStatRow> mostPlayed;
  final List<ListeningStatRow> recent;
  final double bottomPadding;

  /// تشغيل قائمة الصفوف من صف بعينه (الأكثر/الأحدث كلٌّ بطابوره).
  final void Function(List<ListeningStatRow> rows, int index) onPlayRow;
  final Future<void> Function() onClear;

  const ListeningStatsView({
    super.key,
    required this.summary,
    required this.libraryCount,
    required this.mostPlayed,
    required this.recent,
    required this.onPlayRow,
    required this.onClear,
    this.bottomPadding = 24,
  });

  bool get _empty =>
      summary.totalPlays == 0 && summary.totalListenedSeconds < 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_empty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          ThalabSpacing.xxxl,
          ThalabSpacing.xxxl,
          ThalabSpacing.xxxl,
          bottomPadding,
        ),
        children: [
          FoxEmptyState(
            mood: FoxMood.listening,
            title: l10n.musicStatsEmptyTitle,
            subtitle: l10n.musicStatsEmptySub,
          ),
          const SizedBox(height: ThalabSpacing.xxxl),
          _HowCounted(text: l10n.musicStatsHowCounted),
        ],
      );
    }
    final maxPlays = mostPlayed.isEmpty ? 1 : mostPlayed.first.plays;
    // العناصر كدوال بناء: القائمة بقت builder فالصفوف خارج الشاشة
    // ما تتكوّنش أصلًا، وتأخير الظهور بقى من الترتيب (index) لا من
    // عدّاد بيتقدّم مع البناء — عشان الصفوف اللي تتبني بعد التمرير
    // تاخد نفس الإيقاع.
    Duration delayAt(int i) => Duration(milliseconds: 30 + i.clamp(0, 8) * 40);
    final items = <Widget Function(int)>[
      (i) =>
          FadeSlideIn(delay: delayAt(i), child: _summaryCards(context, l10n)),
      if (mostPlayed.isNotEmpty) ...[
        (i) => const SizedBox(height: ThalabSpacing.huge),
        (i) => _SectionTitle(
          icon: Icons.trending_up_rounded,
          text: l10n.musicStatsMostPlayed,
        ),
        (i) => const SizedBox(height: ThalabSpacing.md),
        for (var r = 0; r < mostPlayed.length; r++)
          (i) => FadeSlideIn(
            delay: delayAt(i),
            child: _StatRowTile(
              row: mostPlayed[r],
              rank: r + 1,
              fraction: maxPlays == 0 ? 0 : mostPlayed[r].plays / maxPlays,
              onTap: () => onPlayRow(mostPlayed, r),
            ),
          ),
      ],
      if (recent.isNotEmpty) ...[
        (i) => const SizedBox(height: ThalabSpacing.huge),
        (i) => _SectionTitle(
          icon: Icons.history_rounded,
          text: l10n.musicStatsRecent,
        ),
        (i) => const SizedBox(height: ThalabSpacing.md),
        for (var r = 0; r < recent.length; r++)
          (i) => FadeSlideIn(
            delay: delayAt(i),
            child: _StatRowTile(
              row: recent[r],
              onTap: () => onPlayRow(recent, r),
            ),
          ),
      ],
      (i) => const SizedBox(height: ThalabSpacing.huge),
      (i) => _HowCounted(text: l10n.musicStatsHowCounted),
      (i) => const SizedBox(height: ThalabSpacing.xl),
      (i) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: ThalabPalette.readable(
            context,
            ThalabPalette.accentReadable(context),
          ),
          side: BorderSide(
            color: ThalabPalette.readable(
              context,
              ThalabPalette.accentReadable(context),
            ),
          ),
          shape: RoundedRectangleBorder(borderRadius: ThalabRadius.mdAll),
        ),
        onPressed: () => _confirmClear(context, l10n),
        icon: const Icon(Icons.delete_outline_rounded),
        label: Text(
          l10n.musicStatsClear,
          style: const TextStyle(fontWeight: ThalabType.bold),
        ),
      ),
    ];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        ThalabSpacing.xxxl,
        ThalabSpacing.sm,
        ThalabSpacing.xxxl,
        bottomPadding,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) => items[index](index),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.musicStatsClearConfirmTitle),
        content: Text(l10n.musicStatsClearConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.musicStatsCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ThalabPalette.accent(context),
              foregroundColor: ThalabPalette.onAccent(context),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.musicStatsClear),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await onClear();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.musicStatsCleared)));
  }

  Widget _summaryCards(BuildContext context, AppLocalizations l10n) {
    final cards = <Widget>[
      _SummaryCard(
        icon: Icons.play_circle_rounded,
        label: l10n.musicStatsTotalPlays,
        value: '${summary.totalPlays}',
      ),
      _SummaryCard(
        icon: Icons.schedule_rounded,
        label: l10n.musicStatsTotalTime,
        value: formatListenedDuration(l10n, summary.totalListenedSeconds),
      ),
      _SummaryCard(
        icon: Icons.library_music_rounded,
        label: l10n.musicStatsTracksListened,
        value: '${summary.listenedTrackCount}',
        sub: l10n.musicStatsOfLibrary(libraryCount),
      ),
      _SummaryCard(
        icon: Icons.history_rounded,
        label: l10n.musicStatsLastPlayed,
        value: formatLastPlayed(l10n, summary.lastPlayedMs),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // بطاقتان في الصف على الهاتف، والأربعة صفًا واحدًا على العريض،
        // بلا ارتفاع ثابت ينكسر مع تكبير خط النظام.
        final perRow = constraints.maxWidth >= 560 ? 4 : 2;
        final rows = <Widget>[];
        for (var i = 0; i < cards.length; i += perRow) {
          final slice = cards.sublist(i, (i + perRow).clamp(0, cards.length));
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = 0; j < slice.length; j++) ...[
                  if (j > 0) const SizedBox(width: ThalabSpacing.lg),
                  Expanded(child: slice[j]),
                ],
              ],
            ),
          );
          if (i + perRow < cards.length) {
            rows.add(const SizedBox(height: ThalabSpacing.lg));
          }
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? sub;

  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: '$label: $value${sub == null ? '' : '، $sub'}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(ThalabSpacing.xxl),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                ThalabPalette.accent(context)
                    .withValues(alpha: isDark ? 0.20 : 0.10),
                Theme.of(context).cardColor,
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: ThalabRadius.lgAll,
            border: Border.all(
              color: ThalabPalette.accent(context).withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: ThalabPalette.accent(context),
                size: ThalabIconSize.md,
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                value,
                style: const TextStyle(
                  fontSize: ThalabType.headline,
                  fontWeight: ThalabType.heavy,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: ThalabType.bodySm,
                  color: ThalabPalette.muted(context),
                ),
              ),
              if (sub != null)
                Text(
                  sub!,
                  style: TextStyle(
                    fontSize: ThalabType.caption,
                    color: ThalabPalette.muted(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String text;
  const _SectionTitle({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Row(
        children: [
          Icon(
            icon,
            color: ThalabPalette.accentIcon(context),
            size: ThalabIconSize.md,
          ),
          const SizedBox(width: ThalabSpacing.md),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: ThalabType.bodyLg,
                fontWeight: ThalabType.heavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRowTile extends StatelessWidget {
  final ListeningStatRow row;
  final int? rank;

  /// نسبة العدّ إلى الأعلى للشريط النسبي (قسم الأكثر فقط).
  final double? fraction;
  final VoidCallback onTap;

  const _StatRowTile({
    required this.row,
    required this.onTap,
    this.rank,
    this.fraction,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final plays = l10n.musicStatsPlayCount(row.plays);
    final time = formatListenedDuration(l10n, row.listenedSeconds);
    final last = formatLastPlayed(l10n, row.lastPlayedMs);
    final colors = audioCoverColors(row.title);
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpacing.md),
      child: Semantics(
        button: true,
        label: l10n.musicStatsTrackSemantics(row.title, plays, time, last),
        hint: l10n.musicStatsPlayTrack(row.title),
        child: ExcludeSemantics(
          child: PressableScale(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: ThalabSpacing.xl,
                vertical: ThalabSpacing.lg,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: ThalabRadius.lgAll,
                border: Border.all(
                  color: isDark
                      ? ThalabPalette.borderDark
                      : ThalabPalette.borderLight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (rank != null) ...[
                        Text(
                          '$rank',
                          style: TextStyle(
                            fontSize: ThalabType.bodyLg,
                            fontWeight: ThalabType.heavy,
                            color: ThalabPalette.accent(context),
                          ),
                        ),
                        const SizedBox(width: ThalabSpacing.lg),
                      ],
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: colors,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: ThalabRadius.smAll,
                        ),
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: ThalabPalette.ivory,
                          size: ThalabIconSize.md,
                        ),
                      ),
                      const SizedBox(width: ThalabSpacing.xl),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: ThalabType.body,
                                fontWeight: ThalabType.bold,
                              ),
                            ),
                            const SizedBox(height: ThalabSpacing.xxs),
                            Text(
                              '$plays • $time • ${l10n.musicStatsLastPlayed}: $last',
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: ThalabType.captionLg,
                                color: ThalabPalette.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.play_circle_fill_rounded,
                        color: ThalabPalette.accent(context),
                        size: ThalabIconSize.lg + 6,
                      ),
                    ],
                  ),
                  if (fraction != null) ...[
                    const SizedBox(height: ThalabSpacing.md),
                    ClipRRect(
                      borderRadius: ThalabRadius.pillAll,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: 0,
                          end: fraction!.clamp(0.0, 1.0),
                        ),
                        duration: ThalabMotion.effective(
                          context,
                          ThalabMotion.entrance,
                        ),
                        curve: ThalabMotion.enter,
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 5,
                          backgroundColor: ThalabPalette.accent(context)
                              .withValues(alpha: 0.15),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            ThalabPalette.accent(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HowCounted extends StatelessWidget {
  final String text;
  const _HowCounted({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ThalabSpacing.xxl),
      decoration: BoxDecoration(
        color: ThalabPalette.accent(context).withValues(alpha: 0.08),
        borderRadius: ThalabRadius.lgAll,
        border: Border.all(
          color: ThalabPalette.accent(context).withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: ThalabPalette.accentIcon(context),
            size: ThalabIconSize.sm,
          ),
          const SizedBox(width: ThalabSpacing.md),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: ThalabType.bodySm,
                height: 1.5,
                color: ThalabPalette.muted(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
