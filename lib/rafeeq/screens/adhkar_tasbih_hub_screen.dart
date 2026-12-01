import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/rafeeq_theme.dart';

class AdhkarTasbihHubScreen extends StatefulWidget {
  const AdhkarTasbihHubScreen({super.key});

  @override
  State<AdhkarTasbihHubScreen> createState() => _AdhkarTasbihHubScreenState();
}

class _AdhkarTasbihHubScreenState extends State<AdhkarTasbihHubScreen> {
  int _tasbihCount = 0;
  int _target = 33;
  bool _isBeadMode = true; // الفصل النظيف بين السبحة التفاعلية والعداد الرقمي
  String _selectedDhikr = 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ';

  void _increment() {
    HapticFeedback.lightImpact();
    setState(() {
      _tasbihCount++;
      if (_tasbihCount % _target == 0) {
        HapticFeedback.heavyImpact();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_tasbihCount % _target) / _target;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الأذكار وحصن المسلم والسبحة'),
          bottom: const TabBar(
            indicatorColor: RafeeqTheme.primaryAmber,
            labelColor: RafeeqTheme.primaryAmber,
            tabs: [
              Tab(text: 'السبحة الذكية'),
              Tab(text: 'أذكاري وحصن المسلم'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // التبويب الأول: السبحة الذكية بتصميم نقي وغير مزدحم
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('سبحة الخرز'), icon: Icon(Icons.blur_circular)),
                      ButtonSegment(value: false, label: Text('العداد الرقمي'), icon: Icon(Icons.dialpad)),
                    ],
                    selected: {_isBeadMode},
                    onSelectionChanged: (set) => setState(() => _isBeadMode = set.first),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _selectedDhikr,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: RafeeqTheme.textDark),
                  ),
                  const SizedBox(height: 8),
                  Text('الدورة الحالية: ${_tasbihCount % _target} / $_target  •  الإجمالي: $_tasbihCount'),
                  const Spacer(),
                  GestureDetector(
                    onTap: _increment,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 230,
                      height: 230,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isBeadMode ? const Color(0xFF2D1E12) : RafeeqTheme.ramadanMidnight,
                        border: Border.all(
                          color: RafeeqTheme.primaryAmber,
                          width: _isBeadMode ? 8 : 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: RafeeqTheme.primaryAmber.withOpacity(0.25),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 200,
                            height: 200,
                            child: CircularProgressIndicator(
                              value: progress == 0 && _tasbihCount > 0 ? 1.0 : progress,
                              strokeWidth: 6,
                              color: RafeeqTheme.ramadanGold,
                              backgroundColor: Colors.white12,
                            ),
                          ),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$_tasbihCount',
                                style: const TextStyle(
                                  fontSize: 48,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const Text(
                                'المس للتسبيح',
                                style: TextStyle(color: Colors.white60, fontSize: 13),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _tasbihCount = 0),
                        icon: const Icon(Icons.refresh),
                        label: const Text('تصفير العداد'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.tonal(
                        onPressed: () => setState(() => _target = _target == 33 ? 100 : 33),
                        child: Text('الهدف: $_target'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // التبويب الثاني: الأذكار المدمجة مع حصن المسلم بدون تكرار الشاشات
            ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                _DhikrCategoryTile(title: 'أذكار الصباح', count: '24 ذكر', icon: Icons.wb_sunny_outlined),
                _DhikrCategoryTile(title: 'أذكار المساء', count: '24 ذكر', icon: Icons.nights_stay_outlined),
                _DhikrCategoryTile(title: 'أذكار بعد الصلاة', count: '12 ذكر', icon: Icons.mosque_outlined),
                _DhikrCategoryTile(title: 'أذكار النوم', count: '11 ذكر', icon: Icons.bedtime_outlined),
                _DhikrCategoryTile(title: 'الرقية الشرعية وحصن المسلم', count: '45 باب', icon: Icons.shield_outlined),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DhikrCategoryTile extends StatelessWidget {
  final String title;
  final String count;
  final IconData icon;

  const _DhikrCategoryTile({required this.title, required this.count, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: RafeeqTheme.primaryAmber.withOpacity(0.15),
          child: Icon(icon, color: RafeeqTheme.primaryAmber),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(count),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }
}
