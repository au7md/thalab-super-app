// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../home_widgets/widget_customization.dart';
import '../../../home_widgets/widget_snapshot_service.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';

/// قاعدة تخصيص الويدجت الأربع داخل إعدادات التطبيق في «المزيد».
///
/// معاينة حية بالأحجام المعتمدة نفسها (صلاة وصوتيات ٤×٢،
/// اختصارات ورمضان ٢×٢)، وكل اختيار يُحفظ ويُدفع فورًا إلى
/// الويدجت الموجودة على الشاشة الرئيسية. الخط يرث خط التطبيق
/// المختار (Cairo/Alexandria/Readex Pro) في المعاينة والإعدادات،
/// والألوان والتباعدات من لغة «لوحة حية» فاتحًا وداكنًا.
class WidgetCustomizationScreen extends StatefulWidget {
  const WidgetCustomizationScreen({super.key});

  @override
  State<WidgetCustomizationScreen> createState() =>
      _WidgetCustomizationScreenState();
}

class _WidgetCustomizationScreenState extends State<WidgetCustomizationScreen> {
  WidgetCustomization _custom = const WidgetCustomization();
  bool _loaded = false;

  /// موضع الاختصار الجاري تعديله: شبكة خيارات واحدة مدمجة
  /// تخدم المواضع الأربعة بدل أربع شبكات كبيرة مكررة.
  int _selectedSlot = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final custom = await WidgetCustomization.load();
    if (!mounted) return;
    setState(() {
      _custom = custom;
      _loaded = true;
    });
  }

  Future<void> _update(WidgetCustomization next) async {
    Haptics.selectionClick();
    setState(() => _custom = next);
    await next.save();
    await WidgetSnapshotService.push();
  }

  Future<void> _reset() async {
    // الرجوع للكحلي المعتمد يمسح كل تخصيص: تأكيد صريح أولًا
    // حتى لا يضيع بلمسة عابرة، ثم الافتراضي المعتمد حرفيًا
    // (كحلي صلب، لمسة برتقالية، حواف 26، خط متوازن، كل
    // العناصر ظاهرة، اختصارات المصحف/الأذكار/المعرض/المزيد).
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.widgetCustomReset),
        content: Text(l10n.widgetCustomResetHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.widgetCustomReset),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Haptics.selectionClick();
    final next = await WidgetCustomization.reset();
    if (!mounted) return;
    setState(() => _custom = next);
    await WidgetSnapshotService.push();
  }

  TextStyle _style(
    BuildContext context,
    double size,
    FontWeight weight,
    Color color, {
    double height = 1.35,
  }) {
    final base = Theme.of(context).textTheme.bodyMedium;
    return (base ?? const TextStyle()).copyWith(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.widgetCustomTitle,
      subtitle: l10n.widgetCustomSub,
      children: [
        _previewCard(context, l10n),
        moreCornerGap,
        _appearanceCard(context, l10n),
        moreCornerGap,
        _prayerCard(context, l10n),
        moreCornerGap,
        _audioCard(context, l10n),
        moreCornerGap,
        _shortcutsCard(context, l10n),
        moreCornerGap,
        MoreCornerCard(
          icon: Icons.restart_alt_rounded,
          accent: MoreCornerColors.settings,
          title: l10n.widgetCustomReset,
          subtitle: l10n.widgetCustomResetHint,
          onTap: _loaded ? _reset : null,
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_rounded,
              size: 18,
              color: ThalabPalette.readable(context, MoreCornerColors.settings),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l10n.widgetCustomApplied,
                textAlign: TextAlign.center,
                style: _style(
                  context,
                  ThalabType.bodySm,
                  ThalabType.semibold,
                  ThalabPalette.muted(context),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _sectionCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.settings,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MoreCornerIcon(
                icon: icon,
                accent: MoreCornerColors.settings,
                size: 42,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: _style(
                    context,
                    ThalabType.bodyLg,
                    ThalabType.heavy,
                    ThalabPalette.text(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _choiceRow({
    required BuildContext context,
    required String title,
    required List<(String, String)> options,
    required String selected,
    required ValueChanged<String> onSelected,
    Map<String, Color> dots = const {},
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: _style(
            context,
            ThalabType.body,
            ThalabType.bold,
            ThalabPalette.text(context),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in options)
              _choiceChip(
                context: context,
                label: option.$2,
                selected: option.$1 == selected,
                dot: dots[option.$1],
                onTap: _loaded ? () => onSelected(option.$1) : null,
              ),
          ],
        ),
      ],
    );
  }

  Widget _choiceChip({
    required BuildContext context,
    required String label,
    required bool selected,
    required VoidCallback? onTap,
    Color? dot,
    IconData? icon,
    bool enabled = true,
  }) {
    final dark = ThalabPalette.isDark(context);
    final accent = moreCornerReadable(context, MoreCornerColors.settings);
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled && onTap != null,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: enabled ? onTap : null,
          child: Opacity(
            opacity: enabled ? 1 : 0.38,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? accent.withValues(alpha: dark ? 0.28 : 0.16)
                    : ThalabPalette.card(context),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected ? accent : ThalabPalette.border(context),
                  width: selected ? 1.6 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dot != null) ...[
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ThalabPalette.border(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: accent),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: _style(
                      context,
                      ThalabType.bodySm,
                      selected ? ThalabType.heavy : ThalabType.semibold,
                      ThalabPalette.text(context),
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

  Widget _switchRow({
    required BuildContext context,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 52,
      title: Text(
        title,
        style: _style(
          context,
          ThalabType.body,
          ThalabType.semibold,
          ThalabPalette.text(context),
        ),
      ),
      value: value,
      onChanged: _loaded ? onChanged : null,
    );
  }

  Widget _appearanceCard(BuildContext context, AppLocalizations l10n) {
    return _sectionCard(
      context: context,
      icon: Icons.widgets_rounded,
      title: l10n.settingsWidgetsTitle,
      children: [
        _choiceRow(
          context: context,
          title: l10n.widgetCustomSurface,
          options: [
            ('navy', l10n.widgetCustomSurfaceNavy),
            ('light', l10n.widgetCustomSurfaceLight),
            ('dark', l10n.widgetCustomSurfaceDark),
          ],
          selected: _custom.surface,
          onSelected: (value) => _update(_custom.copyWith(surface: value)),
        ),
        const SizedBox(height: 16),
        _choiceRow(
          context: context,
          title: l10n.widgetCustomOpacity,
          options: [
            ('solid', l10n.widgetCustomOpacitySolid),
            ('soft', l10n.widgetCustomOpacitySoft),
            ('translucent', l10n.widgetCustomOpacityTranslucent),
          ],
          selected: _custom.opacity,
          onSelected: (value) => _update(_custom.copyWith(opacity: value)),
        ),
        const SizedBox(height: 16),
        _choiceRow(
          context: context,
          title: l10n.widgetCustomAccent,
          options: [
            ('orange', l10n.widgetCustomAccentOrange),
            ('gold', l10n.widgetCustomAccentGold),
            ('teal', l10n.widgetCustomAccentTeal),
            ('blue', l10n.widgetCustomAccentBlue),
            ('rose', l10n.widgetCustomAccentRose),
            ('purple', l10n.widgetCustomAccentPurple),
          ],
          selected: _custom.accent,
          dots: const {
            'orange': Color(0xFFF2A65A),
            'gold': Color(0xFFE7B958),
            'teal': Color(0xFF39C2A5),
            'blue': Color(0xFF6EA8FE),
            'rose': Color(0xFFF28BA8),
            'purple': Color(0xFFB79CFF),
          },
          onSelected: (value) => _update(_custom.copyWith(accent: value)),
        ),
        const SizedBox(height: 16),
        _choiceRow(
          context: context,
          title: l10n.widgetCustomRadius,
          options: [
            ('compact', l10n.widgetCustomRadiusCompact),
            ('balanced', l10n.widgetCustomRadiusBalanced),
            ('round', l10n.widgetCustomRadiusRound),
          ],
          selected: _custom.radius,
          onSelected: (value) => _update(_custom.copyWith(radius: value)),
        ),
        const SizedBox(height: 16),
        _choiceRow(
          context: context,
          title: l10n.widgetCustomTextSize,
          options: [
            ('compact', l10n.widgetCustomTextCompact),
            ('balanced', l10n.widgetCustomTextBalanced),
            ('large', l10n.widgetCustomTextLarge),
          ],
          selected: _custom.textSize,
          onSelected: (value) => _update(_custom.copyWith(textSize: value)),
        ),
      ],
    );
  }

  Widget _prayerCard(BuildContext context, AppLocalizations l10n) {
    return _sectionCard(
      context: context,
      icon: Icons.mosque_rounded,
      title: l10n.widgetCustomPrayerSection,
      children: [
        _switchRow(
          context: context,
          title: l10n.widgetCustomShowFox,
          value: _custom.showFox,
          onChanged: (value) => _update(_custom.copyWith(showFox: value)),
        ),
        _switchRow(
          context: context,
          title: l10n.widgetCustomShowLocation,
          value: _custom.showLocation,
          onChanged: (value) => _update(_custom.copyWith(showLocation: value)),
        ),
        _switchRow(
          context: context,
          title: l10n.widgetCustomShowHijri,
          value: _custom.showHijri,
          onChanged: (value) => _update(_custom.copyWith(showHijri: value)),
        ),
        _switchRow(
          context: context,
          title: l10n.widgetCustomShowPrayerIcons,
          value: _custom.showPrayerIcons,
          onChanged: (value) =>
              _update(_custom.copyWith(showPrayerIcons: value)),
        ),
        _switchRow(
          context: context,
          title: l10n.widgetCustomCountdownSeconds,
          value: _custom.countdownSeconds,
          onChanged: (value) =>
              _update(_custom.copyWith(countdownSeconds: value)),
        ),
      ],
    );
  }

  Widget _audioCard(BuildContext context, AppLocalizations l10n) {
    return _sectionCard(
      context: context,
      icon: Icons.headphones_rounded,
      title: l10n.widgetCustomAudioSection,
      children: [
        _switchRow(
          context: context,
          title: l10n.widgetCustomShowAudioProgress,
          value: _custom.showAudioProgress,
          onChanged: (value) =>
              _update(_custom.copyWith(showAudioProgress: value)),
        ),
      ],
    );
  }

  String _shortcutLabel(AppLocalizations l10n, String key) => switch (key) {
    'adhkar' => l10n.widgetShortcutAdhkar,
    'gallery' => l10n.widgetShortcutGallery,
    'more' => l10n.widgetShortcutMore,
    'qibla' => l10n.widgetShortcutQibla,
    'calendar' => l10n.widgetShortcutCalendar,
    'qr' => l10n.widgetShortcutQr,
    'music' => l10n.widgetShortcutMusic,
    _ => l10n.widgetShortcutMushaf,
  };

  IconData _shortcutIcon(String key) => switch (key) {
    'adhkar' => Icons.eco_rounded,
    'gallery' => Icons.photo_library_rounded,
    'more' => Icons.grid_view_rounded,
    'qibla' => Icons.explore_rounded,
    'calendar' => Icons.calendar_month_rounded,
    'qr' => Icons.qr_code_2_rounded,
    'music' => Icons.music_note_rounded,
    _ => Icons.menu_book_rounded,
  };

  /// بلاطة اختصار مدمجة واحدة للمواضع والخيارات معًا.
  Widget _shortcutTile({
    required BuildContext context,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback? onTap,
    String? badge,
  }) {
    final dark = ThalabPalette.isDark(context);
    final accent = moreCornerReadable(context, MoreCornerColors.settings);
    return Semantics(
      button: true,
      selected: selected,
      label: badge == null ? label : '$badge · $label',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? accent.withValues(alpha: dark ? 0.28 : 0.16)
                  : ThalabPalette.card(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? accent : ThalabPalette.border(context),
                width: selected ? 1.8 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 19, color: accent),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: _style(
                      context,
                      11.5,
                      selected ? ThalabType.heavy : ThalabType.semibold,
                      ThalabPalette.text(context),
                    ),
                  ),
                ),
                if (badge != null)
                  Text(
                    badge,
                    maxLines: 1,
                    style: _style(
                      context,
                      9.5,
                      ThalabType.bold,
                      ThalabPalette.muted(context),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcutsCard(BuildContext context, AppLocalizations l10n) {
    final slotTitles = [
      l10n.widgetCustomShortcutFirst,
      l10n.widgetCustomShortcutSecond,
      l10n.widgetCustomShortcutThird,
      l10n.widgetCustomShortcutFourth,
    ];
    return _sectionCard(
      context: context,
      icon: Icons.grid_view_rounded,
      title: l10n.widgetCustomShortcutsSection,
      children: [
        _switchRow(
          context: context,
          title: l10n.widgetCustomShowShortcutLabels,
          value: _custom.showShortcutLabels,
          onChanged: (value) =>
              _update(_custom.copyWith(showShortcutLabels: value)),
        ),
        const SizedBox(height: 6),
        // المواضع الأربعة الحالية في صف واحد: اضغط موضعًا ثم
        // اختر له من الشبكة المدمجة تحته، واختيار مستعمَل في
        // موضع آخر يبدّل بينهما بدل تعطيله.
        Row(
          children: [
            for (var slot = 0; slot < 4; slot++) ...[
              Expanded(
                child: _shortcutTile(
                  context: context,
                  label: _shortcutLabel(l10n, _custom.shortcuts[slot]),
                  icon: _shortcutIcon(_custom.shortcuts[slot]),
                  badge: slotTitles[slot],
                  selected: _selectedSlot == slot,
                  onTap: () => setState(() => _selectedSlot = slot),
                ),
              ),
              if (slot != 3) const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 1.35,
          children: [
            for (final option in WidgetCustomization.shortcutOptions)
              _shortcutTile(
                context: context,
                label: _shortcutLabel(l10n, option),
                icon: _shortcutIcon(option),
                selected: _custom.shortcuts[_selectedSlot] == option,
                onTap: _loaded
                    ? () {
                        final next = [..._custom.shortcuts];
                        final other = next.indexOf(option);
                        if (other >= 0 && other != _selectedSlot) {
                          next[other] = next[_selectedSlot];
                        }
                        next[_selectedSlot] = option;
                        _update(
                          _custom.copyWith(
                            shortcuts: WidgetCustomization.normalizeShortcuts(
                              next,
                            ),
                          ),
                        );
                      }
                    : null,
              ),
          ],
        ),
      ],
    );
  }

  BoxDecoration _widgetDecoration() {
    final palette = _custom.palette;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: AlignmentDirectional.topEnd,
        end: AlignmentDirectional.bottomStart,
        colors: [
          palette.start.withValues(alpha: _custom.surfaceAlpha),
          palette.end.withValues(alpha: _custom.surfaceAlpha),
        ],
      ),
      borderRadius: BorderRadius.circular(_custom.radiusDp),
      border: Border.all(color: palette.border),
    );
  }

  TextStyle _previewStyle(
    BuildContext context,
    double size,
    FontWeight weight,
    Color color, {
    double height = 1.25,
  }) {
    return _style(
      context,
      size * _custom.textScale,
      weight,
      color,
      height: height,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  }

  Widget _previewCard(BuildContext context, AppLocalizations l10n) {
    return _sectionCard(
      context: context,
      icon: Icons.preview_rounded,
      title: l10n.widgetCustomPreview,
      children: [
        Text(
          l10n.widgetCustomPreviewHint,
          style: _style(
            context,
            ThalabType.bodySm,
            ThalabType.semibold,
            ThalabPalette.muted(context),
          ),
        ),
        const SizedBox(height: 12),
        _prayerPreview(context, l10n),
        const SizedBox(height: 10),
        _audioPreview(context, l10n),
        const SizedBox(height: 10),
        Center(
          child: SizedBox(width: 248, child: _shortcutsPreview(context, l10n)),
        ),
      ],
    );
  }

  Widget _toolButton(BuildContext context, IconData icon) {
    final palette = _custom.palette;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(color: palette.tool, shape: BoxShape.circle),
      child: Icon(icon, size: 17, color: palette.ink),
    );
  }

  Widget _prayerPreview(BuildContext context, AppLocalizations l10n) {
    final palette = _custom.palette;
    final times = l10n.widgetPreviewPrayerTimes.split('|');
    final prayers = [
      (Icons.nightlight_round, l10n.prayerFajr, times[0]),
      (Icons.wb_twilight_rounded, l10n.prayerSunrise, times[1]),
      (Icons.wb_sunny_rounded, l10n.prayerDhuhr, times[2]),
      (Icons.wb_sunny_outlined, l10n.prayerAsr, times[3]),
      (Icons.wb_twilight_rounded, l10n.prayerMaghrib, times[4]),
      (Icons.dark_mode_rounded, l10n.prayerIsha, times[5]),
    ];
    return Container(
      constraints: const BoxConstraints(minHeight: 178),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: _widgetDecoration(),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (_custom.showFox) ...[
                          Image.asset(
                            foxTransparentAsset,
                            width: 34,
                            height: 34,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(width: 7),
                        ],
                        Flexible(
                          child: Text(
                            l10n.widgetPreviewNext,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _previewStyle(
                              context,
                              16,
                              FontWeight.w600,
                              palette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _custom.countdownSeconds ? '5:25:44' : '5:26',
                        maxLines: 1,
                        style: _previewStyle(
                          context,
                          42,
                          FontWeight.w700,
                          palette.ink,
                          height: 1.12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _toolButton(context, Icons.notifications_none_rounded),
                      const SizedBox(width: 8),
                      _toolButton(context, Icons.refresh_rounded),
                    ],
                  ),
                  if (_custom.showLocation) ...[
                    const SizedBox(height: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: palette.muted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l10n.widgetPreviewLocation,
                          maxLines: 1,
                          style: _previewStyle(
                            context,
                            14,
                            FontWeight.w600,
                            palette.ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_custom.showHijri) ...[
                    const SizedBox(height: 3),
                    Text(
                      l10n.widgetPreviewHijri,
                      maxLines: 1,
                      style: _previewStyle(
                        context,
                        13,
                        FontWeight.w400,
                        palette.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < prayers.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(2, 7, 2, 6),
                    decoration: BoxDecoration(
                      color: i == 0 ? palette.highlight : palette.cell,
                      borderRadius: BorderRadius.circular(16),
                      border: i == 0
                          ? Border.all(color: palette.border, width: 1.5)
                          : null,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_custom.showPrayerIcons)
                          Icon(
                            prayers[i].$1,
                            size: 16,
                            color: i == 0 ? _custom.accentColor : palette.ink,
                          ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            prayers[i].$2,
                            maxLines: 1,
                            style: _previewStyle(
                              context,
                              12.5,
                              FontWeight.w600,
                              palette.ink,
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            prayers[i].$3,
                            maxLines: 1,
                            style: _previewStyle(
                              context,
                              13,
                              FontWeight.w700,
                              palette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _audioPreview(BuildContext context, AppLocalizations l10n) {
    final palette = _custom.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 80),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: _widgetDecoration(),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: palette.circle,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(Icons.music_note_rounded, size: 20, color: palette.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.widgetPreviewTrack,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _previewStyle(
                    context,
                    16,
                    FontWeight.w700,
                    palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.widgetPreviewArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _previewStyle(
                    context,
                    12.5,
                    FontWeight.w400,
                    palette.muted,
                  ),
                ),
                if (_custom.showAudioProgress) ...[
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: 0.38,
                      minHeight: 5,
                      backgroundColor: palette.track,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _custom.accentColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.skip_previous_rounded, size: 18, color: palette.ink),
          const SizedBox(width: 10),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _custom.accentColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.play_arrow_rounded,
              size: 20,
              color: _custom.onAccent,
            ),
          ),
          const SizedBox(width: 10),
          Icon(Icons.skip_next_rounded, size: 18, color: palette.ink),
        ],
      ),
    );
  }

  Widget _shortcutsPreview(BuildContext context, AppLocalizations l10n) {
    final palette = _custom.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 178),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: _widgetDecoration(),
      child: Column(
        children: [
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 10),
            Expanded(
              child: Row(
                children: [
                  for (var col = 0; col < 2; col++) ...[
                    if (col > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: palette.circle,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _shortcutIcon(_custom.shortcuts[row * 2 + col]),
                              size: 20,
                              color: palette.ink,
                            ),
                          ),
                          if (_custom.showShortcutLabels) ...[
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _shortcutLabel(
                                  l10n,
                                  _custom.shortcuts[row * 2 + col],
                                ),
                                maxLines: 1,
                                style: _previewStyle(
                                  context,
                                  12,
                                  FontWeight.w600,
                                  palette.ink,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
