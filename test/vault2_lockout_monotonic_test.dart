import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/vault2_store.dart';

/// M-04: قفل محاولات الخزنة كان بساعة حائط وسقف قصير: تقديم
/// ساعة الجهاز ينهي القفل فورًا، وتأخيرها أكثر من ساعة كان
/// يُقرأ «قيمة تالفة» فيُلغى القفل أيضًا. القفل الآن بمرساة
/// رتيبة (elapsedRealtime منذ الإقلاع) وسقف 30 دقيقة: تغيير
/// الساعة لا يقصّره ولا يطيله، وإعادة التشغيل تعيد مدته كاملة
/// بدل أن تقصّرها. سلوك القناة الأصلية على جهاز حقيقي MANUAL.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.au7md.thalab_app/vault_keystore');

  // مفاتيح المرساة الرتيبة (نصوص حرفية حتى يفشل الاختبار على
  // الكود القديم سلوكيًا لا بترجمة مفقودة).
  const kAnchor = 'vault2_lock_elapsed_anchor_ms';
  const kElapsedUntil = 'vault2_lock_elapsed_until_ms';
  const kDuration = 'vault2_lock_duration_ms';

  var elapsedNowMs = 0;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'elapsedRealtimeMs') return elapsedNowMs;
          return null;
        });
    Vault2Store.instance.lock();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  int wallNowMs() => DateTime.now().millisecondsSinceEpoch;

  test('تقديم ساعة الجهاز لا يقصّر القفل: المرساة الرتيبة تحكم', () async {
    // قفل 10 دقائق بدأ قبل دقيقتين رتيبتين، والساعة قُدّمت
    // فصار موعد الحائط في الماضي.
    elapsedNowMs = 1000000;
    SharedPreferences.setMockInitialValues(<String, Object>{
      Vault2Store.kFails: 15,
      Vault2Store.kLockUntil: wallNowMs() - 3600000,
      kAnchor: elapsedNowMs - 120000,
      kElapsedUntil: elapsedNowMs + 480000,
      kDuration: 600000,
    });
    final until = await Vault2Store.instance.lockUntil();
    expect(until, isNotNull);
    final remaining = until!.difference(DateTime.now());
    expect(remaining.inSeconds, inInclusiveRange(470, 480));
  });

  test('تأخير الساعة لا يطيل قفلًا منتهيًا رتيبًا', () async {
    elapsedNowMs = 1000000;
    SharedPreferences.setMockInitialValues(<String, Object>{
      Vault2Store.kFails: 15,
      Vault2Store.kLockUntil: wallNowMs() + 1800000,
      kAnchor: elapsedNowMs - 700000,
      kElapsedUntil: elapsedNowMs - 100000,
      kDuration: 600000,
    });
    expect(await Vault2Store.instance.lockUntil(), isNull);
  });

  test('إعادة التشغيل (رجوع العداد الرتيب) تعيد مدة القفل كاملة', () async {
    // المرساة من إقلاع سابق أكبر من عداد الإقلاع الحالي،
    // وموعد الحائط مضى (أو قُدّمت الساعة بعد الإقلاع).
    elapsedNowMs = 60000;
    SharedPreferences.setMockInitialValues(<String, Object>{
      Vault2Store.kFails: 25,
      Vault2Store.kLockUntil: wallNowMs() - 3600000,
      kAnchor: 86400000,
      kElapsedUntil: 86400000 + 960000,
      kDuration: 960000,
    });
    final until = await Vault2Store.instance.lockUntil();
    expect(until, isNotNull);
    final remaining = until!.difference(DateTime.now());
    expect(remaining.inSeconds, inInclusiveRange(950, 960));
    // أُعيدت المرساة على الإقلاع الحالي فلا تتكرر الإعادة.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(kAnchor), elapsedNowMs);
    expect(prefs.getInt(kElapsedUntil), elapsedNowMs + 960000);
  });

  test('موعد حائط بعيد (ساعة مؤخرة) لا يلغي القفل: يُقصّ للسقف', () async {
    elapsedNowMs = 1000000;
    SharedPreferences.setMockInitialValues(<String, Object>{
      Vault2Store.kFails: 30,
      Vault2Store.kLockUntil: wallNowMs() + 86400000,
    });
    final until = await Vault2Store.instance.lockUntil();
    expect(until, isNotNull);
    final remaining = until!.difference(DateTime.now());
    expect(remaining.inSeconds, inInclusiveRange(1790, 1800));
  });

  test('قفل قديم بساعة حائط يُرحَّل لمرساة رتيبة عند أول قراءة', () async {
    elapsedNowMs = 1000000;
    SharedPreferences.setMockInitialValues(<String, Object>{
      Vault2Store.kFails: 10,
      Vault2Store.kLockUntil: wallNowMs() + 300000,
    });
    final until = await Vault2Store.instance.lockUntil();
    expect(until, isNotNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(kAnchor), elapsedNowMs);
    final elapsedUntil = prefs.getInt(kElapsedUntil);
    expect(elapsedUntil, isNotNull);
    expect(elapsedUntil! - elapsedNowMs, inInclusiveRange(290000, 300000));
  });

  test('جدول المهلة متصاعد بسقف 30 دقيقة موثق', () {
    expect(Vault2Store.lockoutDurationForFails(4), Duration.zero);
    expect(Vault2Store.lockoutDurationForFails(5), const Duration(minutes: 1));
    expect(Vault2Store.lockoutDurationForFails(10), const Duration(minutes: 2));
    expect(Vault2Store.lockoutDurationForFails(15), const Duration(minutes: 4));
    expect(Vault2Store.lockoutDurationForFails(20), const Duration(minutes: 8));
    expect(
      Vault2Store.lockoutDurationForFails(25),
      const Duration(minutes: 16),
    );
    expect(
      Vault2Store.lockoutDurationForFails(30),
      const Duration(minutes: 30),
    );
    expect(
      Vault2Store.lockoutDurationForFails(50),
      const Duration(minutes: 30),
    );
  });
}
