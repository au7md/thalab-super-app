import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_info.dart';
import 'release_notes.dart';
import 'error_log.dart';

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

/// فحص هادي لآخر نسخة منشورة من مصدر التطبيق القائم (إصدارات
/// مستودع التحميل العام au7md/thalab على GitHub — القناة نفسها
/// التي يُنزَّل منها التطبيق): مرة كل شهر عند فتح «المزيد»،
/// وتنبيه داخل التطبيق فقط عند وجود نسخة أحدث، بلا إشعارات
/// وبلا إزعاج. لو فشل الفحص (نت مقطوع/رد غريب) تُعاد المحاولة
/// بعد يوم واحد لا بعد شهر، حتى لا يضيع تحديث بسبب فشل عابر.
/// الفحص التلقائي يقدر المستخدم يوقفه من الإعدادات
/// ([setEnabled])، وساعتها مفيش أي طلب شبكة بيحصل من الفحص ده.
/// فشل فحص التحديث بيتسجل مرة واحدة في الجلسة كحد أقصى.
bool _updateCheckLogged = false;

class UpdateChecker {
  UpdateChecker._();

  /// آخر إصدار منشور بيتقرأ من إصدارات مستودع التحميل العام.
  static const String releasesUrl = 'https://au7md.github.io/thalab/';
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

  /// استحقاق الفحص التلقائي الناجح: مرة كل شهر (٣٠ يومًا) بقرار أحمد.
  static const Duration checkInterval = Duration(days: 30);

  /// إعادة المحاولة بعد فشل: يوم واحد.
  static const Duration _retryAfterFailure = Duration(days: 1);

  /// بيرجّع رقم آخر إصدار (بدون v) أو null لو الفحص فشل.
  static Future<String?> _fetchLatest() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6)
      ..userAgent = 'Thalab/${AppInfo.version}';
    try {
      final req = await client.getUrl(Uri.parse(_api));
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        await res.drain<void>().timeout(const Duration(seconds: 8));
        return null;
      }
      // سقف ومهلة لجسم الرد: رد ضخم/متعثر لا يعلّق الفحص ولا
      // يبتلع الذاكرة؛ رقم الإصدار لا يحتاج أكثر من كيلوبايتات.
      final chunks = <int>[];
      await for (final chunk in res.timeout(const Duration(seconds: 8))) {
        chunks.addAll(chunk);
        if (chunks.length > 256 * 1024) return null;
      }
      final body = utf8.decode(chunks);
      final json = jsonDecode(body);
      if (json is! Map) return null;
      final tag = '${json['tag_name'] ?? ''}'.trim();
      if (tag.isEmpty) return null;
      return tag.replaceFirst(RegExp('^[vV]'), '');
    } catch (e) {
      // فشل فحص التحديث: مرة واحدة في الجلسة كحد أقصى (قرار أحمد).
      if (!_updateCheckLogged) {
        _updateCheckLogged = true;
        ErrorLog.instance.record(
          'update check: network failed',
          StackTrace.current,
          kind: 'net',
          where: 'net:update-check',
          errorType: '${e.runtimeType}',
        );
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// فحص كامل بحالته الصريحة. الفحص التلقائي ([force] = false) يحترم
  /// إيقاف المستخدم واستحقاق الشهر (ويومًا واحدًا بعد فشل)؛
  /// الفحص اليدوي الصريح ([force]) بطلب مباشر من المستخدم فيتجاوز
  /// الاثنين. فشل محفوظ في الكاش يظهر [UpdateCheckState.error]
  /// لا «أحدث نسخة».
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
    // الكاش الناجح صالح شهرًا، والفاشل يومًا واحدًا فقط.
    // ساعة راجعة (آخر فحص في المستقبل) فرقها سالب = منتهٍ،
    // وإلا تجمّد الكاش حتى تلحق الساعة ثم يمر شهر آخر.
    final cacheTtl = (cached != null && cached.isEmpty)
        ? _retryAfterFailure
        : checkInterval;
    final cacheAge = now - last;
    if (!force &&
        cached != null &&
        cacheAge >= 0 &&
        cacheAge < cacheTtl.inMilliseconds) {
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
