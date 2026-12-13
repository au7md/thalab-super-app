import 'dart:convert';

import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/location_places.dart';
import '../../core/prayer_calc.dart';
import '../../core/qibla_math.dart';

/// «رفيق السفر» (R3): رحلة بمحطات من الأماكن المحفوظة ومدن
/// منتقي الموقع القائم — مواقيت وقبلة كل محطة، عدّاد للصلاة
/// القادمة في وجهتك، وبطاقة «يوم السفر» واحدة. يفيد قبل السفر
/// لا أثناءه فقط. تبديل المحطة النشطة يدوي صريح دائمًا: لا
/// تتبّع موقع صامت ولا تبديل تلقائي عند عبور مدينة.
///
/// يعرض المواقيت فقط: لا فتوى قصر/جمع — تنبيه ثابت في الشاشة
/// «لأحكام السفر اسأل أهل العلم» بلا أي نص حكم مخترع.
///
/// صدق التوقيت: أوقات المحطة لحظات صحيحة محسوبة بإحداثياتها
/// وطريقة حسابها، لكنها تُعرض بتوقيت جهازك الحالي (لا بتوقيت
/// المحطة المحلي) وتقول الشاشة ذلك صراحة؛ العدّاد للصلاة
/// القادمة صحيح في الحالتين لأنه فرق لحظتين.
///
/// قرار النسخة الاحتياطية: مفتاح [TravelStore.prefsKey] يدخل
/// النسخة عمدًا (رحلات اختارها المستخدم، إحداثيات مدوّرة
/// ~110م كقرار الأماكن المحفوظة القائم، بلا أسرار). مختبَر في
/// backup_prefs_test وtravel_companion_test.
class TravelStop {
  final String label;
  final double lat;
  final double lng;

  /// يوم وصول اختياري `yyyy-mm-dd` كما خططه المستخدم.
  final String? arrivalDay;

  TravelStop({
    required String label,
    required double lat,
    required double lng,
    this.arrivalDay,
  })  : label = label.trim(),
        lat = roundCoord3(lat),
        lng = roundCoord3(lng);

  String get id => '${lat.toStringAsFixed(3)},${lng.toStringAsFixed(3)}';

  double get qiblaBearing => QiblaMath.qiblaBearing(lat, lng);

  TravelStop copyWith({String? arrivalDay, bool clearArrivalDay = false}) =>
      TravelStop(
        label: label,
        lat: lat,
        lng: lng,
        arrivalDay: clearArrivalDay ? null : (arrivalDay ?? this.arrivalDay),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'label': label,
        'lat': lat,
        'lng': lng,
        if (arrivalDay != null) 'day': arrivalDay,
      };

  static TravelStop? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final place = SavedPlace.fromJson(raw);
    if (place == null) return null;
    final day = raw['day'];
    return TravelStop(
      label: place.label,
      lat: place.lat,
      lng: place.lng,
      arrivalDay: day is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)
          ? day
          : null,
    );
  }
}

class TravelTrip {
  final String id;
  final String name;
  final List<TravelStop> stops;

  /// المحطة النشطة باختيار المستخدم الصريح وحده.
  final int activeStopIndex;
  final int createdAtMs;

  const TravelTrip({
    required this.id,
    required this.name,
    this.stops = const <TravelStop>[],
    this.activeStopIndex = 0,
    this.createdAtMs = 0,
  });

  static const int maxStops = 12;

  TravelStop? get activeStop => stops.isEmpty
      ? null
      : stops[activeStopIndex.clamp(0, stops.length - 1).toInt()];

  TravelTrip copyWith({
    String? name,
    List<TravelStop>? stops,
    int? activeStopIndex,
  }) {
    final nextStops = stops ?? this.stops;
    final nextActive = (activeStopIndex ?? this.activeStopIndex)
        .clamp(0, nextStops.isEmpty ? 0 : nextStops.length - 1)
        .toInt();
    return TravelTrip(
      id: id,
      name: name ?? this.name,
      stops: nextStops,
      activeStopIndex: nextActive,
      createdAtMs: createdAtMs,
    );
  }

  /// إضافة محطة؛ نفس الإحداثيات المدوّرة لا تتكرر في الرحلة.
  TravelTrip withStop(TravelStop stop) {
    if (stops.length >= maxStops || stops.any((s) => s.id == stop.id)) {
      return this;
    }
    return copyWith(stops: [...stops, stop]);
  }

  TravelTrip withoutStop(String stopId) {
    final index = stops.indexWhere((s) => s.id == stopId);
    if (index < 0) return this;
    final next = stops.where((s) => s.id != stopId).toList();
    var active = activeStopIndex;
    if (index < active) active--;
    return copyWith(stops: next, activeStopIndex: active);
  }

  /// نقل محطة خطوة لأعلى/أسفل في ترتيب الرحلة، والمحطة النشطة
  /// تبقى هي نفسها أينما انتقلت.
  TravelTrip moveStop(String stopId, int delta) {
    final index = stops.indexWhere((s) => s.id == stopId);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= stops.length) return this;
    final next = [...stops];
    final moved = next.removeAt(index);
    next.insert(target, moved);
    var active = activeStopIndex;
    if (active == index) {
      active = target;
    } else if (index < active && target >= active) {
      active--;
    } else if (index > active && target <= active) {
      active++;
    }
    return copyWith(stops: next, activeStopIndex: active);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'i': id,
        'n': name,
        's': stops.map((s) => s.toJson()).toList(),
        'a': activeStopIndex,
        'c': createdAtMs,
      };

  static TravelTrip? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['i'];
    final name = raw['n'];
    if (id is! String || id.isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    final stops = <TravelStop>[];
    final rawStops = raw['s'];
    if (rawStops is List) {
      final seen = <String>{};
      for (final entry in rawStops) {
        final stop = TravelStop.fromJson(entry);
        if (stop != null && seen.add(stop.id)) {
          stops.add(stop);
          if (stops.length >= maxStops) break;
        }
      }
    }
    final active = raw['a'];
    final created = raw['c'];
    return TravelTrip(
      id: id,
      name: name.trim(),
      stops: stops,
      activeStopIndex: active is int ? active : 0,
      createdAtMs: created is int && created > 0 ? created : 0,
    ).copyWith();
  }
}

/// مواقيت محطة ليوم بعينه بطريقة حساب منطقتها وإعدادات المستخدم
/// القائمة (مذهب العصر وتعديلاته) — نفس حساب شاشة المواقيت.
PrayerTimes travelStopTimes(TravelStop stop, DateTime day) => PrayerTimes(
      Coordinates(stop.lat, stop.lng),
      DateComponents.from(day),
      prayerParamsFor(stop.lat, stop.lng),
    );

/// الصلاة القادمة في محطة من لحظة [now]: خمس اليوم، وإن انتهت
/// ففجر الغد محسوبًا فعليًا لتاريخ الغد لا +24 ساعة.
({String prayerKey, DateTime at, Duration remaining}) nextTravelPrayer(
  TravelStop stop,
  DateTime now,
) {
  const keys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
  final today = travelStopTimes(stop, now);
  final times = [today.fajr, today.dhuhr, today.asr, today.maghrib, today.isha];
  for (var i = 0; i < keys.length; i++) {
    if (times[i].isAfter(now)) {
      return (
        prayerKey: keys[i],
        at: times[i],
        remaining: times[i].difference(now),
      );
    }
  }
  final tomorrow = travelStopTimes(
    stop,
    DateTime(now.year, now.month, now.day + 1),
  );
  return (
    prayerKey: 'fajr',
    at: tomorrow.fajr,
    remaining: tomorrow.fajr.difference(now),
  );
}

class TravelStore {
  static const String prefsKey = 'travel_trips_v1';
  static const int maxTrips = 20;

  static List<TravelTrip> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const <TravelTrip>[];
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const <TravelTrip>[];
    }
    if (decoded is! List) return const <TravelTrip>[];
    final byId = <String, TravelTrip>{};
    for (final entry in decoded) {
      final trip = TravelTrip.fromJson(entry);
      if (trip != null) byId[trip.id] = trip;
      if (byId.length >= maxTrips) break;
    }
    return byId.values.toList();
  }

  static String encode(List<TravelTrip> trips) =>
      jsonEncode(trips.map((t) => t.toJson()).toList());

  static Future<List<TravelTrip>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(prefsKey));
  }

  static Future<void> save(List<TravelTrip> trips) async {
    final prefs = await SharedPreferences.getInstance();
    if (trips.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, encode(trips));
    }
  }

  static Future<List<TravelTrip>> upsert(TravelTrip trip) async {
    final trips = await load();
    final index = trips.indexWhere((t) => t.id == trip.id);
    final next = index >= 0
        ? <TravelTrip>[
            for (final t in trips) t.id == trip.id ? trip : t,
          ]
        : <TravelTrip>[...trips, trip];
    await save(next);
    return next;
  }

  static Future<List<TravelTrip>> remove(String id) async {
    final trips = await load();
    final next = trips.where((t) => t.id != id).toList();
    await save(next);
    return next;
  }
}
