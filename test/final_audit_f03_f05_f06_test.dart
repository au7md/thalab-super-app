// إصلاحات التدقيق النهائي F-03/F-05/F-06: حفظ التلاوات قبل
// التحميل لا يمسح، فكّ متسامح لكل مفتاح، أذكار الويدجت
// بالمفتاح الثابت وبلا رجوع للخلف، وعنصر صوتيات مشوّه لا
// يُفرغ المكتبة مع جيل تحميل يفوز فيه الأحدث.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/core/corrupt_json_quarantine.dart';
import 'package:thalab_app/features/music/audio_channel_hub.dart';
import 'package:thalab_app/features/music/music_controller.dart';
import 'package:thalab_app/features/music/music_models.dart';
import 'package:thalab_app/features/rafiq/recitations_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('F-03 تلاوات', () {
    test('حذف/تبديل/نقل قبل التحميل لا يمسح المحفوظ', () async {
      SharedPreferences.setMockInitialValues({
        'recitations_fav_reciters': ['ar.husary'],
        'recitations_fav_items': ['ar.alafasy|55'],
        'recitations_playlists': jsonEncode({
          'أبقيها': ['ar.alafasy|55', 'ar.husary|36'],
          'احذفها': ['ar.alafasy|18'],
        }),
      });
      final c = RecitationsController.instance;
      c.debugResetForTest();
      // أول استدعاءات قبل أي ensureLoaded صريح.
      await c.moveInPlaylist('أبقيها', 1, -1);
      await c.toggleInPlaylist('أبقيها', const RecitationItem('ar.husary', 36));
      await c.deletePlaylist('احذفها');

      expect(c.favReciters, {'ar.husary'});
      expect(c.favItems, {'ar.alafasy|55'});
      expect(c.playlists.keys, ['أبقيها']);
      expect(c.playlists['أبقيها'], ['ar.alafasy|55']);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('recitations_fav_reciters'), ['ar.husary']);
      expect(prefs.getStringList('recitations_fav_items'), ['ar.alafasy|55']);
      expect(prefs.getString('recitations_playlists'), contains('أبقيها'));
      expect(
        prefs.getString('recitations_playlists'),
        isNot(contains('احذفها')),
      );
    });

    test('قائمة مشوّهة ومفضلة مشوّهة لا تُسقط الاستكمال والإعدادات', () async {
      SharedPreferences.setMockInitialValues({
        // نوع خاطئ كليًا لهذا المفتاح وحده.
        'recitations_fav_reciters': 'ar.husary',
        'recitations_fav_items': ['ar.alafasy|55', 42, 'غير صالح'],
        'recitations_playlists': jsonEncode({
          'سليمة': ['ar.alafasy|55'],
          'مشوّهة': 42,
          'عنصر واحد': 'ar.husary|36',
        }),
        'recitations_resume': '{"item":"ar.mahermuaiqly|18","verse":"42","pos":12.9,"ayah":"false"}',
        // إعدادات مشوّهة النوع: افتراضي بلا إسقاط الباقي.
        'quran_audio_speed': 'سريعة',
      });
      final c = RecitationsController.instance;
      c.debugResetForTest();
      await c.ensureLoaded();

      expect(c.favReciters, isEmpty);
      expect(c.favItems, {'ar.alafasy|55'});
      expect(c.playlists['سليمة'], ['ar.alafasy|55']);
      expect(c.playlists['عنصر واحد'], ['ar.husary|36']);
      expect(c.playlists.containsKey('مشوّهة'), isFalse);
      expect(c.resume?.item.surah, 18);
      expect(c.resume?.verse, 42);
      expect(c.resume?.positionSeconds, 12);
      expect(c.resume?.ayahMode, isFalse);
      expect(c.settings.speed, 1.0);
      // الخام المشوّه محجور قبل أي كتابة فوقه.
      await Future<void>.delayed(Duration.zero);
      expect(
        await CorruptJsonQuarantine.readQuarantined(
          'recitations:playlists-decode',
        ),
        contains('مشوّهة'),
      );
    });

    test('فكّ القوائم والاستكمال متسامح ولا يرمي', () {
      expect(decodeRecitationPlaylists('{تالف'), isEmpty);
      expect(decodeRecitationPlaylists('[1,2]'), isEmpty);
      expect(
        decodeRecitationPlaylists(
          '{"أ":["ar.alafasy|55","ar.alafasy|55",7],"ب":null}',
        ),
        {
          'أ': ['ar.alafasy|55'],
        },
      );
      expect(decodeRecitationResume('{تالف'), isNull);
      expect(decodeRecitationResume('{"item":"ar.unknown|1"}'), isNull);
      final resume = decodeRecitationResume(
        '{"item":"ar.alafasy|2","verse":99999,"pos":-5}',
      );
      expect(resume?.verse, 286);
      expect(resume?.positionSeconds, 0);
      expect(resume?.ayahMode, isTrue);
    });
  });

  group('F-05 أذكار الويدجت', () {
    const items = [
      DhikrItem(text: 'ذكر أول', reference: '', count: 3, category: 'sabah'),
      DhikrItem(text: 'ذكر ثانٍ', reference: '', count: 1, category: 'sabah'),
      DhikrItem(text: 'ذكر ثالث', reference: '', count: 10, category: 'sabah'),
    ];
    final now = DateTime(2026, 12, 24, 9);
    const today = '2026-12-24';

    test('يكتب بالمفتاح الثابت ويحسب به لا بالقديم', () async {
      SharedPreferences.setMockInitialValues({
        // عدّة ثابتة كاملة للثالث وحده (خارج بادئة الويدجت).
        'adhkar_counts_v1_sabah':
            '$today|${AdhkarProgress.stableDhikrKey(items[2].text)}:10',
      });
      final prefs = await SharedPreferences.getInstance();
      final merged = await AdhkarProgress.applyWidgetDone(
        prefs,
        categoryKey: 'sabah',
        items: items,
        doneCount: 1,
        now: now,
      );
      // الأول من الويدجت + الثالث الثابت = 2 (بالقديم كان 1).
      expect(merged, 2);
      final saved = prefs.getString('adhkar_counts_v1_sabah')!;
      expect(
        saved,
        contains('${AdhkarProgress.stableDhikrKey(items[0].text)}:3'),
      );
      expect(
        saved,
        contains('${AdhkarProgress.stableDhikrKey(items[2].text)}:10'),
      );
      expect(saved, isNot(contains('${items[0].text.hashCode}:')));
      expect(prefs.getInt('adhkar_v2_sabah_$today'), 2);
    });

    test('فعل جزئي لا يُرجع تقدّمًا ثابتًا كاملًا للخلف (max)', () async {
      SharedPreferences.setMockInitialValues({
        'adhkar_counts_v1_sabah':
            '$today|${AdhkarProgress.stableDhikrKey(items[0].text)}:3,'
            '${AdhkarProgress.stableDhikrKey(items[1].text)}:1,'
            '${AdhkarProgress.stableDhikrKey(items[2].text)}:7',
        'adhkar_v2_sabah_$today': 2,
        'adhkar_progress_date': today,
        'adhkar_completed_today': 2,
      });
      final prefs = await SharedPreferences.getInstance();
      final merged = await AdhkarProgress.applyWidgetDone(
        prefs,
        categoryKey: 'sabah',
        items: items,
        doneCount: 1,
        now: now,
      );
      expect(merged, 2);
      expect(prefs.getInt('adhkar_v2_sabah_$today'), 2);
      expect(prefs.getInt('adhkar_completed_today'), 2);
      final saved = prefs.getString('adhkar_counts_v1_sabah')!;
      expect(
        saved,
        contains('${AdhkarProgress.stableDhikrKey(items[2].text)}:7'),
      );
    });

    test('عدّة قديمة تُدمج بالأكبر وتُرحَّل للثابت', () async {
      SharedPreferences.setMockInitialValues({
        'adhkar_counts_v1_sabah':
            '$today|${AdhkarProgress.legacyDhikrKey(items[2].text)}:10',
        'adhkar_v2_sabah_$today': 3,
      });
      final prefs = await SharedPreferences.getInstance();
      final merged = await AdhkarProgress.applyWidgetDone(
        prefs,
        categoryKey: 'sabah',
        items: items,
        doneCount: 1,
        now: now,
      );
      // max: المحفوظ 3 لا ينقص رغم أن المحسوب 2.
      expect(merged, 3);
      final saved = prefs.getString('adhkar_counts_v1_sabah')!;
      expect(
        saved,
        contains('${AdhkarProgress.stableDhikrKey(items[2].text)}:10'),
      );
      expect(saved, isNot(contains('${items[2].text.hashCode}:')));
    });
  });

  group('F-06 مكتبة الصوتيات', () {
    test('عنصر مشوّه الحقول يبقى آمنًا والسليم حوله لا يسقط', () {
      ThalabAudioTrack? parse(Object? item) => trackFromDeviceAudioItem(
        item,
        fallbackFolder: 'ملفات صوتية',
        fallbackTitle: 'مقطع',
        recordingsSubtitle: 'تسجيلاتي',
      );
      final ok = parse({
        'id': '1',
        'path': '/a.mp3',
        'title': 'أ',
        'durationSec': 90,
        'dateAdded': 100,
        'size': 1000,
      });
      final deformed = parse({
        'id': '2',
        'path': '/b.mp3',
        'title': 'ب',
        'durationSec': 'x',
        'dateAdded': 'غير رقم',
        'size': [1, 2],
      });
      final numericString = parse({
        'uri': 'content://media/3',
        'durationSec': '45',
        'dateAdded': 200.0,
      });
      expect(ok?.durationSeconds, 90);
      expect(deformed?.durationSeconds, 0);
      expect(deformed?.dateAdded, 0);
      expect(deformed?.sizeBytes, 0);
      expect(numericString?.durationSeconds, 45);
      expect(numericString?.id, 'content://media/3');
      expect(parse('نص مشوّه'), isNull);
      expect(parse({'title': 'بلا مسار ولا رابط'}), isNull);
      expect(tolerantAudioInt(-3), 0);
      expect(tolerantAudioInt(double.nan), 0);
    });

    group('عبر القناة', () {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var deviceAudios = <Object?>[];
      var deviceError = false;
      Completer<List<Object?>>? gate;

      setUp(() {
        deviceAudios = [];
        deviceError = false;
        gate = null;
        messenger.setMockMethodCallHandler(AudioChannelHub.channel, (
          call,
        ) async {
          switch (call.method) {
            case 'hasAudioPermission':
              return true;
            case 'getDeviceAudios':
              if (deviceError) {
                throw PlatformException(code: 'scan_failed');
              }
              final g = gate;
              if (g != null) return g.future;
              return deviceAudios;
            default:
              return null;
          }
        });
      });
      tearDown(() {
        messenger.setMockMethodCallHandler(AudioChannelHub.channel, null);
        MusicController.instance.tracks = <ThalabAudioTrack>[];
      });

      Map<String, Object?> item(String id, {Object? duration = 60}) => {
        'id': id,
        'path': '/music/$id.mp3',
        'title': 'مقطع $id',
        'durationSec': duration,
        'dateAdded': 100,
        'size': 10,
      };

      test('عنصر durationSec نصي بين صالحين لا يفرغ المكتبة', () async {
        deviceAudios = [
          item('a'),
          item('b', duration: 'x'),
          'مشوّه',
          item('c'),
        ];
        final c = MusicController.instance;
        await c.loadLibrary();
        expect(c.tracks.map((t) => t.id), containsAll(['a', 'b', 'c']));
        expect(c.tracks, hasLength(3));
        expect(c.tracks.singleWhere((t) => t.id == 'b').durationSeconds, 0);
        expect(c.isLoading, isFalse);
      });

      test('فشل مسح كلي يبقي المكتبة السابقة', () async {
        final c = MusicController.instance;
        deviceAudios = [item('a')];
        await c.loadLibrary();
        expect(c.tracks.map((t) => t.id), ['a']);
        deviceError = true;
        await c.loadLibrary(silent: true);
        expect(c.tracks.map((t) => t.id), ['a']);
        expect(c.isLoading, isFalse);
      });

      test('جيل التحميل: الأحدث يفوز والأبطأ الأقدم يُهمل', () async {
        final c = MusicController.instance;
        final slow = Completer<List<Object?>>();
        gate = slow;
        final first = c.loadLibrary(silent: true);
        // التحميل الثاني أحدث وينتهي أولًا.
        gate = null;
        deviceAudios = [item('new')];
        await c.loadLibrary(silent: true);
        expect(c.tracks.map((t) => t.id), ['new']);
        // الأقدم ينتهي متأخرًا ببيانات قديمة: لا يكتب فوق الأحدث.
        slow.complete([item('old')]);
        await first;
        expect(c.tracks.map((t) => t.id), ['new']);
      });
    });
  });
}
