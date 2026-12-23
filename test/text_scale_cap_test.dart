// سقف تكبير خط النظام: الشاشات مبنية على مقاسات ثابتة، وتكبير
// أندرويد XXL كان يفيض فيها. الغلاف الجذري يقصّ التكبير عند 1.6
// و«أصغر» يصغّر فعلًا حتى أرضية 0.85 بلا انهيار مقاسات.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/main.dart' show buildAppShell, textScaleCap;

/// يشغّل غلاف التطبيق بمقياس نص معيّن ويرجّع المقياس الفعلي
/// كما يراه أي widget جوه الشجرة.
Future<double> _effectiveScale(WidgetTester t, double systemScale) async {
  var seen = -1.0;
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(systemScale)),
      child: MaterialApp(
        builder: buildAppShell,
        home: Builder(
          builder: (context) {
            seen = MediaQuery.textScalerOf(context).scale(100) / 100;
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  );
  return seen;
}

void main() {
  test('السقف 1.6 مطابق لسقف شاشة الأذان والقارئ', () {
    expect(textScaleCap, 1.6);
  });

  testWidgets('تكبير النظام الكبير يُقصّ عند 1.6', (t) async {
    expect(await _effectiveScale(t, 3.0), closeTo(1.6, 0.001));
    expect(await _effectiveScale(t, 2.0), closeTo(1.6, 0.001));
  });

  testWidgets('التكبير المعتدل يمرّ كما هو، والتصغير لا يخلّ بالمقاسات', (
    t,
  ) async {
    expect(await _effectiveScale(t, 1.3), closeTo(1.3, 0.001));
    expect(await _effectiveScale(t, 1.0), closeTo(1.0, 0.001));
    expect(await _effectiveScale(t, 0.85), closeTo(0.85, 0.001));
    expect(await _effectiveScale(t, 0.8), closeTo(0.85, 0.001));
  });
}
