import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/content/rafiq_content_data.dart';
import 'package:thalab_app/features/rafiq/verse_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('tafsir and gharib cover all 6236 verses offline', () async {
    expect(await RafiqContentData.tafsirCount(), 6236);
    expect(await RafiqContentData.tafsirOf(1, 1), isNotEmpty);
    expect(await RafiqContentData.tafsirOf(114, 6), isNotEmpty);
    expect(await RafiqContentData.gharibOf(2, 255), isNotEmpty);
    expect(await RafiqContentData.gharibOf(114, 6), isNotEmpty);
  });

  test('hadith collections load with source numbering', () async {
    final nawawi = await RafiqContentData.hadithCollection(
        'assets/content/hadith_nawawi.json');
    final qudsi = await RafiqContentData.hadithCollection(
        'assets/content/hadith_qudsi.json');
    expect(nawawi.length, 42);
    expect(qudsi.length, 40);
    expect(nawawi.first.number, 1);
    expect(nawawi.first.text, isNotEmpty);
  });

  test('tajweed spans exist and stay inside verse bounds', () async {
    final spans = await RafiqContentData.tajweedOf(1, 1);
    expect(spans, isNotEmpty);
    final firstOfBaqarah = await RafiqContentData.tajweedOf(2, 1);
    // بعد إزاحة البسملة: مواضع الم في حدود نص الآية القصير
    expect(firstOfBaqarah.every((s) => s.end <= 10), isTrue);
    expect(tajweedRuleNames.length, 18);
  });

  test('global ayah number and streaming url', () {
    expect(globalAyahNumber(1, 1), 1);
    expect(globalAyahNumber(2, 255), 262);
    expect(globalAyahNumber(114, 6), 6236);
    expect(
      ayahAudioUrl(rafiqReciters.first, 2, 255),
      'https://cdn.islamic.network/quran/audio/128/ar.alafasy/262.mp3',
    );
    expect(rafiqReciters.length, 16);
  });

  test('sunny share templates appended without reordering old themes', () {
    expect(verseCardThemes.length, 12);
    expect(verseCardThemes.first.name, 'paper');
    expect(verseCardThemes[8].name, 'ember');
    expect(verseCardThemes.last.name, 'quietGold');
  });
}
