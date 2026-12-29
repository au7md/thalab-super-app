import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-18 (P3): حراس مؤشرات jank مثبتة بالفحص، لا إعادة هيكلة.
///
/// 1. `FutureBuilder` بمستقبل يُنشأ بنداء داخل `build`: كل إعادة
///    بناء تعيد النداء (قناة نظام/قرص) من الصفر. كان في كولاج
///    المعرض (مصغّرة لكل خلية مع كل إطار سحب سلايدر) وورقة اختيار
///    القارئ (فحص تنزيل لكل قارئ، و`dir()` بلا كاش ينادي قناة
///    النظام كل مرة). المستقبل يُنشأ مرة ويُمرَّر كقيمة محفوظة.
/// 2. مستمع `VideoPlayerController` في استوديو الفيديو كان يعيد
///    بناء الشاشة كلها بـ`setState` مع كل نبضة موضع (المشغّل
///    ينبض كل 100ms أثناء التشغيل)، بينما المعروض من الموضع هو
///    ساعة بالثواني ورأس تشغيل وأيقونة ودوّارة تخزين مؤقت فقط —
///    تُعزل بـ`ValueListenableBuilder` على المتحكم نفسه.
void main() {
  Iterable<File> dartFiles() =>
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

  test('لا مستقبل FutureBuilder يُنشأ بنداء داخل build', () {
    final callFuture = RegExp(r'future:\s*[\w.\[\]]+\(');
    final offenders = <String>[];
    for (final file in dartFiles()) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (callFuture.hasMatch(lines[i])) {
          offenders.add('${file.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'أنشئ المستقبل مرة واحدة خارج build ومرّره محفوظًا:\n'
          '${offenders.join('\n')}',
    );
  });

  test('كولاج المعرض يحفظ مستقبلات المصغّرات في الحالة', () {
    final source = File('lib/features/media/gallery_collage_screen.dart')
        .readAsStringSync();
    expect(source, contains('_thumbFutures'));
    expect(source, contains('future: _thumbFutures[i]'));
  });

  test('مستمع متحكم فيديو الاستوديو لا يعيد بناء الشاشة', () {
    final studio = File('lib/features/media/pro_video_studio.dart')
        .readAsStringSync();
    final start = studio.indexOf('_controller.addListener');
    expect(start, isNonNegative);
    final end = studio.indexOf('});', start);
    final listener = studio.substring(start, end);
    expect(
      listener.contains('setState('),
      isFalse,
      reason: 'نبضة الموضع كل 100ms لا تبني الشاشة كلها',
    );
    final views = File('lib/features/media/pro_video_studio_views.dart')
        .readAsStringSync();
    final isolated =
        'ValueListenableBuilder<VideoPlayerValue>'.allMatches(studio).length +
        'ValueListenableBuilder<VideoPlayerValue>'.allMatches(views).length;
    expect(
      isolated,
      greaterThanOrEqualTo(3),
      reason: 'الساعة/الأيقونة ورأس التشغيل ودوّارة التخزين معزولة',
    );
  });
}
