// ركن التلاوات: بحث القرّاء/السور، مفضلة وقوائم واستكمال
// بحفظ محلي، وتسعة قرّاء من مصدرين موثقين، وشاشة الركن
// تفتح بلا فيض.
import 'package:flutter/material.dart' show TextField;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/recitations_controller.dart';
import 'package:thalab_app/features/rafiq/recitations_screen.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تسعة قرّاء موثقو المصدر بينهم الدوسري والقطامي', () {
    expect(kQuranReciters, hasLength(9));
    final names = kQuranReciters.map((r) => r.nameAr).join(' ');
    expect(names, contains('ياسر الدوسري'));
    expect(names, contains('ناصر القطامي'));
    expect(names, contains('أبو بكر الشاطري'));
    expect(names, contains('سعد الغامدي'));
    expect(
      kQuranReciters.where((r) => r.hasFullSurahFile),
      hasLength(8),
      reason: 'السديس وحده بلا ملف سورة عند مصدره',
    );
    expect(searchReciters('الدوسري').single.edition, 'mp3quran.yasser-dosari');
    expect(searchReciters('qatami').single.edition, 'mp3quran.nasser-qatami');
  });

  test('بحث القرّاء والسور عربيًا وإنجليزيًا وبالرقم', () {
    expect(searchReciters('معيقلي').single.edition, 'ar.mahermuaiqly');
    expect(searchReciters('husary').single.edition, 'ar.husary');
    expect(searchSurahs('الكهف'), contains(18));
    expect(searchSurahs('kahf'), contains(18));
    expect(searchSurahs('36'), [36]);
    expect(searchSurahs('غير موجودة أبدًا'), isEmpty);
  });

  test('مفتاح العنصر يرفض قارئًا أو سورة غير حقيقيين', () {
    expect(RecitationItem.fromKey('ar.alafasy|55')?.surah, 55);
    expect(RecitationItem.fromKey('ar.unknown|55'), isNull);
    expect(RecitationItem.fromKey('ar.alafasy|115'), isNull);
    expect(RecitationItem.fromKey('تالف'), isNull);
  });

  test('المفضلة والقوائم والاستكمال تُحفظ محليًا', () async {
    SharedPreferences.setMockInitialValues({
      'recitations_resume':
          '{"item":"ar.mahermuaiqly|18","verse":42,"pos":0,"ayah":true}',
    });
    final c = RecitationsController.instance;
    await c.ensureLoaded();
    expect(c.resume?.item.surah, 18);
    expect(c.resume?.verse, 42);

    await c.toggleFavReciter('ar.husary');
    await c.toggleFavItem(const RecitationItem('ar.alafasy', 55));
    expect(await c.createPlaylist('تلاواتي'), isTrue);
    expect(await c.createPlaylist('تلاواتي'), isFalse);
    await c.toggleInPlaylist('تلاواتي', const RecitationItem('ar.alafasy', 55));
    await c.toggleInPlaylist('تلاواتي', const RecitationItem('ar.husary', 36));
    await c.moveInPlaylist('تلاواتي', 1, -1);
    expect(c.playlistItems('تلاواتي').first.surah, 36);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('recitations_fav_reciters'), ['ar.husary']);
    expect(prefs.getString('recitations_playlists'), contains('تلاواتي'));
  });

  testWidgets('شاشة الركن: بحث واستكمال وقرّاء بلا فيض', (tester) async {
    seedPreferences();
    await renderScreen(tester, const RecitationsScreen());
    expect(find.text('التلاوات القرآنية'), findsWidgets);
    expect(find.text('مشاري راشد العفاسي'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField).first, 'الكهف');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('الكهف'), findsWidgets);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}
