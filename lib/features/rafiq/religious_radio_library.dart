import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'religious_radio_data.dart';

/// Favorites and recent stations for the curated radio section.
///
/// The station list itself is fixed and verified (see
/// [curatedRadioStations]); nothing is fetched at runtime, so no station
/// can appear without a working, documented broadcast behind it.
class ReligiousRadioLibrary extends ChangeNotifier {
  ReligiousRadioLibrary._();

  static final ReligiousRadioLibrary instance = ReligiousRadioLibrary._();

  static const favoritesKey = 'religious_radio_favorites_v1';
  static const recentKey = 'religious_radio_recent_v1';

  List<RadioStation> get stations => curatedRadioStations;
  Set<String> favoriteIds = <String>{};
  List<String> recentIds = <String>[];
  bool loading = false;
  Future<void>? _loadFuture;

  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    loading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final known = curatedRadioStations.map((station) => station.id).toSet();
      favoriteIds = (prefs.getStringList(favoritesKey) ?? <String>[])
          .where(known.contains)
          .toSet();
      recentIds = (prefs.getStringList(recentKey) ?? <String>[])
          .where(known.contains)
          .toList(growable: false);
      await _save(prefs);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  RadioStation? stationById(String id) => radioStationById(id);

  List<RadioStation> get favorites => curatedRadioStations
      .where((station) => favoriteIds.contains(station.id))
      .toList(growable: false);

  List<RadioStation> get recentlyPlayed => recentIds
      .map(radioStationById)
      .whereType<RadioStation>()
      .toList(growable: false);

  bool isFavorite(RadioStation station) => favoriteIds.contains(station.id);

  Future<void> toggleFavorite(RadioStation station) async {
    if (!favoriteIds.add(station.id)) favoriteIds.remove(station.id);
    final prefs = await SharedPreferences.getInstance();
    await _save(prefs);
    notifyListeners();
  }

  Future<void> recordPlayed(RadioStation station) async {
    recentIds = <String>[
      station.id,
      ...recentIds.where((id) => id != station.id),
    ].take(20).toList(growable: false);
    final prefs = await SharedPreferences.getInstance();
    await _save(prefs);
    notifyListeners();
  }

  Future<void> _save(SharedPreferences prefs) async {
    await prefs.setStringList(favoritesKey, favoriteIds.toList()..sort());
    await prefs.setStringList(recentKey, recentIds);
  }
}
