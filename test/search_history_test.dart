// «آخر ما بحثت»: محلي، بلا تكرار، وبحد أقصى.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/search_history.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('التنظيف بيشيل الفراغات والتكرار ويحترم الحد', () {
    expect(SearchHistory.sanitize(['', '  ', ' رحمة ', 'رحمة']), ['رحمة']);
    expect(SearchHistory.sanitize(['رحمه', 'رحمة']), ['رحمه']);
    final many = List<String>.generate(20, (i) => 'q$i');
    expect(SearchHistory.sanitize(many).length, SearchHistory.maxEntries);
  });

  test('الطول الطويل بيتقص', () {
    final long = 'ا' * 200;
    final out = SearchHistory.sanitize([long]);
    expect(out.single.length, SearchHistory.maxQueryLength);
  });

  test('الحفظ والتحميل والترتيب', () async {
    await SearchHistory.remember('الآيات');
    await SearchHistory.remember('الأذكار');
    expect(await SearchHistory.load(), ['الأذكار', 'الآيات']);
  });

  test('إعادة نفس البحث مابتكررش وبتنقله للأول', () async {
    await SearchHistory.remember('الآيات');
    await SearchHistory.remember('الأذكار');
    await SearchHistory.remember('الآيات');
    expect(await SearchHistory.load(), ['الآيات', 'الأذكار']);
  });

  test('الحد الأقصى بيتحترم مع الاستخدام', () async {
    for (var i = 0; i < 12; i++) {
      await SearchHistory.remember('q$i');
    }
    final list = await SearchHistory.load();
    expect(list.length, SearchHistory.maxEntries);
    expect(list.first, 'q11');
  });

  test('استعلام فاضي أو مسافات مش بيتحفظ', () async {
    await SearchHistory.remember('   ');
    expect(await SearchHistory.load(), isEmpty);
  });

  test('المسح بيرجّع القائمة فاضية', () async {
    await SearchHistory.remember('الآيات');
    await SearchHistory.clear();
    expect(await SearchHistory.load(), isEmpty);
  });

  test('مفتاح البحث مش في قائمة سماح النسخة الاحتياطية', () async {
    // الحماية: النسخة الاحتياطية قائمة سماح صريحة، والمفتاح ده لازم
    // يفضل برّاها عشان البحث ما يسافرش لجهاز تاني.
    final prefs = await SharedPreferences.getInstance();
    await SearchHistory.remember('رحمة', prefs);
    expect(prefs.getStringList(SearchHistory.prefsKey), ['رحمة']);
    expect(SearchHistory.prefsKey, 'unified_search_recent');
  });
}
