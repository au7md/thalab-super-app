import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pointycastle/export.dart';

import './error_log.dart';

/// تشفير محتوى «خزنة الثعلب السرية» (حسابات، ملاحظات، ملفات، كبسولات).
///
/// الخزنة القديمة وتشفيرها حُذفا نهائيًا بأمر أحمد وبلا ترحيل، فهذا
/// التشفير الوحيد للجيب. المفتاح مشتق من رقم سري من 6 أرقام عبر
/// PBKDF2-HMAC-SHA256، والتشفير AES-256-GCM (أي تعديل على الملف
/// يجعله غير قابل للفك).
class Vault2Crypto {
  Vault2Crypto._();

  /// 100 ألف تكرار: الرقم 6 أرقام فقط، فمساحة التخمين صغيرة.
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
  /// [iterationCount] لظرف v3 (310k)؛ الافتراضي يبقي v1 كما هو.
  static Uint8List deriveKey(
    String pin,
    String saltB64, {
    int iterationCount = iterations,
  }) {
    final salt = base64Decode(saltB64);
    final d = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iterationCount, keyLen));
    return d.process(Uint8List.fromList(utf8.encode(pin)));
  }

  /// سقف انتظار اشتقاق واحد: 310 ألف تكرار PBKDF2 نقي في Dart
  /// يأخذ ثوانيَ على هاتف بطيء، لكنه لا يأخذ دقيقة. تجاوز السقف
  /// يعني isolate عالقًا/جهازًا مثقلًا، فيفشل التحقق برسالة
  /// قابلة للمحاولة بدل «جارٍ التحقق» بلا نهاية. الاشتقاق نفسه
  /// بلا أي أثر جانبي، فنتيجته المتأخرة تُهمل بأمان.
  static const Duration deriveTimeout = Duration(seconds: 60);

  /// نفس deriveKey لكن في isolate منفصل حتى لا تتجمّد الواجهة.
  /// يرمي [TimeoutException] عند تجاوز [timeout] فلا يعلق أي
  /// مسار فتح/إنشاء على اشتقاق لا يعود، ويُقتل الـisolate نفسه
  /// عند المهلة: مهلة compute() وحدها كانت تترك PBKDF2 يعمل في
  /// الخلفية، فكل محاولة جديدة تنافس سابقتها على المعالج وتبطأ
  /// أكثر حتى تبدو المحاولات كلها معلّقة.
  /// قناة الاشتقاق الأصلي (نفس قناة Keystore): PBKDF2-HMAC-SHA256
  /// نفسه بنفس التكرارات والملح وطول المفتاح، لكن بتنفيذ النظام
  /// المسرَّع عتاديًا بدل pointycastle النقي في Dart. الاشتقاق
  /// النقي 310k كان يأخذ 30-60 ثانية على هاتف أحمد (فتح صحيح
  /// يبدو معلّقًا)، والأصلي أجزاء من الثانية بنفس الناتج بايتًا
  /// ببايت — الرقم آسكي دائمًا بعد التطبيع فلا غموض ترميز.
  /// غياب القناة/فشلها يرجع لعزل Dart كما كان، فلا كسر على
  /// غير أندرويد ولا في الاختبارات، ولا تخفيض تكرارات أبدًا.
  static const MethodChannel _deriveChannel = MethodChannel(
    'com.au7md.thalab_app/vault_keystore',
  );

  static Future<Uint8List?> _deriveNative(
    String pin,
    String saltB64,
    int iterationCount,
    Duration timeout,
  ) async {
    try {
      final b64 = await _deriveChannel
          .invokeMethod<String>('derivePinKey', <String, dynamic>{
            'pin': pin,
            'salt': saltB64,
            'iterations': iterationCount,
          })
          .timeout(timeout);
      if (b64 == null) return null;
      final key = b64ToBytes(b64);
      return (key != null && key.length == keyLen) ? key : null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
    // TimeoutException تخرج كما هي: أصلي عالق لا يُتبع بعزل
    // Dart أبطأ منه، ومهلة المستدعي تبقى صادقة.
  }

  static Future<Uint8List> deriveKeyAsync(
    String pin,
    String saltB64, {
    int iterationCount = iterations,
    Duration timeout = deriveTimeout,
  }) async {
    // مهلة الأصلي سقفها 15 ثانية داخل مهلة المستدعي: 310k
    // أصليًا أقل من ثانية حتى على هاتف بطيء، وتجاوزها تعليق.
    final nativeTimeout = timeout < const Duration(seconds: 15)
        ? timeout
        : const Duration(seconds: 15);
    final native = await _deriveNative(
      pin,
      saltB64,
      iterationCount,
      nativeTimeout,
    );
    if (native != null) return native;
    return _runIsolate<Uint8List>(_deriveKeyEntry, <Object>[
      pin,
      saltB64,
      iterationCount,
    ], timeout);
  }

  static void _deriveKeyEntry(List<Object> args) {
    final send = args[0] as SendPort;
    send.send(
      deriveKey(
        args[1] as String,
        args[2] as String,
        iterationCount: args[3] as int,
      ),
    );
  }

  /// يشغّل [entry] في isolate قابل للقتل: المهلة توقف العمل
  /// فعلًا لا الانتظار فقط، وأي خطأ داخل الـisolate يصل خطأً
  /// للمستدعي بدل انتظار بلا ردّ. [args] تُسبق بمنفذ الردّ.
  static Future<T> _runIsolate<T>(
    void Function(List<Object>) entry,
    List<Object> args,
    Duration timeout,
  ) async {
    final resultPort = ReceivePort();
    final errorPort = ReceivePort();
    final completer = Completer<T>();
    Isolate? isolate;
    final timer = Timer(timeout, () {
      isolate?.kill(priority: Isolate.immediate);
      if (!completer.isCompleted) {
        completer.completeError(
          TimeoutException('vault isolate timed out', timeout),
        );
      }
    });
    resultPort.listen((Object? message) {
      if (!completer.isCompleted) completer.complete(message as T);
    });
    errorPort.listen((Object? message) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('vault isolate failed'));
      }
    });
    Isolate.spawn<List<Object>>(
      entry,
      <Object>[resultPort.sendPort, ...args],
      onError: errorPort.sendPort,
      errorsAreFatal: true,
    ).then(
      (spawned) {
        isolate = spawned;
        // انتهت المهلة/العمل قبل وصول مقبض الـisolate: اقتله
        // فورًا حتى لا يعمل بلا صاحب.
        if (completer.isCompleted) {
          spawned.kill(priority: Isolate.immediate);
        }
      },
      onError: (Object e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
    );
    try {
      return await completer.future;
    } finally {
      timer.cancel();
      resultPort.close();
      errorPort.close();
      isolate?.kill(priority: Isolate.immediate);
    }
  }

  /// يشفّر نصاً ويُعيد ``v2:<base64(nonce|مشفّر|tag)>``.
  static String encryptText(String plain, Uint8List key) =>
      '$prefix${base64Encode(encryptBytes(utf8.encode(plain), key))}';

  /// تشفير نص مع بيانات مصادقة إضافية AAD مربوطة بالوسم:
  /// تعديل الترويسة (تكرارات/ملح/pepperWrapped) يفشل الفك.
  static String encryptTextAad(String plain, Uint8List key, String aad) =>
      '$prefix${base64Encode(encryptBytes(utf8.encode(plain), key, aad: Uint8List.fromList(utf8.encode(aad))))}';

  static String? decryptTextAad(String blob, Uint8List key, String aad) {
    if (!blob.startsWith(prefix)) return null;
    final raw = b64ToBytes(blob.substring(prefix.length));
    if (raw == null) return null;
    final plain = decryptBytes(
      raw,
      key,
      aad: Uint8List.fromList(utf8.encode(aad)),
    );
    if (plain == null) return null;
    try {
      return utf8.decode(plain);
    } catch (e) {
      ErrorLog.instance.record(
        'vault: decrypted payload is not UTF-8',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:decrypt-utf8',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }

  /// يفك التشفير، ويُعيد null لو المفتاح غلط أو المحتوى تالف.
  static String? decryptText(String blob, Uint8List key) {
    if (!blob.startsWith(prefix)) return null;
    final raw = b64ToBytes(blob.substring(prefix.length));
    if (raw == null) return null;
    final plain = decryptBytes(raw, key);
    if (plain == null) return null;
    try {
      return utf8.decode(plain);
    } catch (e) {
      ErrorLog.instance.record(
        'vault: decrypted string is not UTF-8',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:decrypt-string',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }

  /// يشفّر بايتات (ملف/صورة) ويُعيد nonce|مشفّر|tag.
  static Uint8List encryptBytes(
    List<int> plain,
    Uint8List key, {
    Uint8List? aad,
  }) {
    final nonce = randomBytes(nonceLen);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), _tagBits, nonce, aad ?? Uint8List(0)),
      );
    final ct = cipher.process(Uint8List.fromList(plain));
    final out = Uint8List(nonce.length + ct.length)
      ..setRange(0, nonce.length, nonce)
      ..setRange(nonce.length, nonce.length + ct.length, ct);
    return out;
  }

  /// يفك تشفير بايتات، ويُعيد null لو المفتاح غلط أو الملف تالف.
  static Uint8List? decryptBytes(
    Uint8List blob,
    Uint8List key, {
    Uint8List? aad,
  }) {
    if (blob.length <= nonceLen + 16) return null;
    try {
      final nonce = blob.sublist(0, nonceLen);
      final ct = blob.sublist(nonceLen);
      final cipher = GCMBlockCipher(AESEngine())
        ..init(
          false,
          AEADParameters(
            KeyParameter(key),
            _tagBits,
            nonce,
            aad ?? Uint8List(0),
          ),
        );
      return cipher.process(ct);
    } catch (e) {
      ErrorLog.instance.record(
        'vault: decrypt failed',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:decrypt-bytes',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }

  /// عتبة النقل إلى isolate: تحتها كلفة النسخ/الجدولة أكبر من
  /// فائدة التحرير، وفوقها (ملفات حتى 40MB) التشفير المتزامن
  /// على خيط الواجهة يجمّدها ثوانيَ. الصيغة على القرص لا تتغير
  /// إطلاقًا (nonce|مشفّر|tag)، فالملفات القديمة تُفك كما هي.
  static const int isolateThresholdBytes = 256 * 1024;

  /// تشفير بايتات كبيرة خارج خيط الواجهة عبر [compute].
  /// المفتاح والنص ينتقلان نسخًا داخل العملية نفسها فقط،
  /// ولا يخرجان من الجهاز ولا يُحفظان في أي مكان.
  static Future<Uint8List> encryptBytesAsync(
    Uint8List plain,
    Uint8List key,
  ) async {
    if (plain.length < isolateThresholdBytes) {
      return encryptBytes(plain, key);
    }
    return compute(_encryptJob, <Uint8List>[plain, key]);
  }

  static Uint8List _encryptJob(List<Uint8List> args) =>
      encryptBytes(args[0], args[1]);

  /// فك تشفير بايتات كبيرة خارج خيط الواجهة عبر [compute].
  static Future<Uint8List?> decryptBytesAsync(
    Uint8List blob,
    Uint8List key,
  ) async {
    if (blob.length < isolateThresholdBytes) {
      return decryptBytes(blob, key);
    }
    return compute(_decryptJob, <Uint8List>[blob, key]);
  }

  static Uint8List? _decryptJob(List<Uint8List> args) =>
      decryptBytes(args[0], args[1]);

  /// سقف تشفير/فك فهرس كبير: الفهرس في مسار الفتح نفسه، فلا
  /// انتظار بلا نهاية على isolate عالق؛ المهلة خطأ قابل
  /// للمحاولة لا «رقم غلط»، والـisolate يُقتل معها.
  static const Duration textTimeout = Duration(seconds: 60);

  /// تشفير نص كبير (فهرس جيب ضخم) خارج خيط الواجهة؛ الصغير
  /// متزامن كما كان. الصيغة على القرص لا تتغير إطلاقًا.
  static Future<String> encryptTextAsync(String plain, Uint8List key) async {
    if (plain.length < isolateThresholdBytes) {
      return encryptText(plain, key);
    }
    return _runIsolate<String>(_encryptTextEntry, <Object>[
      plain,
      key,
    ], textTimeout);
  }

  static void _encryptTextEntry(List<Object> args) {
    final send = args[0] as SendPort;
    send.send(encryptText(args[1] as String, args[2] as Uint8List));
  }

  /// فك نص كبير خارج خيط الواجهة حتى لا يتجمد فتح جيب بفهرس
  /// ضخم على AES-GCM المتزامن.
  static Future<String?> decryptTextAsync(String blob, Uint8List key) async {
    if (blob.length < isolateThresholdBytes) {
      return decryptText(blob, key);
    }
    return _runIsolate<String?>(_decryptTextEntry, <Object>[
      blob,
      key,
    ], textTimeout);
  }

  static void _decryptTextEntry(List<Object> args) {
    final send = args[0] as SendPort;
    send.send(decryptText(args[1] as String, args[2] as Uint8List));
  }

  /// هل هذا النص مشفّراً بهذه الصيغة؟
  static bool isEncrypted(String? value) =>
      value != null && value.startsWith(prefix);

  static String bytesToB64(Uint8List b) => base64Encode(b);

  static Uint8List? b64ToBytes(String s) {
    try {
      return base64Decode(s);
    } catch (e) {
      ErrorLog.instance.record(
        'vault: base64 decode failed',
        StackTrace.current,
        kind: 'vault',
        where: 'vault:b64-decode',
        errorType: '${e.runtimeType}',
      );
      return null;
    }
  }
}
