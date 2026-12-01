import 'package:flutter/material.dart';
import '../widgets/gallery_theme.dart';

class PrivateVaultScreen extends StatefulWidget {
  const PrivateVaultScreen({super.key});

  @override
  State<PrivateVaultScreen> createState() => _PrivateVaultScreenState();
}

class _PrivateVaultScreenState extends State<PrivateVaultScreen> {
  bool _unlocked = false;
  final TextEditingController _pinController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: GalleryTheme.studioDarkBg,
        appBar: AppBar(
          backgroundColor: GalleryTheme.studioDarkBg,
          foregroundColor: Colors.white,
          title: const Text('الخزنة الخاصة المحمية'),
        ),
        body: Center(
          child: _unlocked
              ? const Text(
                  'الخزنة مفتوحة • لا توجد ملفات مخفية حالياً',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                )
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_person, size: 64, color: GalleryTheme.brandOrange),
                      const SizedBox(height: 16),
                      const Text(
                        'أدخل رمز الحماية (PIN) لفتح الخزنة',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: 180,
                        child: TextField(
                          controller: _pinController,
                          keyboardType: TextInputType.number,
                          obscureText: true,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 22, letterSpacing: 8),
                          decoration: InputDecoration(
                            hintText: '••••',
                            hintStyle: const TextStyle(color: Colors.white24),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Colors.white24),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: GalleryTheme.brandOrange),
                        onPressed: () {
                          if (_pinController.text.length >= 4) {
                            setState(() => _unlocked = true);
                          }
                        },
                        child: const Text('فتح الخزنة'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
