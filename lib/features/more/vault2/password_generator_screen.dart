import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/error_log.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import '../utilities/quick_tools_math.dart';

/// مولّد كلمات المرور داخل خزنة الثعلب السرية (خدمة كلمات
/// المرور المستقلة حُذفت 2026-12-26، والمولّد باقٍ في درج
/// الحسابات كما في تصور الخزنة المعتمد). لا يُحفظ شيء.
class PasswordGeneratorScreen extends StatelessWidget {
  const PasswordGeneratorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.quickPasswordTitle,
      subtitle: l10n.moreToolPasswordSubtitle,
      accent: MoreCornerColors.password,
      foxAsset: 'assets/images/onboarding/fox_key.webp',
      children: const [_PasswordGeneratorBody()],
    );
  }
}

/// مولّد كلمات المرور وحده — اتقصّ من quick_tool_bodies.dart زي ما هو،
/// ومحلّل النصوص حُذف نهائيًا بطلب أحمد.

class _PasswordGeneratorBody extends StatefulWidget {
  const _PasswordGeneratorBody();

  @override
  State<_PasswordGeneratorBody> createState() => _PasswordGeneratorBodyState();
}

class _PasswordGeneratorBodyState extends State<_PasswordGeneratorBody> {
  AppLocalizations get l10n => AppLocalizations.of(context);
  double _length = 16;
  bool _upper = true;
  bool _lower = true;
  bool _numbers = true;
  bool _symbols = true;
  bool _noAmbiguous = false;
  String _password = '';
  double _bits = 0;

  Timer? _clipboardClearTimer;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  @override
  void dispose() {
    // مؤقّت مسح الحافظة لا يُلغى هنا قصدًا (كنمط النسخ
    // الاحتياطي): كلمة المرور المنسوخة لازم تتمسح بعد دقيقة
    // حتى لو المستخدم ساب الشاشة قبلها.
    super.dispose();
  }

  /// نسخ مع مسح تلقائي من الحافظة بعد دقيقة إن بقيت كلمة
  /// المرور نفسها فيها (لا نمسح ما نسخه المستخدم بعدها).
  Future<void> _copyPassword() async {
    final copied = _password;
    await Clipboard.setData(ClipboardData(text: copied));
    Haptics.lightImpact();
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              "${l10n.commonCopied} — ${l10n.passwordClipboardClears}",
            ),
          ),
        );
    }
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = Timer(const Duration(seconds: 60), () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == copied) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (e) {
        ErrorLog.instance.record(
          'tools: clipboard read failed',
          StackTrace.current,
          kind: 'tools',
          where: 'tools:clipboard-read',
          errorType: '${e.runtimeType}',
        );
        // حافظة لا تُقرأ: لا نمسح أعمى ما قد يكون نسخًا أحدث.
      }
    });
  }

  void _generate() {
    final sets = passwordSets(
      upper: _upper,
      lower: _lower,
      numbers: _numbers,
      symbols: _symbols,
      noAmbiguous: _noAmbiguous,
    );
    // لا يمكن إطفاء كل المجموعات (انظر _switch) فالقائمة غير فارغة دائمًا،
    // والتوليد بـ Random.secure داخل generatePassword ولا يُحفظ في أي مكان.
    final len = _length.toInt();
    setState(() {
      _password = generatePassword(length: len, sets: sets);
      _bits = passwordEntropyBits(len, [for (final s in sets) s.length]);
    });
  }

  String get _strength {
    if (_bits < 40) return l10n.passwordStrengthWeak;
    if (_bits < 60) return l10n.passwordStrengthMedium;
    if (_bits < 80) return l10n.passwordStrengthStrong;
    return l10n.passwordStrengthVeryStrong;
  }

  Color get _strengthColor {
    if (_bits < 40) return ThalabPalette.accentReadable(context);
    if (_bits < 60) return ThalabPalette.goldDeep;
    return ThalabPalette.sageDeep;
  }

  int get _activeSets =>
      [_upper, _lower, _numbers, _symbols].where((b) => b).length;

  /// كل خيار في كارت ركن مستقل بأيقونته ومفتاحه، بلا التصاق.
  Widget _switch(
    IconData icon,
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    bool isSetSwitch = false,
  }) {
    // آخر مجموعة مفعّلة لا تُطفأ، وإلا ادّعت الواجهة شيئًا وولّدت غيره.
    final locked = isSetSwitch && value && _activeSets == 1;
    return MoreCornerSettingRow(
      icon: icon,
      accent: MoreCornerColors.password,
      title: title,
      trailing: Switch(
        value: value,
        onChanged: locked
            ? null
            : (v) {
                onChanged(v);
                _generate();
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ToolResultCard(
          title: l10n.passwordStrengthTitle(_strength, _bits.round()),
          value: _password,
          valueSize: 20,
          sub: null,
          accent: MoreCornerColors.password,
        ),
        const SizedBox(height: 10),
        Semantics(
          label: l10n.passwordStrengthSemantics(_strength, _bits.round()),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (_bits / 100).clamp(0.0, 1.0)),
              duration: ThalabMotion.effective(context, ThalabMotion.navItem),
              curve: ThalabMotion.enter,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: ThalabPalette.border(context),
                valueColor: AlwaysStoppedAnimation<Color>(
                  ThalabPalette.readable(context, _strengthColor),
                ),
              ),
            ),
          ),
        ),
        moreCornerGap,
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: MoreCornerColors.password,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.lg),
                  ),
                ),
                onPressed: _copyPassword,
                icon: const Icon(Icons.copy_rounded, size: 17),
                label: Text(l10n.commonCopy),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ThalabPalette.readable(
                    context,
                    MoreCornerColors.password,
                  ),
                  side: BorderSide(color: ThalabPalette.border(context)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.lg),
                  ),
                ),
                onPressed: () {
                  Haptics.selectionClick();
                  _generate();
                },
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: Text(l10n.passwordGenerateNew),
              ),
            ),
          ],
        ),
        moreCornerGap,
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.password,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const MoreCornerIcon(
                    icon: Icons.straighten_rounded,
                    accent: MoreCornerColors.password,
                    size: 38,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.passwordLengthLabel(_length.toInt()),
                    style: TextStyle(
                      fontSize: ThalabType.bodyLg,
                      fontWeight: ThalabType.heavy,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                ],
              ),
              Slider(
                value: _length,
                min: 8,
                max: 40,
                divisions: 32,
                activeColor: MoreCornerColors.password,
                label: l10n.passwordLengthChars(_length.toInt()),
                semanticFormatterCallback: (v) =>
                    l10n.passwordLengthSemantics(v.toInt()),
                onChanged: (v) {
                  setState(() => _length = v);
                  _generate();
                },
              ),
            ],
          ),
        ),
        moreCornerGap,
        _switch(
          Icons.format_size_rounded,
          l10n.passwordUpper,
          _upper,
          (v) => _upper = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.text_fields_rounded,
          l10n.passwordLower,
          _lower,
          (v) => _lower = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.pin_rounded,
          l10n.passwordNumbers,
          _numbers,
          (v) => _numbers = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.tag_rounded,
          l10n.passwordSymbols,
          _symbols,
          (v) => _symbols = v,
          isSetSwitch: true,
        ),
        moreCornerGap,
        _switch(
          Icons.visibility_off_rounded,
          l10n.passwordExcludeAmbiguous,
          _noAmbiguous,
          (v) => _noAmbiguous = v,
        ),
        ToolHint(AppLocalizations.of(context).passwordNotStored),
      ],
    );
  }
}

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
