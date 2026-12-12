// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';

/// مفاتيح خطة الورد اليومية. الأهداف دي هي اللي ورد اليوم بيقيس عليها.
const String kPlanPagesKey = 'wird_plan_pages';
const String kPlanTasbihKey = 'wird_plan_tasbih';
const String kPlanAdhkarKey = 'wird_plan_adhkar';

/// خطة الورد: المستخدم بيحدد هدفه اليومي لكل ركن، والهدف بيتحفظ ويظهر في ورد
/// اليوم على الرئيسية. مفيش أرقام وهمية: اللي بيتحفظ هو الهدف بس.
class WirdPlanScreen extends StatefulWidget {
  const WirdPlanScreen({super.key});

  @override
  State<WirdPlanScreen> createState() => _WirdPlanScreenState();
}

class _WirdPlanScreenState extends State<WirdPlanScreen> {
  int _pages = 4;
  int _tasbih = 1;
  int _adhkar = 1;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _pages = (p.getInt(kPlanPagesKey) ?? 4).clamp(1, 40);
      _tasbih = (p.getInt(kPlanTasbihKey) ?? 1).clamp(1, 20);
      _adhkar = (p.getInt(kPlanAdhkarKey) ?? 1).clamp(1, 5);
      _loading = false;
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(kPlanPagesKey, _pages);
    await p.setInt(kPlanTasbihKey, _tasbih);
    await p.setInt(kPlanAdhkarKey, _adhkar);
  }

  void _bump(String which, int delta) {
    setState(() {
      switch (which) {
        case 'pages':
          _pages = (_pages + delta).clamp(1, 40);
          break;
        case 'tasbih':
          _tasbih = (_tasbih + delta).clamp(1, 20);
          break;
        case 'adhkar':
          _adhkar = (_adhkar + delta).clamp(1, 5);
          break;
      }
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final ink = ThalabPalette.ink(context);
    final quranHue = DomainHue.quran.of(context);
    final adhkarHue = DomainHue.adhkar.of(context);
    final tasbihHue = DomainHue.tasbih.of(context);
    final calHue = DomainHue.calendar.of(context);

    return Scaffold(
      backgroundColor: ThalabPalette.bgBottom(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text('خطة الورد', style: ThalabType.h2.copyWith(color: ink)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                ThalabEntrance(
                  index: 0,
                  child: ThalabCard(
                    kind: CardKind.wird,
                    padding: const EdgeInsets.all(ThalabSpace.x4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('هدفك كل يوم',
                            style: ThalabType.h2.copyWith(color: ink)),
                        const SizedBox(height: 4),
                        Text(
                          'حدد اللي تقدر عليه فعلًا. الهدف الكبير اللي مش هتعمله '
                          'أوحش من هدف صغير بتكمله.',
                          style: ThalabType.caption.copyWith(
                              color: ThalabPalette.inkSecondary(context)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ThalabSpace.x4),
                _goalRow(
                  index: 1,
                  title: 'ورد القرآن',
                  unit: 'صفحة في اليوم',
                  value: _pages,
                  color: quranHue,
                  icon: Icons.menu_book_rounded,
                  onMinus: () => _bump('pages', -1),
                  onPlus: () => _bump('pages', 1),
                ),
                const SizedBox(height: ThalabSpace.x3),
                _goalRow(
                  index: 2,
                  title: 'الأذكار',
                  unit: 'مرة في اليوم',
                  value: _adhkar,
                  color: adhkarHue,
                  icon: Icons.wb_sunny_rounded,
                  onMinus: () => _bump('adhkar', -1),
                  onPlus: () => _bump('adhkar', 1),
                ),
                const SizedBox(height: ThalabSpace.x3),
                _goalRow(
                  index: 3,
                  title: 'السبحة',
                  unit: 'دورة في اليوم',
                  value: _tasbih,
                  color: tasbihHue,
                  icon: Icons.fingerprint_rounded,
                  onMinus: () => _bump('tasbih', -1),
                  onPlus: () => _bump('tasbih', 1),
                ),
                const SizedBox(height: ThalabSpace.x3),
                ThalabEntrance(
                  index: 4,
                  child: ThalabCard(
                    kind: CardKind.wird,
                    padding: const EdgeInsets.all(ThalabSpace.x4),
                    child: Row(
                      children: [
                        ThalabIconChip(
                            icon: Icons.event_available_rounded,
                            color: calHue,
                            size: 34),
                        const SizedBox(width: ThalabSpace.x3),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('الصلاة',
                                  style: ThalabType.bodySm.copyWith(
                                      fontWeight: FontWeight.w800, color: ink)),
                              Text('خمس صلوات، بتتسجل من سجل الصلاة',
                                  style: ThalabType.caption.copyWith(
                                      color:
                                          ThalabPalette.inkSecondary(context))),
                            ],
                          ),
                        ),
                        Text('5',
                            style: ThalabType.number.copyWith(color: calHue)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ThalabSpace.x5),
                ThalabEntrance(
                  index: 5,
                  child: ThalabCard(
                    kind: CardKind.wird,
                    padding: const EdgeInsets.all(ThalabSpace.x4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('خطتك في الأسبوع',
                            style: ThalabType.bodySm.copyWith(
                                fontWeight: FontWeight.w800, color: ink)),
                        const SizedBox(height: 6),
                        Text(
                          '${_pages * 7} صفحة قرآن • '
                          '${_adhkar * 7} مرة أذكار • '
                          '${_tasbih * 7} دورة سبحة • 35 صلاة',
                          style: ThalabType.caption.copyWith(
                              color: ThalabPalette.inkSecondary(context),
                              height: 1.8),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ThalabSpace.x3),
                Text(
                  'الأهداف بتظهر في ورد اليوم على الرئيسية، وبتفضل محفوظة لما تغيّرها.',
                  style: ThalabType.caption
                      .copyWith(color: ThalabPalette.inkTertiary(context)),
                ),
              ],
            ),
    );
  }

  Widget _goalRow({
    required int index,
    required String title,
    required String unit,
    required int value,
    required Color color,
    required IconData icon,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    final ink = ThalabPalette.ink(context);
    return ThalabEntrance(
      index: index,
      child: ThalabCard(
        kind: CardKind.wird,
        padding: const EdgeInsets.fromLTRB(
            ThalabSpace.x4, ThalabSpace.x3, ThalabSpace.x2, ThalabSpace.x3),
        child: Row(
          children: [
            ThalabIconChip(icon: icon, color: color, size: 34),
            const SizedBox(width: ThalabSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: ThalabType.bodySm
                          .copyWith(fontWeight: FontWeight.w800, color: ink)),
                  Text(unit,
                      style: ThalabType.caption.copyWith(
                          color: ThalabPalette.inkSecondary(context))),
                ],
              ),
            ),
            _step(Icons.remove_rounded, onMinus),
            SizedBox(
              width: 44,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: ThalabType.number.copyWith(color: color, fontSize: 18),
              ),
            ),
            _step(Icons.add_rounded, onPlus),
          ],
        ),
      ),
    );
  }

  Widget _step(IconData icon, VoidCallback onTap) {
    return ThalabPressable(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: ThalabPalette.surfaceSunken(context),
          borderRadius: BorderRadius.circular(ThalabRadius.inner),
          border: Border.all(color: ThalabPalette.line(context)),
        ),
        child: Icon(icon, size: 18, color: ThalabPalette.ink(context)),
      ),
    );
  }
}
