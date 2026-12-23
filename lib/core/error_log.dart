import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';

/// سجل أخطاء بسيط على الجهاز: آخر [maxEntries] خطأ، من غير أي إرسال لأي مكان.
/// بيمسك أخطاء الواجهة (FlutterError) والأخطاء غير المتوقعة (PlatformDispatcher)
/// عشان المستخدم يقدر يشوفها أو يبعتها بنفسه لما يبلّغ عن مشكلة.
///
/// الخصوصية: أي نص بيتسجل أو يتعرض أو يتصدّر بيعدّي على [redactSensitive]
/// الأول، فالمسارات والإحداثيات والرموز وأرقام PIN ما تتخزنش ولا تطلع برة
/// الجهاز أصلًا. والسجل مستبعد من النسخ الاحتياطي (backup_prefs).
class ErrorLog {
  ErrorLog._();

  static final ErrorLog instance = ErrorLog._();

  static const String _key = 'error_log_v1';
  static const int maxEntries = 50;

  /// العلامة اللي بتتحط مكان أي جزء حساس اتشال.
  static const String redactedMark = '•••';

  bool _installed = false;

  /// سلسلة تسجيل متسلسلة: أخطاء متزامنة كانت تقرأ القائمة نفسها
  /// وتكتب فوق بعضها فيضيع بعضها.
  Future<void> _queue = Future<void>.value();

  /// يبدأ الاعتراض. بيتنادى مرة واحدة من main().
  void install() {
    if (_installed) return;
    _installed = true;

    final previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      // بنسجّل وبنكمل للمعالج الأصلي (في وضع التطوير بيطبع ويفتح الشاشة الحمراء).
      record(details.exceptionAsString(), details.stack, kind: 'flutter');
      previous?.call(details);
    };

    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      record(error.toString(), stack, kind: 'async');
      return true; // اتعالج: سجّلناه
    };
  }

  /// آخر وقت سُجّل فيه كل موضع — للـdedupe: نفس [where] في نفس
  /// الدقيقة يتسجل مرة واحدة، فما يزيحش الأخطاء المهمة من السجل.
  final Map<String, DateTime> _lastWhere = <String, DateTime>{};

  /// نافذة الـdedupe: نفس [where] خلال المدة دي يتسجل مرة واحدة.
  static const Duration dedupeWindow = Duration(minutes: 1);

  /// تسجيل خطأ ابتُلع قصدًا في catchError (قناة أصلية غائبة،
  /// تحديث ويدجت، مزامنة خلفية…): السلوك يبقى متسامحًا، لكن
  /// الفشل لا يبقى صامتًا. النوع والموضع فقط، بلا نص الخطأ.
  static void recordSwallowed(
    Object error, {
    required String where,
    String kind = 'swallowed',
  }) {
    instance.record(
      'swallowed async error',
      null,
      kind: kind,
      where: where,
      errorType: '${error.runtimeType}',
    );
  }

  Future<void> record(
    String message,
    StackTrace? stack, {
    String kind = 'error',
    String? where,
    String? errorType,
  }) {
    // غياب ملف متوقع (صفحة غير منزّلة، مؤقت نُظّف، ملف نُقل)
    // جواب فحص لا خطأ: لا يزحم السجل ولا يزيح أخطاء حقيقية.
    if (errorType == 'PathNotFoundException') {
      return Future<void>.value();
    }
    final key = (where == null || where.isEmpty) ? message : where;
    final now = DateTime.now();
    final last = _lastWhere[key];
    if (last != null && now.difference(last) < dedupeWindow) {
      return Future<void>.value();
    }
    _lastWhere[key] = now;
    final task = _queue.then(
      (_) => _recordNow(
        message,
        stack,
        kind: kind,
        where: where,
        errorType: errorType,
      ),
    );
    // استثناء موثّق لسياسة catchError: فشل التسجيل نفسه لا يُسجَّل
    // (حلقة لا نهائية)؛ _recordNow يحصر فشله أصلًا.
    _queue = task.catchError((_) {});
    return task;
  }

  Future<void> _recordNow(
    String message,
    StackTrace? stack, {
    String kind = 'error',
    String? where,
    String? errorType,
  }) async {
    try {
      final clean = redactSensitive(message);
      final entry = <String, String>{
        't': DateTime.now().toIso8601String(),
        'k': kind,
        'm': clean.length > 2000 ? clean.substring(0, 2000) : clean,
        's': redactSensitive(_shortStack(stack)),
        'w': redactSensitive(where ?? ''),
        'x': redactSensitive(errorType ?? ''),
      };
      final list = await _read();
      list.add(entry);
      while (list.length > maxEntries) {
        list.removeAt(0);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(list));
    } catch (_) {
      // لو حتى التسجيل فشل، مايحصلش انهيار تاني.
    }
  }

  /// الأخطاء الأحدث أولًا، منقّحة دايمًا — حتى اللي اتسجل قبل إضافة
  /// التنقيح، عشان العرض والمشاركة ما يسرّبوش حاجة قديمة.
  Future<List<Map<String, String>>> entries() async {
    final list = await _read();
    return list.reversed
        .map(
          (e) => <String, String>{
            't': e['t'] ?? '',
            'k': e['k'] ?? '',
            'm': redactSensitive(e['m'] ?? ''),
            's': redactSensitive(e['s'] ?? ''),
            'w': redactSensitive(e['w'] ?? ''),
            'x': redactSensitive(e['x'] ?? ''),
          },
        )
        .toList(growable: false);
  }

  Future<void> clear() async {
    _lastWhere.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// نص جاهز للمشاركة أو النسخ، منقّح. [title] و[emptyText] بييجوا من
  /// الواجهة مترجمين؛ والافتراضي بلغة التطبيق الحالية من ARB.
  Future<String> exportText({String? title, String? emptyText}) async {
    final l10n = lookupAppLocalizations(LocaleController.instance.locale.value);
    final list = await entries();
    if (list.isEmpty) return emptyText ?? l10n.errorLogExportEmpty;
    final b = StringBuffer(
      '${title ?? l10n.errorLogExportTitle} (${list.length})\n',
    );
    for (final e in list) {
      b.writeln('');
      final where = e['w'] ?? '';
      b.writeln('[${e['t']}] (${e['k']})${where.isEmpty ? '' : ' $where'}');
      b.writeln(e['m']);
      if ((e['x'] ?? '').isNotEmpty) {
        b.writeln('type: ${e['x']}');
      }
      if ((e['s'] ?? '').isNotEmpty) {
        b.writeln(e['s']);
      }
    }
    return b.toString();
  }

  /// يشيل الأجزاء الحساسة من نص خطأ قبل ما يتخزن أو يتعرض أو يتشـارك:
  /// مسارات ملفات الجهاز، روابط file/content، رموز وصول (Bearer/JWT/طويلة)،
  /// قيم موسومة (password/pin/token/الرقم السري…)، إحداثيات موقع دقيقة،
  /// بريد إلكتروني، وسلاسل أرقام طويلة (هاتف/بطاقة). بيحافظ على نوع الخطأ
  /// ووصفه العام عشان السجل يفضل مفيد في التشخيص.
  ///
  /// حدّ صريح: ده تنقيح بأنماط، فالنص الحر اللي الاستثناء نفسه حاشره
  /// (مثلًا محتوى ملاحظة) مايتعرّفش عليه تلقائيًا — عشان كده المستخدم
  /// بيشوف السجل بنفسه قبل أي مشاركة، ومفيش إرسال تلقائي أبدًا.
  static String redactSensitive(String input) {
    if (input.isEmpty) return input;
    var out = input;
    // JWT
    out = out.replaceAll(
      RegExp(r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+'),
      redactedMark,
    );
    // Authorization: Bearer/Basic <token>
    out = out.replaceAllMapped(
      RegExp(r'\b(Bearer|Basic)\s+\S+', caseSensitive: false),
      (m) => '${m[1]} $redactedMark',
    );
    // معاملات حساسة في روابط (?token=…&key=…)
    out = out.replaceAllMapped(
      RegExp(
        r'([?&](?:access_token|refresh_token|token|api[_-]?key|key|secret|password|passwd|pin|auth|session|code)=)[^&\s"'
        "'"
        r']+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}$redactedMark',
    );
    // قيم موسومة بالإنجليزي: password=… / pin: … / vault: …
    out = out.replaceAllMapped(
      RegExp(
        r'\b(password|passwd|pwd|pin|otp|token|secret|api[_-]?key|auth|credential|vault)\b(\s*[:=]\s*)[^\s&,;]+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}$redactedMark',
    );
    // قيم موسومة بالعربي وبعدها أرقام: الرقم السري 1234 / كلمة المرور: …
    out = out.replaceAllMapped(
      RegExp(
        r'(الرقم السري|كلمة المرور|كلمة السر|رمز التحقق|رمز الدخول)(\s*[:=]?\s*)[^\s،,;]+',
      ),
      (m) => '${m[1]}${m[2]}$redactedMark',
    );
    // روابط ملفات ومحتوى الجهاز
    out = out.replaceAll(RegExp(r'(?:file|content)://\S+'), redactedMark);
    // مسارات مطلقة على الجهاز (اسم الملف نفسه ممكن يكون حساس)
    out = out.replaceAll(
      RegExp(
        r'/(?:data|storage|sdcard|home|Users|private|var|tmp|mnt|emulated)(?:/[^\s:'
        "'"
        r'"()\[\]]*)+',
      ),
      redactedMark,
    );
    out = out.replaceAll(
      RegExp(
        r'[A-Za-z]:\\[^\s'
        "'"
        r'"]+',
      ),
      redactedMark,
    );
    // إحداثيات موسومة
    out = out.replaceAllMapped(
      RegExp(
        r'\b(lat|lng|lon|latitude|longitude)(\s*[:=]\s*)-?\d+\.\d+',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${m[2]}$redactedMark',
    );
    // زوج إحداثيات دقيق: 30.044420, 31.235712
    out = out.replaceAll(
      RegExp(r'-?\d{1,3}\.\d{4,}\s*,\s*-?\d{1,3}\.\d{4,}'),
      redactedMark,
    );
    // بريد إلكتروني
    out = out.replaceAll(RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+'), redactedMark);
    // رموز طويلة مختلطة حروف وأرقام (مفاتيح/بصمات)
    out = out.replaceAll(
      RegExp(
        r'(?=[A-Za-z0-9_-]*\d)(?=[A-Za-z0-9_-]*[A-Za-z])[A-Za-z0-9_-]{32,}',
      ),
      redactedMark,
    );
    // سلاسل أرقام طويلة، مفصولة أو متصلة (هاتف/بطاقة/حساب)
    out = out.replaceAll(RegExp(r'(?:\d[ -]?){12,}\d'), redactedMark);
    out = out.replaceAll(RegExp(r'\b\d{9,}\b'), redactedMark);
    return out;
  }

  Future<List<Map<String, String>>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <Map<String, String>>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        await _quarantineCorrupt(prefs, raw);
        return <Map<String, String>>[];
      }
      return decoded
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry('$k', '$v')))
          .toList();
    } catch (_) {
      // سجل تالف: نسخة محجورة قبل أن يكتب التسجيل التالي فوقه،
      // ولا تسجيل هنا (التسجيل نفسه يقرأ من هذا الموضع).
      await _quarantineCorrupt(prefs, raw);
      return <Map<String, String>>[];
    }
  }

  /// يحفظ نسخة من سجل تالف تحت مفتاح حجر (نفس بادئة
  /// CorruptJsonQuarantine) بلا استيراد دائري معها.
  Future<void> _quarantineCorrupt(SharedPreferences prefs, String raw) async {
    const key = 'corrupt_json_backup_v1:error-log:read';
    try {
      if (prefs.getString(key) != raw) {
        await prefs.setString(key, raw);
      }
    } catch (e) {
      debugPrint('error log quarantine: $e');
    }
  }

  static String _shortStack(StackTrace? stack) {
    if (stack == null) return '';
    final lines = stack.toString().split('\n');
    return lines.take(8).join('\n');
  }
}

/// مجموعة أخطاء متطابقة (نفس النوع وأول سطر من الرسالة) لعرض أوضح:
/// بدل ٢٠ سطر شبه بعض، سطر واحد بعدّاد وآخر وقت حصل فيه.
class ErrorLogGroup {
  const ErrorLogGroup({
    required this.kind,
    required this.message,
    required this.stack,
    required this.count,
    required this.latestTime,
    required this.firstTime,
  });

  final String kind;

  /// رسالة أحدث مرة (منقّحة، زي ما جت من [ErrorLog.entries]).
  final String message;

  /// تتبّع أحدث مرة فيه تتبّع غير فارغ.
  final String stack;
  final int count;

  /// وقت أحدث مرة (ISO كما هو مخزن).
  final String latestTime;

  /// وقت أول مرة ظهرت في السجل الحالي (ISO).
  final String firstTime;
}

/// يجمّع [entries] (الأحدث أولًا كما ترجع من [ErrorLog.entries]) ويرتّب
/// المجموعات بالأحدث. دالة نقية قابلة للاختبار، من غير تغيير صيغة التخزين.
List<ErrorLogGroup> groupErrorEntries(List<Map<String, String>> entries) {
  final order = <String>[];
  final byKey = <String, _GroupAcc>{};
  for (final e in entries) {
    final message = e['m'] ?? '';
    final firstLine = message.split('\n').first.trim();
    final key = '${e['k'] ?? ''}\n$firstLine';
    final acc = byKey[key];
    if (acc == null) {
      order.add(key);
      byKey[key] = _GroupAcc(
        kind: e['k'] ?? '',
        message: message,
        stack: e['s'] ?? '',
        latestTime: e['t'] ?? '',
        firstTime: e['t'] ?? '',
      );
    } else {
      acc.count++;
      acc.firstTime = e['t'] ?? acc.firstTime;
      if (acc.stack.isEmpty && (e['s'] ?? '').isNotEmpty) {
        acc.stack = e['s']!;
      }
    }
  }
  return [
    for (final key in order)
      ErrorLogGroup(
        kind: byKey[key]!.kind,
        message: byKey[key]!.message,
        stack: byKey[key]!.stack,
        count: byKey[key]!.count,
        latestTime: byKey[key]!.latestTime,
        firstTime: byKey[key]!.firstTime,
      ),
  ];
}

class _GroupAcc {
  _GroupAcc({
    required this.kind,
    required this.message,
    required this.stack,
    required this.latestTime,
    required this.firstTime,
  });

  final String kind;
  final String message;
  String stack;
  int count = 1;
  final String latestTime;
  String firstTime;
}
