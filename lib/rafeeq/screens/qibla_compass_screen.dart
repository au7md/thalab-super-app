import 'package:flutter/material.dart';
import '../widgets/rafeeq_theme.dart';

class QiblaCompassScreen extends StatelessWidget {
  const QiblaCompassScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('اتجاه القبلة')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.explore, size: 120, color: RafeeqTheme.primaryAmber),
              SizedBox(height: 16),
              Text('زاوية القبلة: 136.1° • المسافة للكعبة: 1287 كم', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }
}
