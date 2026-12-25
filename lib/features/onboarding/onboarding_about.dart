part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// خطوة الاسم وتبويب الخطوط: الاسم اختياري ضمنيًا بلا ألقاب،
/// والخطوط بأسمائها المرحة المعتمدة وأيقونة لكل خط، والاختيار
/// ينعكس على التطبيق كله فورًا ويُحفظ.
extension _OnboardingAbout on _OnboardingScreenState {
  Widget _nameFontPage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final fonts = [
      (
        ThalabFont.cairo,
        Icons.wb_sunny_rounded,
        l10n.onboardingFontAsil,
        l10n.onboardingFontAsilDesc,
      ),
      (
        ThalabFont.alexandria,
        Icons.waves_rounded,
        l10n.onboardingFontBahr,
        l10n.onboardingFontBahrDesc,
      ),
      (
        ThalabFont.readexPro,
        Icons.eco_rounded,
        l10n.onboardingFontWaraqa,
        l10n.onboardingFontWaraqaDesc,
      ),
    ];
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _foxHead(
            'assets/images/onboarding/fox_read.webp',
            l10n.onboardingTourNameBubble,
          ),
          const SizedBox(height: 18),
          Semantics(
            label: l10n.onboardingTourNameHint,
            textField: true,
            child: TextField(
              controller: _name,
              onChanged: (_) => setState(() => _nameTouched = true),
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: l10n.onboardingTourNameHint,
                filled: true,
                fillColor: dark
                    ? const Color(0xFF1E2842).withValues(alpha: 0.88)
                    : Colors.white.withValues(alpha: 0.88),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: const Color(0xFFB25F22).withValues(alpha: 0.55),
                    width: 1.6,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: const Color(0xFFB25F22).withValues(alpha: 0.55),
                    width: 1.6,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: Color(0xFFC96F2E),
                    width: 1.8,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: dark
                  ? const Color(0xFF18223A).withValues(alpha: 0.58)
                  : const Color(0xFFFFFBF3).withValues(alpha: 0.58),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFC96F2E).withValues(alpha: 0.5),
                width: 1.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.onboardingTourFontsTab,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: ThalabType.heavy,
                    color: Color(0xFFA85A20),
                  ),
                ),
                const SizedBox(height: 10),
                ValueListenableBuilder<ThalabFont>(
                  valueListenable: ThemeController.instance.font,
                  builder: (_, current, __) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < fonts.length; i++) ...[
                        if (i > 0) const SizedBox(width: 9),
                        Expanded(
                          child: _fontCard(
                            fonts[i],
                            selected: current == fonts[i].$1,
                            dark: dark,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ValueListenableBuilder<ThalabFont>(
                  valueListenable: ThemeController.instance.font,
                  builder: (_, current, __) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFC96F2E).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _name.text.trim().isEmpty
                          ? l10n.onboardingTourFontPreview
                          : _name.text.trim(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: current.family,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.onboardingTourFontHint,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: muted, height: 1.7),
          ),
        ],
      ),
    );
  }

  Widget _fontCard(
    (ThalabFont, IconData, String, String) font, {
    required bool selected,
    required bool dark,
  }) {
    return PressableScale(
      onTap: () => ThemeController.instance.setFont(font.$1),
      semanticLabel: font.$3,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        transform: Matrix4.translationValues(0, selected ? -4 : 0, 0),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 11),
        decoration: BoxDecoration(
          color: dark
              ? const Color(0xFF263454).withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? const Color(0xFFC96F2E) : Colors.transparent,
            width: 1.6,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFFA05A1E).withValues(alpha: 0.22),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(font.$2, size: 20, color: const Color(0xFFB25F22)),
            const SizedBox(height: 4),
            Text(
              font.$3,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: ThalabType.heavy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              font.$4,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: thalabMuted(context),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context).appTitle,
              style: TextStyle(
                fontFamily: font.$1.family,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: const Color(0xFFC96F2E),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
