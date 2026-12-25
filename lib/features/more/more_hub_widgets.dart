// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'more_corner_design.dart';

/// عناصر واجهة رئيسية «المزيد» (تصور 2026-12-25): كل بطاقة
/// مشهد مرسوم معبّر بلون هوية قسمها — شروق ومنبّه، قلم
/// وملاحظات، قرص خزنة، تقويم وكعكة، درع كلمات مرور، سحابة
/// نسخ، غصن مطوّر — لا رموز ولا إيموجي. ديناميكية هادية
/// موحدة (طفو/نبض خفيف في المشهد نفسه) تقف مع تقليل الحركة،
/// وقياسات متناسقة فاتحًا وليليًا بلا قصّ ولا تداخل: المشهد
/// في جنب النهاية، والنص في جنب البداية فوق حجاب من لون
/// البطاقة يضمن القراءة.

/// مشهد كل بطاقة في الرئيسية.
enum MoreSceneKind { alarm, notes, vault, age, password, backup, developer }

extension MoreSceneKindId on MoreSceneKind {
  static MoreSceneKind fromId(String id) => switch (id) {
    'alarm' => MoreSceneKind.alarm,
    'notes' => MoreSceneKind.notes,
    'vault' => MoreSceneKind.vault,
    'age' => MoreSceneKind.age,
    'password' => MoreSceneKind.password,
    'backup' => MoreSceneKind.backup,
    _ => MoreSceneKind.developer,
  };

  /// بطاقة عميقة اللون في الوضعين (نصها فاتح دائمًا).
  bool get deep => this == MoreSceneKind.alarm || this == MoreSceneKind.vault;

  /// بطاقة نصف صف (عمر/كلمات مرور، نسخ/مطوّر).
  bool get half =>
      this == MoreSceneKind.age ||
      this == MoreSceneKind.password ||
      this == MoreSceneKind.backup ||
      this == MoreSceneKind.developer;
}

/// كبسولة حالة صغيرة داخل بطاقة مشهد (مقفول، تكرار المنبّه،
/// قوة كلمات المرور): نبض خفيف موحّد، وتقف مع تقليل الحركة.
class MoreScenePill extends StatelessWidget {
  const MoreScenePill({
    super.key,
    required this.label,
    this.deep = false,
    this.icon,
    this.dots = 0,
  });

  final String label;
  final bool deep;
  final IconData? icon;

  /// نقط مرسومة قبل النص (قوة كلمات المرور).
  final int dots;

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    final fg = deep || dark ? const Color(0xFFF3ECFF) : const Color(0xFF43331F);
    return MoreCalmFloat(
      amplitude: 1.2,
      pulse: true,
      phase: 0.35,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: deep
              ? const Color(0xFF1C1238).withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: dark ? 0.16 : 0.55),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: Colors.white.withValues(alpha: deep ? 0.22 : 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 5),
            ],
            if (dots > 0) ...[
              for (var i = 0; i < dots; i++) ...[
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
                ),
                const SizedBox(width: 3),
              ],
              const SizedBox(width: 3),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// معاينة ملاحظة واحدة داخل بطاقة الملاحظات (نص حقيقي من
/// ملاحظات المستخدم، لا أمثلة مخترعة).
typedef MoreNotePreview = ({String text, bool pinned});

/// صف معاينة الملاحظات: حتى ثلاث ورقات ملوّنة خفيفة بنص
/// الملاحظة الحقيقي، تطفو بهدوء بأطوار مختلفة. بلا ملاحظات
/// ورقة واحدة بحالة الفراغ الصادقة.
class MoreNotesPreview extends StatelessWidget {
  const MoreNotesPreview({
    super.key,
    required this.notes,
    required this.emptyLabel,
    required this.emptyHint,
  });

  final List<MoreNotePreview> notes;
  final String emptyLabel;
  final String emptyHint;

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    final papers = dark
        ? const [Color(0xFFFDF3CF), Color(0xFFFDE3E3), Color(0xFFDCF2DC)]
        : const [Color(0xFFFFFBEB), Color(0xFFFDE3E3), Color(0xFFDCF2DC)];
    final dots = const [
      Color(0xFFD9534F),
      Color(0xFFE8A13A),
      Color(0xFF4A9A5C),
    ];
    Widget paper(int i, String text, {bool pinned = false}) {
      return MoreCalmFloat(
        amplitude: 1.6,
        phase: i * 0.33,
        child: Container(
          height: 56,
          padding: const EdgeInsetsDirectional.fromSTEB(9, 7, 9, 6),
          decoration: BoxDecoration(
            color: papers[i % papers.length].withValues(alpha: dark ? 0.92 : 1),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.28 : 0.08),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: pinned
                          ? const Color(0xFFD9534F)
                          : dots[i % dots.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (pinned) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.push_pin_rounded,
                      size: 11,
                      color: Color(0xFFD9534F),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF4D3F10),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (notes.isEmpty) {
      return Row(
        children: [Expanded(child: paper(0, '$emptyLabel\n$emptyHint'))],
      );
    }
    final shown = notes.take(3).toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(child: paper(i, shown[i].text, pinned: shown[i].pinned)),
        ],
      ],
    );
  }
}

/// بطاقة مشهد واحدة في رئيسية «المزيد»: خلفية متدرجة بلون
/// هوية القسم، مشهد مرسوم في جنب النهاية يتحرك بهدوء،
/// عنوان ووصف في جنب البداية، ومحتوى إضافي اختياري
/// ([child]: وقت المنبّه الكبير، معاينة الملاحظات، كبسولة).
/// بوجود [leading]/[trailing] تصبح صفًا (بطاقة الخزنة:
/// الثعلب بالمفتاح، العنوان، كبسولة مقفول).
class MoreSceneCard extends StatefulWidget {
  const MoreSceneCard({
    super.key,
    required this.kind,
    required this.accent,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.child,
    this.leading,
    this.trailing,
    this.minHeight = 112,
    this.semanticLabel,
    this.clockTime,
  });

  final MoreSceneKind kind;
  final Color accent;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Widget? child;
  final Widget? leading;
  final Widget? trailing;
  final double minHeight;
  final String? semanticLabel;

  /// وقت عقارب منبّه المشهد (المنبّه القادم الحقيقي).
  final TimeOfDay? clockTime;

  @override
  State<MoreSceneCard> createState() => _MoreSceneCardState();
}

class _MoreSceneCardState extends State<MoreSceneCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2750),
  );
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduced) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      // طور مختلف لكل مشهد حتى لا تتنفس البطاقات معًا.
      _controller.value = (widget.kind.index * 0.17) % 1.0;
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// مساحة محجوزة للمشهد في جنب النهاية حتى لا يزاحم النص.
  double get _reserveEnd => switch (widget.kind) {
    MoreSceneKind.alarm => 124,
    MoreSceneKind.notes => 0,
    MoreSceneKind.vault => 0,
    _ => 52,
  };

  @override
  Widget build(BuildContext context) {
    final dark = ThalabPalette.isDark(context);
    final kind = widget.kind;
    final accent = widget.accent;
    // تدرج البطاقة مشتق من لون الهوية وحده: عميق للمنبّه
    // والخزنة في الوضعين، وباستيل هادئ فاتحًا ودرجة محتوية
    // داكنًا للباقي — نفس عائلة لون القسم من الداخل.
    final (bgA, bgB) = kind.deep
        ? (
            Color.lerp(accent, Colors.black, 0.38)!,
            Color.lerp(accent, Colors.black, 0.08)!,
          )
        : dark
        ? (
            Color.lerp(accent, Colors.black, 0.58)!,
            Color.lerp(accent, Colors.black, 0.38)!,
          )
        : (
            Color.lerp(accent, Colors.white, 0.84)!,
            Color.lerp(accent, Colors.white, 0.60)!,
          );
    final titleColor = kind.deep ? Colors.white : ThalabPalette.text(context);
    final subtitleColor = kind.deep
        ? const Color(0xFFD9E1F2)
        : ThalabPalette.muted(context);

    Widget titleBlock(double reserveEnd) {
      return Padding(
        padding: EdgeInsetsDirectional.only(end: reserveEnd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: titleColor,
                fontSize: kind.half ? 15.5 : 16.5,
                fontWeight: FontWeight.w900,
                height: 1.3,
              ),
            ),
            if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                widget.subtitle!,
                maxLines: kind.half ? 3 : 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: subtitleColor,
                  fontSize: kind.half ? 11.5 : 12,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ],
          ],
        ),
      );
    }

    final Widget content;
    if (widget.leading != null || widget.trailing != null) {
      content = Row(
        children: [
          if (widget.leading != null) ...[
            widget.leading!,
            const SizedBox(width: 12),
          ],
          Expanded(child: titleBlock(0)),
          if (widget.trailing != null) ...[
            const SizedBox(width: 10),
            widget.trailing!,
          ],
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // الملاحظات: القلم أعلى جنب النهاية، فالحجز للعنوان
          // والوصف فقط والمعاينة بعرض البطاقة كاملًا أسفلهما.
          titleBlock(kind == MoreSceneKind.notes ? 58 : _reserveEnd),
          if (widget.child != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: EdgeInsetsDirectional.only(end: _reserveEnd),
              child: widget.child!,
            ),
          ],
        ],
      );
    }

    return PressableScale(
      onTap: widget.onTap,
      pressedScale: 0.985,
      semanticLabel:
          widget.semanticLabel ??
          (widget.subtitle == null
              ? widget.title
              : '${widget.title}${AppLocalizations.of(context).commonSemanticSeparator}${widget.subtitle}'),
      child: Container(
        constraints: BoxConstraints(minHeight: widget.minHeight),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [bgA, bgB],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: accent.withValues(alpha: dark ? 0.45 : 0.32),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.30 : 0.09),
              blurRadius: 16,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _MoreScenePainter(
                      kind: kind,
                      accent: accent,
                      dark: dark,
                      rtl: Directionality.of(context) == TextDirection.rtl,
                      phase: _reduced
                          ? 0.5
                          : Curves.easeInOut.transform(_controller.value),
                      clockTime: widget.clockTime,
                    ),
                  ),
                ),
              ),
              // حجاب من لون البطاقة فوق جنب النص: المشهد يذوب
              // تحت الكلام ويظهر كاملًا في جنبه.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [
                        bgA.withValues(alpha: kind.deep ? 0.55 : 0.88),
                        bgA.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.74],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: kind.half
                    ? const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12)
                    : const EdgeInsetsDirectional.fromSTEB(16, 13, 14, 13),
                child: content,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// رسّام مشاهد البطاقات: يُرسم المشهد في جنب النهاية دائمًا
/// (يُعكَس أفقيًا في RTL)، و[phase] 0..1 يحركه بهدوء
/// (شروق يصعد، سحابة تطفو، قرص يدور ببطء، لهب يرفّ).
class _MoreScenePainter extends CustomPainter {
  const _MoreScenePainter({
    required this.kind,
    required this.accent,
    required this.dark,
    required this.rtl,
    required this.phase,
    this.clockTime,
  });

  final MoreSceneKind kind;
  final Color accent;
  final bool dark;
  final bool rtl;
  final double phase;
  final TimeOfDay? clockTime;

  Paint _fill(Color c) => Paint()..color = c;
  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    switch (kind) {
      case MoreSceneKind.alarm:
        _alarm(canvas, size);
      case MoreSceneKind.notes:
        _notes(canvas, size);
      case MoreSceneKind.vault:
        _vault(canvas, size);
      case MoreSceneKind.age:
        _age(canvas, size);
      case MoreSceneKind.password:
        _password(canvas, size);
      case MoreSceneKind.backup:
        _backup(canvas, size);
      case MoreSceneKind.developer:
        _developer(canvas, size);
    }
  }

  /// شروق كحلي: سماء متدرجة ونجوم وشمس تصعد خلف تلال،
  /// ومنبّه ذهبي عقاربه على وقت المنبّه القادم الحقيقي.
  void _alarm(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF22315C), Color(0xFF6D5586), Color(0xFFF0A35E)],
        stops: [0, 0.55, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);
    final star = _fill(Colors.white);
    for (final (x, y, r, a) in [
      (0.08, 0.14, 1.6, 0.8),
      (0.20, 0.08, 1.2, 0.6),
      (0.34, 0.16, 1.4, 0.5),
      (0.05, 0.32, 1.1, 0.5),
      (0.44, 0.09, 1.2, 0.4),
      (0.62, 0.12, 1.3, 0.45),
    ]) {
      canvas.drawCircle(
        Offset(w * x, h * y),
        r,
        star..color = Colors.white.withValues(alpha: a),
      );
    }
    final cx = w - 70;
    final sunY = h * 0.82 - phase * 7;
    canvas.drawCircle(
      Offset(cx, sunY),
      52,
      _fill(const Color(0xFFFFCF87).withValues(alpha: 0.35)),
    );
    canvas.drawCircle(Offset(cx, sunY), 33, _fill(const Color(0xFFFFB35C)));
    canvas.drawCircle(Offset(cx, sunY), 26, _fill(const Color(0xFFFFE9B0)));
    final hill1 = Path()
      ..moveTo(0, h * 0.84)
      ..quadraticBezierTo(w * 0.3, h * 0.68, w * 0.55, h * 0.80)
      ..quadraticBezierTo(w * 0.8, h * 0.90, w, h * 0.78)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill1, _fill(const Color(0xFF2C3D68)));
    final hill2 = Path()
      ..moveTo(0, h * 0.93)
      ..quadraticBezierTo(w * 0.4, h * 0.82, w * 0.7, h * 0.92)
      ..quadraticBezierTo(w * 0.88, h * 0.98, w, h * 0.90)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(hill2, _fill(const Color(0xFF1B294C)));

    // المنبّه الذهبي فوق الشروق، يطفو خفيفًا.
    final center = Offset(cx, h * 0.40 - phase * 3);
    const gold = Color(0xFFD9A441);
    canvas.drawArc(
      Rect.fromCircle(center: center + const Offset(-24, -22), radius: 13),
      math.pi * 0.9,
      math.pi * 0.9,
      false,
      _stroke(gold, 5),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center + const Offset(24, -22), radius: 13),
      math.pi * 1.2,
      math.pi * 0.9,
      false,
      _stroke(gold, 5),
    );
    canvas.drawLine(
      center + const Offset(-14, 24),
      center + const Offset(-21, 38),
      _stroke(gold, 5),
    );
    canvas.drawLine(
      center + const Offset(14, 24),
      center + const Offset(21, 38),
      _stroke(gold, 5),
    );
    canvas.drawCircle(center, 27, _fill(const Color(0xFFFFF8EA)));
    canvas.drawCircle(center, 27, _stroke(gold, 5));
    final tick = _fill(const Color(0xFF8A5A1E));
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      canvas.drawCircle(
        center + Offset(math.sin(a) * 19, -math.cos(a) * 19),
        2,
        tick,
      );
    }
    final time = clockTime ?? const TimeOfDay(hour: 7, minute: 0);
    final hourAngle = ((time.hour % 12) + time.minute / 60) / 12 * 2 * math.pi;
    final minuteAngle = time.minute / 60 * 2 * math.pi;
    canvas.drawLine(
      center,
      center + Offset(math.sin(hourAngle) * 12, -math.cos(hourAngle) * 12),
      _stroke(const Color(0xFF43331F), 4),
    );
    canvas.drawLine(
      center,
      center + Offset(math.sin(minuteAngle) * 17, -math.cos(minuteAngle) * 17),
      _stroke(const Color(0xFFC96A2D), 3.4),
    );
    canvas.drawCircle(center, 3.4, _fill(const Color(0xFF43331F)));
  }

  /// ورقة مسطّرة وقلم رصاص مائل يطفو أعلى جنب النهاية.
  void _notes(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final line = _stroke(
      const Color(0xFFD9B84A).withValues(alpha: dark ? 0.30 : 0.45),
      1.4,
    );
    for (var i = 1; i <= 5; i++) {
      final y = h * i / 6;
      canvas.drawLine(Offset(0, y), Offset(w, y), line);
    }
    canvas.save();
    canvas.translate(w - 42, 40 - phase * 4);
    canvas.rotate(0.42);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-8, -34, 16, 56),
      const Radius.circular(3),
    );
    canvas.drawRRect(body, _fill(const Color(0xFFF2B544)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-8, -34, 16, 11),
        const Radius.circular(3),
      ),
      _fill(const Color(0xFFE88CA0)),
    );
    final tip = Path()
      ..moveTo(-8, 22)
      ..lineTo(0, 40)
      ..lineTo(8, 22)
      ..close();
    canvas.drawPath(tip, _fill(const Color(0xFFF6E3C8)));
    final lead = Path()
      ..moveTo(-3.2, 32)
      ..lineTo(0, 40)
      ..lineTo(3.2, 32)
      ..close();
    canvas.drawPath(lead, _fill(const Color(0xFF43331F)));
    canvas.restore();
    final squiggle = Path()
      ..moveTo(w - 92, h - 18)
      ..quadraticBezierTo(w - 78, h - 26, w - 64, h - 18)
      ..quadraticBezierTo(w - 50, h - 10, w - 36, h - 18);
    canvas.drawPath(
      squiggle,
      _stroke(const Color(0xFFC96A2D).withValues(alpha: 0.55), 2.4),
    );
  }

  /// قرص خزنة دوّار ببطء خلف كبسولة «مقفول» في جنب النهاية.
  void _vault(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w - 46, h / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: 78, height: h - 22),
        const Radius.circular(15),
      ),
      _stroke(Colors.white.withValues(alpha: 0.28), 2),
    );
    final rivet = _fill(Colors.white.withValues(alpha: 0.5));
    for (final d in [const Offset(-31, -1), const Offset(31, -1)]) {
      canvas.drawCircle(center + Offset(d.dx, -(h / 2 - 20)), 2.4, rivet);
      canvas.drawCircle(center + Offset(d.dx, h / 2 - 20), 2.4, rivet);
    }
    // قرص متقطع يدور ببطء مع الطور.
    final dash = _stroke(Colors.white.withValues(alpha: 0.55), 5);
    final rot = phase * 0.5;
    for (var i = 0; i < 12; i++) {
      final a = rot + i * math.pi / 6;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: 27),
        a,
        math.pi / 10,
        false,
        dash,
      );
    }
    canvas.drawCircle(center, 16, _fill(Colors.white.withValues(alpha: 0.10)));
    canvas.drawCircle(
      center,
      16,
      _stroke(Colors.white.withValues(alpha: 0.6), 2.4),
    );
    final spoke = _stroke(const Color(0xFFF0CF9E), 3.4);
    for (var i = 0; i < 3; i++) {
      final a = rot * 0.6 + i * 2 * math.pi / 3 - math.pi / 2;
      canvas.drawLine(
        center,
        center + Offset(math.cos(a) * 12, math.sin(a) * 12),
        spoke,
      );
    }
    canvas.drawCircle(center, 4, _fill(const Color(0xFFF0CF9E)));
  }

  /// تقويم ذهبي بيوم محوّط وكعكة عيد ميلاد بلهب يرفّ.
  void _age(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w - 34;
    // قصاصات احتفال خفيفة.
    canvas.drawCircle(Offset(cx - 28, 12), 3, _fill(const Color(0xFFE88CA0)));
    canvas.drawCircle(Offset(cx + 24, 10), 2.6, _fill(const Color(0xFF4A90C4)));
    canvas.save();
    canvas.translate(cx + 16, 14);
    canvas.rotate(0.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4, -2, 8, 3.4),
        const Radius.circular(1.7),
      ),
      _fill(const Color(0xFF4A9A5C)),
    );
    canvas.restore();

    canvas.save();
    canvas.translate(cx, h * 0.46 - phase * 2.5);
    canvas.rotate(-0.07);
    final sheet = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-27, -35, 54, 70),
      const Radius.circular(9),
    );
    canvas.drawRRect(sheet, _fill(const Color(0xFFFFFAF0)));
    canvas.drawRRect(sheet, _stroke(const Color(0xFFE3C493), 1.6));
    canvas.save();
    canvas.clipRRect(sheet);
    canvas.drawRect(
      const Rect.fromLTWH(-27, -35, 54, 18),
      _fill(const Color(0xFFD98A3D)),
    );
    canvas.restore();
    for (final x in [-14.0, 14.0]) {
      canvas.drawCircle(Offset(x, -35), 4, _fill(const Color(0xFFFFFAF0)));
      canvas.drawCircle(
        Offset(x, -35),
        4,
        _stroke(const Color(0xFFB97A2E), 2.4),
      );
    }
    final dot = _fill(const Color(0xFFD8C3A0));
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 4; col++) {
        canvas.drawCircle(Offset(-17.5 + col * 11.5, -5 + row * 13), 2.6, dot);
      }
    }
    canvas.drawCircle(
      const Offset(5.5, 8),
      8.5,
      _stroke(const Color(0xFFD9534F), 2.6),
    );
    canvas.restore();

    // كعكة صغيرة أسفل التقويم.
    final cake = Offset(cx - 4, h - 15);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: cake, width: 34, height: 13),
        const Radius.circular(3),
      ),
      _fill(const Color(0xFFE88CA0)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: cake + const Offset(0, -10),
          width: 26,
          height: 11,
        ),
        const Radius.circular(3),
      ),
      _fill(const Color(0xFFFFF3F6)),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: cake + const Offset(0, -18),
        width: 2.6,
        height: 6,
      ),
      _fill(const Color(0xFFD9A514)),
    );
    final flameH = 9 + phase * 2.5;
    final flame = Path()
      ..moveTo(cake.dx, cake.dy - 21 - flameH)
      ..quadraticBezierTo(cake.dx + 4.5, cake.dy - 24, cake.dx, cake.dy - 20)
      ..quadraticBezierTo(
        cake.dx - 4.5,
        cake.dy - 24,
        cake.dx,
        cake.dy - 21 - flameH,
      );
    canvas.drawPath(flame, _fill(const Color(0xFFFFB35C)));
  }

  /// درع فيروزي بثقب مفتاح.
  void _password(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w - 34;
    final cy = h * 0.48 - phase * 2.5;
    Path shield(double halfW, double top, double bottom) {
      return Path()
        ..moveTo(cx, top)
        ..lineTo(cx + halfW, top + 9)
        ..lineTo(cx + halfW, cy + 6)
        ..quadraticBezierTo(cx + halfW, bottom - 12, cx, bottom)
        ..quadraticBezierTo(cx - halfW, bottom - 12, cx - halfW, cy + 6)
        ..lineTo(cx - halfW, top + 9)
        ..close();
    }

    final outer = shield(25, cy - 38, cy + 40);
    canvas.drawPath(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2C8A80), Color(0xFF1C5C55)],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: 46)),
    );
    canvas.drawPath(outer, _stroke(Colors.white.withValues(alpha: 0.55), 2.2));
    canvas.drawPath(
      shield(18, cy - 30, cy + 32),
      _stroke(Colors.white.withValues(alpha: 0.32), 1.8),
    );
    canvas.drawCircle(Offset(cx, cy - 4), 8.5, _fill(const Color(0xFFFFF8EA)));
    final keyhole = Path()
      ..moveTo(cx - 4.5, cy + 1)
      ..lineTo(cx + 4.5, cy + 1)
      ..lineTo(cx + 7, cy + 18)
      ..lineTo(cx - 7, cy + 18)
      ..close();
    canvas.drawPath(keyhole, _fill(const Color(0xFFFFF8EA)));
  }

  /// سحابة سماوية بسهم رفع وشارة إتمام خضراء تطفو بهدوء.
  void _backup(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w - 36;
    canvas.drawCircle(
      Offset(cx + 24, 18),
      12,
      _fill(const Color(0xFFFFD98A).withValues(alpha: 0.8)),
    );
    void cloud(Offset c, double scale, double alpha) {
      final paint = _fill(Colors.white.withValues(alpha: alpha));
      canvas.drawCircle(c + Offset(-20 * scale, 4 * scale), 15 * scale, paint);
      canvas.drawCircle(c + Offset(-4 * scale, -8 * scale), 20 * scale, paint);
      canvas.drawCircle(c + Offset(15 * scale, -2 * scale), 15 * scale, paint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: c + Offset(0, 8 * scale),
            width: 62 * scale,
            height: 20 * scale,
          ),
          Radius.circular(10 * scale),
        ),
        paint,
      );
    }

    final c = Offset(cx, h * 0.46 - phase * 4);
    cloud(c, 0.9, 0.97);
    final arrow = _stroke(const Color(0xFF4A90C4), 6);
    canvas.drawLine(c + const Offset(0, 14), c + const Offset(0, -14), arrow);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 11, c.dy - 3)
        ..lineTo(c.dx, c.dy - 15)
        ..lineTo(c.dx + 11, c.dy - 3),
      arrow,
    );
    final badge = Offset(cx + 24, h - 24);
    canvas.drawCircle(badge, 13, _fill(const Color(0xFF4A9A5C)));
    canvas.drawCircle(badge, 13, _stroke(Colors.white, 3));
    canvas.drawPath(
      Path()
        ..moveTo(badge.dx - 6, badge.dy)
        ..lineTo(badge.dx - 1.5, badge.dy + 5)
        ..lineTo(badge.dx + 7, badge.dy - 5),
      _stroke(Colors.white, 3.4),
    );
  }

  /// غصن أخضر بأوراق تتمايل وزهر وردي وشمس خفيفة.
  void _developer(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w - 32;
    canvas.drawCircle(
      Offset(cx - 20, 22),
      16,
      _fill(const Color(0xFFFFE9B0).withValues(alpha: 0.75)),
    );
    final sway = (phase - 0.5) * 0.06;
    final branch = Path()
      ..moveTo(cx - 34, h - 4)
      ..quadraticBezierTo(cx - 12, h * 0.55, cx + 26, 16);
    canvas.drawPath(branch, _stroke(const Color(0xFF7A5A34), 4.4));
    void leaf(Offset c, double rx, double angle, Color color) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(angle + sway);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: rx * 0.92),
        _fill(color),
      );
      canvas.restore();
    }

    leaf(Offset(cx - 20, h * 0.72), 16, -0.66, const Color(0xFF4A9A5C));
    leaf(Offset(cx - 2, h * 0.52), 17, -0.52, const Color(0xFF5CAB6E));
    leaf(Offset(cx + 16, h * 0.32), 15, -0.42, const Color(0xFF4A9A5C));
    leaf(Offset(cx - 28, h * 0.88), 13, -0.9, const Color(0xFF3C8450));
    leaf(Offset(cx + 6, h * 0.66), 13, 0.32, const Color(0xFF6FBF7E));
    final blossom = _fill(const Color(0xFFE88CA0));
    canvas.drawCircle(Offset(cx - 8, h * 0.82), 3.6, blossom);
    canvas.drawCircle(Offset(cx + 28, h * 0.46), 3.2, blossom);
    canvas.drawCircle(Offset(cx - 32, h * 0.58), 3, blossom);
  }

  @override
  bool shouldRepaint(_MoreScenePainter old) =>
      old.kind != kind ||
      old.accent != accent ||
      old.dark != dark ||
      old.rtl != rtl ||
      old.phase != phase ||
      old.clockTime != clockTime;
}

/// مشاركة محسّنة: بطاقة بالثعلب ونص المشاركة ورابط التحميل،
/// بمشاركة نظام أو نسخ الرابط — لا إرسال تلقائي لأي مكان.
/// تُفتح من اختصار المشاركة أعلى الرئيسية.
Future<void> showShareAppSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  Haptics.selectionClick();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: ThalabPalette.background(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: ThalabPalette.heroGradient(ctx),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  const FoxMascot(
                    size: 76,
                    mood: FoxMood.idle,
                    showBadge: false,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.moreHubShareSubject,
                    style: TextStyle(
                      color: ThalabPalette.onHero(ctx),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.moreHubShareText,
              style: TextStyle(
                color: thalabMuted(ctx),
                fontSize: 12.5,
                height: 1.7,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Share.share(
                        l10n.moreHubShareText,
                        subject: l10n.moreHubShareSubject,
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(l10n.commonShare),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        const ClipboardData(
                          text: 'https://au7md.github.io/thalab/',
                        ),
                      );
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(l10n.commonCopied)),
                        );
                    },
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: Text(l10n.commonCopy),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// دخول متتابع خفيف لعناصر «المزيد» (حركة مميزة لا صامتة،
/// وتتوقف مع تقليل حركة النظام عبر [FadeSlideIn]).
class MoreEntrance extends StatelessWidget {
  final int index;
  final Widget child;

  const MoreEntrance({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: Duration(milliseconds: index * 55),
      child: child,
    );
  }
}
