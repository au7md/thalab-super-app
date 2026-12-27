part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// خطوة «الموقع واسمي» المعتمدة: الاسم اختياري ضمنيًا بلا
/// ألقاب، والموقع خياران واضحان — اختيار يدوي ببحث ومدن، أو
/// موقعي الحالي — و«التالي» يعتمد المختار فعلًا في المواقيت.
extension _OnboardingAbout on _OnboardingScreenState {
  Widget _locationNamePage(Color muted) {
    final l10n = AppLocalizations.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _foxHead(
            'assets/images/onboarding/fox_read.webp',
            l10n.onboardingTourLocationNameBubble,
          ),
          const SizedBox(height: 16),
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
          const SizedBox(height: 14),
          _locationCard(muted),
        ],
      ),
    );
  }
}
