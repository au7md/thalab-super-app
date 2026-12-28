import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_trash.dart';

/// GAL-16 من تدقيق 2026-12-27: خيار «نقل إلى السلة» كان يظهر
/// لمجرد أن الجهاز Android، بينما سلة MediaStore و`moveToTrash`
/// في photo_manager لا تعملان إلا من API 30 (Android 11)؛ تحتها
/// يختار المستخدم الخيار فيفشل النقل برسالة «غير مدعوم».
/// الإصلاح: إخفاء الخيار تحت API 30، وSDK يأتي من الأصلي
/// (`Build.VERSION.SDK_INT`) لا من تحليل نص نسخة النظام.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('galleryTrashSupported — بوابة API 30', () {
    test('تحت API 30 مخفي: 28 و29', () {
      expect(galleryTrashSupported(isAndroid: true, sdkInt: 28), isFalse);
      expect(galleryTrashSupported(isAndroid: true, sdkInt: 29), isFalse);
    });

    test('من API 30 ظاهر: 30 وما فوقه', () {
      expect(galleryTrashSupported(isAndroid: true, sdkInt: 30), isTrue);
      expect(galleryTrashSupported(isAndroid: true, sdkInt: 35), isTrue);
    });

    test('SDK مجهول أو غير Android = مخفي (لا وعد بما لا نعرفه)', () {
      expect(galleryTrashSupported(isAndroid: true, sdkInt: null), isFalse);
      expect(galleryTrashSupported(isAndroid: false, sdkInt: 35), isFalse);
      expect(galleryTrashSupported(isAndroid: false, sdkInt: null), isFalse);
    });
  });

  group('galleryAndroidSdkInt — قناة media_tools', () {
    const channel = MethodChannel('com.au7md.thalab_app/media_tools');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('يقرأ SDK من الأصلي بلا معاملات ملف', () async {
      String? seenMethod;
      Object? seenArgs;
      messenger.setMockMethodCallHandler(channel, (call) async {
        seenMethod = call.method;
        seenArgs = call.arguments;
        return 29;
      });
      expect(await galleryAndroidSdkInt(), 29);
      expect(seenMethod, 'sdkInt');
      expect(seenArgs, isNull);
    });

    test('غياب القناة أو خطؤها = null فيُخفى الخيار', () async {
      messenger.setMockMethodCallHandler(channel, null);
      expect(await galleryAndroidSdkInt(), isNull);
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'x');
      });
      expect(await galleryAndroidSdkInt(), isNull);
    });
  });

  group('عقد المصدر — الحوار والقناة الأصلية', () {
    final selection = File('lib/features/media/gallery_screen_selection.dart')
        .readAsStringSync();
    final channelKt = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MediaToolsChannel.kt',
    ).readAsStringSync();

    test('حوار الحذف يبني الخيار على البوابة لا على isAndroid وحده', () {
      expect(selection, contains('galleryTrashSupported('));
      expect(selection, contains('galleryAndroidSdkInt()'));
      expect(selection, isNot(contains('if (Platform.isAndroid) ...[')));
    });

    test('الأصلي يجيب sdkInt من SDK_INT قبل فحص معرّف الملف', () {
      expect(channelKt, contains('"sdkInt"'));
      expect(channelKt, contains('Build.VERSION.SDK_INT'));
      expect(
        channelKt.indexOf('"sdkInt"'),
        lessThan(channelKt.indexOf('bad_args')),
      );
    });
  });
}
