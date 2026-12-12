import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/rafiq/verse_library.dart';

void main() {
  group('VerseMark/VerseLibraryStore', () {
    test('ترميز وفك يحفظان الحقول ويرتبان بالسورة ثم الآية', () {
      final marks = {
        '2:255': const VerseMark(
          surah: 2,
          verse: 255,
          bookmarked: true,
          note: 'آية الكرسي',
        ),
        '1:1': const VerseMark(surah: 1, verse: 1, highlighted: true),
        '2:1': const VerseMark(surah: 2, verse: 1), // فارغة: تُحذف
      };
      final decoded = VerseLibraryStore.decode(VerseLibraryStore.encode(marks));
      expect(decoded.length, 2);
      expect(decoded['2:255']!.bookmarked, isTrue);
      expect(decoded['2:255']!.note, 'آية الكرسي');
      expect(decoded['1:1']!.highlighted, isTrue);
      expect(decoded.containsKey('2:1'), isFalse);
    });

    test('بيانات تالفة أو خارج النطاق تُتجاهل بلا انهيار', () {
      expect(VerseLibraryStore.decode(null), isEmpty);
      expect(VerseLibraryStore.decode('not json'), isEmpty);
      expect(VerseLibraryStore.decode('{"a":1}'), isEmpty);
      expect(
        VerseLibraryStore.decode(
          '[{"s":999,"v":1,"b":true},{"s":2,"v":0,"b":true}]',
        ),
        isEmpty,
      );
    });

    test('update يبدّل ويحذف عند الفراغ ويحفظ في prefs', () async {
      SharedPreferences.setMockInitialValues({});
      var mark = await VerseLibraryStore.update(
        36,
        58,
        (m) => m.copyWith(bookmarked: true),
      );
      expect(mark!.bookmarked, isTrue);
      mark = await VerseLibraryStore.update(
        36,
        58,
        (m) => m.copyWith(highlighted: true, note: 'سلام'),
      );
      expect(mark!.highlighted, isTrue);
      expect(mark.note, 'سلام');
      final loaded = await VerseLibraryStore.load();
      expect(loaded['36:58']!.note, 'سلام');
      mark = await VerseLibraryStore.update(
        36,
        58,
        (m) => m.copyWith(bookmarked: false, highlighted: false, note: ''),
      );
      expect(mark, isNull);
      expect(await VerseLibraryStore.load(), isEmpty);
    });
  });
}
