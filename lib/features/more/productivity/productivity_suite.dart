// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../../core/haptics.dart';
import '../../../core/thalab_hub_service.dart';
import '../../rafiq/adhkar_screen.dart';
import '../../rafiq/quran_screen.dart';
import '../focus/pomodoro_screen.dart';

// =========================================================================
// =========================================================================
// 3. متتبع العادات والمهام المتكامل (مربوط بـ ThalabHubService)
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
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const AdhkarScreen()));
    } else if (route == 'quran') {
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const QuranScreen()));
    } else if (route == 'pomodoro') {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => const PomodoroProScreen()));
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _hub,
      builder: (context, _) {
        final doneCount = _hub.completedHabitsCount;
        final total = _hub.habits.length;
        final pct = _hub.habitsProgress;

        return Scaffold(backgroundColor: Colors.transparent, 
          appBar: AppBar(title: const Text('متتبع العادات والمهام')),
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
                        const Text('إنجاز اليوم',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('$doneCount من $total',
                            style: TextStyle(
                                color: primary, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: pct,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: Theme.of(context).dividerColor,
                      color: primary,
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
                        decoration: InputDecoration(
                          hintText: 'أضف عادة جديدة...',
                          filled: true,
                          fillColor: Theme.of(context).cardColor,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                                color: Theme.of(context).dividerColor),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: primary),
                      onPressed: () {
                        final t = _ctrl.text.trim();
                        if (t.isNotEmpty) {
                          _hub.addHabit(t);
                          _ctrl.clear();
                        }
                      },
                      icon: const Icon(Icons.add_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: _hub.habits.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, i) {
                    final item = _hub.habits[i];
                    final done = item['done'] == true;
                    final route = item['route'] as String?;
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
                          onChanged: (v) {
                            Haptics.selectionClick();
                            _hub.toggleHabit(i, v ?? false);
                          },
                        ),
                        title: Text(
                          item['title'],
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            decoration:
                                done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (route != null)
                              TextButton(
                                onPressed: () => _openLinkedTask(route),
                                child: Text('انتقل',
                                    style: TextStyle(
                                        color: primary,
                                        fontWeight: FontWeight.bold)),
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.redAccent, size: 20),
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
