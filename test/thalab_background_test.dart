import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/thalab_background.dart';

void main() {
  test('الخلفيتان المعتمدتان مسجلتان في pubspec وموجودتان على القرص', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final asset in [
      ThalabBackground.lightAsset,
      ThalabBackground.darkAsset,
    ]) {
      expect(pubspec, contains('- $asset'));
      expect(File(asset).existsSync(), isTrue, reason: asset);
      // مضغوطتان: لا عبء حجم على التطبيق.
      expect(File(asset).lengthSync(), lessThan(64 * 1024));
    }
  });

  for (final dark in [false, true]) {
    testWidgets('الخلفية ${dark ? 'الليلية' : 'الفاتحة'} تظهر خلف المحتوى', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          home: const ThalabBackground(child: Text('محتوى')),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      var provider = image.image;
      if (provider is ResizeImage) {
        provider = provider.imageProvider;
      }
      expect(
        (provider as AssetImage).assetName,
        dark ? ThalabBackground.darkAsset : ThalabBackground.lightAsset,
      );
      expect(find.text('محتوى'), findsOneWidget);
    });
  }
}
