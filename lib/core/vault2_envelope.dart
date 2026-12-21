import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/export.dart';

import 'vault2_crypto.dart';
import './error_log.dart';

/// ظرف مفاتيح الجيب v3: مقاومة تخمين PIN دون اتصال.
///
/// المشكلة في v1: مفتاح البيانات DEK ملفوف بمفتاح مشتق من PIN من
/// 6 أرقام فقط (مليون احتمال) عبر PBKDF2، وكل ما يلزم التخمين
/// (الملح + المغلّف) موجود في SharedPreferences. من يستخرج بيانات
/// التطبيق يخمّن دون اتصال حتى يجد الرقم، وقفل المحاولات في
/// الواجهة لا يعنيه.
///
/// حل v3: سرّ جهاز عشوائي 256 بت («pepper») لا يوجد صريحًا في أي
/// ملف؛ نسخته الوحيدة ملفوفة بمفتاح Android Keystore غير قابل
/// للتصدير (انظر VaultKeystoreChannel). مفتاح اللف النهائي:
///
///   kekPin  = PBKDF2-HMAC-SHA256(pin, salt, iterations)
///   wrapKey = HKDF-SHA256(IKM = kekPin || pepper, salt, info)
///   wrapped = AES-256-GCM(wrapKey, DEK, AAD = ترويسة الظرف)
///
/// استخراج prefs والملفات وحده لا يعطي المهاجم ما يخمّن ضده:
/// بلا pepper (256 بت داخل Keystore) لا يمكن التحقق من أي PIN.
/// الترويسة كلها مربوطة AAD، فتخفيض التكرارات أو تبديل
/// pepperWrapped يفشل فك التشفير.
///
/// حدود صريحة: من يملك الجهاز مفتوحًا أو صلاحيات root أو يستطيع
/// تشغيل كود داخل عملية التطبيق يقدر يستخدم Keystore كأوراكل
/// لفك pepper، وعندها يرجع التخمين لمليون احتمال بكلفة PBKDF2.
/// وفقدان مفتاح Keystore (أو نقل البيانات لجهاز آخر) يعني PIN
/// وحده لا يفتح الجيب؛ مسار النقل هو التصدير المشفر المستقل.
class Vault2Envelope {
  const Vault2Envelope({
    required this.iterations,
    required this.saltB64,
    required this.pepperWrappedB64,
    required this.wrapped,
  });

  static const String format = 'thalab-vault-kek';
  static const int version = 3;
  static const String kdfName = 'PBKDF2-HMAC-SHA256';

  /// تكرارات الإنشاء الجديد، بمستوى النسخة الاحتياطية المشفرة.
  /// محفوظة في الظرف ومربوطة AAD، فرفعها مستقبلًا لا يكسر القديم.
  static const int defaultIterations = 310000;
  static const int minAcceptedIterations = 100000;
  static const int maxAcceptedIterations = 1000000;

  static const int saltLen = 32;
  static const int pepperLen = 32;
  static const String _info = 'thalab-vault2-wrap-v3';

  final int iterations;
  final String saltB64;

  /// pepper ملفوف بمفتاح Keystore: base64(iv | ciphertext | tag).
  final String pepperWrappedB64;

  /// DEK ملفوف بصيغة Vault2Crypto النصية `v2:...` مع AAD.
  final String wrapped;

  String get _aad =>
      '$format|$version|$kdfName|$iterations|$saltB64|$pepperWrappedB64';

  String encode() => jsonEncode(<String, dynamic>{
    'format': format,
    'version': version,
    'kdf': kdfName,
    'iterations': iterations,
    'salt': saltB64,
    'pepperWrapped': pepperWrappedB64,
    'wrapped': wrapped,
  });

  /// قراءة صارمة: أي حقل ناقص أو قيمة خارج الحدود = null،
  /// فلا يتحول ظرف معدّل إلى مسار فتح أضعف.
  static Vault2Envelope? parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (e) {
      ErrorLog.instance.record(
        'vault: envelope JSON unreadable',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:envelope-parse',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
    if (decoded is! Map) return null;
    if (decoded['format'] != format ||
        decoded['version'] != version ||
        decoded['kdf'] != kdfName) {
      return null;
    }
    final iterations = decoded['iterations'];
    final saltB64 = decoded['salt'];
    final pepperWrappedB64 = decoded['pepperWrapped'];
    final wrapped = decoded['wrapped'];
    if (iterations is! int ||
        iterations < minAcceptedIterations ||
        iterations > maxAcceptedIterations ||
        saltB64 is! String ||
        pepperWrappedB64 is! String ||
        wrapped is! String ||
        !Vault2Crypto.isEncrypted(wrapped)) {
      return null;
    }
    final salt = Vault2Crypto.b64ToBytes(saltB64);
    final pepperWrapped = Vault2Crypto.b64ToBytes(pepperWrappedB64);
    if (salt == null || salt.length < 16 || salt.length > 64) return null;
    // iv ‏12 + pepper ‏32 + tag ‏16 على الأقل.
    if (pepperWrapped == null ||
        pepperWrapped.length < 12 + pepperLen + 16 ||
        pepperWrapped.length > 4096) {
      return null;
    }
    return Vault2Envelope(
      iterations: iterations,
      saltB64: saltB64,
      pepperWrappedB64: pepperWrappedB64,
      wrapped: wrapped,
    );
  }

  /// يبني ظرفًا جديدًا لنفس DEK (إنشاء/هجرة/تغيير PIN):
  /// المحتوى والفهرس والملفات لا تُعاد كتابتها ولا تشفيرها.
  static Future<Vault2Envelope> create({
    required String pin,
    required Uint8List dek,
    required Uint8List pepper,
    required String pepperWrappedB64,
    int iterations = defaultIterations,
  }) async => (await createWithWrapKey(
    pin: pin,
    dek: dek,
    pepper: pepper,
    pepperWrappedB64: pepperWrappedB64,
    iterations: iterations,
  )).$1;

  /// نفس [create] مع مفتاح اللف المحسوب أصلًا، للتحقق الراجع
  /// بعد الكتابة دون إعادة PBKDF2 ‏310k مرة ثانية: الاشتقاق
  /// حتمي، فمطابقة pepper المفكوك من Keystore للأصلي وفكّ
  /// الظرف المقروء راجعًا بهذا المفتاح (وAADه من القراءة نفسها)
  /// يثبتان أن [open] بنفس الرقم سيصل لنفس المفتاح ونفس DEK.
  /// كان التحقق يعيد الاشتقاق كاملًا فيضاعف زمن الإنشاء/الهجرة/
  /// تغيير الرقم (ثوانٍ إضافية تبدو تعليقًا) بلا أي قوة إضافية.
  /// المفتاح يبقى في ذاكرة العملية فقط ولا يُحفظ في أي مكان.
  static Future<(Vault2Envelope, Uint8List)> createWithWrapKey({
    required String pin,
    required Uint8List dek,
    required Uint8List pepper,
    required String pepperWrappedB64,
    int iterations = defaultIterations,
  }) async {
    final saltB64 = Vault2Crypto.bytesToB64(Vault2Crypto.randomBytes(saltLen));
    final wrapKey = await _wrapKey(pin, saltB64, iterations, pepper);
    final draft = Vault2Envelope(
      iterations: iterations,
      saltB64: saltB64,
      pepperWrappedB64: pepperWrappedB64,
      wrapped: '',
    );
    final wrapped = Vault2Crypto.encryptTextAad(
      Vault2Crypto.bytesToB64(dek),
      wrapKey,
      draft._aad,
    );
    return (
      Vault2Envelope(
        iterations: iterations,
        saltB64: saltB64,
        pepperWrappedB64: pepperWrappedB64,
        wrapped: wrapped,
      ),
      wrapKey,
    );
  }

  /// يفك DEK، ويعيد null لو PIN غلط أو pepper غلط أو الظرف معدّل.
  static Future<Uint8List?> open({
    required String pin,
    required Vault2Envelope bundle,
    required Uint8List pepper,
  }) async {
    if (pepper.length != pepperLen) return null;
    final wrapKey = await _wrapKey(
      pin,
      bundle.saltB64,
      bundle.iterations,
      pepper,
    );
    return openWithWrapKey(bundle: bundle, wrapKey: wrapKey);
  }

  /// فكّ DEK بمفتاح لفّ محسوب سلفًا (تحقق راجع بعد كتابة ظرف
  /// جديد فقط، انظر [createWithWrapKey]). AAD من الظرف المعطى
  /// نفسه، فأي تعديل على الترويسة المقروءة راجعًا يفشل الفك.
  static Uint8List? openWithWrapKey({
    required Vault2Envelope bundle,
    required Uint8List wrapKey,
  }) {
    final dekText = Vault2Crypto.decryptTextAad(
      bundle.wrapped,
      wrapKey,
      bundle._aad,
    );
    if (dekText == null) return null;
    final dek = Vault2Crypto.b64ToBytes(dekText);
    if (dek == null || dek.length != Vault2Crypto.keyLen) return null;
    return dek;
  }

  static Future<Uint8List> _wrapKey(
    String pin,
    String saltB64,
    int iterations,
    Uint8List pepper,
  ) async {
    final kekPin = await Vault2Crypto.deriveKeyAsync(
      pin,
      saltB64,
      iterationCount: iterations,
    );
    final salt = base64Decode(saltB64);
    final ikm = Uint8List(kekPin.length + pepper.length)
      ..setRange(0, kekPin.length, kekPin)
      ..setRange(kekPin.length, kekPin.length + pepper.length, pepper);
    return _hkdfSha256(ikm, salt, utf8.encode(_info), Vault2Crypto.keyLen);
  }

  /// HKDF-SHA256 (RFC 5869) فوق HMac الموجود أصلًا في pointycastle.
  static Uint8List _hkdfSha256(
    Uint8List ikm,
    Uint8List salt,
    List<int> info,
    int length,
  ) {
    Uint8List hmac(Uint8List key, List<int> data) {
      final mac = HMac(SHA256Digest(), 64)..init(KeyParameter(key));
      final input = Uint8List.fromList(data);
      mac.update(input, 0, input.length);
      final out = Uint8List(mac.macSize);
      mac.doFinal(out, 0);
      return out;
    }

    final prk = hmac(salt, ikm);
    final okm = <int>[];
    var block = Uint8List(0);
    var counter = 1;
    while (okm.length < length) {
      block = hmac(prk, <int>[...block, ...info, counter]);
      okm.addAll(block);
      counter++;
    }
    return Uint8List.fromList(okm.sublist(0, length));
  }
}
