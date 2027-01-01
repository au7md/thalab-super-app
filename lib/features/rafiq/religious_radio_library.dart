import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/error_log.dart';
import '../../core/rafiq_notifications_service.dart';
import 'religious_radio_data.dart';

class ReligiousRadioCatalog {
  ReligiousRadioCatalog({HttpClient? client})
    : _client = client ?? HttpClient();

  final HttpClient _client;

  Future<List<RadioStation>> fetchStations() async {
    final request = await _client
        .getUrl(Uri.parse(radioCatalogEndpoint))
        .timeout(const Duration(seconds: 15));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final response = await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException('Radio catalog HTTP ${response.statusCode}');
    }
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 15))) {
      bytes.addAll(chunk);
      if (bytes.length > 2 * 1024 * 1024) {
        throw const FormatException('Radio catalog response exceeds 2 MiB');
      }
    }
    return decodeMp3QuranRadios(utf8.decode(bytes));
  }

  void close() => _client.close(force: true);
}

class ReligiousRadioLibrary extends ChangeNotifier {
  ReligiousRadioLibrary._();

  static final ReligiousRadioLibrary instance = ReligiousRadioLibrary._();

  static const favoritesKey = 'religious_radio_favorites_v1';
  static const recentKey = 'religious_radio_recent_v1';
  static const remindersKey = 'religious_radio_reminders_v1';
  static const catalogCacheKey = 'religious_radio_catalog_cache_v1';

  List<RadioStation> stations = const [];
  Set<String> favoriteIds = <String>{};
  List<String> recentIds = <String>[];
  Set<String> savedProgramReminders = <String>{};
  bool loading = false;
  Object? loadError;
  Future<void>? _loadFuture;

  Future<void> load({ReligiousRadioCatalog? catalog}) {
    return _loadFuture ??= _load(catalog ?? ReligiousRadioCatalog());
  }

  Future<void> _load(ReligiousRadioCatalog catalog) async {
    loading = true;
    loadError = null;
    stations = seedRadioStations;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      favoriteIds = prefs.getStringList(favoritesKey)?.toSet() ?? <String>{};
      recentIds = prefs.getStringList(recentKey) ?? <String>[];
      savedProgramReminders =
          prefs.getStringList(remindersKey)?.toSet() ?? <String>{};
      try {
        stations = mergeRadioStations(
          seedRadioStations,
          await catalog.fetchStations(),
        );
        await prefs.setString(
          catalogCacheKey,
          jsonEncode(stations.map((station) => station.toJson()).toList()),
        );
      } catch (error) {
        final cached = prefs.getString(catalogCacheKey);
        if (cached != null) {
          stations = mergeRadioStations(
            seedRadioStations,
            _decodeCachedStations(cached),
          );
        }
        loadError = error;
      }
      if (stations.isNotEmpty) {
        favoriteIds.retainAll(stations.map((station) => station.id));
        recentIds = recentIds
            .where((id) => stations.any((station) => station.id == id))
            .toList();
        await _save(prefs);
      }
    } catch (error, stackTrace) {
      loadError ??= error;
      ErrorLog.instance.record(
        'religious radio: catalog load failed',
        stackTrace,
        kind: 'radio',
        where: 'radio:catalog-load',
        errorType: '${error.runtimeType}',
      );
    } finally {
      catalog.close();
      loading = false;
      notifyListeners();
    }
  }

  List<RadioStation> _decodeCachedStations(String raw) {
    try {
      final records = jsonDecode(raw);
      if (records is! List) return const [];
      final ids = <String>{};
      return List<RadioStation>.unmodifiable(
        records
            .map(RadioStation.fromJson)
            .whereType<RadioStation>()
            .where((station) => ids.add(station.id)),
      );
    } on FormatException {
      return const [];
    }
  }

  Future<void> retry() async {
    _loadFuture = null;
    await load();
  }

  RadioStation? stationById(String id) {
    for (final station in stations) {
      if (station.id == id) return station;
    }
    return null;
  }

  List<RadioStation> get favorites => favoriteIds
      .map(stationById)
      .whereType<RadioStation>()
      .toList(growable: false);

  List<RadioStation> get recentlyPlayed => recentIds
      .map(stationById)
      .whereType<RadioStation>()
      .toList(growable: false);

  Future<void> toggleFavorite(RadioStation station) async {
    final prefs = await SharedPreferences.getInstance();
    if (!favoriteIds.add(station.id)) favoriteIds.remove(station.id);
    await _save(prefs);
    notifyListeners();
  }

  Future<void> removeFavorite(RadioStation station) async {
    favoriteIds.remove(station.id);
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

  Future<void> removeRecent(RadioStation station) async {
    recentIds = recentIds
        .where((id) => id != station.id)
        .toList(growable: false);
    final prefs = await SharedPreferences.getInstance();
    await _save(prefs);
    notifyListeners();
  }

  Future<void> toggleProgramReminder({
    required String key,
    required RadioProgram program,
    required String notificationTitle,
    required String notificationBody,
    required String notificationChannel,
  }) async {
    final id = _notificationId(key);
    if (savedProgramReminders.remove(key)) {
      await RafiqNotificationsService.instance.cancelRadioProgramReminder(id);
    } else {
      savedProgramReminders.add(key);
      final scheduled = await RafiqNotificationsService.instance
          .scheduleRadioProgramReminder(
            id: id,
            title: notificationTitle,
            body: notificationBody,
            channelName: notificationChannel,
            weekday: program.weekday,
            hour: program.startMinute ~/ 60,
            minute: program.startMinute % 60,
          );
      if (!scheduled) {
        savedProgramReminders.remove(key);
        notifyListeners();
        return;
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await _save(prefs);
    notifyListeners();
  }

  int _notificationId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return 1000000000 + hash % 1000000000;
  }

  Future<void> removeProgramReminder(String key) async {
    savedProgramReminders.remove(key);
    await RafiqNotificationsService.instance.cancelRadioProgramReminder(
      _notificationId(key),
    );
    final prefs = await SharedPreferences.getInstance();
    await _save(prefs);
    notifyListeners();
  }

  Future<void> _save(SharedPreferences prefs) async {
    await prefs.setStringList(favoritesKey, favoriteIds.toList()..sort());
    await prefs.setStringList(recentKey, recentIds);
    await prefs.setStringList(
      remindersKey,
      savedProgramReminders.toList()..sort(),
    );
  }
}
