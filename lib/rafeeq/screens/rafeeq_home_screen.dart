import 'package:flutter/material.dart';
import '../widgets/rafeeq_theme.dart';
import '../services/hijri_calculator.dart';
import 'notifications_center_screen.dart';
import 'qibla_compass_screen.dart';

class RafeeqHomeScreen extends StatefulWidget {
  const RafeeqHomeScreen({super.key});

  @override
  State<RafeeqHomeScreen> createState() => _RafeeqHomeScreenState();
}

class _RafeeqHomeScreenState extends State<RafeeqHomeScreen> {
  // تتبع الصلوات التفاعلي مباشرة من الرئيسية
  final Map<String, bool> _prayersLogged = {
    'الفجر': true,
    'الظهر': true,
    'العصر': false,
    'المغرب': false,
    'العشاء': false,
  };

  final Map<String, String> _prayerTimes = {
    'الفجر': '05:02 ص',
    'الظهر': '11:45 ص',
    'العصر': '02:35 م',
    'المغرب': '04:55 م',
    'العشاء': '06:17 م',
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final ramadanEvent = HijriEventsService.getUpcomingEvents(now).firstWhere(
      (e) => e.hijriMonth == 9 && e.hijriDay == 1,
      orElse: () => IslamicEvent(
        title: 'شهر رمضان المبارك',
        subtitle: '',
        hijriMonth: 9,
        hijriDay: 1,
        gregorianDate: DateTime(2027, 2, 8),
      ),
    );

    final completedCount = _prayersLogged.values.where((v) => v).length;

    return Scaffold(
      backgroundColor: RafeeqTheme.softCream,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // 1. رأس الصفحة النظيف (بدون تكرار التاريخ أو بتر النصوص)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'السلام عليكم، ليلتك سكينة',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: RafeeqTheme.textDark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.location_on, size: 14, color: RafeeqTheme.primaryAmber),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'القاهرة، مصر • 21 جمادى الآخرة 1448 هـ',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: RafeeqTheme.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // زر الوصول المباشر لمركز الإشعارات بنقرة واحدة
                    IconButton.filledTonal(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const NotificationsCenterScreen()),
                        );
                      },
                      icon: const Icon(Icons.notifications_active_outlined, color: RafeeqTheme.primaryAmber),
                      tooltip: 'مركز الإشعارات والأذان',
                    ),
                  ],
                ),
              ),
            ),

            // 2. بطاقة الصلاة القادمة + شريط التتبع التفاعلي المدمج
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'الصلاة القادمة: الفجر',
                              style: TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '05:02 ص',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: RafeeqTheme.primaryAmber.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: RafeeqTheme.primaryAmber.withOpacity(0.5)),
                          ),
                          child: Column(
                            children: const [
                              Text('متبقي على الأذان', style: TextStyle(color: Colors.white70, fontSize: 11)),
                              Text(
                                '05:20:33',
                                style: TextStyle(
                                  color: RafeeqTheme.ramadanGold,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(color: Colors.white12, height: 1),
                    ),
                    // شريط المواقيت التفاعلي: اضغط لتسجيل صلاتك فوراً
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: _prayerTimes.keys.map((prayer) {
                        final isDone = _prayersLogged[prayer] ?? false;
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _prayersLogged[prayer] = !isDone;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDone
                                  ? RafeeqTheme.emeraldAccent.withOpacity(0.25)
                                  : Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isDone ? RafeeqTheme.emeraldAccent : Colors.transparent,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  isDone ? Icons.check_circle : Icons.radio_button_unchecked,
                                  size: 16,
                                  color: isDone ? RafeeqTheme.emeraldAccent : Colors.white54,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  prayer,
                                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  _prayerTimes[prayer]!.split(' ')[0],
                                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'إنجاز صلوات اليوم: $completedCount من 5 (اضغط على الصلاة للتسجيل)',
                          style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 3. بطاقة رفيق اللحظة الذكية (تتغير حسب الوقت: أذكار النوم / الصباح / الكهف)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7).withOpacity(0.6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: RafeeqTheme.primaryAmber.withOpacity(0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.auto_awesome, size: 18, color: RafeeqTheme.primaryAmber),
                        SizedBox(width: 6),
                        Text(
                          'رفيق اللحظة • أذكار قبل المنام',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: RafeeqTheme.textDark,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '«بِاسْمِكَ رَبِّي وَضَعْتُ جَنْبِي، وَبِكَ أَرْفَعُهُ، فَإِنْ أَمْسَكْتَ نَفْسِي فَارْحَمْهَا...»',
                      style: TextStyle(fontSize: 15, height: 1.6, color: RafeeqTheme.textDark),
                    ),
                  ],
                ),
              ),
            ),

            // 4. شبكة الأدوات السريعة المنظمة (بدون تكرار أو تشتيت)
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid.count(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.45,
                children: [
                  _QuickActionCard(
                    title: 'اتجاه القبلة',
                    subtitle: 'بوصلة دقيقة • 136°',
                    icon: Icons.explore,
                    color: Colors.teal,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const QiblaCompassScreen()),
                    ),
                  ),
                  _QuickActionCard(
                    title: 'العد التنازلي لرمضان',
                    subtitle: ramadanEvent.formattedCountdown(now),
                    icon: Icons.nights_stay,
                    color: RafeeqTheme.primaryAmber,
                    onTap: () {},
                  ),
                  _QuickActionCard(
                    title: 'آية اليوم',
                    subtitle: 'سورة الزخرف • آية 40',
                    icon: Icons.format_quote,
                    color: Colors.indigo,
                    onTap: () {},
                  ),
                  _QuickActionCard(
                    title: 'محراب الخشوع',
                    subtitle: 'وضع التركيز وعدم الإزعاج',
                    icon: Icons.do_not_disturb_on_total_silence,
                    color: Colors.deepPurple,
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم تفعيل وضع محراب الخشوع الهادئ')),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withOpacity(0.12),
              child: Icon(icon, color: color, size: 20),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: RafeeqTheme.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
