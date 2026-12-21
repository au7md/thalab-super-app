part of 'qr_screen.dart';

/// رسّام رمز QR وبطاقتا الإجراء والاختيار في ركن QR — نقل حرفي
/// من qr_screen.dart بلا أي تغيير سلوك (تقسيم ملف كبير).

class QrCodePainter extends CustomPainter {
  final QrImage image;
  final Color foreground;
  final bool rounded;

  const QrCodePainter({
    required this.image,
    required this.foreground,
    required this.rounded,
  });

  @override
  void paint(Canvas canvas, Size size) => paintQrModules(
    canvas,
    size,
    image,
    foreground: foreground,
    rounded: rounded,
  );

  @override
  bool shouldRepaint(QrCodePainter old) =>
      old.image != image ||
      old.foreground != foreground ||
      old.rounded != rounded;
}

/// يصدّر الرمز PNG مربعًا بحجم [sizePx] (للمشاركة والحفظ في المعرض).
Future<Uint8List?> renderQrPng({
  required String payload,
  required QrErrorLevel level,
  required Color foreground,
  required bool rounded,
  required int sizePx,
}) async {
  final image = tryBuildQrImage(payload, level);
  if (image == null) return null;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, sizePx.toDouble(), sizePx.toDouble()),
  );
  paintQrModules(
    canvas,
    Size(sizePx.toDouble(), sizePx.toDouble()),
    image,
    foreground: foreground,
    rounded: rounded,
  );
  final picture = recorder.endRecording();
  final rendered = await picture.toImage(sizePx, sizePx);
  picture.dispose();
  final data = await rendered.toByteData(format: ui.ImageByteFormat.png);
  rendered.dispose();
  if (data == null) return null;
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// كارت إجراء مستقل في ركن QR (مشاركة/حفظ/تحليل/لصق): أيقونة
/// موحدة وعنوان، بلغة اللوحة الحية، ويخفت وهو معطّل.
class QrCornerActionCard extends StatelessWidget {
  const QrCornerActionCard({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(ThalabRadius.card),
            onTap: onTap == null
                ? null
                : () {
                    Haptics.selectionClick();
                    onTap!();
                  },
            child: Container(
              decoration: moreCornerCardDecoration(
                context,
                accent: MoreCornerColors.qr,
                emphasized: emphasized,
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  MoreCornerIcon(
                    icon: icon,
                    accent: MoreCornerColors.qr,
                    size: 40,
                  ),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: ThalabType.body,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// كارت اختيار مستقل (نوع الرمز/تبويب الركن): المختار مميز
/// بإطار لون الركن، بلا شرائح مزدحمة.
class QrCornerSelectCard extends StatelessWidget {
  const QrCornerSelectCard({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.card),
          onTap: () {
            Haptics.selectionClick();
            onTap();
          },
          child: Container(
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.qr,
              emphasized: selected,
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 12, 11),
            child: Row(
              children: [
                MoreCornerIcon(
                  icon: icon,
                  accent: MoreCornerColors.qr,
                  size: 40,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ThalabType.body,
                      fontWeight: selected
                          ? ThalabType.heavy
                          : ThalabType.semibold,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: 19,
                    color: moreCornerReadable(context, MoreCornerColors.qr),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
