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
    return _scrollPage(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _foxHead(
            'assets/images/onboarding/fox_read.webp',
            l10n.onboardingTourLocationNameBubble,
          ),
          const SizedBox(height: 16),
          _nameCard(l10n, muted),
          const SizedBox(height: 14),
          _locationCard(muted),
        ],
      ),
    );
  }

  /// بطاقة الاسم: إطار مميز متناسق مع التطبيق، أيقونة وعنوان
  /// واضح، حالة تركيز حية تكبر الإطار وتضيئه، ومعاينة ترحيب
  /// فورية بالاسم أثناء الكتابة تنعكس فعلًا تحت الحقل.
  Widget _nameCard(AppLocalizations l10n, Color muted) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    const accent = Color(0xFFC96F2E);
    return StatefulBuilder(
      builder: (context, setCardState) {
        final name = _name.text.trim();
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: dark
                  ? const [Color(0xFF232D4A), Color(0xFF1E2842)]
                  : const [Color(0xFFFFF3E2), Color(0xFFFFFDF8)],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: accent.withValues(alpha: _nameFocused ? 0.95 : 0.45),
              width: _nameFocused ? 2.0 : 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: _nameFocused ? 0.22 : 0.08),
                blurRadius: _nameFocused ? 18 : 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [Color(0xFFE8930C), Color(0xFFB45309)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      l10n.onboardingNameTitle,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: dark ? FoxBrand.nightInk : FoxBrand.charcoal,
                      ),
                    ),
                  ),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: name.isEmpty ? 0 : 1,
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF2E7D5B),
                      size: 22,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Semantics(
                label: l10n.onboardingTourNameHint,
                textField: true,
                child: Focus(
                  onFocusChange: (focused) =>
                      setCardState(() => _nameFocused = focused),
                  child: TextField(
                    key: const ValueKey('onboarding-name-field'),
                    controller: _name,
                    onChanged: (_) => setState(() => _nameTouched = true),
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.words,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: dark ? FoxBrand.nightInk : FoxBrand.charcoal,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.onboardingTourNameHint,
                      hintStyle: TextStyle(color: muted),
                      filled: true,
                      fillColor: dark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.white.withValues(alpha: 0.92),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: accent.withValues(alpha: 0.45),
                          width: 1.4,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                          color: accent.withValues(alpha: 0.45),
                          width: 1.4,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(
                          color: accent,
                          width: 2.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 11),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: Align(
                  key: ValueKey(name),
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    name.isEmpty
                        ? l10n.onboardingNameGreetingEmpty
                        : l10n.onboardingNameGreeting(name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: name.isEmpty
                          ? muted
                          : (dark
                                ? const Color(0xFFF5B971)
                                : const Color(0xFF9A4A08)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
