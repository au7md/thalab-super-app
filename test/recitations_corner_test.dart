// ركن التلاوات: بحث القرّاء/السور، مفضلة وقوائم واستكمال
// بحفظ محلي، وخمسة قرّاء حاليين فقط بلا ياسر/ناصر قبل تحقق
// المصدر والحقوق، وشاشة الركن تفتح بلا فيض.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/features/rafiq/recitations_controller.dart';
import 'package:thalab_app/features/rafiq/recitations_screen.dart';

import 'support/screen_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('خمسة قرّاء حاليين فقط، بلا غير المتحقق منهم', () {
    expect(kQuranReciters, hasLength(5));
    final names = kQuranReciters.map((r) => r.nameAr).join(' ');
    expect(names, isNot(contains('الدوسري')));
    expect(names, isNot(contains('القطامي')));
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
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appFor(const RecitationsScreen()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('التلاوات القرآنية'), findsWidgets);
    expect(find.text('استكمل الاستماع'), findsOneWidget);
    expect(find.text('مشاري راشد العفاسي'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField), 'الكهف');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('الكهف'), findsWidgets);
    expect(tester.takeException(), isNull);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
