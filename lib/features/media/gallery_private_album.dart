import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «ألبومي الخاص» (G5): إخفاء صور/فيديوهات مختارة أو ألبوم كامل
/// من شبكة المعرض داخل الثعلب خلف بوابة بصمة/رمز جهاز.
///
/// صدق صريح (يُقال في الشاشة أيضًا): هذا **إخفاء داخل التطبيق
/// فقط، وليس تشفيرًا**. الملفات تبقى في تخزين الجهاز كما هي
/// وتظهر في تطبيقات أخرى وفي مدير الملفات، وبوابة البصمة تمنع
/// فتح قسم «ألبومي الخاص» داخل الثعلب ولا تحمي الملف نفسه.
/// نقل الملفات فعليًا إلى الخزنة المشفّرة مرحلة منفصلة بقرار
/// أحمد لخطر الفقد، وليست جزءًا من هذا الركن.
///
/// قرار النسخة الاحتياطية: قائمتا الإخفاء (معرّفات أصول وألبومات
/// MediaStore خاصة بهذا الجهاز) مستبعدتان قطعًا من كل نسخة —
/// عادية أو مشفّرة — في backup_prefs (_deviceLocalKeys)، فلا
/// تسرب معرّفات ما أخفاه المستخدم ولا تُزرع قائمة إخفاء من نسخة
/// مستوردة على جهاز آخر. الثمن المعلن: جهاز جديد يبدأ بلا إخفاء.
///
/// الإخفاء لا يمسّ المفضلة ولا الوسوم: العنصر المخفي المفضّل
/// يختفي من «المفضلة» وبحث المعرض والألبومات الذكية والذكريات
/// والمكررات ما دام مخفيًا، ويعود لمكانه عند إظهاره.
class PrivateAlbumData {
  /// معرّفات أصول أخفاها المستخدم فرديًا.
  final Set<String> assetIds;

  /// معرّفات ألبومات (AssetPathEntity.id) أخفاها كاملة؛ عضويتها
  /// تُحسب عند تحميل المعرض فتشمل ما يُضاف للألبوم لاحقًا.
  final Set<String> albumIds;

  const PrivateAlbumData({
    this.assetIds = const <String>{},
    this.albumIds = const <String>{},
  });

  static const PrivateAlbumData empty = PrivateAlbumData();

  bool get isEmpty => assetIds.isEmpty && albumIds.isEmpty;

  PrivateAlbumData copyWith({Set<String>? assetIds, Set<String>? albumIds}) =>
      PrivateAlbumData(
        assetIds: assetIds ?? this.assetIds,
        albumIds: albumIds ?? this.albumIds,
      );
}

class PrivateAlbumStore {
  PrivateAlbumStore._();

  static const String assetIdsKey = 'gallery_private_ids_v1';
  static const String albumIdsKey = 'gallery_private_album_ids_v1';

  static PrivateAlbumData decode(Object? assetIds, Object? albumIds) {
    Set<String> clean(Object? raw) => raw is List
        ? raw.map((e) => '$e').where((e) => e.isNotEmpty).toSet()
        : <String>{};
    return PrivateAlbumData(
      assetIds: clean(assetIds),
      albumIds: clean(albumIds),
    );
  }

  static Future<PrivateAlbumData> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(
      prefs.getStringList(assetIdsKey),
      prefs.getStringList(albumIdsKey),
    );
  }

  static Future<void> save(PrivateAlbumData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(assetIdsKey, data.assetIds.toList()..sort());
    await prefs.setStringList(albumIdsKey, data.albumIds.toList()..sort());
  }
}

/// هل العنصر مخفي؟ فرديًا أو لانتمائه لألبوم مخفي
/// ([albumMemberIds] عضوية الألبومات المخفية المحسوبة عند التحميل).
bool isPrivateHidden(
  String assetId, {
  required Set<String> assetIds,
  Set<String> albumMemberIds = const <String>{},
}) => assetIds.contains(assetId) || albumMemberIds.contains(assetId);

/// ترشيح قائمة معرّفات للعرض العام: كل مخفي يخرج، والترتيب يبقى.
/// هذا هو قرار البحث/المفضلة/الذكريات/المكررات/الألبومات الذكية:
/// كلها تعرض من القائمة المرشّحة نفسها فلا يتسرب مخفي لأيٍّ منها.
List<String> visibleAssetIds(
  Iterable<String> ids, {
  required Set<String> assetIds,
  Set<String> albumMemberIds = const <String>{},
}) => ids
    .where(
      (id) => !isPrivateHidden(
        id,
        assetIds: assetIds,
        albumMemberIds: albumMemberIds,
      ),
    )
    .toList();

/// هل بوابة الجهاز متاحة أصلًا (بصمة أو رمز/نمط جهاز)؟ بلا بوابة
/// لا إخفاء ولا فتح: إخفاء بلا وسيلة فتح كان سيحبس صور المستخدم،
/// وفتح بلا بوابة كان سيجعل «الخاص» اسمًا كاذبًا.
Future<bool> privateAlbumGateAvailable() async {
  try {
    final auth = LocalAuthentication();
    return await auth.canCheckBiometrics || await auth.isDeviceSupported();
  } catch (_) {
    return false;
  }
}

/// مصادقة بوابة الجهاز (بصمة مع بديل رمز الجهاز، كبوابة دفتر
/// الدعاء). [override] حقن للاختبار فقط.
Future<bool> authenticatePrivateAlbum({
  required String reason,
  Future<bool> Function()? override,
}) async {
  if (override != null) return override();
  try {
    final auth = LocalAuthentication();
    final can = await auth.canCheckBiometrics || await auth.isDeviceSupported();
    if (!can) return false;
    return await auth.authenticate(
      localizedReason: reason,
      options: const AuthenticationOptions(
        biometricOnly: false,
        stickyAuth: true,
      ),
    );
  } catch (_) {
    return false;
  }
}
