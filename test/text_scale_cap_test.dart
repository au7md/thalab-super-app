// سقف تكبير الخط (GEN-10): الشاشات مبنية على مقاسات ثابتة،
// وتكبير أندرويد XXL كان يفيض فيها. قرار أحمد 2026-12-28:
// الوقوف عند سقف 1.6 لا رفعه تدريجيًا. الغلاف الجذري يقصّ
// حاصل تكبير النظام × اختيار «أصغر/أكبر» معًا عند 1.6،
// و«أصغر» يصغّر فعلًا حتى تحت السقف وبأرضية 0.8 بلا انهيار.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/theme.dart' show ThemeController;
import 'package:thalab_app/main.dart'
    show buildAppShell, effectiveTextScale, textScaleCap;

/// يشغّل غلاف التطبيق بمقياس نظام واختيار مستخدم معيّنين
/// ويرجّع المقياس الفعلي كما يراه أي widget جوه الشجرة.
Future<double> _effectiveScale(
  WidgetTester t,
  double systemScale, {
  double userScale = 1.0,
  TextDirection direction = TextDirection.ltr,
}) async {
  ThemeController.instance.textScale.value = userScale;
  var seen = -1.0;
  TextDirection? seenDirection;
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(systemScale)),
      child: MaterialApp(
        builder: buildAppShell,
        home: Directionality(
          textDirection: direction,
          child: Builder(
            builder: (context) {
              seen = MediaQuery.textScalerOf(context).scale(100) / 100;
              seenDirection = Directionality.of(context);
              // نص عربي طويل في عرض ضيّق: عند السقف يجب أن
              // يلتفّ بلا فيض ولا استثناء تخطيط.
              return const SizedBox(
                width: 200,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'رفيقك الهادي كل يوم في الصلاة والأذكار والمصحف',
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
  expect(seenDirection, direction);
  expect(t.takeException(), isNull);
  return seen;
}

void main() {
  // اختيار المستخدم singleton: لا يسرّب لاختبار آخر.
  tearDown(() => ThemeController.instance.textScale.value = 1.0);

  test('السقف 1.6 مطابق لسقف شاشة الأذان والقارئ', () {
    expect(textScaleCap, 1.6);
  });

  testWidgets('تكبير النظام الكبير يُقصّ عند 1.6', (t) async {
    expect(await _effectiveScale(t, 3.0), closeTo(1.6, 0.001));
    expect(await _effectiveScale(t, 2.0), closeTo(1.6, 0.001));
    expect(await _effectiveScale(t, 1.6), closeTo(1.6, 0.001));
  });

  testWidgets('التكبير المعتدل يمرّ كما هو، والتصغير لا يخلّ بالمقاسات', (
    t,
  ) async {
    expect(await _effectiveScale(t, 1.3), closeTo(1.3, 0.001));
    expect(await _effectiveScale(t, 1.0), closeTo(1.0, 0.001));
    expect(await _effectiveScale(t, 0.85), closeTo(0.85, 0.001));
    expect(await _effectiveScale(t, 0.8), closeTo(0.85, 0.001));
  });

  // GEN-10: السقف على الحاصل معًا، لا على النظام وحده؛
  // «أكبر» فوق نظام كبير لا يكسر السقف، و«أصغر» فوق نظام
  // كبير يظل أصغر فعلًا من السقف لا يذوب فيه.
  test('الحاصل نظام × اختيار محصور عند 1.6 و«أصغر» لا ينكسر', () {
    final smaller = ThemeController.textScaleChoices.first; // 0.85
    final larger = ThemeController.textScaleChoices[2]; // 1.15
    // عند 1.0: الاختيار يمرّ كما هو في الاتجاهين.
    expect(effectiveTextScale(1.0, 1.0), closeTo(1.0, 0.001));
    expect(effectiveTextScale(1.0, larger), closeTo(1.15, 0.001));
    expect(effectiveTextScale(1.0, smaller), closeTo(0.85, 0.001));
    // عند 1.6 و2.0: «أكبر» لا يتجاوز السقف أبدًا.
    expect(effectiveTextScale(1.6, 1.0), closeTo(1.6, 0.001));
    expect(effectiveTextScale(1.6, larger), closeTo(1.6, 0.001));
    expect(effectiveTextScale(2.0, 1.0), closeTo(1.6, 0.001));
    expect(effectiveTextScale(2.0, larger), closeTo(1.6, 0.001));
    // «أصغر» فوق نظام عند السقف أو فوقه: أصغر من السقف فعلًا.
    expect(effectiveTextScale(1.6, smaller), closeTo(1.36, 0.001));
    expect(effectiveTextScale(2.0, smaller), closeTo(1.36, 0.001));
    // أرضية 0.8: أصغر نظام × «أصغر» لا ينهار تحتها،
    // ويبقى أصغر من العادي عند النظام نفسه.
    expect(effectiveTextScale(0.85, smaller), closeTo(0.8, 0.001));
    expect(
      effectiveTextScale(0.85, smaller),
      lessThan(effectiveTextScale(0.85, 1.0)),
    );
    // مسح شامل: لا حاصل يتجاوز السقف مهما كان النظام.
    for (final system in [0.5, 0.85, 1.0, 1.3, 1.6, 2.0, 3.0]) {
      for (final user in ThemeController.textScaleChoices) {
        expect(
          effectiveTextScale(system, user),
          lessThanOrEqualTo(textScaleCap),
          reason: 'system=$system user=$user',
        );
      }
    }
  });

  testWidgets('الغلاف يفرض السقف على النظام والاختيار معًا', (t) async {
    final smaller = ThemeController.textScaleChoices.first;
    final larger = ThemeController.textScaleChoices[2];
    expect(
      await _effectiveScale(t, 2.0, userScale: larger),
      closeTo(1.6, 0.001),
    );
    expect(
      await _effectiveScale(t, 1.6, userScale: larger),
      closeTo(1.6, 0.001),
    );
    expect(
      await _effectiveScale(t, 2.0, userScale: smaller),
      closeTo(1.36, 0.001),
    );
    expect(
      await _effectiveScale(t, 1.0, userScale: smaller),
      closeTo(0.85, 0.001),
    );
    expect(
      await _effectiveScale(t, 1.0, userScale: larger),
      closeTo(1.15, 0.001),
    );
  });

  testWidgets('RTL: السقف نفسه ونص عربي طويل بلا فيض عند 2.0', (t) async {
    final larger = ThemeController.textScaleChoices[2];
    final smaller = ThemeController.textScaleChoices.first;
    expect(
      await _effectiveScale(
        t,
        2.0,
        userScale: larger,
        direction: TextDirection.rtl,
      ),
      closeTo(1.6, 0.001),
    );
    expect(
      await _effectiveScale(
        t,
        1.0,
        userScale: smaller,
        direction: TextDirection.rtl,
      ),
      closeTo(0.85, 0.001),
    );
  });
}
