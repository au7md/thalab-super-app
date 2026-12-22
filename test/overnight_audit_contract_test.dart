import 'dart:io';

import './support/lib_source.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('overnight: biometric unlock is biometric-only', () {
    final s = File('lib/features/more/vault2/vault2_lock_part.dart')
        .readAsStringSync();
    expect(s.contains('biometricOnly: true'), isTrue);
    expect(s.contains('biometricOnly: false'), isFalse);
  });
  test('overnight: mushaf download progress is throttled', () {
    final s = libSource('lib/features/rafiq/quran_screen.dart');
    expect('p % 10 == 0'.allMatches(s).length, greaterThanOrEqualTo(2));
  });
}
