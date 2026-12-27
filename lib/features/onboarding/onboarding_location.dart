part of 'onboarding_screen.dart';

// جزء من نفس مكتبة onboarding_screen.dart، فالدوال دي أعضاء في
// _OnboardingScreenState، والنداءات على `setState` مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// كارت الموقع واختيار المدينة وطريقة تحديد الموقع.
/// اتقصّ من onboarding_screen.dart زي ما هو، بلا أي تغيير.

extension _OnboardingLocation on _OnboardingScreenState {
  /// بطاقة الموقع: اختيار ظاهر يدوي/فعلي، بحث مدينة عند اليدوي،
  /// وزر اعتماد واحد يعكس الاختيار فعليًا في المواقيت.
  Widget _locationCard(Color muted, {VoidCallback? onChanged}) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const green = Color(0xFF5F6B52);
    final query = _citySearch.text.trim();
    final cities = query.isEmpty
        ? offlineCityPresets.take(6).toList()
        : offlineCityPresets
              .where(
                (c) =>
                    c.name.contains(query) ||
                    c.country.contains(query) ||
                    c.nameEn.toLowerCase().contains(query.toLowerCase()),
              )
              .take(8)
              .toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: ThalabRadius.xlAll,
        border: Border.all(
          color: _locationAppliedForChosen
              ? green.withValues(alpha: 0.6)
              : theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ExcludeSemantics(
                child: Text('📍', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.onboardingPermLocationTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.onboardingPermLocationWhy,
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              if (_locationAppliedForChosen)
                const Icon(Icons.check_circle_rounded, color: green, size: 28),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _locationMethodCard(
                  icon: Icons.location_city_rounded,
                  title: l10n.onboardingLocationManual,
                  sub: l10n.onboardingLocationManualSub,
                  selected: _locMethod == _LocationMethod.manual,
                  onTap: () {
                    setState(() => _locMethod = _LocationMethod.manual);
                    onChanged?.call();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _locationMethodCard(
                  icon: Icons.my_location_rounded,
                  title: l10n.onboardingLocationGps,
                  sub: l10n.onboardingLocationGpsSub,
                  selected: _locMethod == _LocationMethod.gps,
                  onTap: () {
                    setState(() => _locMethod = _LocationMethod.gps);
                    onChanged?.call();
                  },
                ),
              ),
            ],
          ),
          if (_locMethod == _LocationMethod.manual) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _citySearch,
              onChanged: (_) {
                setState(() {});
                onChanged?.call();
              },
              decoration: InputDecoration(
                hintText: l10n.onboardingCitySearchHint,
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final w = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final city in cities)
                      SizedBox(width: w, child: _cityTile(city)),
                  ],
                );
              },
            ),
          ],
          if (_locMethod == _LocationMethod.gps) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: ThalabTheme.foxOrange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: ThalabTheme.foxOrange.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.my_location_rounded, color: ThalabTheme.foxOrange),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _locationAppliedForChosen
                          ? _appliedLocationLabel
                          : l10n.onboardingPermLocationWhy,
                      style: const TextStyle(
                        fontWeight: ThalabType.bold,
                        height: 1.5,
                      ),
                    ),
                  ),
                  if (_locationAppliedForChosen)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF3FAE6A),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
            onPressed: _gpsBusy
                ? null
                : () async {
                    await _applyChosenLocation();
                    onChanged?.call();
                  },
            child: _gpsBusy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : Text(
                    _locationAppliedForChosen
                        ? l10n.onboardingLocationApplied(_appliedLocationLabel)
                        : l10n.onboardingLocationApply,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: ThalabType.bold),
                  ),
          ),
        ],
      ),
    );
  }

  /// بلاطة مدينة ثابتة المقاس في شبكة عمودين: أيقونة واسم
  /// وبلد وعلامة اختيار، بدل شرائح متفاوتة العرض عشوائية.
  Widget _cityTile(OfflineCityPreset city, {VoidCallback? onChanged}) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    final selected = city.name == _city.name && city.country == _city.country;
    return PressableScale(
      onTap: () {
        setState(() => _city = city);
        onChanged?.call();
      },
      semanticLabel: city.labelFor(l10n),
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.14)
              : ThalabPalette.background(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? ThalabTheme.foxOrange
                : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.location_on_rounded,
              size: 20,
              color: selected ? ThalabTheme.foxOrange : muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    city.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: ThalabType.bold,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    city.country,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                Icons.check_circle_rounded,
                size: 19,
                color: ThalabTheme.foxOrange,
              ),
          ],
        ),
      ),
    );
  }

  Widget _locationMethodCard({
    required IconData icon,
    required String title,
    required String sub,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final muted = thalabMuted(context);
    return PressableScale(
      onTap: onTap,
      semanticLabel: title,
      selected: selected,
      child: AnimatedContainer(
        duration: ThalabMotion.effective(context, ThalabMotion.navItem),
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? ThalabTheme.foxOrange.withValues(alpha: 0.14)
              : ThalabPalette.background(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? ThalabTheme.foxOrange
                : theme.dividerColor.withValues(alpha: 0.6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: selected ? ThalabTheme.foxOrange : muted,
              size: 22,
            ),
            const SizedBox(height: 7),
            Text(title, style: const TextStyle(fontWeight: ThalabType.bold)),
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(color: muted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  // 4) ملخص المفاتيح ومعاينة التحية والدخول.
}
