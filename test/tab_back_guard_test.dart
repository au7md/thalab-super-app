import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/tab_back_guard.dart';

/// حارس زر الرجوع: الغلاف الرئيسي لا ينقل المستخدم إلى تبويب «رفيق»
/// وهو منشغل بشيء يملك زر الرجوع بنفسه (تحديد في المعرض، بحث، ألبوم).
///
/// المنطق كله حالة ثابتة على مستوى التطبيق، فالاختبار يبدأ من حالة
/// نظيفة وينتهي بها حتى لا يتسرّب تبويب «مشغول» إلى اختبار آخر.
void main() {
  setUp(() {
    for (var tab = 0; tab < 5; tab++) {
      TabBackGuard.mark(tab, false);
    }
  });

  tearDown(() {
    for (var tab = 0; tab < 5; tab++) {
      TabBackGuard.mark(tab, false);
    }
  });

  test('التبويب ليس مشغولًا قبل أي تعليم', () {
    expect(TabBackGuard.isBusy(1), isFalse);
    expect(TabBackGuard.isBusy(2), isFalse);
  });

  test('التعليم ثم الإلغاء يرجّع الحالة', () {
    TabBackGuard.mark(1, true);
    expect(TabBackGuard.isBusy(1), isTrue);

    TabBackGuard.mark(1, false);
    expect(TabBackGuard.isBusy(1), isFalse);
  });

  test('الحالة لكل تبويب على حدة: تبويب مشغول لا يجمّد غيره', () {
    TabBackGuard.mark(1, true);
    expect(TabBackGuard.isBusy(1), isTrue);
    expect(TabBackGuard.isBusy(2), isFalse);
    expect(TabBackGuard.isBusy(0), isFalse);

    TabBackGuard.mark(2, true);
    expect(TabBackGuard.isBusy(1), isTrue);
    expect(TabBackGuard.isBusy(2), isTrue);

    TabBackGuard.mark(1, false);
    expect(TabBackGuard.isBusy(1), isFalse);
    expect(TabBackGuard.isBusy(2), isTrue);
  });

  test('التعليم مرتين لا يتطلب إلغاءين', () {
    TabBackGuard.mark(1, true);
    TabBackGuard.mark(1, true);
    TabBackGuard.mark(1, false);
    expect(TabBackGuard.isBusy(1), isFalse);
  });

  test('إلغاء تبويب غير مشغول آمن ولا يغيّر غيره', () {
    TabBackGuard.mark(1, true);
    TabBackGuard.mark(3, false);
    expect(TabBackGuard.isBusy(3), isFalse);
    expect(TabBackGuard.isBusy(1), isTrue);
  });
}
