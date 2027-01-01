// ركن التلاوات: بحث القرّاء/السور، مفضلة وقوائم واستكمال
// بحفظ محلي، وتسعة قرّاء من مصدرين موثقين، وشاشة الركن
// تفتح بلا فيض.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart' show Key;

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
      hasLength(9),
      reason: 'التسعة كلهم بملف سورة كاملة من mp3quran مع توقيتات',
    );
    expect(searchReciters('الدوسري').single.edition, 'mp3quran.yasser-dosari');
    expect(searchReciters('qatami').single.edition, 'mp3quran.nasser-qatami');
  });

  test('ثماني صور موثقة والشاطري وحده بديل حرفي', () {
    final withPhoto = kQuranReciters.where((r) => r.photoAsset != null);
    expect(withPhoto, hasLength(8));
    for (final r in withPhoto) {
      expect(r.photoAsset, startsWith('assets/images/reciters/'));
      expect(r.photoAsset, endsWith('.jpg'));
    }
    final shatri = kQuranReciters.singleWhere(
      (r) => r.edition == 'mp3quran.abubakr-shatri',
    );
    expect(shatri.photoAsset, isNull, reason: 'لا صورة حرة موثقة للشاطري');
  });

  test('ورد اليوم ثابت لكل يوم والكهف الجمعة', () {
    expect(wirdSurahForWeekday(DateTime.friday), 18);
    for (var d = 1; d <= 7; d++) {
      expect(wirdSurahForWeekday(d), inInclusiveRange(1, 114));
    }
  });

  test('الأذان يوقف التلاوة ويستكملها إن كان الإيقاف بسببه', () {
    expect(
      adhanPauseDecision(
        adhanActive: true,
        playing: true,
        pausedForAdhan: false,
      ),
      AdhanPauseDecision.pause,
    );
    expect(
      adhanPauseDecision(
        adhanActive: false,
        playing: false,
        pausedForAdhan: true,
      ),
      AdhanPauseDecision.resume,
    );
    // إيقاف يدوي لا يُستكمل وحده، وتشغيل يدوي أثناء الأذان لا يُكرر.
    expect(
      adhanPauseDecision(
        adhanActive: false,
        playing: false,
        pausedForAdhan: false,
      ),
      AdhanPauseDecision.none,
    );
    expect(
      adhanPauseDecision(
        adhanActive: false,
        playing: true,
        pausedForAdhan: true,
      ),
      AdhanPauseDecision.none,
    );
  });

  test('أفعال السماعة لمالك جلسة الوسائط وحده', () {
    expect(recitationsHandleMediaAction('recitations'), isTrue);
    expect(recitationsHandleMediaAction('music'), isFalse);
    expect(recitationsHandleMediaAction(null), isFalse);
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

  test('تلاوات الكتالوج تُحل لشيخها ومصدرها لا لأول قارئ', () {
    const murattal = RecitationItem('mp3quran.majlis.minshawi-murattal', 1);
    expect(murattal.reciter.nameAr, 'محمد صديق المنشاوي');
    expect(
      recitationSurahAudioUrl(murattal),
      'https://cdn.mp3quran.net/audio/muhammad-minshawi/r1/001.mp3',
    );
    expect(murattal.reciter.mp3QuranCode, 'muhammad-minshawi/r1');
    expect(
      RecitationItem.fromKey('mp3quran.majlis.minshawi-1387|114')?.surah,
      114,
    );
    expect(
      recitationLabelAr('mp3quran.majlis.minshawi-1387'),
      contains('1387'),
    );
    expect(recitationLabelAr('ar.husary'), 'المصحف المرتل كاملًا');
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

  testWidgets('قسم التلاوات: ثلاثة تبويبات وبطاقات شيوخ وبحث', (tester) async {
    seedPreferences();
    await renderScreen(tester, const RecitationsScreen());
    expect(find.text('قسم تلاوات'), findsOneWidget);
    expect(find.text('القرآن'), findsOneWidget);
    expect(find.textContaining('ركن'), findsNothing);
    expect(find.text('بثوث هادئة'), findsOneWidget);
    expect(find.text('المزيد'), findsOneWidget);
    expect(find.textContaining('العفاسي'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.byKey(const Key('recitations_sheikh_search')),
      'الحصري',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('الحصري'), findsWidgets);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}
