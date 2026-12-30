import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/export.dart';

import '../l10n/app_localizations.dart';
import 'locale_controller.dart';
import './error_log.dart';

/// نسخة احتياطية مشفّرة اختياريًا بكلمة مرور يختارها المستخدم.
///
/// التشفير يلفّ نفس حمولة التصدير العادية (JSON v3 بعد استبعاد الأسرار
/// في backup_prefs.dart) — مفيش مسار تصدير موازي، فالخزنة والأسرار
/// مستثناة من النسخة المشفّرة زي العادية بالظبط.
///
/// الصيغة ظرف JSON مُصدَّر الإصدار ومميَّز بوضوح عن النص العادي:
/// ```json
/// {
///   "app": "Thalab Super App",
///   "format": "thalab-encrypted-backup",
///   "version": 1,
///   "kdf": "PBKDF2-HMAC-SHA256",
///   "iterations": 310000,
///   "cipher": "AES-256-GCM",
///   "salt": "<base64: 32 بايت عشوائي>",
///   "nonce": "<base64: 12 بايت عشوائي>",
///   "ciphertext": "<base64: مشفّر + وسم مصادقة 128 بت>"
/// }
/// ```
/// الترويسة (كل الحقول ما عدا ciphertext) مربوطة كبيانات مصادقة إضافية
/// AAD، فأي تعديل عليها — كتخفيض عدد التكرارات — يفشل فك التشفير.
/// كلمة المرور لا تُخزَّن ولا تُسجَّل في أي مكان؛ نسيانها يعني النسخة
/// غير قابلة للاستعادة نهائيًا.

/// سبب فشل فك نسخة مشفّرة، من غير تسريب أي تفاصيل عن كلمة المرور.
enum BackupCryptoError {
  /// النص ليس ظرف نسخة مشفّرة أصلاً.
  notEncrypted,

  /// ظرف ناقص أو تالف البنية (حقول غائبة/أنواع غلط/base64 فاسد).
  malformed,

  /// إصدار أو خوارزمية لا يعرفها هذا الإصدار من التطبيق.
  unsupported,

  /// كلمة مرور خاطئة أو محتوى مُعدَّل — GCM لا يفرّق بينهما، وده مقصود.
  wrongPasswordOrTampered,

  /// كلمة المرور أقصر من الحد الأدنى عند الإنشاء.
  passwordTooShort,
}

class BackupCryptoException implements Exception {
  const BackupCryptoException(this.error);

  final BackupCryptoError error;

  @override
  String toString() => 'BackupCryptoException(${error.name})';
}

class BackupCrypto {
  BackupCrypto._();

  static const String format = 'thalab-encrypted-backup';
  static const int envelopeVersion = 1;
  static const String kdfName = 'PBKDF2-HMAC-SHA256';
  static const String cipherName = 'AES-256-GCM';

  /// تكرارات PBKDF2 للإنشاء الجديد: مساوية لظرف الخزنة v3
  /// (310000) وأعلى من مسارها القديم (100000)، لأن ملف النسخة
  /// بيخرج من الجهاز ويتعرض لهجوم تخمين دون اتصال. الرقم
  /// محفوظ في الظرف، فرفعه مستقبلاً لا يكسر النسخ القديمة.
  static const int defaultIterations = 310000;

  /// حدود قبول عند الفك: تمنع ملفًا خبيثًا من تعليق التطبيق بتكرارات
  /// ضخمة، وتمنع قيمًا عبثية. الترويسة مربوطة AAD فلا يمكن تخفيض
  /// التكرارات في ملف حقيقي من غير إفشال الفك.
  static const int minAcceptedIterations = 1000;
  static const int maxAcceptedIterations = 1000000;

  static const int minPasswordLength = 8;
  static const int _saltLen = 32;
  static const int _nonceLen = 12;
  static const int _keyLen = 32;
  static const int _tagBits = 128;

  /// سقف حجم النص المشفّر (base64) ضد ملفات ملصوقة عملاقة تعلّق الفك.
  static const int _maxCiphertextChars = 32 * 1024 * 1024;

  /// هل النص ظرف نسخة مشفّرة؟ (فحص بنية خفيف، من غير فك تشفير)
  static bool isEncryptedBackupJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map && decoded['format'] == format;
    } catch (e) {
      ErrorLog.instance.record(
        'backup: value is not an encrypted envelope',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:not-encrypted-probe',
        errorType: '${e.runtimeType}',
      );
      return false;
    }
  }

  /// يشفّر حمولة النسخة العادية ويعيد نص الظرف JSON.
  ///
  /// [iterations] قابل للضبط للاختبارات فقط عمليًا؛ الإنتاج يستخدم
  /// [defaultIterations].
  static String encryptBackupJson(
    String plaintextJson,
    String password, {
    int iterations = defaultIterations,
  }) {
    if (password.length < minPasswordLength) {
      throw const BackupCryptoException(BackupCryptoError.passwordTooShort);
    }
    if (iterations < minAcceptedIterations ||
        iterations > maxAcceptedIterations) {
      throw ArgumentError.value(
        iterations,
        'iterations',
        lookupAppLocalizations(LocaleController.instance.locale.value)
            .backupCryptoOutOfRange,
      );
    }
    final salt = _randomBytes(_saltLen);
    final nonce = _randomBytes(_nonceLen);
    final header = <String, dynamic>{
      'app': 'Thalab Super App',
      'format': format,
      'version': envelopeVersion,
      'kdf': kdfName,
      'iterations': iterations,
      'cipher': cipherName,
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
    };
    final key = _deriveKey(password, salt, iterations);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), _tagBits, nonce, _aad(header)),
      );
    final ct = cipher.process(Uint8List.fromList(utf8.encode(plaintextJson)));
    final envelope = <String, dynamic>{
      ...header,
      'ciphertext': base64Encode(ct),
    };
    return const JsonEncoder.withIndent('  ').convert(envelope);
  }

  /// يفك ظرفًا مشفّرًا ويعيد حمولة النسخة العادية كنص JSON.
  ///
  /// يرمي [BackupCryptoException] عند أي مشكلة؛ لا يعيد نصًا جزئيًا أبدًا.
  /// التحقق من صلاحية الحمولة نفسها مسؤولية المستدعي قبل أي استعادة.
  static String decryptBackupJson(String envelopeJson, String password) {
    final Object? decoded;
    try {
      decoded = jsonDecode(envelopeJson);
    } catch (e) {
      ErrorLog.instance.record(
        'backup: envelope is not valid JSON',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:envelope-parse',
        errorType: '${e.runtimeType}',
      );
      throw const BackupCryptoException(BackupCryptoError.notEncrypted);
    }
    if (decoded is! Map || decoded['format'] != format) {
      throw const BackupCryptoException(BackupCryptoError.notEncrypted);
    }
    if (decoded['app'] != 'Thalab Super App' ||
        decoded['version'] != envelopeVersion ||
        decoded['kdf'] != kdfName ||
        decoded['cipher'] != cipherName) {
      throw const BackupCryptoException(BackupCryptoError.unsupported);
    }
    final iterations = decoded['iterations'];
    final saltB64 = decoded['salt'];
    final nonceB64 = decoded['nonce'];
    final ciphertextB64 = decoded['ciphertext'];
    if (iterations is! int ||
        iterations < minAcceptedIterations ||
        iterations > maxAcceptedIterations ||
        saltB64 is! String ||
        nonceB64 is! String ||
        ciphertextB64 is! String ||
        ciphertextB64.length > _maxCiphertextChars) {
      throw const BackupCryptoException(BackupCryptoError.malformed);
    }
    final Uint8List salt;
    final Uint8List nonce;
    final Uint8List ct;
    try {
      salt = base64Decode(saltB64);
      nonce = base64Decode(nonceB64);
      ct = base64Decode(ciphertextB64);
    } catch (e) {
      ErrorLog.instance.record(
        'backup: envelope fields are not base64',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:fields-decode',
        errorType: '${e.runtimeType}',
      );
      throw const BackupCryptoException(BackupCryptoError.malformed);
    }
    if (salt.length < 16 ||
        salt.length > 64 ||
        nonce.length != _nonceLen ||
        ct.length <= _tagBits ~/ 8) {
      throw const BackupCryptoException(BackupCryptoError.malformed);
    }
    // إعادة بناء الترويسة بنفس ترتيب الإنشاء من القيم المقروءة:
    // أي تعديل على أي حقل يغيّر AAD ويفشل وسم GCM.
    final header = <String, dynamic>{
      'app': decoded['app'],
      'format': decoded['format'],
      'version': decoded['version'],
      'kdf': decoded['kdf'],
      'iterations': iterations,
      'cipher': decoded['cipher'],
      'salt': saltB64,
      'nonce': nonceB64,
    };
    final key = _deriveKey(password, salt, iterations);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(KeyParameter(key), _tagBits, nonce, _aad(header)),
      );
    try {
      return utf8.decode(cipher.process(ct));
    } catch (e) {
      ErrorLog.instance.record(
        'backup: decrypted payload is not UTF-8',
        StackTrace.current,
        kind: 'backup',
        where: 'backup:decrypt-utf8',
        errorType: '${e.runtimeType}',
      );
      throw const BackupCryptoException(
        BackupCryptoError.wrongPasswordOrTampered,
      );
    }
  }

  /// نفس التشفير في isolate منفصل: اشتقاق المفتاح ثقيل ولا يجب أن
  /// يجمّد الواجهة.
  static Future<String> encryptBackupJsonAsync(
    String plaintextJson,
    String password,
  ) => compute(_encryptJob, <String>[plaintextJson, password]);

  static String _encryptJob(List<String> args) =>
      encryptBackupJson(args[0], args[1]);

  /// نفس الفك في isolate منفصل. الاستثناء يعبر الـisolate كخطأ عام،
  /// فنحوّل النتيجة لخريطة صغيرة تحمل نوع الخطأ من غير كلمة المرور.
  static Future<String> decryptBackupJsonAsync(
    String envelopeJson,
    String password,
  ) async {
    final result = await compute(_decryptJob, <String>[envelopeJson, password]);
    final error = result['error'];
    if (error is String) {
      throw BackupCryptoException(
        BackupCryptoError.values.firstWhere(
          (e) => e.name == error,
          orElse: () => BackupCryptoError.malformed,
        ),
      );
    }
    return result['plaintext'] as String;
  }

  static Map<String, String> _decryptJob(List<String> args) {
    try {
      return {'plaintext': decryptBackupJson(args[0], args[1])};
    } on BackupCryptoException catch (e) {
      return {'error': e.error.name};
    }
  }

  static Uint8List _aad(Map<String, dynamic> header) =>
      Uint8List.fromList(utf8.encode(jsonEncode(header)));

  static Uint8List _deriveKey(String password, Uint8List salt, int iterations) {
    final d = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iterations, _keyLen));
    return d.process(Uint8List.fromList(utf8.encode(password)));
  }

  static Uint8List _randomBytes(int n) {
    final r = Random.secure();
    final b = Uint8List(n);
    for (var i = 0; i < n; i++) {
      b[i] = r.nextInt(256);
    }
    return b;
  }
}
