import 'package:flutter/material.dart';
import '../widgets/rafeeq_theme.dart';

class RamadanHubScreen extends StatefulWidget {
  const RamadanHubScreen({super.key});

  @override
  State<RamadanHubScreen> createState() => _RamadanHubScreenState();
}

class _RamadanHubScreenState extends State<RamadanHubScreen> {
  int _targetKhatmahCount = 1;
  int _completedPages = 0;
  int _familyMembersCount = 4;
  double _zakatPerPersonEgp = 35.0;

  final Map<String, bool> _dailyChecklist = {
    'صلاة التراويح': false,
    'ورد القرآن بعد كل صلاة': false,
    'دعاء قبل الإفطار': false,
    'صدقة اليوم': false,
    'سنة السحور': false,
  };

  @override
  Widget build(BuildContext context) {
    final totalPages = 604 * _targetKhatmahCount;
    final pagesPerPrayer = (totalPages / (30 * 5)).ceil();
    final progress = (_completedPages / totalPages).clamp(0.0, 1.0);
    final totalZakat = _familyMembersCount * _zakatPerPersonEgp;

    return Scaffold(
      backgroundColor: RafeeqTheme.ramadanMidnight,
      appBar: AppBar(
        title: const Text(
          'ركن شهر رمضان المبارك',
          style: TextStyle(color: RafeeqTheme.ramadanGoldLight),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. شريط الإمساكية الحي (Live Imsakiyah Bar)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF312E81), Color(0xFF1E1B4B)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: RafeeqTheme.ramadanGold.withOpacity(0.4)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text('إمساكية اليوم • 1 رمضان', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    Chip(
                      label: Text('متبقي 69 يوماً على الشهر', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      backgroundColor: RafeeqTheme.ramadanGoldLight,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _ImsakTimeColumn(label: 'الإمساك والفجر', time: '04:55 ص', icon: Icons.wb_twilight),
                    Container(width: 1, height: 40, color: Colors.white24),
                    _ImsakTimeColumn(label: 'الإفطار (المغرب)', time: '05:42 م', icon: Icons.nights_stay),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. مخطط الختمة التكيفي (موزع على الصلوات الخمس)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: RafeeqTheme.ramadanCard,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'مخطط الختمة الذكي',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    DropdownButton<int>(
                      value: _targetKhatmahCount,
                      dropdownColor: RafeeqTheme.ramadanCard,
                      style: const TextStyle(color: RafeeqTheme.ramadanGold, fontWeight: FontWeight.bold),
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('ختمة واحدة')),
                        DropdownMenuItem(value: 2, child: Text('ختمتان')),
                        DropdownMenuItem(value: 3, child: Text('3 ختمات')),
                      ],
                      onChanged: (val) => setState(() => _targetKhatmahCount = val ?? 1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'وردك المقترح: $pagesPerPrayer صفحات بعد كل صلاة مفروضة',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  color: RafeeqTheme.ramadanGold,
                  backgroundColor: Colors.white12,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('المنجز: $_completedPages / $totalPages صفحة', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: RafeeqTheme.ramadanGold, foregroundColor: Colors.black),
                      onPressed: () {
                        setState(() {
                          _completedPages = (_completedPages + pagesPerPrayer).clamp(0, totalPages);
                        });
                      },
                      child: Text('أتممت ورد الصلاة (+$pagesPerPrayer ص)'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3. حقيبة الصائم اليومية (Daily Ramadan Checklist)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: RafeeqTheme.ramadanCard,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'حقيبة الصائم اليومية',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ..._dailyChecklist.keys.map((task) {
                  return CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: RafeeqTheme.emeraldAccent,
                    title: Text(task, style: const TextStyle(color: Colors.white)),
                    value: _dailyChecklist[task],
                    onChanged: (val) => setState(() => _dailyChecklist[task] = val ?? false),
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. حاسبة زكاة الفطر والفدية
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: RafeeqTheme.ramadanCard,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'حاسبة زكاة الفطر السريعة',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('عدد أفراد الأسرة: $_familyMembersCount', style: const TextStyle(color: Colors.white70)),
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => setState(() {
                            if (_familyMembersCount > 1) _familyMembersCount--;
                          }),
                          icon: const Icon(Icons.remove_circle_outline, color: Colors.white70),
                        ),
                        IconButton(
                          onPressed: () => setState(() => _familyMembersCount++),
                          icon: const Icon(Icons.add_circle_outline, color: RafeeqTheme.ramadanGold),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(color: Colors.white12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('إجمالي زكاة الفطر المستحقة:', style: TextStyle(color: Colors.white)),
                    Text(
                      '${totalZakat.toStringAsFixed(0)} ج.م',
                      style: const TextStyle(color: RafeeqTheme.ramadanGold, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImsakTimeColumn extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;

  const _ImsakTimeColumn({required this.label, required this.time, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: RafeeqTheme.ramadanGold, size: 24),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 2),
        Text(time, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
