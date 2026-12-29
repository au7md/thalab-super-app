// R-11 (P3): المعوذات في أذكار بعد الصلاة عددها 1 رغم أن مرجعها
// داخل المشروع يقول «تُقرأ دبر كل صلاة مرة واحدة، وبعد الفجر
// والمغرب ثلاث مرات — رواه أبو داود». العدد يتبع سياق الفرض حين
// يُعرف (شاشة الأذان، إشعار بعد الصلاة، بطاقة الفرض): ثلاثًا بعد
// الفجر والمغرب، ومرة فيما عداهما وبلا سياق. النص والمرجع
// والمصدر الموثّق (سور الإخلاص والفلق والناس) كما هي بلا اختراع.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';
import 'package:thalab_app/features/rafiq/adhkar_reader_screen.dart';

import 'support/screen_harness.dart';

DhikrItem _muawwidhat(List<DhikrItem> items) =>
    items.firstWhere((d) => d.reference.contains('بعد الفجر والمغرب'));

void main() {
  setUpAll(loadFonts);

  test('العدد ثلاثًا بعد الفجر والمغرب ومرة فيما عداهما', () {
    for (final key in ['fajr', 'maghrib']) {
      expect(
        _muawwidhat(AdhkarRepository.afterPrayerAdhkarFor(key)).count,
        3,
        reason: key,
      );
    }
    for (final key in ['dhuhr', 'asr', 'isha', null, 'غير-معروف']) {
      expect(
        _muawwidhat(AdhkarRepository.afterPrayerAdhkarFor(key)).count,
        1,
        reason: '$key',
      );
    }
    // القائمة الأساسية بلا سياق تبقى كما هي: مرة واحدة.
    expect(_muawwidhat(AdhkarRepository.afterPrayerAdhkar).count, 1);
  });

  test('لا يتغير غير عدد المعوذات: ترتيب وبقية الأعداد والنص والمصدر', () {
    final base = AdhkarRepository.afterPrayerAdhkar;
    final fajr = AdhkarRepository.afterPrayerAdhkarFor('fajr');
    expect(fajr.length, base.length);
    for (var i = 0; i < base.length; i++) {
      expect(fajr[i].text, base[i].text);
      expect(fajr[i].reference, base[i].reference);
      expect(fajr[i].source, base[i].source);
      expect(fajr[i].sourceStatus, base[i].sourceStatus);
      if (base[i].reference.contains('بعد الفجر والمغرب')) {
        expect(fajr[i].count, 3);
      } else {
        expect(fajr[i].count, base[i].count, reason: base[i].reference);
      }
    }
    // المصدر الموثّق داخل المشروع كما هو، بلا رقم حديث مختلق.
    final m = _muawwidhat(fajr);
    expect(
      m.reference,
      'تُقرأ دبر كل صلاة مرة واحدة، وبعد الفجر والمغرب ثلاث مرات — رواه أبو داود',
    );
    expect(
      m.source,
      'القرآن الكريم: سورة الإخلاص 112، وسورة الفلق 113، وسورة الناس 114',
    );
    expect(m.hasVerifiedSource, isTrue);
  });

  test('حمولة إشعار بعد الصلاة تحمل الفرض والحمولة القديمة تبقى صالحة', () {
    expect(parseAdhkarPayload('adhkar:salah:fajr'), (
      categoryKey: 'salah',
      prayerKey: 'fajr',
    ));
    expect(parseAdhkarPayload('adhkar:salah:maghrib'), (
      categoryKey: 'salah',
      prayerKey: 'maghrib',
    ));
    // مجدولة قبل هذا التغيير: بلا فرض، تفتح القسم بعدده الأساسي.
    expect(parseAdhkarPayload('adhkar:salah'), (
      categoryKey: 'salah',
      prayerKey: null,
    ));
    expect(parseAdhkarPayload('adhkar:sabah'), (
      categoryKey: 'sabah',
      prayerKey: null,
    ));
    // فرض مشوّه لا يُخترع منه سياق: القسم يفتح بلا فرض.
    expect(parseAdhkarPayload('adhkar:salah:xyz'), (
      categoryKey: 'salah',
      prayerKey: null,
    ));
    expect(parseAdhkarPayload('prayer'), isNull);
    expect(parseAdhkarPayload('adhkar:'), isNull);
  });

  Future<void> openSalahAtMuawwidhat(WidgetTester t, String prayerKey) async {
    final now = DateTime.now();
    final idx = AdhkarRepository.afterPrayerAdhkar.indexWhere(
      (d) => d.reference.contains('بعد الفجر والمغرب'),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mushaf_offline_downloaded': true,
      'mushaf_asked_offline_download': true,
      'mushaf_legacy_png_cleared': true,
      // ما قبل المعوذات مُتمّ اليوم فيفتح القارئ عليها هي.
      'adhkar_v2_salah_${now.year}-${now.month}-${now.day}': idx,
    });
    await renderScreen(
      t,
      AdhkarHubScreen(initialCategoryKey: 'salah', prayerKey: prayerKey),
    );
    expect(find.byType(AdhkarReaderScreen), findsOneWidget);
    expect(find.textContaining('قُلْ هُوَ اللَّهُ أَحَدٌ'), findsWidgets);
  }

  testWidgets('سياق الفجر: القارئ يعرض المعوذات ثلاث مرات', (t) async {
    await openSalahAtMuawwidhat(t, 'fajr');
    expect(find.text('يُقال 3 مرات'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });

  testWidgets('سياق الظهر: القارئ يعرض المعوذات مرة واحدة', (t) async {
    await openSalahAtMuawwidhat(t, 'dhuhr');
    expect(find.text('يُقال مرة واحدة'), findsOneWidget);
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
