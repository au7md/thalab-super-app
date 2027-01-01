import 'dart:io';

import './support/lib_source.dart';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('phase4 batch1: onAccent + touch 48 in core Rafiq pages', () {
    final reader = [
      'quran_reader.dart',
      'quran_reader_logic.dart',
      'quran_reader_verse_sheet.dart',
      'quran_reader_share.dart',
      'quran_reader_index.dart',
      'quran_reader_settings.dart',
      'quran_reader_page.dart',
      'quran_reader_search.dart',
    ].map((f) => File('lib/features/rafiq/$f').readAsStringSync()).join('\n');
    expect(reader.contains('selectedForegroundColor: Colors.white'), isFalse);
    expect(reader.contains('ThalabTheme.onAccent'), isTrue);
    expect(reader.contains('ThalabTouch.min'), isTrue);
    final home = libSource('lib/features/rafiq/rafiq_tab.dart');
    expect(home.contains('width: ThalabTouch.min'), isTrue);
    // أيقونتا البحث والإشعارات خيار 4 المعتمد: دائرة بيضاء بإطار
    // ذهبي وأيقونة زمردية، بدل لون الثيم السابق.
    expect(home.contains('Color(0xFFC5A059)'), isTrue);
    expect(home.contains('Color(0xFF1F5E5B)'), isTrue);
  });
}
