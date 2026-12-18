import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'vault2_crypto.dart';
import 'vault2_envelope.dart';

/// عميل قناة Android Keystore للجيب السري.
///
/// مفتاحان غير قابلين للتصدير داخل Keystore (StrongBox حيث توفر،
/// وإلا TEE/برمجي بحسب الجهاز):
/// - مفتاح الجهاز: يلفّ pepper ظرف v3، بلا شرط بصمة لأن PIN هو
///   عامل المصادقة في هذا المسار؛ لكنه مربوط بجهاز مفتوح القفل
///   (API 28+) فلا يعمل أوراكلًا والهاتف مقفل.
/// - مفتاح البصمة: يلفّ DEK نفسه، وفكّه مشروط بمصادقة بصمة قوية
///   عبر CryptoObject، ويُبطَل عند تسجيل بصمة جديدة. قبله كان DEK
///   صريحًا (base64) داخل flutter_secure_storage والبصمة بوابة
///   واجهة فقط؛ الآن البصمة شرط تشفيري فعلي.
///
/// كل دالة تعيد null/false عند غياب القناة (غير أندرويد/اختبارات)
/// أو فشل Keystore، فيرجع المخزن لمسار v1 القديم بدل كسر الفتح.
/// الاستثناء الوحيد: ظرف v3 موجود أصلًا وفشل فك pepperه لا يوجد
/// له بديل صامت — الفتح يفشل والبيانات تبقى كما هي.
class Vault2Keystore {
  Vault2Keystore._();

  static const MethodChannel channel =
      MethodChannel('com.au7md.thalab_app/vault_keystore');

  /// يلفّ pepper جديدًا بمفتاح الجهاز. يعيد base64(iv|ct|tag).
  static Future<String?> wrapPepper(Uint8List pepper) async {
    if (pepper.length != Vault2Envelope.pepperLen) return null;
    return _invokeString('wrapPepper', <String, dynamic>{
      'data': base64Encode(pepper),
    });
  }

  /// يفك pepper ملفوفًا بمفتاح الجهاز.
  static Future<Uint8List?> unwrapPepper(String pepperWrappedB64) async {
    final b64 = await _invokeString('unwrapPepper', <String, dynamic>{
      'data': pepperWrappedB64,
    });
    if (b64 == null) return null;
    final pepper = Vault2Crypto.b64ToBytes(b64);
    if (pepper == null || pepper.length != Vault2Envelope.pepperLen) {
      return null;
    }
    return pepper;
  }

  /// يلفّ DEK بمفتاح البصمة (التشفير لا يشترط مصادقة؛ الفك يشترط).
  static Future<String?> wrapDekForBiometric(Uint8List dek) async {
    if (dek.length != Vault2Crypto.keyLen) return null;
    return _invokeString('wrapDek', <String, dynamic>{
      'data': base64Encode(dek),
    });
  }

  /// يعرض موجّه البصمة مربوطًا بعملية الفك نفسها (CryptoObject):
  /// نجاح البصمة وحده يسمح للنظام بإتمام فك DEK. الإلغاء يعيد null.
  static Future<Uint8List?> unwrapDekWithBiometric(
    String wrappedB64, {
    required String title,
    required String subtitle,
    required String negativeButton,
  }) async {
    final b64 = await _invokeString('unwrapDekBiometric', <String, dynamic>{
      'data': wrappedB64,
      'title': title,
      'subtitle': subtitle,
      'negative': negativeButton,
    });
    if (b64 == null) return null;
    final dek = Vault2Crypto.b64ToBytes(b64);
    if (dek == null || dek.length != Vault2Crypto.keyLen) return null;
    return dek;
  }

  /// حذف مفتاحي Keystore (مسح الجيب الكامل فقط).
  static Future<bool> deleteKeys() async {
    try {
      return await channel.invokeMethod<bool>('deleteKeys') ?? false;
    } catch (e) {
      debugPrint('pocket keystore deleteKeys: $e');
      return false;
    }
  }

  /// مستوى حماية مفتاح الجهاز كما يبلّغه النظام:
  /// strongbox / trustedEnvironment / software / unknown.
  /// للتشخيص والتقرير فقط، لا يغيّر أي قرار فتح.
  static Future<String?> deviceKeySecurityLevel() =>
      _invokeString('deviceKeySecurityLevel', null);

  static Future<String?> _invokeString(
    String method,
    Map<String, dynamic>? args,
  ) async {
    try {
      return await channel.invokeMethod<String>(method, args);
    } catch (e) {
      // MissingPluginException على غير أندرويد، وPlatformException
      // عند إبطال مفتاح أو فشل Keystore: كلاهما «غير متاح» هنا،
      // والمخزن يقرر الرجوع أو الفشل الصريح بحسب الحالة.
      debugPrint('pocket keystore $method: $e');
      return null;
    }
  }
}
