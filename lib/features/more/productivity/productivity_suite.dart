// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import '../../../core/app_routes.dart';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/design/thalab_design.dart';

// =========================================================================
// متتبع العادات والمهام المتكامل (مربوط بـ ThalabHubService)
// العادات تُصفَّر يوميًا مع حفظ السجل؛ عادات القرآن/الأذكار/التركيز
// تكتمل تلقائيًا عند فعلها فعلًا. لا تذكيرات مجدولة للعادات — النص
// في الشاشة يقول ذلك صراحة بدل وعد لا يُنفَّذ.
// =========================================================================
class IntegratedHabitScreen extends StatefulWidget {
  const IntegratedHabitScreen({super.key});

  @override
  State<IntegratedHabitScreen> createState() => _IntegratedHabitScreenState();
}

class _IntegratedHabitScreenState extends State<IntegratedHabitScreen> {
  final _hub = ThalabHubService.instance;
  final TextEditingController _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _hub.init();
  }

  void _openLinkedTask(String? route) {
    if (route == 'adhkar') {
      AppRoutes.push(context, AppRoute.adhkar);
    } else if (route == 'quran') {
      AppRoutes.push(context, AppRoute.quran);
    } else if (route == 'pomodoro') {
      AppRoutes.push(context, AppRoute.pomodoro);
    }
  }

  String? _routeLabel(AppLocalizations l10n, String? route) => switch (route) {
        'adhkar' => l10n.habitsGoAdhkar,
        'quran' => l10n.habitsGoQuran,
        'pomodoro' => l10n.habitsGoPomodoro,
        _ => null,
      };

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _addHabit() {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    _hub.addHabit(t);
    _ctrl.clear();
    Haptics.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final doneCount = _hub.completedHabitsCount;
        final total = _hub.habits.length;
        final pct = _hub.habitsProgress;
        final streak = _hub.habitStreak;
        final last7 = _hub.habitsLastDays(7);
        final maxDay = last7.fold<int>(
          total,
          (m, e) => e.value > m ? e.value : m,
        );

        return Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: Text(l10n.habitsTitle)),
          body: Column(
            children: [
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          l10n.habitsTodayProgress,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          l10n.habitsDoneOfTotal('$doneCount', '$total'),
                          style: TextStyle(
                            color: primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Semantics(
                      label:
                          '${l10n.habitsTodayProgress}: ${l10n.habitsDoneOfTotal('$doneCount', '$total')}',
                      child: ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: Theme.of(context).dividerColor,
                          color: primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          color: streak > 0 ? primary : thalabMuted(context),
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            streak > 0
                                ? l10n.habitsStreak('$streak')
                                : l10n.habitsStreakNone,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          l10n.habitsLast7,
                          style: TextStyle(
                            color: thalabMuted(context),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Semantics(
                      label:
                          '${l10n.habitsLast7}: ${last7.map((e) => e.value).join('، ')}',
                      child: ExcludeSemantics(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final day in last7) ...[
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '${day.value}',
                                      style: TextStyle(
                                        color: thalabMuted(context),
                                        fontSize: 10.5,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Container(
                                      height: maxDay == 0
                                          ? 4
                                          : 4 + 28 * (day.value / maxDay),
                                      decoration: BoxDecoration(
                                        color: day.value > 0
                                            ? primary
                                            : Theme.of(context).dividerColor,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      l10n.habitsAutoNote,
                      style: TextStyle(
                        color: thalabMuted(context),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addHabit(),
                        decoration: InputDecoration(
                          hintText: l10n.habitsAddHint,
                          filled: true,
                          fillColor: Theme.of(context).cardColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: Theme.of(context).dividerColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: l10n.habitsAdd,
                      style: IconButton.styleFrom(backgroundColor: primary),
                      onPressed: _addHabit,
                      icon: const Icon(Icons.add_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _hub.habits.isEmpty
                    ? Center(
                        child: FoxEmptyState(
                          mood: FoxMood.idle,
                          title: l10n.habitsEmptyTitle,
                          subtitle: l10n.habitsEmptySubtitle,
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: _hub.habits.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final item = _hub.habits[i];
                          final done = item['done'] == true;
                          final route = item['route'] as String?;
                          final routeLabel = _routeLabel(l10n, route);
                          return Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: done
                                    ? primary
                                    : Theme.of(context).dividerColor,
                              ),
                            ),
                            child: ListTile(
                              leading: Checkbox(
                                activeColor: primary,
                                value: done,
                                semanticLabel: '${item['title'] ?? ''}',
                                onChanged: (v) {
                                  Haptics.selectionClick();
                                  _hub.toggleHabit(i, v ?? false);
                                },
                              ),
                              title: Text(
                                '${item['title'] ?? ''}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  decoration:
                                      done ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (routeLabel != null)
                                    TextButton(
                                      onPressed: () => _openLinkedTask(route),
                                      child: Semantics(
                                        label: routeLabel,
                                        child: Text(
                                          l10n.habitsGo,
                                          style: TextStyle(
                                            color: primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  IconButton(
                                    tooltip: l10n.habitsDelete,
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: MoreSunny.ember,
                                      size: 20,
                                    ),
                                    onPressed: () => _hub.removeHabit(i),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
