part of 'photo_editor_logic.dart';

// ───────────── مصفوفات الألوان (4×5) ─────────────
List<double> identityMatrix() => [
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

/// نتيجة = تطبيق b أولًا ثم a
List<double> multiplyMatrix(List<double> a, List<double> b) {
  final r = List<double>.filled(20, 0);
  for (var i = 0; i < 4; i++) {
    for (var j = 0; j < 5; j++) {
      double v = 0;
      for (var k = 0; k < 4; k++) {
        v += a[i * 5 + k] * b[k * 5 + j];
      }
      if (j == 4) v += a[i * 5 + 4];
      r[i * 5 + j] = v;
    }
  }
  return r;
}

List<double> saturationMatrix(double s) {
  final ir = (1 - s) * 0.2126, ig = (1 - s) * 0.7152, ib = (1 - s) * 0.0722;
  return [
    ir + s, ig, ib, 0, 0, //
    ir, ig + s, ib, 0, 0, //
    ir, ig, ib + s, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

List<double> contrastMatrix(double c) {
  final t = 128 * (1 - c);
  return [c, 0, 0, 0, t, 0, c, 0, 0, t, 0, 0, c, 0, t, 0, 0, 0, 1, 0];
}

List<double> brightnessMatrix(double b) {
  final o = b * 255;
  return [1, 0, 0, 0, o, 0, 1, 0, 0, o, 0, 0, 1, 0, o, 0, 0, 0, 1, 0];
}

List<double> warmthMatrix(double w) {
  return [
    1 + 0.18 * w, 0, 0, 0, 0, //
    0, 1 + 0.04 * w, 0, 0, 0, //
    0, 0, 1 - 0.18 * w, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

/// الفلاتر الجاهزة (0 = الأصلي). الأسماء في ملفات ARB.
List<double> filterMatrix(int idx) {
  switch (idx) {
    case 1:
      return warmthMatrix(0.7);
    case 2:
      return warmthMatrix(-0.7);
    case 3:
      return multiplyMatrix(
        contrastMatrix(1.15),
        multiplyMatrix(saturationMatrix(0.88), [
          0.97, 0, 0.03, 0, -4, //
          0, 1, 0.02, 0, 0, //
          0.04, 0.02, 1.08, 0, 6, //
          0, 0, 0, 1, 0,
        ]),
      );
    case 4:
      return multiplyMatrix(contrastMatrix(1.1), saturationMatrix(0));
    case 5:
      return multiplyMatrix(contrastMatrix(1.08), saturationMatrix(1.45));
    case 6:
      return [
        0.393, 0.769, 0.189, 0, 0, //
        0.349, 0.686, 0.168, 0, 0, //
        0.272, 0.534, 0.131, 0, 0, //
        0, 0, 0, 1, 0,
      ];
    case 7:
      return multiplyMatrix(
        brightnessMatrix(0.05),
        multiplyMatrix(contrastMatrix(0.85), saturationMatrix(0.85)),
      );
    default:
      return identityMatrix();
  }
}

// ───────────── حالة التعديل (لقطة غير قابلة للتغيير) ─────────────

/// نسب القص الجاهزة: 0 حر، 1 أصلي، ثم 1:1، 4:3، 3:4، 16:9، 9:16.
// ───────────── التعليقات: رسم ونص وتمويه وممحاة ─────────────
