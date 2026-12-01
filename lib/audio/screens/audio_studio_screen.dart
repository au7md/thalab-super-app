import 'package:flutter/material.dart';
import '../models/audio_track_model.dart';
import '../widgets/audio_theme.dart';

class AudioStudioScreen extends StatefulWidget {
  const AudioStudioScreen({super.key});

  @override
  State<AudioStudioScreen> createState() => _AudioStudioScreenState();
}

class _AudioStudioScreenState extends State<AudioStudioScreen> {
  bool _isRecording = false;
  int _recordedSeconds = 0;
  RangeValues _trimRange = const RangeValues(0.0, 1.0);
  final TextEditingController _nameController = TextEditingController(text: 'تسجيل_صوتي_جديد');

  void _finishAndNameRecording() {
    setState(() => _isRecording = false);
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('حفظ التسجيل الصوتي'),
          content: TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'اسم التسجيل (بدلاً من الترقيم العشوائي)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AudioTheme.brandOrange),
              onPressed: () {
                final track = AudioTrack(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  title: _nameController.text.trim().isEmpty ? 'تسجيل جديد' : _nameController.text.trim(),
                  folder: 'Thalab Recordings',
                  duration: Duration(seconds: _recordedSeconds == 0 ? 15 : _recordedSeconds),
                  addedAt: DateTime.now(),
                );
                Navigator.pop(ctx);
                Navigator.pop(context, track);
              },
              child: const Text('حفظ في المكتبة'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AudioTheme.warmCream,
        appBar: AppBar(
          backgroundColor: AudioTheme.warmCream,
          elevation: 0,
          title: const Text(
            'استوديو الصوت والتسجيل',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AudioTheme.textDark, fontWeight: FontWeight.bold),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // 1. قسم التسجيل عالي الجودة (AAC / M4A)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  children: [
                    Text(
                      _isRecording ? 'جاري التسجيل بجودة AAC...' : 'جاهز للتسجيل الصوتي النقي',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AudioTheme.textMuted),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '00:${_recordedSeconds.toString().padLeft(2, '0')}.0',
                      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _isRecording ? Colors.red : AudioTheme.brandOrange,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                          onPressed: () {
                            if (_isRecording) {
                              _finishAndNameRecording();
                            } else {
                              setState(() {
                                _isRecording = true;
                                _recordedSeconds = 12;
                              });
                            }
                          },
                          icon: Icon(_isRecording ? Icons.stop : Icons.mic),
                          label: Text(_isRecording ? 'إيقاف وحفظ' : 'ابدأ التسجيل'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 2. محرر الموجات الصوتية وصانع نغمات الرنين
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AudioTheme.darkPlayerBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'محرر الموجات الصوتية ونغمات الرنين',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 16),
                    RangeSlider(
                      values: _trimRange,
                      activeColor: AudioTheme.brandOrange,
                      inactiveColor: Colors.white24,
                      onChanged: (val) => setState(() => _trimRange = val),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم قص المقطع وحفظه بنجاح')),
                            );
                          },
                          icon: const Icon(Icons.content_cut, size: 18),
                          label: const Text('قص الجزء المحدد'),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AudioTheme.zenTeal),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم تعيين المقطع كنغمة رنين للهاتف')),
                            );
                          },
                          icon: const Icon(Icons.notifications_active, size: 18),
                          label: const Text('نغمة رنين'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
