import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// سجل أخطاء بسيط على الجهاز: آخر [maxEntries] خطأ، من غير أي إرسال لأي مكان.
/// بيمسك أخطاء الواجهة (FlutterError) والأخطاء غير المتوقعة (PlatformDispatcher)
/// عشان المستخدم يقدر يشوفها أو يبعتها بنفسه لما يبلّغ عن مشكلة.
class ErrorLog {
  ErrorLog._();

  static final ErrorLog instance = ErrorLog._();

  static const String _key = 'error_log_v1';
  static const int maxEntries = 50;

  bool _installed = false;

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

  Future<void> record(String message, StackTrace? stack,
      {String kind = 'error'}) async {
    try {
      final entry = <String, String>{
        't': DateTime.now().toIso8601String(),
        'k': kind,
        'm': message.length > 2000 ? message.substring(0, 2000) : message,
        's': _shortStack(stack),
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

  Future<List<Map<String, String>>> entries() async {
    final list = await _read();
    return list.reversed.toList(growable: false);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// نص جاهز للمشاركة أو النسخ.
  Future<String> exportText() async {
    final list = await entries();
    if (list.isEmpty) return 'لا توجد أخطاء مسجلة.';
    final b = StringBuffer('سجل أخطاء الثعلب (${list.length} خطأ)\n');
    for (final e in list) {
      b.writeln('');
      b.writeln('[${e['t']}] (${e['k']})');
      b.writeln(e['m']);
      if ((e['s'] ?? '').isNotEmpty) {
        b.writeln(e['s']);
      }
    }
    return b.toString();
  }

  Future<List<Map<String, String>>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <Map<String, String>>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <Map<String, String>>[];
      return decoded
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry('$k', '$v')))
          .toList();
    } catch (_) {
      return <Map<String, String>>[];
    }
  }

  static String _shortStack(StackTrace? stack) {
    if (stack == null) return '';
    final lines = stack.toString().split('\n');
    return lines.take(8).join('\n');
  }
}
