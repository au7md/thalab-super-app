// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/fox_mascot.dart';
import '../../../core/haptics.dart';
import '../../../home_widgets/widget_customization.dart';
import '../../../home_widgets/widget_snapshot_service.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';

/// تخصيص الويدجت «قائمة هادئة» المعتمدة (2026-12-26):
/// معاينة ويدجت الصلاة فوق، ثم بطاقة مفاتيحها الخمسة، ثم
/// بطاقة الاختصارات بشبكة اختيار أربعة. كل اختيار يُحفظ
/// ويُدفع فورًا إلى الويدجت الموجودة على الشاشة الرئيسية.
/// قيم المظهر وأسماء الاختصارات المخزنة تبقى كما هي في
/// النموذج واللقطة بلا حذف بيانات، وإن لم تعد لها أدوات هنا.
class WidgetCustomizationScreen extends StatefulWidget {
  const WidgetCustomizationScreen({super.key});

  @override
  State<WidgetCustomizationScreen> createState() =>
      _WidgetCustomizationScreenState();
}

class _WidgetCustomizationScreenState extends State<WidgetCustomizationScreen> {
  WidgetCustomization _custom = const WidgetCustomization();
  bool _loaded = false;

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

  Future<void> _saveChain = Future<void>.value();

  Future<void> _update(WidgetCustomization next) async {
    Haptics.selectionClick();
    setState(() => _custom = next);
    // لمسات سريعة متتالية: الحفظ والدفع بالترتيب نفسه حتى لا
    // يسبق حفظ قديم الأحدث فيرجع اختيار أحمد خطوة للخلف.
    _saveChain = _saveChain.then((_) async {
      await next.save();
      await WidgetSnapshotService.push();
    });
    await _saveChain;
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
      children: [
        _prayerPreview(context, l10n),
        moreCornerGap,
        _prayerCard(context, l10n),
        moreCornerGap,
        _shortcutsCard(context, l10n),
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

  String _shortcutLabel(AppLocalizations l10n, String key) => switch (key) {
    'adhkar' => l10n.widgetShortcutAdhkar,
    'gallery' => l10n.widgetShortcutGallery,
    'more' => l10n.widgetShortcutMore,
    'qibla' => l10n.widgetShortcutQibla,
    'calendar' => l10n.widgetShortcutCalendar,
    'recitations' => l10n.widgetShortcutRecitations,
    'alarm' => l10n.widgetShortcutAlarm,
    'music' => l10n.widgetShortcutMusic,
    _ => l10n.widgetShortcutMushaf,
  };

  IconData _shortcutIcon(String key) => switch (key) {
    'adhkar' => Icons.eco_rounded,
    'gallery' => Icons.photo_library_rounded,
    'more' => Icons.grid_view_rounded,
    'qibla' => Icons.explore_rounded,
    'calendar' => Icons.calendar_month_rounded,
    'recitations' => Icons.headphones_rounded,
    'alarm' => Icons.alarm_rounded,
    'music' => Icons.music_note_rounded,
    _ => Icons.menu_book_rounded,
  };

  /// بلاطة اختصار في شبكة الاختيار: المختار مميز بحدّ وصبغة
  /// وعلامة ✓.
  Widget _shortcutTile({
    required BuildContext context,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback? onTap,
  }) {
    final dark = ThalabPalette.isDark(context);
    final accent = moreCornerReadable(context, MoreCornerColors.settings);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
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
            child: Stack(
              children: [
                if (selected)
                  PositionedDirectional(
                    top: 0,
                    end: 2,
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 14,
                      color: accent,
                    ),
                  ),
                Column(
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
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcutsCard(BuildContext context, AppLocalizations l10n) {
    return _sectionCard(
      context: context,
      icon: Icons.grid_view_rounded,
      title: l10n.widgetCustomShortcutsSection,
      children: [
        Text(
          l10n.widgetCustomShortcutsHint,
          style: _style(
            context,
            ThalabType.bodySm,
            ThalabType.semibold,
            ThalabPalette.muted(context),
          ),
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
                selected: _custom.shortcuts.contains(option),
                onTap: _loaded ? () => _pickShortcut(option) : null,
              ),
          ],
        ),
      ],
    );
  }

  /// اختيار الاختصارات: أربعة دائمًا؛ دوس غير المختار فيحل
  /// محل أقدم مختار (FIFO)، ودوس المختار لا يفعل شيئًا.
  void _pickShortcut(String option) {
    if (_custom.shortcuts.contains(option)) return;
    final next = [..._custom.shortcuts.skip(1), option];
    _update(
      _custom.copyWith(shortcuts: WidgetCustomization.normalizeShortcuts(next)),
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
                    Text(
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
                      if (_custom.showFox) ...[
                        const SizedBox(width: 8),
                        Image.asset(
                          foxTransparentAsset,
                          width: 34,
                          height: 34,
                          fit: BoxFit.contain,
                          cacheWidth:
                              (34 * MediaQuery.devicePixelRatioOf(context))
                                  .ceil()
                                  .clamp(1, 512),
                        ),
                      ],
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
}
