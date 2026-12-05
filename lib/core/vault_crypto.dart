import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/export.dart';

/// تشفير محتوى الخزنة (الملاحظات وكبسولات الزمن) على الجهاز.
///
/// المفتاح مشتق من رقم الخزنة عبر PBKDF2-HMAC-SHA256، والتشفير AES-256-GCM
/// (المصادقة مدمجة: أي تعديل على الملف يجعله غير قابل للفك).
/// لا شيء يخرج من الجهاز ولا خدمة مدفوعة.
class VaultCrypto {
  VaultCrypto._();

  static const int iterations = 60000;
  static const int keyLen = 32;
  static const int nonceLen = 12;
  static const int _tagBits = 128;
  static const String prefix = 'v1:';

  /// بايتات عشوائية آمنة.
  static Uint8List randomBytes(int n) {
    final r = Random.secure();
    final b = Uint8List(n);
    for (var i = 0; i < n; i++) {
      b[i] = r.nextInt(256);
    }
    return b;
  }

  static String newSalt() => base64Encode(randomBytes(16));

  /// مفتاح 32 بايت من الرقم السري + الملح.
  static Uint8List deriveKey(String pin, String saltB64) {
    final salt = base64Decode(saltB64);
    final d = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iterations, keyLen));
    return d.process(Uint8List.fromList(utf8.encode(pin)));
  }

  /// نفس deriveKey لكن في isolate منفصل حتى لا تتجمّد الواجهة أثناء كتابة الرقم.
  static Future<Uint8List> deriveKeyAsync(String pin, String saltB64) =>
      compute(_deriveKeyJob, <String>[pin, saltB64]);

  static Uint8List _deriveKeyJob(List<String> args) =>
      deriveKey(args[0], args[1]);

  /// يشفّر نصاً ويُعيد "v1:<base64(nonce|مشفّر|tag)>".
  static String encryptText(String plain, Uint8List key) {
    final nonce = randomBytes(nonceLen);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), _tagBits, nonce, Uint8List(0)),
      );
    final ct = cipher.process(Uint8List.fromList(utf8.encode(plain)));
    final out = Uint8List(nonce.length + ct.length)
      ..setRange(0, nonce.length, nonce)
      ..setRange(nonce.length, nonce.length + ct.length, ct);
    return '$prefix${base64Encode(out)}';
  }

  /// يفك التشفير، ويُعيد null لو المفتاح غلط أو المحتوى تالف.
  static String? decryptText(String blob, Uint8List key) {
    if (!blob.startsWith(prefix)) return null;
    try {
      final raw = base64Decode(blob.substring(prefix.length));
      if (raw.length <= nonceLen + 16) return null;
      final nonce = raw.sublist(0, nonceLen);
      final ct = raw.sublist(nonceLen);
      final cipher = GCMBlockCipher(AESEngine())
        ..init(
          false,
          AEADParameters(KeyParameter(key), _tagBits, nonce, Uint8List(0)),
        );
      return utf8.decode(cipher.process(ct));
    } catch (_) {
      return null;
    }
  }

  /// هل هذا النص مشفّراً بهذه الصيغة؟
  static bool isEncrypted(String? value) =>
      value != null && value.startsWith(prefix);

  static String bytesToB64(Uint8List b) => base64Encode(b);

  static Uint8List? b64ToBytes(String s) {
    try {
      return base64Decode(s);
    } catch (_) {
      return null;
    }
  }
}
