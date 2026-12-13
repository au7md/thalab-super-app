import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_info.dart';
import 'release_notes.dart';

/// حالة فحص التحديث كما تظهر للمستخدم — كل حالة لها نصها الصادق،
/// ولا حالة تتظاهر بغيرها (الفشل ليس «إنت على أحدث نسخة»).
enum UpdateCheckState {
  /// المستخدم قافل الفحص التلقائي: لا شبكة ولا تنبيه.
  disabled,

  /// الفحص شغال دلوقتي.
  checking,

  /// فيه نسخة منشورة أحدث من اللي عندنا.
  available,

  /// آخر نسخة منشورة هي اللي عندنا أو أقدم.
  upToDate,

  /// الفحص فشل (شبكة/رد غريب): لا نعرف، ونقول إننا لا نعرف.
  error,
}

/// نتيجة فحص واحدة: الحالة + رقم النسخة الأحدث لو وُجدت.
class UpdateCheckResult {
  const UpdateCheckResult(this.state, {this.version, this.dismissed = false});

  final UpdateCheckState state;

  /// رقم النسخة الأحدث عند [UpdateCheckState.available]، وإلا null.
  final String? version;

  /// المستخدم أخفى تنبيه هذه النسخة بعينها: الحالة تظل available
  /// (هذه هي الحقيقة) لكن الشريط لا يظهر.
  final bool dismissed;

  /// هل يظهر شريط التحديث؟ فقط لنسخة أحدث لم تُخفَ.
  bool get showBanner =>
      state == UpdateCheckState.available && version != null && !dismissed;
}

/// يحسم حالة الفحص من مدخلات نقية — قابل للاختبار بلا شبكة ولا تخزين.
UpdateCheckResult resolveUpdateState({
  required bool enabled,
  required String? latest,
  required bool fetchFailed,
  required String current,
  String? dismissedVersion,
}) {
  if (!enabled) return const UpdateCheckResult(UpdateCheckState.disabled);
  if (fetchFailed || latest == null || latest.isEmpty) {
    return const UpdateCheckResult(UpdateCheckState.error);
  }
  if (compareVersions(latest, current) <= 0) {
    return const UpdateCheckResult(UpdateCheckState.upToDate);
  }
  return UpdateCheckResult(
    UpdateCheckState.available,
    version: latest,
    dismissed: dismissedVersion == latest,
  );
}

/// فحص هادي لآخر نسخة منشورة: مرة كل 24 ساعة كتير، ولو النت قطع
/// أو الرد غريب بنسكت من غير أي إزعاج للمستخدم. الفحص التلقائي
/// يقدر المستخدم يوقفه من الإعدادات ([setEnabled])، وساعتها مفيش
/// أي طلب شبكة بيحصل من الفحص ده.
class UpdateChecker {
  UpdateChecker._();

  /// آخر إصدار منشور بيتقرأ من إصدارات مستودع التحميل العام.
  static const String releasesUrl =
      'https://github.com/au7md/thalab/releases/latest';
  static const String _api =
      'https://api.github.com/repos/au7md/thalab/releases/latest';

  static const String _kLastCheck = 'update_last_check_v1';
  static const String _kLatest = 'update_latest_v1';
  static const String _kDismissed = 'update_dismissed_v1';
  static const String _kEnabled = 'update_check_enabled_v1';

  /// هل الفحص التلقائي مفعّل؟ الافتراضي نعم، والمستخدم يقدر يوقفه.
  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kEnabled) ?? true;
  }

  static Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kEnabled, enabled);
  }

  static const Duration _every = Duration(hours: 24);

  /// بيرجّع رقم آخر إصدار (بدون v) أو null لو الفحص فشل.
  static Future<String?> _fetchLatest() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6)
      ..userAgent = 'Thalab/${AppInfo.version}';
    try {
      final req = await client.getUrl(Uri.parse(_api));
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      if (json is! Map) return null;
      final tag = '${json['tag_name'] ?? ''}'.trim();
      if (tag.isEmpty) return null;
      return tag.replaceFirst(RegExp('^[vV]'), '');
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// فحص كامل بحالته الصريحة. الفحص التلقائي ([force] = false) يحترم
  /// إيقاف المستخدم وكاش الـ24 ساعة؛ الفحص اليدوي الصريح ([force])
  /// بطلب مباشر من المستخدم فيتجاوز الاثنين. فشل محفوظ في الكاش
  /// يظهر [UpdateCheckState.error] لا «أحدث نسخة».
  static Future<UpdateCheckResult> check({bool force = false}) async {
    // إيقاف المستخدم يلغي الفحص التلقائي تمامًا؛ الفحص اليدوي
    // الصريح (force) يفضل شغال لأنه بطلب مباشر منه.
    if (!force && !await isEnabled()) {
      return const UpdateCheckResult(UpdateCheckState.disabled);
    }
    final prefs = await SharedPreferences.getInstance();
    final last = int.tryParse(prefs.getString(_kLastCheck) ?? '') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cached = prefs.getString(_kLatest);

    String? latest;
    var failed = false;
    if (!force && cached != null && now - last < _every.inMilliseconds) {
      // سلسلة فاضية في الكاش = آخر محاولة فشلت، ونقول ذلك بصدق.
      failed = cached.isEmpty;
      latest = failed ? null : cached;
    } else {
      latest = await _fetchLatest();
      failed = latest == null;
      await prefs.setString(_kLastCheck, '$now');
      // بنحفظ حتى الفشل كسلسلة فاضية عشان ما نعيدش المحاولة كل فتحة.
      await prefs.setString(_kLatest, latest ?? '');
    }
    return resolveUpdateState(
      enabled: true,
      latest: latest,
      fetchFailed: failed,
      current: AppInfo.version,
      dismissedVersion: prefs.getString(_kDismissed),
    );
  }

  /// فحص محفوظ: مابيضربش الشبكة أكتر من مرة كل 24 ساعة إلا لو [force].
  static Future<String?> latest({bool force = false}) async {
    if (!force && !await isEnabled()) return null;
    final prefs = await SharedPreferences.getInstance();
    final last = int.tryParse(prefs.getString(_kLastCheck) ?? '') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    final cached = prefs.getString(_kLatest);

    if (!force && cached != null && now - last < _every.inMilliseconds) {
      return cached.isEmpty ? null : cached;
    }

    final fetched = await _fetchLatest();
    await prefs.setString(_kLastCheck, '$now');
    await prefs.setString(_kLatest, fetched ?? '');
    return fetched;
  }

  /// نسخة أحدث من اللي عندنا، أو null (مخفية أو لا جديد أو فشل/إيقاف).
  static Future<String?> newerVersion({bool force = false}) async {
    final result = await check(force: force);
    return result.showBanner ? result.version : null;
  }

  /// المستخدم شاف التنبيه وقرر يخفيه لهذه النسخة.
  static Future<void> dismiss(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDismissed, version);
  }
}
