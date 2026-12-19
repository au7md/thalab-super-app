// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// مشهد مرسوم داخل التطبيق لكل قسم أذكار (درجة أ المعتمدة):
/// شروق ومسجد وتلال للصباح، هلال للمساء، جالس على سجادة لبعد الصلاة،
/// ليل وبيت بنافذة مضيئة للنوم، نافذة فجر للاستيقاظ، نوافذ مسجد
/// وكرسي مصحف للرقية. بلا أي صور خارجية؛ الأشكال نسبية فتتكيف مع
/// بلاطة الواجهة وشريط القارئ العريض معًا.
class AdhkarScene extends StatelessWidget {
  final String categoryKey;
  const AdhkarScene({super.key, required this.categoryKey});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _AdhkarScenePainter(categoryKey),
      size: Size.infinite,
    );
  }
}

class _AdhkarScenePainter extends CustomPainter {
  final String key;
  const _AdhkarScenePainter(this.key);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    double x(double f) => f * w;
    double y(double f) => f * h;
    Paint fill(Color c) => Paint()..color = c;

    void sky(Color c) => canvas.drawRect(Offset.zero & size, fill(c));

    void sun(double cx, double cy, double r, Color c) =>
        canvas.drawCircle(Offset(x(cx), y(cy)), r * h, fill(c));

    void crescent(double cx, double cy, double r, Color c, Color bg) {
      canvas.drawCircle(Offset(x(cx), y(cy)), r * h, fill(c));
      canvas.drawCircle(
        Offset(x(cx) + r * h * 0.55, y(cy) - r * h * 0.35),
        r * h * 0.88,
        fill(bg),
      );
    }

    void stars(List<(double, double, double)> pts) {
      for (final (sx, sy, sr) in pts) {
        canvas.drawCircle(Offset(x(sx), y(sy)), sr * h, fill(Colors.white));
      }
    }

    void hills(Color back, Color front) {
      final p1 = Path()
        ..moveTo(0, y(0.68))
        ..quadraticBezierTo(x(0.28), y(0.46), x(0.55), y(0.62))
        ..quadraticBezierTo(x(0.8), y(0.74), w, y(0.58))
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(p1, fill(back));
      final p2 = Path()
        ..moveTo(0, y(0.84))
        ..quadraticBezierTo(x(0.32), y(0.64), x(0.62), y(0.78))
        ..quadraticBezierTo(x(0.85), y(0.88), w, y(0.76))
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      canvas.drawPath(p2, fill(front));
    }

    void mosque(double cx, double base, double s, Color c) {
      // جسم + قبة + مئذنة، بمقياس s من الارتفاع.
      final bw = 0.20 * s * w;
      final bh = 0.30 * s * h;
      final left = x(cx) - bw / 2;
      final top = y(base) - bh;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, bw, bh),
          Radius.circular(3 * s),
        ),
        fill(c),
      );
      final dome = Path()
        ..moveTo(left, top + 2)
        ..quadraticBezierTo(x(cx), top - 0.30 * s * h, left + bw, top + 2)
        ..close();
      canvas.drawPath(dome, fill(c));
      final mx = left + bw + 0.035 * s * w;
      canvas.drawRect(
        Rect.fromLTWH(mx, top - 0.16 * s * h, 0.032 * s * w, bh + 0.16 * s * h),
        fill(c),
      );
      final tip = Path()
        ..moveTo(mx - 0.012 * s * w, top - 0.14 * s * h)
        ..lineTo(mx + 0.016 * s * w, top - 0.34 * s * h)
        ..lineTo(mx + 0.044 * s * w, top - 0.14 * s * h)
        ..close();
      canvas.drawPath(tip, fill(c));
      // نافذة مضيئة
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x(cx), y(base) - bh * 0.42),
            width: bw * 0.26,
            height: bh * 0.44,
          ),
          Radius.circular(bw * 0.13),
        ),
        fill(const Color(0xFFFFD98A)),
      );
    }

    void tree(double cx, double base, double s) {
      canvas.drawRect(
        Rect.fromLTWH(
          x(cx) - 0.008 * w,
          y(base) - 0.20 * s * h,
          0.016 * w,
          0.20 * s * h,
        ),
        fill(const Color(0xFF5A3D2B)),
      );
      canvas.drawCircle(
        Offset(x(cx), y(base) - 0.34 * s * h),
        0.17 * s * h,
        fill(const Color(0xFF4F7A3D)),
      );
    }

    switch (key) {
      case 'masaa':
        sky(const Color(0xFF5D5A8E));
        crescent(
          0.78,
          0.28,
          0.15,
          const Color(0xFFF6DFAE),
          const Color(0xFF5D5A8E),
        );
        stars(const [
          (0.15, 0.2, 0.022),
          (0.34, 0.34, 0.018),
          (0.55, 0.16, 0.02),
        ]);
        hills(const Color(0xFF3F4470), const Color(0xFF2E3358));
        mosque(0.42, 0.78, 0.9, const Color(0xFF232743));
      case 'salah':
        sky(const Color(0xFF7FA6C9));
        final beam = Path()
          ..moveTo(0, 0)
          ..lineTo(x(0.46), h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(beam, fill(Colors.white.withValues(alpha: 0.14)));
        // سجادة
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x(0.5), y(0.9)),
            width: x(0.68),
            height: y(0.18),
          ),
          fill(const Color(0xFF5B4A8A)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x(0.5), y(0.85)),
              width: x(0.6),
              height: y(0.11),
            ),
            const Radius.circular(4),
          ),
          fill(const Color(0xFF6B579E)),
        );
        // جالس على السجادة
        canvas.drawCircle(
          Offset(x(0.5), y(0.36)),
          0.13 * h,
          fill(const Color(0xFFF3EAD8)),
        );
        final body = Path()
          ..moveTo(x(0.41), y(0.84))
          ..quadraticBezierTo(x(0.4), y(0.5), x(0.5), y(0.48))
          ..quadraticBezierTo(x(0.6), y(0.5), x(0.59), y(0.84))
          ..close();
        canvas.drawPath(body, fill(const Color(0xFFF3EAD8)));
        final cap = Path()
          ..moveTo(x(0.44), y(0.27))
          ..quadraticBezierTo(x(0.5), y(0.17), x(0.56), y(0.27))
          ..lineTo(x(0.56), y(0.34))
          ..quadraticBezierTo(x(0.5), y(0.28), x(0.44), y(0.34))
          ..close();
        canvas.drawPath(cap, fill(const Color(0xFFFFFAF0)));
      case 'nawm':
        sky(const Color(0xFF2F3358));
        crescent(
          0.2,
          0.28,
          0.14,
          const Color(0xFFF6DFAE),
          const Color(0xFF2F3358),
        );
        stars(const [
          (0.5, 0.18, 0.02),
          (0.72, 0.34, 0.017),
          (0.88, 0.16, 0.022),
        ]);
        hills(const Color(0xFF232743), const Color(0xFF1B1E36));
        // بيت بنافذة مضيئة
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x(0.38), y(0.56), x(0.26), y(0.3)),
            const Radius.circular(3),
          ),
          fill(const Color(0xFF454A75)),
        );
        final roof = Path()
          ..moveTo(x(0.35), y(0.58))
          ..lineTo(x(0.51), y(0.4))
          ..lineTo(x(0.67), y(0.58))
          ..close();
        canvas.drawPath(roof, fill(const Color(0xFF333862)));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x(0.46), y(0.64), x(0.1), y(0.13)),
            const Radius.circular(2),
          ),
          fill(const Color(0xFFFFD98A)),
        );
      case 'istiqaz':
        sky(const Color(0xFFF2DDBA));
        // نافذة مقوسة على فجر
        Path arch(double inset, double top) => Path()
          ..moveTo(x(0.3 + inset), h)
          ..lineTo(x(0.3 + inset), y(top + 0.18))
          ..quadraticBezierTo(
            x(0.5),
            y(top - 0.06),
            x(0.7 - inset),
            y(top + 0.18),
          )
          ..lineTo(x(0.7 - inset), h)
          ..close();
        canvas.drawPath(arch(0, 0.14), fill(const Color(0xFFFDF3DD)));
        canvas.drawPath(arch(0.05, 0.2), fill(const Color(0xFFF7CF7D)));
        sun(0.5, 0.52, 0.14, const Color(0xFFFFF3CF));
        final ground = Path()
          ..moveTo(x(0.35), y(0.78))
          ..quadraticBezierTo(x(0.5), y(0.64), x(0.65), y(0.78))
          ..lineTo(x(0.65), h)
          ..lineTo(x(0.35), h)
          ..close();
        canvas.drawPath(ground, fill(const Color(0xFF8FAE5D)));
        canvas.drawRect(
          Rect.fromLTWH(x(0.49), y(0.24), x(0.02), y(0.76)),
          fill(const Color(0xFFE8CF9F)),
        );
      case 'ruqyah':
        sky(const Color(0xFF6B5570));
        for (final (ax, c) in [
          (0.1, const Color(0xFFA8C8C0)),
          (0.32, const Color(0xFFD9B878)),
        ]) {
          final p = Path()
            ..moveTo(x(ax), y(0.92))
            ..lineTo(x(ax), y(0.34))
            ..quadraticBezierTo(x(ax + 0.08), y(0.14), x(ax + 0.16), y(0.34))
            ..lineTo(x(ax + 0.16), y(0.92))
            ..close();
          canvas.drawPath(p, fill(c));
        }
        canvas.drawRect(
          Rect.fromLTWH(x(0.64), y(0.1), x(0.28), y(0.82)),
          fill(const Color(0xFFE8C98A).withValues(alpha: 0.5)),
        );
        canvas.drawRect(
          Rect.fromLTWH(0, y(0.92), w, y(0.08)),
          fill(const Color(0xFF3F6F6A)),
        );
        // مصحف على كرسي (رحل)
        final book = Path()
          ..moveTo(x(0.58), y(0.74))
          ..lineTo(x(0.74), y(0.62))
          ..lineTo(x(0.9), y(0.74))
          ..lineTo(x(0.74), y(0.84))
          ..close();
        canvas.drawPath(book, fill(const Color(0xFFFDF6E3)));
        final stand = Path()
          ..moveTo(x(0.66), y(0.84))
          ..lineTo(x(0.74), y(0.98))
          ..lineTo(x(0.82), y(0.84));
        canvas.drawPath(
          stand,
          Paint()
            ..color = const Color(0xFF5A3D2B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(3, h * 0.055)
            ..strokeCap = StrokeCap.round,
        );
      case 'asma':
        sky(const Color(0xFF2E4A4A));
        stars(const [
          (0.14, 0.22, 0.02),
          (0.3, 0.4, 0.016),
          (0.7, 0.18, 0.022),
          (0.86, 0.38, 0.017),
        ]);
        crescent(
          0.5,
          0.42,
          0.2,
          const Color(0xFFE8C98A),
          const Color(0xFF2E4A4A),
        );
        hills(const Color(0xFF24403E), const Color(0xFF1B3230));
      case 'safar':
        sky(const Color(0xFFBFE3EA));
        sun(0.8, 0.28, 0.14, const Color(0xFFFFF3CF));
        hills(const Color(0xFF7FA8A0), const Color(0xFF5C8A7E));
        canvas.drawPath(
          Path()
            ..moveTo(x(0.08), h)
            ..quadraticBezierTo(x(0.4), y(0.72), x(0.72), y(0.6)),
          Paint()
            ..color = const Color(0xFFFDF3DD)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(3, h * 0.06)
            ..strokeCap = StrokeCap.round,
        );
      case 'manzil':
        sky(const Color(0xFFF7DDB8));
        sun(0.18, 0.26, 0.13, const Color(0xFFFFF3CF));
        hills(const Color(0xFFC9A86A), const Color(0xFFA8844E));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x(0.38), y(0.52), x(0.26), y(0.34)),
            const Radius.circular(3),
          ),
          fill(const Color(0xFFFFFAF0)),
        );
        canvas.drawPath(
          Path()
            ..moveTo(x(0.35), y(0.54))
            ..lineTo(x(0.51), y(0.36))
            ..lineTo(x(0.67), y(0.54))
            ..close(),
          fill(const Color(0xFFB84A12)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x(0.47), y(0.64), x(0.08), y(0.22)),
            const Radius.circular(2),
          ),
          fill(const Color(0xFF7A4410)),
        );
      case 'taam':
        sky(const Color(0xFFFBE3C2));
        sun(0.5, 0.34, 0.17, const Color(0xFFFFF3CF));
        hills(const Color(0xFFE0B27A), const Color(0xFFC98A4E));
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x(0.5), y(0.82)),
            width: x(0.44),
            height: y(0.2),
          ),
          fill(const Color(0xFFFFFAF0)),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x(0.5), y(0.8)),
            width: x(0.3),
            height: y(0.13),
          ),
          fill(const Color(0xFFF3C98B)),
        );
      case 'hamm':
        sky(const Color(0xFF8E8AB8));
        crescent(
          0.76,
          0.3,
          0.14,
          const Color(0xFFF6DFAE),
          const Color(0xFF8E8AB8),
        );
        hills(const Color(0xFF5D5A8E), const Color(0xFF454270));
        mosque(0.4, 0.8, 0.9, const Color(0xFF33305A));
      case 'istighfar':
        sky(const Color(0xFFCFE8D8));
        sun(0.5, 0.55, 0.18, const Color(0xFFFFF7DC));
        hills(const Color(0xFF8FAE8D), const Color(0xFF6F9448));
        mosque(0.5, 0.82, 0.85, const Color(0xFF4F7A5C));
      case 'qurani':
        sky(const Color(0xFF2E4A4A));
        stars(const [(0.16, 0.2, 0.02), (0.82, 0.24, 0.018)]);
        final book = Path()
          ..moveTo(x(0.3), y(0.68))
          ..quadraticBezierTo(x(0.5), y(0.56), x(0.7), y(0.68))
          ..lineTo(x(0.7), y(0.88))
          ..quadraticBezierTo(x(0.5), y(0.76), x(0.3), y(0.88))
          ..close();
        canvas.drawPath(book, fill(const Color(0xFFFDF6E3)));
        canvas.drawLine(
          Offset(x(0.5), y(0.62)),
          Offset(x(0.5), y(0.82)),
          Paint()
            ..color = const Color(0xFFC9A24B)
            ..strokeWidth = math.max(2, h * 0.03),
        );
        hills(const Color(0xFF24403E), const Color(0xFF1B3230));
      case 'favorites':
        sky(const Color(0xFFF6D9B8));
        sun(0.8, 0.26, 0.13, const Color(0xFFFFF3CF));
        hills(const Color(0xFFC98A6A), const Color(0xFFA86A4E));
        final heart = Path()
          ..moveTo(x(0.42), y(0.72))
          ..cubicTo(x(0.2), y(0.52), x(0.28), y(0.24), x(0.42), y(0.36))
          ..cubicTo(x(0.56), y(0.24), x(0.64), y(0.52), x(0.42), y(0.72))
          ..close();
        canvas.drawPath(heart, fill(const Color(0xFFB83A18)));
      default: // sabah
        sky(const Color(0xFFF7CF7D));
        sun(0.76, 0.3, 0.16, const Color(0xFFFFF3CF));
        hills(const Color(0xFF8FAE5D), const Color(0xFF6F9448));
        mosque(0.46, 0.72, 1.0, const Color(0xFF7B6AA8));
        tree(0.86, 0.82, 0.9);
        final path = Path()
          ..moveTo(x(0.12), h)
          ..quadraticBezierTo(x(0.32), y(0.8), x(0.44), y(0.7));
        canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFFE9D9A8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(3, h * 0.06)
            ..strokeCap = StrokeCap.round,
        );
    }
  }

  @override
  bool shouldRepaint(_AdhkarScenePainter old) => old.key != key;
}
