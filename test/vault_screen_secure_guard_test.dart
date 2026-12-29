import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/screen_secure.dart';

/// M-07 (P3): FLAG_SECURE الخزنة كان يُفعَّل بعد قراءة prefs فقط،
/// فتبقى نافذة غير محمية عند الفتح، وخروج سريع قبل وصول prefs
/// يعيد تفعيله بعد dispose فيلتصق بكل التطبيق، وdispose يلغيه
/// بلا شرط حتى لو لم يُفعَّل أو أطفأه المستخدم من داخل الخزنة.
/// الإصلاح: تطبيق متزامن عند الفتح (الافتراضي مفعّل)، وحارس
/// حالة في ScreenSecure، وردّ prefs محروس بـ mounted، وإلغاء
/// dispose مشروط بأن العلم مطبّق فعلًا.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.au7md.thalab_app/screen_secure');
  final calls = <Object?>[];

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.arguments);
          return null;
        });
    await ScreenSecure.apply(false);
    calls.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('حارس ScreenSecure', () {
    test('التطبيق متزامن الحالة ومكرره لا يرسل للقناة ثانية', () async {
      final pending = ScreenSecure.apply(true);
      // الحالة تنقلب فورًا قبل اكتمال نداء القناة.
      expect(ScreenSecure.applied, isTrue);
      await pending;
      await ScreenSecure.apply(true);
      expect(calls, [true]);
    });

    test('الإلغاء المكرر لا يرسل للقناة ثانية', () async {
      await ScreenSecure.apply(true);
      final pending = ScreenSecure.apply(false);
      expect(ScreenSecure.applied, isFalse);
      await pending;
      await ScreenSecure.apply(false);
      expect(calls, [true, false]);
    });
  });

  group('توصيل شاشة الخزنة', () {
    final screen = File('lib/features/more/vault2/vault2_screen.dart')
        .readAsStringSync();
    final secure = File('lib/core/screen_secure.dart').readAsStringSync();

    test('التفعيل المتزامن يسبق قراءة prefs وردّها محروس', () {
      final init = screen.substring(
        screen.indexOf('void initState()'),
        screen.indexOf('void dispose()'),
      );
      final applyAt = init.indexOf('ScreenSecure.apply(true);');
      final prefsAt = init.indexOf('ScreenSecure.enabled()');
      expect(applyAt, isNonNegative);
      expect(prefsAt, isNonNegative);
      expect(applyAt, lessThan(prefsAt));
      // ردّ prefs بعد الخروج لا يعيد التفعيل ولا يلغي علم شاشة أحدث.
      expect(init, contains('if (!mounted) return;'));
      // إعداد مطفأ يلغي التفعيل الافتراضي بعد وصول prefs.
      expect(init, contains('if (!on) ScreenSecure.apply(false);'));
    });

    test('إلغاء dispose مشروط بالعلم المطبّق فعلًا', () {
      final dispose = screen.substring(
        screen.indexOf('void dispose()'),
        screen.indexOf('void didChangeAppLifecycleState'),
      );
      expect(dispose, contains('if (ScreenSecure.applied)'));
      expect(
        dispose.indexOf('if (ScreenSecure.applied)'),
        lessThan(dispose.indexOf('ScreenSecure.apply(false);')),
      );
    });

    test('الحارس يقلب الحالة قبل نداء القناة ويمنع التكرار', () {
      expect(secure, contains('if (_applied == on) return;'));
      expect(
        secure.indexOf('_applied = on;'),
        lessThan(secure.indexOf("invokeMethod<void>('set', on)")),
      );
    });
  });
}
