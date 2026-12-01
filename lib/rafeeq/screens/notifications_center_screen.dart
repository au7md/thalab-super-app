import 'package:flutter/material.dart';
import '../widgets/rafeeq_theme.dart';

class NotificationsCenterScreen extends StatefulWidget {
  const NotificationsCenterScreen({super.key});

  @override
  State<NotificationsCenterScreen> createState() => _NotificationsCenterScreenState();
}

class _NotificationsCenterScreenState extends State<NotificationsCenterScreen> {
  double _adhanVolume = 1.0;
  bool _respectSilentMode = true;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('مركز الإشعارات والأذان')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('مستوى صوت المؤذن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text('${(_adhanVolume * 100).toInt()}%', style: const TextStyle(color: RafeeqTheme.primaryAmber, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    Slider(
                      value: _adhanVolume,
                      activeColor: RafeeqTheme.primaryAmber,
                      onChanged: (v) => setState(() => _adhanVolume = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('احترام وضع الصامت في الهاتف'),
                      subtitle: const Text('يكتم صوت الأذان تلقائياً عندما يكون الهاتف صامتاً'),
                      value: _respectSilentMode,
                      activeColor: RafeeqTheme.emeraldAccent,
                      onChanged: (v) => setState(() => _respectSilentMode = v),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
