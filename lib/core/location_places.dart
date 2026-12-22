import 'dart:convert';

import 'arabic_text.dart';
import './corrupt_json_quarantine.dart';
import './error_log.dart';

/// منطق منتقي موقع المواقيت النقي: مصدر الموقع الحالي، نتيجة محاولة
/// GPS، والأماكن المحفوظة (مفضلة المدن + نقطة GPS يحفظها المستخدم).
///
/// قرار الخصوصية/النسخة الاحتياطية: الأماكن المحفوظة بيانات مستخدم
/// صريحة (اختار حفظها بنفسه) فتدخل النسخة الاحتياطية،
/// لكن الإحداثيات تُدوَّر دائمًا لثلاث خانات عشرية (~110م) قبل الحفظ —
/// كافية تمامًا لمواقيت الصلاة ولا تكشف عنوان بيت في ملف نصي غير
/// مشفّر. نفس التدوير يطبّقه backup_prefs على saved_lat/saved_lng عند
/// التصدير والاستيراد.

/// مفتاح الأماكن المحفوظة في SharedPreferences (JSON).
const String savedPlacesKey = 'saved_places_v1';

/// حد أقصى للأماكن المحفوظة حتى لا تتحول القائمة لسجل تنقّل.
const int maxSavedPlaces = 12;

/// قيم `saved_loc_mode` المخزّنة كما كتبتها الشاشات تاريخيًا.
/// قيم تخزين لا نصوص واجهة: تبقى حرفيًا مهما كانت لغة الواجهة حتى
/// تظل البيانات القديمة والشاشات الأخرى (القبلة) مفهومة.
const String savedLocModeGps = 'GPS مباشر';
const String savedLocModeOffline = 'أوفلاين';

/// مصدر الموقع الحالي كما يُفصح عنه للمستخدم.
enum LocationSource {
  /// إحداثيات GPS مباشرة محفوظة.
  gps,

  /// مدينة/مكان اختاره المستخدم يدويًا من القائمة الأوفلاين.
  manual,

  /// لا موقع محفوظ أصلًا — المواقيت على الافتراضي (القاهرة).
  fallback,
}

/// يفسّر قيمة `saved_loc_mode` القديمة (نصوص عربية حرة كتبتها شاشات
/// مختلفة: «GPS مباشر» / «أوفلاين») إلى مصدر واضح. إحداثيات محفوظة
/// بلا وضع معروف تُعامل كاختيار يدوي، وغياب الإحداثيات = افتراضي.
LocationSource parseSavedLocMode(String? mode, {required bool hasSavedCoords}) {
  if (!hasSavedCoords) return LocationSource.fallback;
  if (mode == savedLocModeGps) return LocationSource.gps;
  return LocationSource.manual;
}

/// نتيجة محاولة تحديد GPS، حتى تعرض الورقة خطأً دقيقًا داخلها بدل
/// SnackBar عام بعد إغلاقها.
enum GpsOutcome {
  success,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  failed,
}

/// تدوير إحداثي لثلاث خانات عشرية (~110م خط عرض).
double roundCoord3(double value) => (value * 1000).round() / 1000;

/// مكان حفظه المستخدم: مدينة من القائمة الأوفلاين أو نقطة GPS حالية.
/// الإحداثيات مدوّرة دائمًا (انظر قرار الخصوصية أعلى الملف).
class SavedPlace {
  final String label;
  final double lat;
  final double lng;

  /// هل أصل المكان نقطة GPS (لا مدينة جاهزة)؟ للعرض الصادق فقط.
  final bool fromGps;

  SavedPlace({
    required String label,
    required double lat,
    required double lng,
    this.fromGps = false,
  }) : label = label.trim(),
       lat = roundCoord3(lat),
       lng = roundCoord3(lng);

  /// هوية المكان: إحداثياته المدوّرة، فمدينة جاهزة ونقطة GPS قربها
  /// بنفس التدوير مكان واحد لا مكرر.
  String get id => '${lat.toStringAsFixed(3)},${lng.toStringAsFixed(3)}';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'label': label,
    'lat': lat,
    'lng': lng,
    'gps': fromGps,
  };

  /// فكّ متسامح: أي عنصر مشوّه يُتخطى بدل إسقاط القائمة كلها.
  static SavedPlace? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final label = raw['label'];
    final lat = raw['lat'];
    final lng = raw['lng'];
    if (label is! String || label.trim().isEmpty) return null;
    if (lat is! num || lng is! num) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return SavedPlace(
      label: label.length > 80 ? label.substring(0, 80) : label,
      lat: lat.toDouble(),
      lng: lng.toDouble(),
      fromGps: raw['gps'] == true,
    );
  }

  @override
  bool operator ==(Object other) => other is SavedPlace && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// ترميز القائمة للحفظ. الترتيب: الأحدث أولًا كما تُبنى في [addSavedPlace].
String encodeSavedPlaces(List<SavedPlace> places) =>
    jsonEncode(places.map((p) => p.toJson()).toList());

/// فكّ متسامح: قيمة غائبة/مشوّهة = قائمة فارغة، عناصر مشوّهة تُتخطى،
/// مكررات تُدمج، والسقف [maxSavedPlaces] يُفرض حتى على بيانات مستوردة.
List<SavedPlace> decodeSavedPlaces(String? raw) {
  if (raw == null || raw.isEmpty) return const <SavedPlace>[];
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (e) {
    CorruptJsonQuarantine.preserve(
      where: 'location:saved-places-decode',
      raw: raw,
    );
    ErrorLog.instance.record(
      'location: saved places JSON unreadable',
      StackTrace.current,
      kind: 'location',
      where: 'location:saved-places-decode',
      errorType: '${e.runtimeType}',
    );
    return const <SavedPlace>[];
  }
  if (decoded is! List) return const <SavedPlace>[];
  final out = <SavedPlace>[];
  final seen = <String>{};
  for (final item in decoded) {
    final place = SavedPlace.fromJson(item);
    if (place == null || !seen.add(place.id)) continue;
    out.add(place);
    if (out.length >= maxSavedPlaces) break;
  }
  return out;
}

bool isPlaceSaved(List<SavedPlace> places, double lat, double lng) {
  final id =
      '${roundCoord3(lat).toStringAsFixed(3)},${roundCoord3(lng).toStringAsFixed(3)}';
  return places.any((p) => p.id == id);
}

/// إضافة مكان (الأحدث أولًا). يرجع القائمة الجديدة وهل أُضيف فعلًا —
/// `false` عند التكرار أو بلوغ السقف، حتى تُعلم الواجهة المستخدم.
(List<SavedPlace>, bool) addSavedPlace(
  List<SavedPlace> places,
  SavedPlace place,
) {
  if (places.any((p) => p.id == place.id)) return (places, false);
  if (places.length >= maxSavedPlaces) return (places, false);
  return (<SavedPlace>[place, ...places], true);
}

List<SavedPlace> removeSavedPlace(List<SavedPlace> places, SavedPlace place) =>
    places.where((p) => p.id != place.id).toList();

/// نجمة المدينة: حفظ إن لم تكن محفوظة، إزالة إن كانت. يرجع القائمة
/// وهل صارت محفوظة بعد التبديل (`null` = رُفضت الإضافة لبلوغ السقف).
(List<SavedPlace>, bool?) toggleSavedPlace(
  List<SavedPlace> places,
  SavedPlace place,
) {
  if (places.any((p) => p.id == place.id)) {
    return (removeSavedPlace(places, place), false);
  }
  final (next, added) = addSavedPlace(places, place);
  return (next, added ? true : null);
}

/// بحث مدن يتجاهل التشكيل والهمزات والتاء المربوطة («الاسكندريه» تجد
/// «الإسكندرية»، «عمان» تجد «عمّان»، «مكه» تجد «مكة المكرمة») ويبحث في
/// الاسم والبلد معًا، وبالإنجليزية إن مُرّرت أسماؤها — كان البحث
/// `contains` خامًا فتفشل كل هذه.
bool cityMatchesQuery(
  String name,
  String country,
  String query, {
  String nameEn = '',
  String countryEn = '',
}) {
  final q = normalizeArabic(query);
  if (q.isEmpty) return true;
  if (normalizeArabic(name).contains(q) ||
      normalizeArabic(country).contains(q) ||
      normalizeArabic('$name $country').contains(q)) {
    return true;
  }
  // بحث إنجليزي أيضًا مهما كانت لغة الواجهة («cairo»/«egypt»).
  final qEn = query.trim().toLowerCase();
  return nameEn.toLowerCase().contains(qEn) ||
      countryEn.toLowerCase().contains(qEn) ||
      '$nameEn $countryEn'.toLowerCase().contains(qEn);
}

/// ينزع لاحقة الإحداثيات من تسمية GPS («القاهرة، مصر (30.04, 31.24)»
/// ← «القاهرة، مصر») حتى تُحفظ التسمية نظيفة كمكان محفوظ.
String stripCoordsSuffix(String label) {
  final match = RegExp(r'\s*\(-?\d+\.\d+,\s*-?\d+\.\d+\)\s*$')
      .firstMatch(label);
  if (match == null) return label.trim();
  return label.substring(0, match.start).trim();
}
