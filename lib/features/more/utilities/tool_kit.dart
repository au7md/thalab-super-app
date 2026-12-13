// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';

/// حقل إدخال موحّد لكل الأدوات.
InputDecoration toolInput(
  BuildContext context,
  String label, {
  String? hint,
  String? suffix,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    suffixText: suffix,
    filled: true,
    fillColor: Theme.of(context).cardColor,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
  );
}

/// نسخ نص للحافظة مع تنبيه.
void copyWithToast(
  BuildContext context,
  String text, {
  String message = 'تم النسخ ✓',
}) {
  Clipboard.setData(ClipboardData(text: text));
  Haptics.lightImpact();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
}

/// بطاقة النتيجة الداكنة المشتركة.
class ToolResultCard extends StatelessWidget {
  final String title;
  final String value;
  final String? sub;
  final String? copyText;
  final double valueSize;

  const ToolResultCard({
    super.key,
    required this.title,
    required this.value,
    this.sub,
    this.copyText,
    this.valueSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThalabTheme.darkSlate,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 6),
          SelectableText(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ThalabTheme.foxOrange,
              fontSize: valueSize,
              fontWeight: FontWeight.w900,
              height: 1.3,
            ),
          ),
          if (sub != null && sub!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              sub!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
          if (copyText != null) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => copyWithToast(context, copyText!),
              icon: const Icon(
                Icons.copy_rounded,
                size: 16,
                color: Colors.white,
              ),
              label: Text(
                AppLocalizations.of(context).commonCopyResult,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// بطاقة برتقالية متدرجة للنتائج الإيجابية.
class ToolGradientCard extends StatelessWidget {
  final String title;
  final String value;
  final String? sub;
  const ToolGradientCard({
    super.key,
    required this.title,
    required this.value,
    this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final secondary = Theme.of(context).colorScheme.secondary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [primary, secondary]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              height: 1.3,
            ),
          ),
          if (sub != null && sub!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              sub!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// شريط اختيار أوضاع (Chips) بعرض كامل.
class ToolModeSwitch extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const ToolModeSwitch({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: ChoiceChip(
              label: SizedBox(
                width: double.infinity,
                child: Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              selected: selected == i,
              showCheckmark: false,
              selectedColor: ThalabTheme.foxOrange,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: selected == i ? ThalabTheme.onAccent : onSurface,
              ),
              onSelected: (_) {
                Haptics.selectionClick();
                onChanged(i);
              },
            ),
          ),
        ],
      ],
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
          color: thalabMuted(context),
          fontSize: 11.5,
          height: 1.5,
        ),
      ),
    );
  }
}
