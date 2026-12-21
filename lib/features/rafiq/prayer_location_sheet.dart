// material_ui migration is blocked: google_fonts and flutter_localizations still
// return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/location_places.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'prayer_times_ui.dart';

/// ورقة اختيار موقع المواقيت: إفصاح مصدر الموقع الحالي، GPS بأخطاء
/// دقيقة داخل الورقة، أماكن محفوظة (نجوم مدن + حفظ نقطة GPS الحالية)،
/// وبحث مدن أوفلاين يتجاهل التشكيل والهمزات.
///
/// كانت: بحث `contains` خامًا يفشل مع «الاسكندريه/عمان/مكه»، وزر GPS
/// يغلق الورقة فورًا فلا يرى المستخدم إلا SnackBar عامًا (أو لا شيء
/// إطلاقًا بعد تحذير «الخدمة غير مفعّلة» الأول)، ولا أماكن محفوظة،
/// ولا إفصاح داخل الورقة عن مصدر الموقع الحالي.

Future<void> showPrayerLocationSheet({
  required BuildContext context,
  required String currentLabel,
  required Color cardBg,
  required Color innerBg,
  required Color textColor,
  required Future<GpsOutcome> Function() onUseGps,
  required Future<void> Function(OfflineCityPreset city) onPickCity,
  required Future<void> Function(SavedPlace place) onPickSavedPlace,
  LocationSource currentSource = LocationSource.fallback,
  double? currentLat,
  double? currentLng,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: cardBg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _PrayerLocationSheet(
      currentLabel: currentLabel,
      currentSource: currentSource,
      currentLat: currentLat,
      currentLng: currentLng,
      innerBg: innerBg,
      textColor: textColor,
      onUseGps: onUseGps,
      onPickCity: onPickCity,
      onPickSavedPlace: onPickSavedPlace,
    ),
  );
}

class _PrayerLocationSheet extends StatefulWidget {
  final String currentLabel;
  final LocationSource currentSource;
  final double? currentLat;
  final double? currentLng;
  final Color innerBg;
  final Color textColor;
  final Future<GpsOutcome> Function() onUseGps;
  final Future<void> Function(OfflineCityPreset city) onPickCity;
  final Future<void> Function(SavedPlace place) onPickSavedPlace;

  const _PrayerLocationSheet({
    required this.currentLabel,
    required this.currentSource,
    required this.currentLat,
    required this.currentLng,
    required this.innerBg,
    required this.textColor,
    required this.onUseGps,
    required this.onPickCity,
    required this.onPickSavedPlace,
  });

  @override
  State<_PrayerLocationSheet> createState() => _PrayerLocationSheetState();
}

class _PrayerLocationSheetState extends State<_PrayerLocationSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  List<SavedPlace> _savedPlaces = const <SavedPlace>[];
  bool _gpsBusy = false;
  GpsOutcome? _gpsError;
  bool _placesFull = false;

  @override
  void initState() {
    super.initState();
    _loadSavedPlaces();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedPlaces() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _savedPlaces = decodeSavedPlaces(prefs.getString(savedPlacesKey)),
    );
  }

  Future<void> _persistSavedPlaces(List<SavedPlace> places) async {
    setState(() => _savedPlaces = places);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(savedPlacesKey, encodeSavedPlaces(places));
  }

  Future<void> _toggleStar(OfflineCityPreset city) async {
    final place = SavedPlace(
      // التسمية المحفوظة عربية قانونية دائمًا؛ العرض يوطّنها.
      label: city.labelAr,
      lat: city.lat,
      lng: city.lng,
    );
    final (next, nowSaved) = toggleSavedPlace(_savedPlaces, place);
    setState(() => _placesFull = nowSaved == null);
    if (nowSaved != null) await _persistSavedPlaces(next);
  }

  Future<void> _saveCurrentGpsPlace() async {
    final lat = widget.currentLat;
    final lng = widget.currentLng;
    if (lat == null || lng == null) return;
    final place = SavedPlace(
      label: stripCoordsSuffix(widget.currentLabel),
      lat: lat,
      lng: lng,
      fromGps: true,
    );
    final (next, added) = addSavedPlace(_savedPlaces, place);
    setState(
      () => _placesFull = !added && !isPlaceSaved(_savedPlaces, lat, lng),
    );
    if (added) await _persistSavedPlaces(next);
  }

  Future<void> _runGps() async {
    if (_gpsBusy) return;
    setState(() {
      _gpsBusy = true;
      _gpsError = null;
    });
    final outcome = await widget.onUseGps();
    if (!mounted) return;
    if (outcome == GpsOutcome.success) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _gpsBusy = false;
      _gpsError = outcome;
    });
  }

  bool _isCitySelected(OfflineCityPreset city) {
    if (widget.currentSource != LocationSource.manual) return false;
    // تسمية القبلة القديمة اسم المدينة وحده بلا بلد.
    return widget.currentLabel == city.labelAr ||
        widget.currentLabel == city.name ||
        widget.currentLabel == '${city.nameEn}, ${city.countryEn}' ||
        widget.currentLabel == city.nameEn;
  }

  bool _isSavedSelected(SavedPlace place) {
    if (widget.currentSource == LocationSource.fallback) return false;
    final lat = widget.currentLat;
    final lng = widget.currentLng;
    if (lat == null || lng == null) return false;
    return roundCoord3(lat) == place.lat && roundCoord3(lng) == place.lng;
  }

  String _gpsErrorText(AppLocalizations l10n, GpsOutcome outcome) {
    switch (outcome) {
      case GpsOutcome.serviceDisabled:
        return l10n.locGpsServiceOff;
      case GpsOutcome.permissionDenied:
        return l10n.locGpsDenied;
      case GpsOutcome.permissionDeniedForever:
        return l10n.locGpsDeniedForever;
      case GpsOutcome.failed:
      case GpsOutcome.success:
        return l10n.locGpsFailed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final filteredCities = offlineCityPresets
        .where(
          (c) => cityMatchesQuery(
            c.name,
            c.country,
            _query,
            nameEn: c.nameEn,
            countryEn: c.countryEn,
          ),
        )
        .toList();
    final filteredSaved = _savedPlaces
        .where(
          (p) =>
              cityMatchesQuery(p.label, '', _query) ||
              cityMatchesQuery(
                '',
                '',
                _query,
                nameEn: resolveLocationLabel(l10n, p.label),
              ),
        )
        .toList();
    final canSaveCurrent =
        widget.currentSource == LocationSource.gps &&
        widget.currentLat != null &&
        widget.currentLng != null &&
        !isPlaceSaved(_savedPlaces, widget.currentLat!, widget.currentLng!);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.92,
      minChildSize: 0.45,
      builder: (_, scrollController) => Padding(
        // لوحة المفاتيح لا تبتلع الورقة ولا تفيض بها عند البحث.
        padding: EdgeInsets.fromLTRB(
          18,
          16,
          18,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        // قائمة واحدة بمتحكم السحب نفسه: لا فيض عمودي على شاشة صغيرة
        // أو مع بانر خطأ/لوحة مفاتيح، والسحب يوسّع الورقة ثم يمرّر.
        child: ListView(
          controller: scrollController,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    l10n.locSheetTitle,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: widget.textColor,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonClose,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _currentLocationCard(l10n),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: ThalabPalette.accent(context),
                foregroundColor: ThalabTheme.onAccent,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _gpsBusy ? null : _runGps,
              icon: _gpsBusy && !ThalabMotion.reduced(context)
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    )
                  : const Icon(Icons.my_location_rounded),
              label: AnimatedSwitcher(
                duration: ThalabMotion.effective(context, ThalabMotion.press),
                child: Text(
                  _gpsBusy ? l10n.locGpsWorking : l10n.locUseGps,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  key: ValueKey<bool>(_gpsBusy),
                ),
              ),
            ),
            if (_gpsError != null) ...[
              const SizedBox(height: 10),
              _gpsErrorBanner(l10n, _gpsError!),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: l10n.locSearchHint,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: ThalabPalette.readable(
                    context,
                    ThalabPalette.accent(context),
                  ),
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.locSearchClear,
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
                filled: true,
                fillColor: widget.innerBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) => setState(() => _query = val),
            ),
            if (_placesFull) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  l10n.locPlacesFull,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: ThalabPalette.readable(
                      context,
                      ThalabPalette.accent(context),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (filteredCities.isEmpty && filteredSaved.isEmpty)
              SizedBox(
                height: 240,
                child: FoxEmptyState(
                  mood: FoxMood.sleepy,
                  title: l10n.locEmptyTitle(_query.trim()),
                  subtitle: l10n.locEmptySubtitle,
                ),
              )
            else ...[
              if (filteredSaved.isNotEmpty || canSaveCurrent) ...[
                _sectionTitle(l10n.locSavedPlaces),
                for (final place in filteredSaved) ...[
                  _savedPlaceTile(l10n, place),
                  const SizedBox(height: 6),
                ],
                if (canSaveCurrent)
                  OutlinedButton.icon(
                    onPressed: _saveCurrentGpsPlace,
                    icon: const Icon(Icons.bookmark_add_rounded),
                    label: Text(l10n.locSaveCurrent),
                  ),
                const SizedBox(height: 8),
              ],
              for (final city in filteredCities) ...[
                _cityTile(l10n, city),
                const SizedBox(height: 6),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.bold,
        color: widget.textColor,
      ),
    ),
  );

  Widget _currentLocationCard(AppLocalizations l10n) {
    final displayLabel = resolveLocationLabel(l10n, widget.currentLabel);
    final source = widget.currentSource;
    final sourceText = switch (source) {
      LocationSource.gps => l10n.locSourceGps,
      LocationSource.manual => l10n.locSourceManual,
      LocationSource.fallback => l10n.locSourceFallback,
    };
    final icon = switch (source) {
      LocationSource.gps => Icons.my_location_rounded,
      LocationSource.manual => Icons.location_city_rounded,
      LocationSource.fallback => Icons.warning_amber_rounded,
    };
    final accent = source == LocationSource.fallback
        ? Colors.amber.shade700
        : ThalabPalette.readable(context, ThalabPalette.accent(context));
    return Semantics(
      label: '${l10n.locCurrentLabel(displayLabel)}. $sourceText',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.locCurrentLabel(displayLabel),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: widget.textColor,
                    ),
                  ),
                  Text(
                    sourceText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gpsErrorBanner(AppLocalizations l10n, GpsOutcome outcome) {
    final settingsAction = switch (outcome) {
      GpsOutcome.serviceDisabled => (
        label: l10n.locOpenLocationSettings,
        onPressed: () => Geolocator.openLocationSettings(),
      ),
      GpsOutcome.permissionDeniedForever => (
        label: l10n.locOpenAppSettings,
        onPressed: () => Geolocator.openAppSettings(),
      ),
      _ => null,
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              Icons.location_off_rounded,
              color: Colors.red.shade400,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _gpsErrorText(l10n, outcome),
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
            if (settingsAction != null)
              TextButton(
                onPressed: settingsAction.onPressed,
                child: Text(settingsAction.label),
              ),
          ],
        ),
      ),
    );
  }

  Widget _savedPlaceTile(AppLocalizations l10n, SavedPlace place) {
    final displayLabel = resolveLocationLabel(l10n, place.label);
    final isSelected = _isSavedSelected(place);
    return Semantics(
      button: true,
      selected: isSelected,
      label: displayLabel,
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        tileColor: isSelected
            ? ThalabPalette.accent(context).withValues(alpha: 0.12)
            : widget.innerBg,
        leading: Icon(
          place.fromGps ? Icons.my_location_rounded : Icons.bookmark_rounded,
          color: ThalabPalette.readable(context, ThalabPalette.accent(context)),
        ),
        title: Text(
          displayLabel,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isSelected
                ? ThalabPalette.readable(context, ThalabPalette.accent(context))
                : widget.textColor,
          ),
        ),
        subtitle: Text(
          place.fromGps ? l10n.locSavedFromGps : l10n.locSavedFromCity,
          style: const TextStyle(fontSize: 11),
        ),
        trailing: IconButton(
          tooltip: l10n.locStarRemove(displayLabel),
          icon: Icon(
            Icons.star_rounded,
            color: ThalabPalette.readable(
              context,
              ThalabPalette.accent(context),
            ),
          ),
          onPressed: () async {
            setState(() => _placesFull = false);
            await _persistSavedPlaces(removeSavedPlace(_savedPlaces, place));
          },
        ),
        onTap: () async {
          Navigator.pop(context);
          await widget.onPickSavedPlace(place);
        },
      ),
    );
  }

  Widget _cityTile(AppLocalizations l10n, OfflineCityPreset city) {
    final fullLabel = city.labelFor(l10n);
    final isSelected = _isCitySelected(city);
    final isSaved = isPlaceSaved(_savedPlaces, city.lat, city.lng);
    return Semantics(
      button: true,
      selected: isSelected,
      label: fullLabel,
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        tileColor: isSelected
            ? ThalabPalette.accent(context).withValues(alpha: 0.12)
            : widget.innerBg,
        leading: Icon(
          Icons.location_city_rounded,
          color: isSelected
              ? ThalabPalette.readable(context, ThalabPalette.accent(context))
              : thalabMuted(context),
        ),
        title: Text(
          fullLabel,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isSelected
                ? ThalabPalette.readable(context, ThalabPalette.accent(context))
                : widget.textColor,
          ),
        ),
        subtitle: Text(
          l10n.locOfflineCoords(
            city.lat.toStringAsFixed(2),
            city.lng.toStringAsFixed(2),
          ),
          style: const TextStyle(fontSize: 11),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected)
              Icon(
                Icons.check_circle_rounded,
                color: ThalabPalette.readable(
                  context,
                  ThalabPalette.accent(context),
                ),
              ),
            IconButton(
              tooltip: isSaved
                  ? l10n.locStarRemove(fullLabel)
                  : l10n.locStarAdd(fullLabel),
              icon: Icon(
                isSaved ? Icons.star_rounded : Icons.star_border_rounded,
                color: isSaved
                    ? ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      )
                    : thalabMuted(context),
              ),
              onPressed: () => _toggleStar(city),
            ),
          ],
        ),
        onTap: () async {
          Navigator.pop(context);
          await widget.onPickCity(city);
        },
      ),
    );
  }
}
