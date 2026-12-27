// R-12: بوصلة الهاتف تقرأ الشمال المغناطيسي، واتجاه القبلة محسوب
// من الشمال الحقيقي. بلا تصحيح الانحراف المغناطيسي (declination)
// تنحرف المحاذاة بقدر الانحراف نفسه — في مصر نحو ٤٫٥° شرقًا، أي
// بقدر حدّ المحاذاة (±٥°) تقريبًا. التصحيح من GeomagneticField
// الأصلي عبر قناة صغيرة، وبلا dependency أو permission جديد.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/magnetic_declination.dart';
import 'package:thalab_app/core/qibla_math.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('trueHeading: من المغناطيسي إلى الحقيقي', () {
    test('انحراف شرقي يُضاف: قراءة القاهرة المغناطيسية تصل للقبلة', () {
      // قبلة القاهرة ~136° حقيقي؛ بانحراف +4.5° شرقي تقرأ البوصلة
      // 131.5° مغناطيسي وهي على القبلة تمامًا.
      expect(QiblaMath.trueHeading(131.5, 4.5), 136);
      expect(
        QiblaMath.isAligned(
          QiblaMath.qiblaBearing(30.0444, 31.2357),
          QiblaMath.trueHeading(131.5, 4.5),
        ),
        isTrue,
      );
    });

    test('انحراف غربي يُطرح', () {
      expect(QiblaMath.trueHeading(100, -12), 88);
    });

    test('يلفّ حول الشمال في الاتجاهين', () {
      expect(QiblaMath.trueHeading(358, 5), 3);
      expect(QiblaMath.trueHeading(2, -5), 357);
    });

    test('انحراف صفر يبقي القراءة كما هي (السلوك قبل الإصلاح)', () {
      expect(QiblaMath.trueHeading(136, 0), 136);
    });
  });

  group('MagneticDeclination: قناة GeomagneticField الأصلية', () {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel(MagneticDeclination.channelName);
    MethodCall? lastCall;

    void mock(Future<Object?> Function(MethodCall call)? handler) {
      messenger.setMockMethodCallHandler(channel, handler);
    }

    tearDown(() => mock(null));

    test('يطلب الانحراف بإحداثيات الموقع ويعيد قيمة النظام', () async {
      mock((call) async {
        lastCall = call;
        return 4.5;
      });
      final value = await MagneticDeclination.declinationDeg(30.0444, 31.2357);
      expect(value, 4.5);
      expect(lastCall?.method, 'declination');
      final args = lastCall!.arguments as Map;
      expect(args['lat'], 30.0444);
      expect(args['lng'], 31.2357);
    });

    test('فشل القناة يعيد null فتبقى البوصلة بلا تصحيح لا منهارة', () async {
      mock((call) async => throw PlatformException(code: 'boom'));
      expect(
        await MagneticDeclination.declinationDeg(30.0444, 31.2357),
        isNull,
      );
    });

    test('قيمة غير منتهية من النظام تُرفض', () async {
      mock((call) async => double.nan);
      expect(
        await MagneticDeclination.declinationDeg(30.0444, 31.2357),
        isNull,
      );
    });

    test('إحداثيات خارج النطاق لا تصل للقناة أصلًا', () async {
      var called = false;
      mock((call) async {
        called = true;
        return 4.5;
      });
      expect(await MagneticDeclination.declinationDeg(91, 31), isNull);
      expect(await MagneticDeclination.declinationDeg(30, 181), isNull);
      expect(called, isFalse);
    });
  });

  group('عقد القناة بين Dart وKotlin والشاشة', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
    ).readAsStringSync();
    final screen = File('lib/features/rafiq/qibla_screen.dart')
        .readAsStringSync();

    test('اسم القناة وطريقتها متطابقان والانحراف من GeomagneticField', () {
      expect(
        MagneticDeclination.channelName,
        'com.au7md.thalab_app/geomagnetic',
      );
      expect(kotlin, contains('"com.au7md.thalab_app/geomagnetic"'));
      expect(kotlin, contains('"declination"'));
      expect(kotlin, contains('GeomagneticField('));
      expect(kotlin, contains('.declination'));
    });

    test('شاشة القبلة تصحّح قراءة البوصلة قبل التنعيم والمحاذاة', () {
      expect(screen, contains('QiblaMath.trueHeading(raw, _declinationDeg)'));
      expect(screen, contains('MagneticDeclination.declinationDeg'));
    });
  });
}
