// GEN-21 (P3): موحّدات الحالات قليلة الاستعمال وFoxErrorState صفر
// في lib — هجرة تدريجية آمنة: أول استعمال حقيقي لحالة الخطأ
// الموحّدة (فشل تحميل مقصّ الصوت) وثلاث حالات تحميل كاملة
// الشاشة عارية إلى ThalabLoading، بلا تغيير سلوك أو نصوص جديدة.
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/ui_kit.dart';

String _src(String path) => File(path).readAsStringSync();

void main() {
  group('GEN-21 عقد التوصيل', () {
    test('FoxErrorState لم تعد صفرًا: فشل تحميل المقصّ يستعملها', () {
      final trimmer = _src('lib/features/music/audio_trimmer_views_part.dart');
      expect(trimmer, contains('FoxErrorState('));
      expect(trimmer, contains('subtitle: l10n.trimmerLoadError'));
      // منطق إعادة المحاولة نفسه محفوظ حرفيًا.
      expect(trimmer, contains('setState(() => _loadError = null)'));
      expect(trimmer, contains('_loadWorking(_working, start: _start'));
      // البناء اليدوي القديم (أيقونة + نص + زر) زال.
      expect(trimmer, isNot(contains('Icons.audio_file_rounded')));
      expect(trimmer, isNot(contains('l10n.trimmerRetry')));
    });

    test('حالات تحميل كاملة الشاشة تستعمل ThalabLoading لا مؤشرًا عاريًا', () {
      for (final path in [
        'lib/features/media/gallery_trash_screen.dart',
        'lib/features/more/alarm/alarm_screen.dart',
        'lib/features/more/licenses_screen.dart',
      ]) {
        final src = _src(path);
        expect(src, contains('ThalabLoading('), reason: path);
        expect(
          src,
          isNot(contains('Center(child: CircularProgressIndicator())')),
          reason: path,
        );
      }
    });
  });

  testWidgets('FoxErrorState: العنوان العام وزر إعادة المحاولة يعملان', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FoxErrorState(
            subtitle: 'تعذر فتح هذا الملف الصوتي أو معرفة مدته',
            onRetry: () => retries++,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('حدث خطأ'), findsOneWidget);
    expect(
      find.text('تعذر فتح هذا الملف الصوتي أو معرفة مدته'),
      findsOneWidget,
    );
    await tester.tap(find.text('إعادة المحاولة'));
    expect(retries, 1);
  });

  testWidgets('ThalabLoading بلا نص: مؤشر واحد معلن كمنطقة حية', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ThalabLoading())),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final semantics = tester.getSemantics(find.byType(ThalabLoading));
    expect(semantics.flagsCollection.isLiveRegion, isTrue);
  });
}
