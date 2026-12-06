import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/export.dart';

/// تشفير محتوى الخزنة الجديدة (صور، ملفات، ملاحظات).
///
/// مفتاح مستقل تماماً عن خزنة الملاحظات القديمة (vault_crypto.dart):
/// تغيير رقم هذه الخزنة أو مسحها لا يمسّ بيانات الخزنة القديمة إطلاقاً،
/// والعكس صحيح. المفتاح مشتق من رقم سري من 6 أرقام عبر PBKDF2-HMAC-SHA256،
/// والتشفير AES-256-GCM (أي تعديل على الملف يجعله غير قابل للفك).
class Vault2Crypto {
  Vault2Crypto._();

  /// أطول من القديمة (60 ألف) لأن الرقم هنا 6 أرقام: مساحة تخمين أقل بكثير.
  static const int iterations = 100000;
  static const int keyLen = 32;
  static const int nonceLen = 12;
  static const int _tagBits = 128;
  static const String prefix = 'v2:';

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

  /// نفس deriveKey لكن في isolate منفصل حتى لا تتجمّد الواجهة.
  static Future<Uint8List> deriveKeyAsync(String pin, String saltB64) =>
      compute(_deriveKeyJob, <String>[pin, saltB64]);

  static Uint8List _deriveKeyJob(List<String> args) =>
      deriveKey(args[0], args[1]);

  /// يشفّر نصاً ويُعيد "v2:<base64(nonce|مشفّر|tag)>".
  static String encryptText(String plain, Uint8List key) =>
      '$prefix${base64Encode(encryptBytes(utf8.encode(plain), key))}';

  /// يفك التشفير، ويُعيد null لو المفتاح غلط أو المحتوى تالف.
  static String? decryptText(String blob, Uint8List key) {
    if (!blob.startsWith(prefix)) return null;
    final raw = b64ToBytes(blob.substring(prefix.length));
    if (raw == null) return null;
    final plain = decryptBytes(raw, key);
    if (plain == null) return null;
    try {
      return utf8.decode(plain);
    } catch (_) {
      return null;
    }
  }

  /// يشفّر بايتات (ملف/صورة) ويُعيد nonce|مشفّر|tag.
  static Uint8List encryptBytes(List<int> plain, Uint8List key) {
    final nonce = randomBytes(nonceLen);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), _tagBits, nonce, Uint8List(0)),
      );
    final ct = cipher.process(Uint8List.fromList(plain));
    final out = Uint8List(nonce.length + ct.length)
      ..setRange(0, nonce.length, nonce)
      ..setRange(nonce.length, nonce.length + ct.length, ct);
    return out;
  }

  /// يفك تشفير بايتات، ويُعيد null لو المفتاح غلط أو الملف تالف.
  static Uint8List? decryptBytes(Uint8List blob, Uint8List key) {
    if (blob.length <= nonceLen + 16) return null;
    try {
      final nonce = blob.sublist(0, nonceLen);
      final ct = blob.sublist(nonceLen);
      final cipher = GCMBlockCipher(AESEngine())
        ..init(
          false,
          AEADParameters(KeyParameter(key), _tagBits, nonce, Uint8List(0)),
        );
      return cipher.process(ct);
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
