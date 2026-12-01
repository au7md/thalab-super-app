import 'package:flutter/material.dart';
import '../widgets/rafeeq_theme.dart';

class QuranHubScreen extends StatefulWidget {
  const QuranHubScreen({super.key});

  @override
  State<QuranHubScreen> createState() => _QuranHubScreenState();
}

class _QuranHubScreenState extends State<QuranHubScreen> {
  double _fontSize = 23.0;
  bool _nightReadingMode = false;
  bool _immersiveMode = false;

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'إعدادات عرض المصحف',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('حجم الخط العثماني'),
                        Text('${_fontSize.toInt()}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Slider(
                      value: _fontSize,
                      min: 18,
                      max: 34,
                      divisions: 16,
                      activeColor: RafeeqTheme.primaryAmber,
                      onChanged: (val) {
                        setModalState(() => _fontSize = val);
                        setState(() => _fontSize = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('وضع القراءة الليلية الهادئة'),
                      value: _nightReadingMode,
                      activeColor: RafeeqTheme.primaryAmber,
                      onChanged: (val) {
                        setModalState(() => _nightReadingMode = val);
                        setState(() => _nightReadingMode = val);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _nightReadingMode ? const Color(0xFF121212) : const Color(0xFFFDF8EE);
    final textColor = _nightReadingMode ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: _immersiveMode
          ? null
          : AppBar(
              title: const Text(
                'المصحف الشريف • سورة الفاتحة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.tune),
                  tooltip: 'إعدادات القراءة',
                  onPressed: _openSettingsSheet,
                ),
              ],
            ),
      body: GestureDetector(
        onTap: () => setState(() => _immersiveMode = !_immersiveMode),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // بطاقة السورة النظيفة (بدون أي تكرار نصي)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: RafeeqTheme.primaryAmber.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: RafeeqTheme.primaryAmber.withOpacity(0.35)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('سورة الفاتحة', style: TextStyle(fontWeight: FontWeight.bold, color: textColor, fontSize: 16)),
                      Text('مكية • آياتها 7', style: TextStyle(color: textColor.withOpacity(0.75), fontSize: 13)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ ﴿١﴾ '
                      'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ ﴿٢﴾ '
                      'الرَّحْمَٰنِ الرَّحِيمِ ﴿٣﴾ '
                      'مَالِكِ يَوْمِ الدِّينِ ﴿٤﴾ '
                      'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ ﴿٥﴾ '
                      'اهْدِنَا الصِّرَاطَ الْمُسْتَقِيمَ ﴿٦﴾ '
                      'صِرَاطَ الَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ الْمَغْضُوبِ عَلَيْهِمْ وَلَا الضَّالِّينَ ﴿٧﴾',
                      textAlign: TextAlign.justify,
                      style: TextStyle(
                        fontSize: _fontSize,
                        height: 2.1,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'صفحة 1 من 604 • المس الشاشة لتفعيل القراءة الغامرة',
                  style: TextStyle(fontSize: 12, color: textColor.withOpacity(0.6)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
