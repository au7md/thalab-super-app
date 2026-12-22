import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'error_log.dart';

/// حجر على JSON مخزّن تالف: لا فقد صامت لبيانات المستخدم.
///
/// مواضع الفكّ المتسامح (قوائم تشغيل، ملاحظات، أماكن محفوظة، خطة
/// ختمة…) كانت ترجع قيمة فارغة عند تلف JSON وتسجّل الخطأ فقط،
/// فأول حفظ لاحق يكتب فوق النص التالف ويضيع الأصل نهائيًا — مع أن
/// التلف قد يكون حرفًا واحدًا قابلًا للإصلاح اليدوي أو الاسترداد.
///
/// القاعدة الآن: عند فشل الفكّ يُحفظ النص الخام كما هو تحت مفتاح
/// حجر مستقل قبل أي كتابة فوق الأصل، ويُسجَّل الحدث في [ErrorLog]
/// بلا أي جزء من المحتوى (الموضع والطول فقط). نسخة واحدة لكل موضع
/// (الأحدث المختلفة)، فلا تتضخم التفضيلات بتكرار القراءة نفسها.
///
/// الخصوصية: النسخة تبقى على الجهاز في SharedPreferences نفسها،
/// ومفاتيح الحجر ليست في قائمة سماح النسخ الاحتياطي
/// (backup_prefs.dart) فلا تخرج في أي نسخة مُصدَّرة. لا تُستخدم
/// أبدًا لنص خزنة مفكوك التشفير — ذلك لا يُنسخ خارج مغلّفه.
///
/// الاسترداد الآمن: [readQuarantined] يعيد النسخة المحفوظة لموضع
/// ما كي تُفحص أو تُستعاد يدويًا؛ لا استبدال تلقائي للأصل أبدًا.
abstract final class CorruptJsonQuarantine {
  /// بادئة مفاتيح الحجر في SharedPreferences.
  static const String keyPrefix = 'corrupt_json_backup_v1:';

  /// سقف حجم النسخة المحفوظة: أكبر من أي JSON مستخدم حقيقي هنا
  /// (ملاحظات/قوائم)، وأصغر من أن يملأ التخزين بنص عبثي مستورد.
  static const int maxRawLength = 4 * 1024 * 1024;

  /// مواضع حُجرت في هذه الجلسة بنفس البصمة — منع كتابة مكررة عند
  /// إعادة قراءة القيمة التالفة نفسها مرارًا (شاشة تُبنى كل إطار).
  static final Set<String> _seenThisSession = <String>{};

  static String keyFor(String where) => '$keyPrefix$where';

  /// يحفظ نسخة من [raw] التالف لموضع [where] ويسجّل الحدث.
  /// آمن للنداء من فكّ متزامن: لا يرمي أبدًا، والكتابة في الخلفية.
  static void preserve({required String where, required String raw}) {
    if (raw.isEmpty) return;
    final fingerprint = '$where:${raw.length}:${raw.hashCode}';
    if (!_seenThisSession.add(fingerprint)) return;
    unawaited(_preserveNow(where: where, raw: raw));
  }

  static Future<void> _preserveNow({
    required String where,
    required String raw,
  }) async {
    try {
      if (raw.length > maxRawLength) {
        await ErrorLog.instance.record(
          'corrupt JSON too large to quarantine (${raw.length} chars); '
          'original left untouched',
          StackTrace.current,
          kind: 'data',
          where: where,
          errorType: 'CorruptJsonTooLarge',
        );
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      final key = keyFor(where);
      if (prefs.getString(key) == raw) return;
      await prefs.setString(key, raw);
      await ErrorLog.instance.record(
        'corrupt stored JSON quarantined (${raw.length} chars); '
        'a copy is kept on-device for recovery',
        StackTrace.current,
        kind: 'data',
        where: where,
        errorType: 'CorruptJsonQuarantined',
      );
    } catch (e) {
      // فشل الحجر نفسه لا يكسر الفكّ المتسامح؛ الأصل لم يُمسّ بعد،
      // والتسجيل هنا آخر محاولة إفصاح ممكنة.
      // ErrorLog.record لا يرمي (فشل تسجيله محصور داخله).
      await ErrorLog.instance.record(
        'corrupt JSON quarantine failed',
        StackTrace.current,
        kind: 'data',
        where: where,
        errorType: '${e.runtimeType}',
      );
    }
  }

  /// النسخة المحجورة لموضع [where] إن وُجدت — للفحص/الاسترداد
  /// اليدوي فقط، لا تُطبَّق تلقائيًا فوق بيانات المستخدم.
  static Future<String?> readQuarantined(String where) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(keyFor(where));
  }

  /// كل المواضع التي لها نسخة محجورة حاليًا.
  static Future<List<String>> quarantinedWheres() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs
        .getKeys()
        .where((k) => k.startsWith(keyPrefix))
        .map((k) => k.substring(keyPrefix.length))
        .toList(growable: false);
  }
}
