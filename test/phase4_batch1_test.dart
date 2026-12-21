import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('phase4 batch1: onAccent + touch 48 in core Rafiq pages', () {
    final reader = File('lib/features/rafiq/quran_reader.dart')
        .readAsStringSync();
    expect(reader.contains('selectedForegroundColor: Colors.white'), isFalse);
    expect(reader.contains('ThalabTheme.onAccent'), isTrue);
    expect(reader.contains('ThalabTouch.min'), isTrue);
    final home = File('lib/features/rafiq/rafiq_tab.dart').readAsStringSync();
    expect(home.contains('width: ThalabTouch.min'), isTrue);
    expect(home.contains('primaryOnSurface'), isTrue);
  });
}
