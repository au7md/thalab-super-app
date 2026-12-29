// حارس GEN-16 (P3): أرضية 11 لحجم النص المعلوماتي.
//
// كل `fontSize` حرفي أقل من 11 في lib/ إما نص معلوماتي يقرؤه
// المستخدم ليفهم (عنوان/وصف/تلميح/تسمية/حالة) فيُرفع إلى 11،
// أو شارة/علامة مدمجة حجمها جزء من تصميمها المضغوط فيبقى كما
// هو بقائمة سماح صريحة أدناه. أي موضع جديد أقل من 11 خارج
// القائمة يفشل هنا حتى يُفرز عمدًا: معلومة تُرفع، أو شارة
// تُضاف للقائمة بتعليل.
//
// قائمة السماح (7 مواضع، فرز 2026-12-29):
// - gallery_grid: مدة فيديو فوق مصغّرة (تراكب على وسائط).
// «المفضلة» كانت 8.5 داخل مربع 47px؛ بقرار أحمد وُسّع
// الصندوق إلى 62 ورُفعت إلى 11 فخرجت من قائمة السماح.
// - adhkar_hub 10.5 ×3: نسبة % فوق مشهد، شارة «جديد»، عدّاد
//   أذكار — شارات/عدّادات لا نص يُقرأ.
// - notifications_hub_prayers 9.5: شارة «التالي».
// - qibla 10: علامة الكعبة على رسم البوصلة.
// - quran_screen 10.5: شارة «أنت هنا».

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/design/thalab_design.dart';

/// المواضع المسموحة أقل من 11: مسار -> الأحجام المتوقعة مرتبة.
const _allowedUnder11 = <String, List<double>>{
  'lib/features/media/gallery_grid.dart': [10],
  'lib/features/rafiq/adhkar_hub_screen.dart': [10.5, 10.5, 10.5],
  'lib/features/rafiq/notifications_hub_prayers.dart': [9.5],
  'lib/features/rafiq/qibla_screen.dart': [10],
  'lib/features/rafiq/quran_screen.dart': [10.5],
};

void main() {
  test('GEN-16: لا نص معلوماتي أقل من 11 خارج شارات معللة', () {
    final pattern = RegExp(r'fontSize:\s*([0-9]+(?:\.[0-9]+)?)(?![0-9])');
    final found = <String, List<double>>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll('\\', '/');
      for (final match in pattern.allMatches(entity.readAsStringSync())) {
        final size = double.parse(match.group(1)!);
        if (size < 11) (found[path] ??= []).add(size);
      }
    }
    for (final sizes in found.values) {
      sizes.sort();
    }
    expect(
      found,
      _allowedUnder11,
      reason:
          'موضع أقل من 11 خارج قائمة الشارات المعللة: ارفعه إلى 11 '
          'إن كان معلوماتيًا، أو أضفه للقائمة بتعليل إن كان شارة. '
          'وإن اختفى موضع مسموح احذفه من القائمة.',
    );
  });

  test('GEN-16: رمز التسمية نفسه عند الأرضية أو فوقها', () {
    expect(ThalabType.caption, greaterThanOrEqualTo(11));
    expect(ThalabType.captionLg, greaterThanOrEqualTo(ThalabType.caption));
  });
}
