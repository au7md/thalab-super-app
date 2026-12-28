import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'vault2_crypto.dart';
import 'vault2_envelope.dart';

/// قناة Keystore لم تردّ في المهلة: ليست «رقمًا غلطًا» ولا
/// «لا Keystore»، فلا تُحسب محاولة خاطئة ولا تُخفّض الحماية
/// لحزمة v1 بصمت. المخزن/الواجهة يعرضانها فشلًا قابلًا
/// للمحاولة، والعملية الأصلية قد تكمل في الخلفية (توليد مفتاح
/// StrongBox بطيء مثلًا) فتنجح المحاولة التالية فورًا.
/// Keystore موجود لكن مفتاحه مفقود/مُبطَل/فشل فكّه: ليست
/// «رقمًا غلطًا» أبدًا. تحمل رمزًا آمنًا للتشخيص فقط (لا سرّ).
class Vault2KeystoreUnavailableException implements Exception {
  final String code;
  const Vault2KeystoreUnavailableException(this.code);
  @override
  String toString() => 'Vault2KeystoreUnavailableException($code)';
}

class Vault2KeystoreTimeoutException implements Exception {
  final String method;
  const Vault2KeystoreTimeoutException(this.method);

  @override
  String toString() => 'Vault2KeystoreTimeoutException($method)';
}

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
///
/// وكل انتظار على القناة له مهلة صريحة: قناة لا تردّ (Keystore
/// عالق، موجّه بصمة لم يُعرض/لم يُجب) كانت تعلّق «جارٍ التحقق»
/// بلا نهاية وبلا مخرج إلا قتل التطبيق. المهلة ترمي
/// [Vault2KeystoreTimeoutException] فيعود المستخدم لحالة قابلة
/// للمحاولة، عدا الحذف/التشخيص فهما أفضل جهد ويعيدان false/null.
class Vault2Keystore {
  Vault2Keystore._();

  static const MethodChannel channel = MethodChannel(
    'com.au7md.thalab_app/vault_keystore',
  );

  /// مهلة عمليات اللف/الفك: توليد مفتاح StrongBox أول مرة على
  /// جهاز بطيء قد يأخذ ثوانيَ، لكنه لا يأخذ عشرين. غير ثابتة
  /// حتى تقصّرها الاختبارات فقط؛ كود الإنتاج لا يغيّرها.
  static Duration operationTimeout = const Duration(seconds: 25);

  /// مهلة موجّه البصمة: تشمل انتظار لمسة المستخدم نفسه، فهي
  /// أطول بكثير، لكنها ليست بلا نهاية لو لم يصل أي ردّ من النظام.
  static Duration biometricTimeout = const Duration(seconds: 90);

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

  /// يلفّ DEK بمفتاح البصمة. بلا نصوص موجّه: لفّ صامت خلفي
  /// (إعادة لفّ بعد فتح ناجح) ينجح على أجهزة تسمح بالتشفير
  /// بلا مصادقة ويفشل بأمان على غيرها فيبقى الملفوف القائم.
  /// بنصوص موجّه (تفعيل بفعل المستخدم): لفّ بموجّه بصمة
  /// مربوط بعملية التشفير نفسها، لأن أجهزة كثيرة تشترط
  /// المصادقة لكل عملية بما فيها التشفير فكان التفعيل
  /// الصامت يفشل عليها دائمًا رغم سلامة البصمة والمفتاح.
  static Future<String?> wrapDekForBiometric(
    Uint8List dek, {
    String? title,
    String? subtitle,
    String? negativeButton,
  }) async {
    if (dek.length != Vault2Crypto.keyLen) return null;
    if (title != null && subtitle != null && negativeButton != null) {
      return _invokeString(
        'wrapDekBiometric',
        <String, dynamic>{
          'data': base64Encode(dek),
          'title': title,
          'subtitle': subtitle,
          'negative': negativeButton,
        },
        timeout: biometricTimeout,
        joinInFlight: false,
      );
    }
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
    final b64 = await _invokeString(
      'unwrapDekBiometric',
      <String, dynamic>{
        'data': wrappedB64,
        'title': title,
        'subtitle': subtitle,
        'negative': negativeButton,
      },
      timeout: biometricTimeout,
      joinInFlight: false,
    );
    if (b64 == null) return null;
    final dek = Vault2Crypto.b64ToBytes(b64);
    if (dek == null || dek.length != Vault2Crypto.keyLen) return null;
    return dek;
  }

  /// حالة البصمة القوية: success / none_enrolled / no_hardware /
  /// hw_unavailable / unavailable، وnull حيث لا قناة (غير
  /// أندرويد/اختبارات) فلا يُرفض تفعيل بلا دليل. التفعيل بلا
  /// بصمة مسجّلة كان ينجح باللفّ وحده ثم الموجّه لا يظهر أبدًا.
  static Future<String?> biometricStatus() async {
    try {
      return await _invokeString('biometricStatus', null);
    } on Vault2KeystoreTimeoutException {
      return null;
    } on Vault2KeystoreUnavailableException {
      return null;
    }
  }

  /// عداد رتيب منذ إقلاع الجهاز شاملًا النوم
  /// (SystemClock.elapsedRealtime) لقفل المحاولات (M-04):
  /// لا يمسّه تغيير ساعة الحائط، ويتصفّر عند إعادة التشغيل
  /// فيكشفها المخزن برجوعه عن المرساة. null حيث لا قناة
  /// (غير أندرويد/اختبارات بلا بديل) أو فشل/مهلة قصيرة،
  /// فيرجع المخزن لموعد الحائط المقصوص بدل تعليق الفتح.
  static Future<int?> elapsedRealtimeMs() async {
    try {
      final ms = await channel
          .invokeMethod<int>('elapsedRealtimeMs')
          .timeout(const Duration(seconds: 2));
      return (ms != null && ms >= 0) ? ms : null;
    } catch (e) {
      debugPrint('pocket elapsedRealtime: $e');
      return null;
    }
  }

  /// حذف مفاتيح Keystore (مسح الجيب الكامل فقط). أفضل جهد:
  /// مهلته تعيد false ولا توقف بقية المسح ولا تعلّقه.
  static Future<bool> deleteKeys() async {
    try {
      return await channel
              .invokeMethod<bool>('deleteKeys')
              .timeout(operationTimeout) ??
          false;
    } catch (e) {
      debugPrint('pocket keystore deleteKeys: $e');
      return false;
    }
  }

  /// مستوى حماية مفتاح الجهاز كما يبلّغه النظام:
  /// strongbox / trustedEnvironment / software / unknown.
  /// للتشخيص والتقرير فقط، لا يغيّر أي قرار فتح.
  static Future<String?> deviceKeySecurityLevel() async {
    try {
      return await _invokeString('deviceKeySecurityLevel', null);
    } on Vault2KeystoreTimeoutException {
      return null;
    } on Vault2KeystoreUnavailableException {
      return null;
    }
  }

  /// عمليات قناة جارية بمفتاح (طريقة + وسائط): مهلة Dart لا
  /// تلغي العمل الأصلي، فإعادة المحاولة بعملية جديدة كانت
  /// تكدّس عمليات خلف عملية بطيئة/عالقة في Keystore حتى لا
  /// تصل أي محاولة. المحاولة المطابقة تنضم للجارية نفسها
  /// وتنتظر نتيجتها بنافذة مهلة جديدة، فبطء أصلي واحد لا
  /// يتحول لطابور لا ينتهي. وسائط مختلفة (pepper جديد عند
  /// إعادة إنشاء) عملية مختلفة فعلًا ولا تُدمج.
  static final Map<String, Future<String?>> _inFlight =
      <String, Future<String?>>{};
  static final Map<String, DateTime> _inFlightSince = <String, DateTime>{};

  /// سقف عمر الانضمام: عملية أصلية أقدم من هذا تُهجر ويبدأ
  /// نداء جديد، فلا يحبس ردّ قناة ضائع الفتح حتى إعادة تشغيل
  /// العملية. النيتف نفسه يردّ دائمًا قبل هذا بكثير بحرّاسه.
  /// غير ثابتة حتى تقصّرها الاختبارات فقط.
  static Duration inFlightJoinWindow = const Duration(seconds: 90);

  static Future<String?> _invokeString(
    String method,
    Map<String, dynamic>? args, {
    Duration? timeout,
    bool joinInFlight = true,
  }) async {
    // موجّه البصمة لا ينضم: موجّه عالق/ضائع الردّ لا يحبس
    // محاولة بصمة جديدة، والنيتف نفسه يرفض موجّهًا ثانيًا
    // متزامنًا بانشغال صريح إن كان الأول ما زال معروضًا.
    if (!joinInFlight) {
      try {
        return await _invokeOnce(
          method,
          args,
        ).timeout(timeout ?? operationTimeout);
      } on TimeoutException {
        debugPrint('pocket keystore $method: timeout');
        throw Vault2KeystoreTimeoutException(method);
      }
    }
    final key = '$method|${jsonEncode(args)}';
    var underlying = _inFlight[key];
    final since = _inFlightSince[key];
    if (underlying != null &&
        (since == null ||
            DateTime.now().difference(since) > inFlightJoinWindow)) {
      underlying = null;
    }
    if (underlying == null) {
      underlying = _invokeOnce(method, args);
      _inFlight[key] = underlying;
      _inFlightSince[key] = DateTime.now();
      // فرع صامت: نتيجة متأخرة بعد مهلة كل المنتظرين لا تصبح
      // خطأً غير مُمسك، والحذف عند الاكتمال فقط حتى تنضم
      // إعادة المحاولة للعملية نفسها ما دامت جارية.
      underlying.then<void>(
        (_) {
          if (identical(_inFlight[key], underlying)) {
            _inFlight.remove(key);
            _inFlightSince.remove(key);
          }
        },
        onError: (Object _) {
          if (identical(_inFlight[key], underlying)) {
            _inFlight.remove(key);
            _inFlightSince.remove(key);
          }
        },
      );
    }
    try {
      return await underlying.timeout(timeout ?? operationTimeout);
    } on TimeoutException {
      // لا ردّ في المهلة: حالة مميزة عن الفشل/الغياب حتى لا
      // تُحسب رقمًا غلطًا ولا تُخفّض الحماية بصمت (انظر الأعلى).
      // والانضمام يُهجر هنا: إعادة المحاولة كانت تنضم للعملية
      // العالقة نفسها حتى 90 ثانية فلا يصل نداء جديد أبدًا.
      // الفك النيتف بلا قفل واللف يردّ انشغالًا صريحًا، فنداء
      // جديد آمن ولا يتراكم خلف قفل.
      if (identical(_inFlight[key], underlying)) {
        _inFlight.remove(key);
        _inFlightSince.remove(key);
      }
      debugPrint('pocket keystore $method: timeout');
      throw Vault2KeystoreTimeoutException(method);
    }
  }

  static Future<String?> _invokeOnce(
    String method,
    Map<String, dynamic>? args,
  ) async {
    try {
      return await channel.invokeMethod<String>(method, args);
    } on PlatformException catch (e) {
      // انشغال أصلي صريح (قفل مفتاح/موجّه قائم): حالة مؤقتة
      // قابلة للمحاولة، لا «لا Keystore» فلا تُخفّض الحماية
      // لحزمة v1 ولا تُحسب رقمًا غلطًا.
      if (e.code == 'keystore_busy' || e.code == 'biometric_busy') {
        throw Vault2KeystoreTimeoutException(method);
      }
      // مفتاح مفقود/مُبطَل أو فشل فك حقيقي: سبب مميز يصل
      // للمخزن فلا يُحسب رقمًا غلطًا ولا يُقفل بعدّاد محاولات.
      debugPrint('pocket keystore $method: ${e.code}');
      throw Vault2KeystoreUnavailableException(e.code);
    } on Vault2KeystoreTimeoutException {
      rethrow;
    } on Vault2KeystoreUnavailableException {
      rethrow;
    } on MissingPluginException {
      // غير أندرويد/اختبارات بلا قناة: غياب حقيقي، والمخزن
      // يقرر الرجوع لـv1 عند الإنشاء فقط.
      return null;
    } catch (e) {
      debugPrint('pocket keystore $method: $e');
      throw Vault2KeystoreUnavailableException('channel_error');
    }
  }
}
