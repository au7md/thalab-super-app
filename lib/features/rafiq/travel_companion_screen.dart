import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/fox_mascot.dart';
import '../../core/location_places.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'prayer_times_ui.dart';
import 'travel_companion.dart';

/// شاشة «رفيق السفر» (R3): رحلات بمحطات من الأماكن المحفوظة
/// ومدن منتقي الموقع القائم، بطاقة يوم سفر واحدة بعدّاد الصلاة
/// القادمة في المحطة النشطة، ومواقيت وقبلة كل محطة. التبديل
/// بين المحطات يدوي صريح — لا تتبّع موقع ولا تبديل صامت.
class TravelCompanionScreen extends StatefulWidget {
  const TravelCompanionScreen({super.key});

  @override
  State<TravelCompanionScreen> createState() => _TravelCompanionScreenState();
}

class _TravelCompanionScreenState extends State<TravelCompanionScreen> {
  List<TravelTrip> _trips = const <TravelTrip>[];
  String? _selectedTripId;
  bool _loading = true;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _load();
    // عدّاد الصلاة القادمة حيّ كل ثانية ما دامت الشاشة ظاهرة.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final trips = await TravelStore.load();
    if (!mounted) return;
    setState(() {
      _trips = trips;
      _selectedTripId ??= trips.isEmpty ? null : trips.first.id;
      _loading = false;
    });
  }

  TravelTrip? get _trip {
    for (final trip in _trips) {
      if (trip.id == _selectedTripId) return trip;
    }
    return _trips.isEmpty ? null : _trips.first;
  }

  Future<void> _saveTrip(TravelTrip trip) async {
    final trips = await TravelStore.upsert(trip);
    if (!mounted) return;
    setState(() {
      _trips = trips;
      _selectedTripId = trip.id;
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _newTrip() async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.travelNewTrip),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.travelTripName,
            hintText: l10n.travelTripNameHint,
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: RafiqV6.purple,
            ),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty || !mounted) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await _saveTrip(TravelTrip(
      id: 'trip-$now',
      name: name,
      createdAtMs: now,
    ));
  }

  Future<void> _deleteTrip(TravelTrip trip) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.travelDeleteTrip),
        content: Text(l10n.travelDeleteTripConfirm(trip.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final trips = await TravelStore.remove(trip.id);
    if (!mounted) return;
    setState(() {
      _trips = trips;
      _selectedTripId = trips.isEmpty ? null : trips.first.id;
    });
  }

  Future<void> _addStop(TravelTrip trip) async {
    final l10n = AppLocalizations.of(context);
    final prefs = await SharedPreferences.getInstance();
    final saved = decodeSavedPlaces(prefs.getString(savedPlacesKey));
    if (!mounted) return;
    final stop = await showModalBottomSheet<TravelStop>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => _StopPickerSheet(savedPlaces: saved),
    );
    if (stop == null || !mounted) return;
    final next = trip.withStop(stop);
    if (next.stops.length == trip.stops.length) {
      _snack(l10n.travelStopExists);
      return;
    }
    await _saveTrip(next);
    _snack(l10n.travelStopAdded(resolveLocationLabel(l10n, stop.label)));
  }

  Future<void> _setArrival(TravelTrip trip, TravelStop stop) async {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
      helpText: l10n.travelSetArrival,
    );
    if (picked == null || !mounted) return;
    final day = '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
    await _saveTrip(trip.copyWith(stops: [
      for (final s in trip.stops)
        s.id == stop.id ? s.copyWith(arrivalDay: day) : s,
    ]));
  }

  String _prayerName(AppLocalizations l10n, String key) => switch (key) {
        'fajr' => l10n.prayerFajr,
        'dhuhr' => l10n.prayerDhuhr,
        'asr' => l10n.prayerAsr,
        'maghrib' => l10n.prayerMaghrib,
        _ => l10n.prayerIsha,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final trip = _trip;
    return Scaffold(
      backgroundColor: RafiqV6.background(context),
      appBar: AppBar(title: Text(l10n.travelTitle)),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: RafiqV6.purple,
        foregroundColor: ThalabTheme.onAccent,
        onPressed: _newTrip,
        icon: const Icon(Icons.add_rounded),
        label: Text(l10n.travelNewTrip),
      ),
      body: V6Entrance(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : trip == null
                  ? FoxEmptyState(
                      mood: FoxMood.studying,
                      title: l10n.travelEmptyTitle,
                      subtitle: l10n.travelEmptySub,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
                      children: [
                        Text(
                          l10n.travelSubtitle,
                          style: TextStyle(
                              color: thalabMuted(context), height: 1.5),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final t in _trips)
                              ChoiceChip(
                                label: Text(t.name),
                                selected: t.id == trip.id,
                                onSelected: (_) =>
                                    setState(() => _selectedTripId = t.id),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                trip.name,
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w900),
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.travelDeleteTrip,
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.redAccent),
                              onPressed: () => _deleteTrip(trip),
                            ),
                          ],
                        ),
                        if (trip.activeStop != null) ...[
                          const SizedBox(height: 8),
                          _dayCard(l10n, trip),
                        ],
                        const SizedBox(height: 16),
                        if (trip.stops.isEmpty)
                          Text(
                            l10n.travelNoStops,
                            style: TextStyle(color: thalabMuted(context)),
                          ),
                        for (var i = 0; i < trip.stops.length; i++)
                          _stopCard(l10n, trip, i),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 52)),
                          onPressed: () => _addStop(trip),
                          icon: const Icon(Icons.add_location_alt_rounded),
                          label: Text(l10n.travelAddStop),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          l10n.travelDeviceTimeNote,
                          style: TextStyle(
                              fontSize: 12,
                              color: thalabMuted(context),
                              height: 1.6),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.travelScholarsNote,
                          style: TextStyle(
                              fontSize: 12,
                              color: thalabMuted(context),
                              height: 1.6),
                        ),
                      ],
                    )),
    );
  }

  Widget _dayCard(AppLocalizations l10n, TravelTrip trip) {
    final stop = trip.activeStop!;
    final next = nextTravelPrayer(stop, DateTime.now());
    final place = resolveLocationLabel(l10n, stop.label);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [RafiqV6.navy, RafiqV6.navyEnd],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flight_rounded, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${l10n.travelDayCard} • $place',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n.travelNextPrayer(
              place,
              _prayerName(l10n, next.prayerKey),
              formatCountdown(next.remaining),
            ),
            style: const TextStyle(color: Colors.white, height: 1.6),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.travelQiblaBearing(stop.qiblaBearing.round()),
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _stopCard(AppLocalizations l10n, TravelTrip trip, int index) {
    final stop = trip.stops[index];
    final isActive = trip.activeStop?.id == stop.id;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final times = travelStopTimes(stop, DateTime.now());
    final rows = <(String, DateTime)>[
      ('fajr', times.fajr),
      ('dhuhr', times.dhuhr),
      ('asr', times.asr),
      ('maghrib', times.maghrib),
      ('isha', times.isha),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? ThalabTheme.darkCardSurface : ThalabTheme.cardSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive
              ? RafiqV6.purple.withValues(alpha: 0.6)
              : (isDark ? ThalabTheme.darkBorder : ThalabTheme.softBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isActive
                    ? Icons.location_on_rounded
                    : Icons.location_on_outlined,
                color: RafiqV6.purple,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      resolveLocationLabel(l10n, stop.label),
                      style: const TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      [
                        if (isActive) l10n.travelActiveStop,
                        l10n.travelQiblaBearing(stop.qiblaBearing.round()),
                        if (stop.arrivalDay != null)
                          l10n.travelArrivalDay(stop.arrivalDay!),
                      ].join(' • '),
                      style: TextStyle(
                          fontSize: 12.5, color: thalabMuted(context)),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.travelMoveUp,
                icon: const Icon(Icons.arrow_upward_rounded),
                onPressed: index == 0
                    ? null
                    : () => _saveTrip(trip.moveStop(stop.id, -1)),
              ),
              IconButton(
                tooltip: l10n.travelMoveDown,
                icon: const Icon(Icons.arrow_downward_rounded),
                onPressed: index >= trip.stops.length - 1
                    ? null
                    : () => _saveTrip(trip.moveStop(stop.id, 1)),
              ),
              IconButton(
                tooltip: l10n.travelRemoveStop,
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Colors.redAccent),
                onPressed: () => _saveTrip(trip.withoutStop(stop.id)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final row in rows)
                Chip(
                  label: Text(
                      '${_prayerName(l10n, row.$1)} ${formatPrayerTime(l10n, row.$2)}'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!isActive)
                OutlinedButton.icon(
                  onPressed: () =>
                      _saveTrip(trip.copyWith(activeStopIndex: index)),
                  icon: const Icon(Icons.my_location_rounded),
                  label: Text(l10n.travelMakeActive),
                ),
              OutlinedButton.icon(
                onPressed: () => _setArrival(trip, stop),
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text(l10n.travelSetArrival),
              ),
              if (stop.arrivalDay != null)
                TextButton(
                  onPressed: () => _saveTrip(trip.copyWith(stops: [
                    for (final s in trip.stops)
                      s.id == stop.id ? s.copyWith(clearArrivalDay: true) : s,
                  ])),
                  child: Text(l10n.travelClearArrival),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StopPickerSheet extends StatefulWidget {
  final List<SavedPlace> savedPlaces;
  const _StopPickerSheet({required this.savedPlaces});

  @override
  State<_StopPickerSheet> createState() => _StopPickerSheetState();
}

class _StopPickerSheetState extends State<_StopPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cities = offlineCityPresets
        .where((city) => cityMatchesQuery(
              city.name,
              city.country,
              _query,
              nameEn: city.nameEn,
              countryEn: city.countryEn,
            ))
        .toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.travelPickStopTitle,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: l10n.travelSearchCity,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: [
                  if (widget.savedPlaces.isNotEmpty) ...[
                    Text(
                      l10n.travelSavedPlaces,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    for (final place in widget.savedPlaces)
                      ListTile(
                        leading:
                            Icon(Icons.star_rounded, color: RafiqV6.purple),
                        title: Text(resolveLocationLabel(l10n, place.label)),
                        onTap: () => Navigator.pop(
                          context,
                          TravelStop(
                            label: place.label,
                            lat: place.lat,
                            lng: place.lng,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    l10n.travelCities,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  for (final city in cities)
                    ListTile(
                      leading: Icon(Icons.location_city_rounded,
                          color: RafiqV6.purple),
                      title: Text(city.labelFor(l10n)),
                      onTap: () => Navigator.pop(
                        context,
                        TravelStop(
                          label: city.labelAr,
                          lat: city.lat,
                          lng: city.lng,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
