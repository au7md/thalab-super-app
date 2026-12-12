import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_info.dart';
import 'release_notes.dart';

/// فحص هادي لآخر نسخة منشورة: مرة كل 24 ساعة كتير، ولو النت قطع
/// أو الرد غريب بنسكت من غير أي إزعاج للمستخدم. الفحص التلقائي
/// يقدر المستخدم يوقفه من الإعدادات ([setEnabled])، وساعتها مفيش
/// أي طلب شبكة بيحصل من الفحص ده.
class UpdateChecker {
  UpdateChecker._();

  /// آخر إصدار منشور بيتقرأ من إصدارات مستودع التحميل العام.
  static const String releasesUrl = 'https://github.com/au7md/thalab/releases/latest';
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

  /// فحص محفوظ: مابيضربش الشبكة أكتر من مرة كل 24 ساعة إلا لو [force].
  static Future<String?> latest({bool force = false}) async {
    // إيقاف المستخدم يلغي الفحص التلقائي تمامًا؛ الفحص اليدوي
    // الصريح (force) يفضل شغال لأنه بطلب مباشر منه.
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
    // بنحفظ حتى الفشل كسلسلة فاضية عشان ما نعيدش المحاولة كل فتحة.
    await prefs.setString(_kLatest, fetched ?? '');
    return fetched;
  }

  /// نسخة أحدث من اللي عندنا، أو null.
  static Future<String?> newerVersion({bool force = false}) async {
    final v = await latest(force: force);
    if (v == null || v.isEmpty) return null;
    if (compareVersions(v, AppInfo.version) <= 0) return null;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_kDismissed) == v) return null;
    return v;
  }

  /// المستخدم شاف التنبيه وقرر يخفيه لهذه النسخة.
  static Future<void> dismiss(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kDismissed, version);
  }
}
