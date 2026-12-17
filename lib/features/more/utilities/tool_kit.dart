// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';

/// حقل إدخال موحّد لكل الأدوات بلغة «لوحة حية»: سطح كارت
/// وحدّ خافت يتلوّن بلون الركن عند التركيز.
InputDecoration toolInput(
  BuildContext context,
  String label, {
  String? hint,
  String? suffix,
  Color accent = MoreCornerColors.settings,
}) {
  final radius = BorderRadius.circular(ThalabRadius.lg);
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixText: suffix,
    filled: true,
    fillColor: ThalabPalette.card(context),
    labelStyle: TextStyle(color: ThalabPalette.muted(context)),
    hintStyle: TextStyle(color: ThalabPalette.muted(context)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: ThalabPalette.border(context)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: ThalabPalette.border(context)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(
        color: ThalabPalette.readable(context, accent),
        width: 1.6,
      ),
    ),
  );
}

/// نسخ نص للحافظة مع تنبيه.
void copyWithToast(BuildContext context, String text, {String? message}) {
  Clipboard.setData(ClipboardData(text: text));
  Haptics.lightImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message ?? AppLocalizations.of(context).commonCopied),
        duration: const Duration(seconds: 2),
      ),
    );
}

/// مشاركة نص نتيجة عبر ورقة مشاركة النظام. لا تُستخدم أبدًا لكلمات
/// المرور المولّدة — تلك نسخ فقط وبقرار المستخدم.
void shareToolText(String text) {
  Haptics.selectionClick();
  Share.share(text);
}

/// أزرار نسخ/مشاركة النتيجة بشكل واحد في كل الأدوات.
class _ResultActions extends StatelessWidget {
  const _ResultActions({
    required this.accent,
    required this.copyText,
    required this.shareable,
  });

  final Color accent;
  final String copyText;
  final bool shareable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = ThalabPalette.readable(context, accent);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        TextButton.icon(
          onPressed: () => copyWithToast(context, copyText),
          icon: Icon(Icons.copy_rounded, size: 16, color: color),
          label: Text(l10n.commonCopy, style: TextStyle(color: color)),
        ),
        if (shareable)
          TextButton.icon(
            onPressed: () => shareToolText(copyText),
            icon: Icon(Icons.share_rounded, size: 16, color: color),
            label: Text(l10n.commonShare, style: TextStyle(color: color)),
          ),
      ],
    );
  }
}

/// بطاقة نتيجة الأداة: كارت ركن مؤكّد بلون الأداة نفسه،
/// فاتح عاجي وليلي دافئ، بلا كتلة داكنة غريبة عن اللوحة.
class ToolResultCard extends StatelessWidget {
  final String title;
  final String value;
  final String? sub;
  final String? copyText;

  /// إظهار زر مشاركة بجانب النسخ (يُعطَّل صراحةً لما لا يصح مشاركته).
  final bool shareable;
  final double valueSize;
  final Color accent;

  const ToolResultCard({
    super.key,
    required this.title,
    required this.value,
    this.sub,
    this.copyText,
    this.shareable = true,
    this.valueSize = 24,
    this.accent = MoreCornerColors.settings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      decoration: moreCornerCardDecoration(
        context,
        accent: accent,
        emphasized: true,
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.bodySm,
              fontWeight: ThalabType.medium,
            ),
          ),
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            label: '$title: $value',
            child: AnimatedSwitcher(
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              switchInCurve: ThalabMotion.enter,
              child: SelectableText(
                value,
                key: ValueKey(value),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ThalabPalette.readable(context, accent),
                  fontSize: valueSize,
                  fontWeight: ThalabType.heavy,
                  height: 1.3,
                ),
              ),
            ),
          ),
          if (sub != null && sub!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              sub!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: ThalabType.bodySm,
                height: ThalabType.captionLineHeight,
              ),
            ),
          ],
          if (copyText != null)
            _ResultActions(
              accent: accent,
              copyText: copyText!,
              shareable: shareable,
            )
          else
            const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// بطاقة نتيجة مميزة (عمرك الآن): نفس كارت النتيجة بتأكيد
/// لوني أقوى، بلا تدرّج منفصل عن لغة الأركان.
class ToolGradientCard extends StatelessWidget {
  final String title;
  final String value;
  final String? sub;
  final String? copyText;
  final Color accent;
  const ToolGradientCard({
    super.key,
    required this.title,
    required this.value,
    this.sub,
    this.copyText,
    this.accent = MoreCornerColors.age,
  });

  @override
  Widget build(BuildContext context) {
    return ToolResultCard(
      title: title,
      value: value,
      sub: sub,
      copyText: copyText,
      valueSize: 26,
      accent: accent,
    );
  }
}

/// نص مساعد صغير تحت الأدوات.
class ToolHint extends StatelessWidget {
  final String text;
  const ToolHint(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: ThalabPalette.muted(context),
          fontSize: ThalabType.caption,
          height: 1.5,
        ),
      ),
    );
  }
}
