import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/qibla_math.dart';

// Reference bearings are the widely published great-circle qibla bearings
// for these cities (rounded); tolerance 1° absorbs coordinate rounding.
void main() {
  group('qiblaBearing', () {
    test('Cairo faces south-east (~136°)', () {
      expect(QiblaMath.qiblaBearing(30.0444, 31.2357), closeTo(136, 1));
    });
    test('London faces south-east (~119°)', () {
      expect(QiblaMath.qiblaBearing(51.5074, -0.1278), closeTo(119, 1));
    });
    test('New York faces north-east (~58°)', () {
      expect(QiblaMath.qiblaBearing(40.7128, -74.0060), closeTo(58, 1));
    });
    test('Jakarta faces north-west (~295°)', () {
      expect(QiblaMath.qiblaBearing(-6.2088, 106.8456), closeTo(295, 1));
    });
    test('at the Kaaba itself bearing is 0, distance ~0', () {
      expect(QiblaMath.qiblaBearing(QiblaMath.kaabaLat, QiblaMath.kaabaLng), 0);
      expect(
        QiblaMath.distanceToKaabaKm(QiblaMath.kaabaLat, QiblaMath.kaabaLng),
        closeTo(0, 0.01),
      );
    });
    test('result always in [0, 360)', () {
      for (final lat in [-60.0, -20.0, 0.0, 25.0, 60.0, 80.0]) {
        for (final lng in [-170.0, -90.0, 0.0, 90.0, 170.0]) {
          final b = QiblaMath.qiblaBearing(lat, lng);
          expect(b, inInclusiveRange(0, 360));
          expect(b, lessThan(360));
        }
      }
    });
  });

  group('distanceToKaabaKm', () {
    test('Cairo is roughly 1280 km away', () {
      expect(QiblaMath.distanceToKaabaKm(30.0444, 31.2357), closeTo(1280, 25));
    });
    test('Madinah is roughly 340 km away', () {
      expect(QiblaMath.distanceToKaabaKm(24.4672, 39.6111), closeTo(340, 15));
    });
  });

  group('signedDiff', () {
    test('positive means turn right', () {
      expect(QiblaMath.signedDiff(140, 100), 40);
    });
    test('negative means turn left', () {
      expect(QiblaMath.signedDiff(100, 140), -40);
    });
    test('wraps across north the short way', () {
      expect(QiblaMath.signedDiff(10, 350), 20);
      expect(QiblaMath.signedDiff(350, 10), -20);
    });
    test('opposite direction is 180', () {
      expect(QiblaMath.signedDiff(180, 0).abs(), 180);
    });
  });

  group('smoothHeading', () {
    test('moves a fraction of the way', () {
      expect(QiblaMath.smoothHeading(0, 100, 0.25), 25);
    });
    test('crosses the 0/360 seam the short way', () {
      // From 350 toward 10 the short arc is +20, so a quarter step is 355,
      // never a long spin backwards through 180.
      expect(QiblaMath.smoothHeading(350, 10, 0.25), 355);
      expect(QiblaMath.smoothHeading(10, 350, 0.25), 5);
    });
    test('alpha 0 keeps previous, alpha 1 reaches next', () {
      expect(QiblaMath.smoothHeading(40, 90, 0), 40);
      expect(QiblaMath.smoothHeading(40, 90, 1), 90);
    });
    test('repeated smoothing converges without oscillation', () {
      var h = 0.0;
      for (var i = 0; i < 60; i++) {
        h = QiblaMath.smoothHeading(h, 359, 0.25);
      }
      expect(QiblaMath.signedDiff(359, h).abs(), lessThan(0.5));
    });
  });

  group('isAligned', () {
    test('within tolerance counts, outside does not', () {
      expect(QiblaMath.isAligned(136, 132), isTrue);
      expect(QiblaMath.isAligned(136, 141), isTrue);
      expect(QiblaMath.isAligned(136, 125), isFalse);
    });
    test('works across north', () {
      expect(QiblaMath.isAligned(2, 358), isTrue);
      expect(QiblaMath.isAligned(358, 10), isFalse);
    });
  });

  group('cardinalSector', () {
    test('wind centres map to their sectors', () {
      expect(QiblaMath.cardinalSector(0), 0); // N
      expect(QiblaMath.cardinalSector(45), 1); // NE
      expect(QiblaMath.cardinalSector(90), 2); // E
      expect(QiblaMath.cardinalSector(135), 3); // SE
      expect(QiblaMath.cardinalSector(180), 4); // S
      expect(QiblaMath.cardinalSector(225), 5); // SW
      expect(QiblaMath.cardinalSector(270), 6); // W
      expect(QiblaMath.cardinalSector(315), 7); // NW
    });
    test('boundaries at ±22.5°', () {
      expect(QiblaMath.cardinalSector(22.4), 0);
      expect(QiblaMath.cardinalSector(22.5), 1);
      expect(QiblaMath.cardinalSector(337.4), 7);
      expect(QiblaMath.cardinalSector(337.5), 0);
      expect(QiblaMath.cardinalSector(359), 0);
    });
    test('Cairo qibla is south-east sector', () {
      expect(
        QiblaMath.cardinalSector(QiblaMath.qiblaBearing(30.0444, 31.2357)),
        3,
      );
    });
  });
}
