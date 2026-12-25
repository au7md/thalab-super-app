import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/alarm/alarm_editor.dart';
import 'package:thalab_app/features/more/alarm/alarm_models.dart';
import 'package:thalab_app/features/more/alarm/alarm_ringing.dart';
import 'package:thalab_app/features/more/alarm/alarm_screen.dart';
import 'package:thalab_app/features/more/alarm/alarm_service.dart';
import 'package:thalab_app/features/more/alarm/alarm_sounds.dart';
import 'package:thalab_app/features/more/more_registry.dart';

import 'support/screen_harness.dart';

void main() {
  group('منبّه الثعلب: المواعيد', () {
    final now = DateTime(2026, 12, 23, 1, 0); // الأربعاء

    test('أيام الدراسة والإجازة وتخطي المرة القادمة', () {
      const alarm = FoxAlarm(
        id: 'study',
        hour: 6,
        minute: 30,
        repeat: AlarmRepeat.weekdays,
      );
      expect(
        nextAlarmOccurrence(alarm, const AlarmSettings(), now: now),
        DateTime(2026, 12, 23, 6, 30),
      );
      expect(
        nextAlarmOccurrence(
          alarm,
          AlarmSettings(vacationUntil: DateTime(2026, 12, 27)),
          now: now,
        ),
        DateTime(2026, 12, 28, 6, 30),
      );
      expect(
        nextAlarmOccurrence(
          alarm.copyWith(skipNextDate: DateTime(2026, 12, 23)),
          const AlarmSettings(),
          now: now,
        ),
        DateTime(2026, 12, 24, 6, 30),
      );
    });

    test('كل يومين وتاريخ محدد ومرة واحدة', () {
      final interval = FoxAlarm(
        id: 'interval',
        hour: 5,
        minute: 45,
        repeat: AlarmRepeat.interval,
        intervalDays: 2,
        anchorDate: DateTime(2026, 12, 23),
      );
      expect(
        alarmOccurrences(
          interval,
          const AlarmSettings(),
          now: now,
          maxCount: 3,
        ),
        [
          DateTime(2026, 12, 23, 5, 45),
          DateTime(2026, 12, 25, 5, 45),
          DateTime(2026, 12, 27, 5, 45),
        ],
      );
      final dated = FoxAlarm(
        id: 'dated',
        hour: 8,
        minute: 0,
        repeat: AlarmRepeat.date,
        specificDate: DateTime(2026, 12, 25),
      );
      expect(alarmOccurrences(dated, const AlarmSettings(), now: now), [
        DateTime(2026, 12, 25, 8),
      ]);
    });

    test('تخطي عطلة مصرية ويوم خاص', () {
      const alarm = FoxAlarm(
        id: 'holiday',
        hour: 7,
        minute: 0,
        repeat: AlarmRepeat.daily,
        skipHolidays: true,
      );
      // ٧ يناير عطلة ثابتة؛ اليوم الخاص ٨ يناير.
      expect(
        nextAlarmOccurrence(
          alarm,
          const AlarmSettings(customSkipDates: {'2027-01-08'}),
          now: DateTime(2027, 1, 6, 23),
        ),
        DateTime(2027, 1, 9, 7),
      );
      expect(isEgyptHoliday(DateTime(2027, 1, 7)), isTrue);
      expect(isEgyptHoliday(DateTime(2027, 1, 9)), isFalse);
    });

    test('مرة واحدة مثبّتة بيومها ولا تتجدّد بعد موعدها', () {
      final anchored = anchorOnceAlarm(
        const FoxAlarm(id: 'once', hour: 6, minute: 0),
        now: now,
      );
      expect(anchored.anchorDate, DateTime(2026, 12, 23));
      expect(alarmOccurrences(anchored, const AlarmSettings(), now: now), [
        DateTime(2026, 12, 23, 6),
      ]);
      // بعد الموعد بيوم: لا موعد جديد (كان يتجدّد يوميًا).
      expect(
        alarmOccurrences(
          anchored,
          const AlarmSettings(),
          now: DateTime(2026, 12, 24, 1),
        ),
        isEmpty,
      );
      // تخطي المرة القادمة لموعد مرة واحدة يلغيه لا يؤجّله يومًا.
      expect(
        alarmOccurrences(
          anchored.copyWith(skipNextDate: DateTime(2026, 12, 23)),
          const AlarmSettings(),
          now: now,
        ),
        isEmpty,
      );
      // وقت مرّ اليوم يثبَّت للغد.
      expect(
        anchorOnceAlarm(
          const FoxAlarm(id: 'once2', hour: 0, minute: 30),
          now: now,
        ).anchorDate,
        DateTime(2026, 12, 24),
      );
    });

    test('يوم خاص يُتخطّى بلا مفتاح عطلات، وفاصل بلا مرساة ليس يوميًا', () {
      const daily = FoxAlarm(
        id: 'daily',
        hour: 7,
        minute: 0,
        repeat: AlarmRepeat.daily,
      );
      expect(
        nextAlarmOccurrence(
          daily,
          const AlarmSettings(customSkipDates: {'2026-12-23'}),
          now: now,
        ),
        DateTime(2026, 12, 24, 7),
      );
      const interval = FoxAlarm(
        id: 'interval2',
        hour: 5,
        minute: 0,
        repeat: AlarmRepeat.interval,
        intervalDays: 3,
      );
      expect(
        alarmOccurrences(
          interval,
          const AlarmSettings(),
          now: now,
          maxCount: 3,
        ),
        [
          DateTime(2026, 12, 23, 5),
          DateTime(2026, 12, 26, 5),
          DateTime(2026, 12, 29, 5),
        ],
      );
    });

    test('تحميل منبّه مرة واحدة منتهٍ يطفئه', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'alarm_alarms_v1': jsonEncode([
          FoxAlarm(
            id: 'done',
            hour: 6,
            minute: 0,
            anchorDate: DateTime(2020, 1, 1),
          ).toJson(),
        ]),
      });
      final bundle = await AlarmService.load();
      expect(bundle.alarms.single.enabled, isFalse);
    });

    test('JSON يتحمل القيم التالفة ويحصرها', () {
      final alarm = FoxAlarm.fromJson({
        'id': 'ok_1',
        'hour': 99,
        'minute': -4,
        'weekdays': [1, 9, 'x'],
        'intervalDays': 100,
        'snoozeMax': 99,
      })!;
      expect(alarm.hour, 23);
      expect(alarm.minute, 0);
      expect(alarm.weekdays, {1});
      expect(alarm.intervalDays, 30);
      expect(alarm.snoozeMax, 10);
      expect(FoxAlarm.fromJson({'id': '../bad'}), isNull);
    });
  });

  group('نغمات المنبّه الخمس CC0', () {
    test('واحدة مدمجة وأربع للتنزيل، ببصمات وأحجام موثقة', () {
      expect(AlarmSounds.catalog, hasLength(5));
      expect(AlarmSounds.catalog.where((s) => s.bundled), hasLength(1));
      expect(
        AlarmSounds.catalog.singleWhere((s) => s.bundled).id,
        'marimba_morning',
      );
      expect(AlarmSounds.defaultId, 'marimba_morning');
      for (final sound in AlarmSounds.catalog) {
        expect(sound.sha256, hasLength(64), reason: sound.id);
        expect(sound.bytes, greaterThan(200000), reason: sound.id);
        expect(
          sound.downloadUrl,
          startsWith('https://clipabay.com/downloads/preview/ring/'),
          reason: sound.id,
        );
        if (sound.bundled) {
          final file = File('android/app/src/main/res/raw/${sound.fileName}');
          expect(file.existsSync(), isTrue, reason: sound.id);
          final bytes = file.readAsBytesSync();
          expect(bytes.length, sound.bytes, reason: sound.id);
          final digest = SHA256Digest()
              .process(bytes)
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join();
          expect(digest, sound.sha256, reason: sound.id);
          expect(bytes.take(3).toList(), [0x49, 0x44, 0x33], reason: sound.id);
        }
      }
      // لا ملفات الأصوات القديمة المحذوفة في أي مكان.
      for (final old in [
        'alarm_classic_digital.mp3',
        'alarm_twin_bell.mp3',
        'alarm_heavy_buzzer.mp3',
        'alarm_rapid_beep.mp3',
        'alarm_two_tone.mp3',
      ]) {
        expect(
          File('android/app/src/main/res/raw/$old').existsSync(),
          isFalse,
          reason: old,
        );
        expect(
          File('docs/alarm-sounds/$old').existsSync(),
          isFalse,
          reason: old,
        );
      }
      // توثيق المصدر والترخيص والبصمات حاضر.
      final doc = File('docs/alarm-sounds/README.md').readAsStringSync();
      expect(doc, contains('https://clipabay.com/free-ringtones'));
      expect(doc, contains('CC0'));
      for (final sound in AlarmSounds.catalog) {
        expect(doc, contains(sound.sha256), reason: sound.id);
        expect(doc, contains(sound.downloadUrl), reason: sound.id);
      }
    });

    test('ملف منزّل تالف بنفس الحجم لا يُعدّ منزّلًا', () async {
      final tmp = Directory.systemTemp.createTempSync('alarm_sounds_test');
      AlarmSounds.testDirOverride = tmp;
      addTearDown(() {
        AlarmSounds.testDirOverride = null;
        tmp.deleteSync(recursive: true);
      });
      final sound = AlarmSounds.byId('glass_bells')!;
      final file = File('${tmp.path}/${sound.fileName}');
      file.writeAsBytesSync(List<int>.filled(sound.bytes, 0));
      expect(await AlarmSounds.isDownloaded(sound), isFalse);
    });

    test('المعرّفات القديمة تُرحَّل للمدمج الجديد', () {
      for (final old in AlarmSounds.legacyIds) {
        expect(AlarmSounds.canonicalId(old), 'marimba_morning', reason: old);
        expect(
          FoxAlarm.fromJson({'id': 'a1', 'soundId': old})!.soundId,
          'marimba_morning',
          reason: old,
        );
      }
    });
  });

  test('حمولة الرنين صارمة والسجل والنسخ الاحتياطي', () {
    expect(parseAlarmPayload('alarm:study_1:123:confirm')?.kind, 'confirm');
    expect(parseAlarmPayload('alarm:../x:123:alarm'), isNull);
    expect(parseAlarmPayload('alarm:study:0:alarm'), isNull);
    expect(MoreRegistry.byId('alarm'), isNotNull);
    for (final key in [
      'alarm_alarms_v1',
      'alarm_settings_v1',
      'alarm_history_v1',
    ]) {
      expect(isBackupAllowedKey(key), isTrue, reason: key);
    }
    expect(isBackupAllowedKey('alarm_imported_sounds_v1'), isFalse);
  });

  test('النظام الأصلي: منبّه دقيق ورنين وتأكيد وغفوة', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/au7md/thalab_app/AlarmSystem.kt',
    ).readAsStringSync();
    expect(kotlin, contains('setAlarmClock'));
    expect(kotlin, contains('USAGE_ALARM'));
    expect(kotlin, contains('setFullScreenIntent'));
    expect(kotlin, contains('ACTION_SNOOZE'));
    expect(kotlin, contains('wakeConfirmation'));
    expect(kotlin, contains('alarm_marimba_morning'));
    // فصل المعاينة عن الرنين، حفظ الموعد المستحق للتو عند
    // المزامنة، وتسجيل فوات عند قتل العملية أثناء الرنين.
    expect(kotlin, contains('previewPlayer'));
    expect(kotlin, contains('isRingingNow'));
    expect(kotlin, contains('justDue'));
    expect(kotlin, contains('"missed"'));
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('AlarmService'));
    expect(manifest, contains('AlarmBootReceiver'));
  });

  group('إصلاحات مراجعة ٢٣ ديسمبر', () {
    const channel = MethodChannel('com.au7md.thalab_app/alarm');

    void mockNative(List<Map<String, Object>> events) {
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            return switch (call.method) {
              'consumeEvents' => events,
              'preview' => false,
              _ => null,
            };
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
    }

    test('أيام الدراسة أحد–خميس {7,1,2,3,4} باقية', () {
      const alarm = FoxAlarm(
        id: 'study',
        hour: 6,
        minute: 30,
        repeat: AlarmRepeat.weekdays,
      );
      expect(alarm.weekdays, {7, 1, 2, 3, 4});
      // الخميس ٢٤ ديسمبر ٢٠٢٦ بعد الموعد: التالي الأحد ٢٧،
      // لا الجمعة ولا السبت.
      expect(
        nextAlarmOccurrence(
          alarm,
          const AlarmSettings(),
          now: DateTime(2026, 12, 24, 7),
        ),
        DateTime(2026, 12, 27, 6, 30),
      );
      expect(
        alarmOccurrences(
          alarm,
          const AlarmSettings(),
          now: DateTime(2026, 12, 20, 1),
          maxCount: 5,
        ).map((d) => d.weekday),
        [7, 1, 2, 3, 4],
      );
    });

    test('مرة واحدة: مرساة ماضية لا تزحف للغد عند أي حفظ', () {
      final past = FoxAlarm(
        id: 'once',
        hour: 6,
        minute: 0,
        anchorDate: DateTime(2026, 12, 22),
      );
      // حفظ منبّه آخر أثناء الرنين/الغفوة كان يعيد تثبيتها.
      expect(
        anchorOnceAlarm(past, now: DateTime(2026, 12, 23, 6, 5)).anchorDate,
        DateTime(2026, 12, 22),
      );
      expect(
        alarmOccurrences(
          past,
          const AlarmSettings(),
          now: DateTime(2026, 12, 23, 6, 5),
        ),
        isEmpty,
      );
    });

    test('انتهاء مرة واحدة: كل مسارات الرنين ومهلة المتأخر', () {
      final now = DateTime(2026, 12, 23, 6, 5);
      final alarm = FoxAlarm(
        id: 'once',
        hour: 6,
        minute: 0,
        anchorDate: DateTime(2026, 12, 23),
      );
      // داخل مهلة ١٥ دقيقة بلا حدث: لا يُطفأ قبل أن يرنّ.
      expect(isOneShotAlarmFinished(alarm, now: now), isFalse);
      // إيقاف/غفوة/سقف أمان (إيقاف مسجّل)/فوات قتل العملية/
      // تأكيد: كلها تُطفئ الأصل فورًا.
      for (final action in ['stopped', 'snoozed', 'missed', 'confirmed']) {
        expect(
          isOneShotAlarmFinished(alarm, now: now, finishedIds: {'once'}),
          isTrue,
          reason: action,
        );
      }
      // بعد المهلة بلا حدث (فات والجهاز مغلق): منتهٍ.
      expect(
        isOneShotAlarmFinished(alarm, now: DateTime(2026, 12, 23, 6, 16)),
        isTrue,
      );
      // المتكرر لا ينتهي بحدث ولا بمرور وقت.
      const daily = FoxAlarm(
        id: 'daily',
        hour: 6,
        minute: 0,
        repeat: AlarmRepeat.daily,
      );
      expect(
        isOneShotAlarmFinished(daily, now: now, finishedIds: {'daily'}),
        isFalse,
      );
    });

    test('تحميل: حدث غفوة يطفئ مرة واحدة، وبلا مرساة تُثبَّت', () async {
      mockNative([
        {
          'alarmId': 'snoozed_once',
          'atMs': DateTime.now().millisecondsSinceEpoch,
          'action': 'snoozed',
          'snoozeCount': 1,
        },
      ]);
      SharedPreferences.setMockInitialValues({
        'alarm_alarms_v1': jsonEncode([
          FoxAlarm(
            id: 'snoozed_once',
            hour: 6,
            minute: 0,
            anchorDate: DateTime.now().add(const Duration(days: 1)),
          ).toJson(),
          const FoxAlarm(id: 'legacy', hour: 23, minute: 59).toJson(),
        ]),
      });
      final bundle = await AlarmService.load();
      final snoozed = bundle.alarms.firstWhere((a) => a.id == 'snoozed_once');
      final legacy = bundle.alarms.firstWhere((a) => a.id == 'legacy');
      expect(snoozed.enabled, isFalse);
      expect(legacy.enabled, isTrue);
      expect(legacy.anchorDate, isNotNull);
      // المرساة مثبّتة ومحفوظة: لا زحف يومي عند مزامنة بلا حفظ.
      final prefs = await SharedPreferences.getInstance();
      final saved = jsonDecode(prefs.getString('alarm_alarms_v1')!) as List;
      expect(
        saved.whereType<Map>().firstWhere(
          (a) => a['id'] == 'legacy',
        )['anchorDate'],
        isNotNull,
      );
    });

    test('تحميل: موعد استحق للتو لا يُطفأ قبل رنينه المتأخر', () async {
      mockNative(const []);
      final intended = DateTime.now().subtract(const Duration(minutes: 5));
      SharedPreferences.setMockInitialValues({
        'alarm_alarms_v1': jsonEncode([
          FoxAlarm(
            id: 'just_due',
            hour: intended.hour,
            minute: intended.minute,
            anchorDate: alarmDateOnly(intended),
          ).toJson(),
        ]),
      });
      final bundle = await AlarmService.load();
      expect(bundle.alarms.single.enabled, isTrue);
    });

    test('صوت غير متاح: توفّر صريح ورجوع للمدمج لا صمت', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final tmp = Directory.systemTemp.createTempSync('alarm_missing_test');
      AlarmSounds.testDirOverride = tmp;
      addTearDown(() {
        AlarmSounds.testDirOverride = null;
        tmp.deleteSync(recursive: true);
      });
      expect(
        await AlarmSounds.availability('marimba_morning'),
        AlarmSoundAvailability.available,
      );
      expect(
        await AlarmSounds.availability('glass_bells'),
        AlarmSoundAvailability.missingDownload,
      );
      // صوت هاتف من نسخة مستعادة: ملفه لا يسافر مع النسخة.
      expect(
        await AlarmSounds.availability('phone_123'),
        AlarmSoundAvailability.missingImported,
      );
      for (final id in ['glass_bells', 'phone_123', 'rapid_beep']) {
        expect(await AlarmSounds.nativeSource(id), {
          'kind': 'raw',
          'value': 'alarm_marimba_morning',
        }, reason: id);
      }
    });

    test('معاينة أثناء الرنين تُرفض وترجع false', () async {
      mockNative(const []);
      SharedPreferences.setMockInitialValues({});
      expect(await AlarmService.preview('marimba_morning'), isFalse);
    });

    test('حارس منتقي التاريخ يحصر الماضي والبعيد', () {
      final first = DateTime(2026, 12, 23);
      final last = DateTime(2028, 12, 22);
      expect(
        clampAlarmPickerDate(
          DateTime(2020, 1, 2),
          first: first,
          last: last,
          fallback: first,
        ),
        first,
      );
      expect(
        clampAlarmPickerDate(
          DateTime(2035, 5, 5),
          first: first,
          last: last,
          fallback: first,
        ),
        last,
      );
      expect(
        clampAlarmPickerDate(
          DateTime(2027, 3, 4, 18, 30),
          first: first,
          last: last,
          fallback: first,
        ),
        DateTime(2027, 3, 4),
      );
      expect(
        clampAlarmPickerDate(null, first: first, last: last, fallback: last),
        last,
      );
    });

    testWidgets('حفظ المحرر يحفظ حالة تعطيل المنبّه', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final tmp = Directory.systemTemp.createTempSync('alarm_editor_test');
      AlarmSounds.testDirOverride = tmp;
      addTearDown(() {
        AlarmSounds.testDirOverride = null;
        tmp.deleteSync(recursive: true);
      });
      FoxAlarm? result;
      var popped = false;
      await tester.pumpWidget(
        appFor(
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await Navigator.push<FoxAlarm>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AlarmEditorScreen(
                        initial: FoxAlarm(
                          id: 'off',
                          hour: 6,
                          minute: 0,
                          enabled: false,
                        ),
                      ),
                    ),
                  );
                  popped = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('alarm-save')), findsOneWidget);
      expect(find.text('التكرار'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('alarm-save')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(popped, isTrue);
      expect(result?.enabled, isFalse);
      await unmountScreen(tester);
    });

    testWidgets('منتقي تاريخ ماضٍ يفتح ولا ينهار', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final tmp = Directory.systemTemp.createTempSync('alarm_picker_test');
      AlarmSounds.testDirOverride = tmp;
      addTearDown(() {
        AlarmSounds.testDirOverride = null;
        tmp.deleteSync(recursive: true);
      });
      await renderScreen(
        tester,
        AlarmEditorScreen(
          initial: FoxAlarm(
            id: 'dated',
            hour: 8,
            minute: 0,
            repeat: AlarmRepeat.date,
            specificDate: DateTime(2020, 1, 2),
          ),
        ),
      );
      final dateButton = find.widgetWithText(OutlinedButton, '2/1/2020');
      await tester.scrollUntilVisible(
        dateButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(dateButton);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(dateButton);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });

    testWidgets('شاشة المنبّه تُظهر غياب الصوت المختار', (tester) async {
      final tmp = Directory.systemTemp.createTempSync('alarm_screen_test');
      AlarmSounds.testDirOverride = tmp;
      addTearDown(() {
        AlarmSounds.testDirOverride = null;
        tmp.deleteSync(recursive: true);
      });
      SharedPreferences.setMockInitialValues({
        'alarm_alarms_v1': jsonEncode([
          const FoxAlarm(
            id: 'study',
            hour: 6,
            minute: 30,
            label: 'محاضرة الصبح',
            repeat: AlarmRepeat.weekdays,
            soundId: 'glass_bells',
          ).toJson(),
        ]),
      });
      // فحص توفّر الصوت قراءة ملفات حقيقية: يبدأ التحميل في
      // زمن حقيقي حتى تكتمل، لا في زمن الاختبار الوهمي.
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await tester.pumpWidget(appFor(const AlarmScreen()));
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ListView), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('غير متاح'), findsWidgets);
      expect(tester.takeException(), isNull);
      await unmountScreen(tester);
    });
  });

  test('مستوى صوت المنبّه يُحفظ ويُحصر', () {
    const alarm = FoxAlarm(id: 'v', hour: 6, minute: 0, volumePct: 40);
    expect(FoxAlarm.fromJson(alarm.toJson())?.volumePct, 40);
    expect(
      FoxAlarm.fromJson({'id': 'v', 'hour': 6, 'minute': 0, 'volumePct': 500})
          ?.volumePct,
      100,
    );
    expect(
      FoxAlarm.fromJson({'id': 'v', 'hour': 6, 'minute': 0})?.volumePct,
      100,
    );
  });

  test('تخطّي العطل العام يخطّي العطلة الرسمية', () {
    // ٧ يناير عطلة ثابتة في قائمة عطلات مصر.
    const alarm = FoxAlarm(
      id: 'h',
      hour: 6,
      minute: 0,
      repeat: AlarmRepeat.daily,
    );
    final now = DateTime(2026, 1, 6, 12);
    expect(
      nextAlarmOccurrence(alarm, const AlarmSettings(), now: now),
      DateTime(2026, 1, 7, 6),
    );
    expect(
      nextAlarmOccurrence(
        alarm,
        const AlarmSettings(skipHolidays: true),
        now: now,
      ),
      DateTime(2026, 1, 8, 6),
    );
  });

  test('هدف النوم القديم الصحيح يرحل لنصف ساعة', () {
    expect(AlarmSettings.fromJson({'bedtimeHours': 7}).bedtimeHours, 7.5);
    expect(AlarmSettings.fromJson({'bedtimeHours': 8.0}).bedtimeHours, 8.0);
  });

  testWidgets('شاشة المنبّه تعرض القادم والملفات والمنبّهات', (tester) async {
    SharedPreferences.setMockInitialValues({
      'alarm_alarms_v1': jsonEncode([
        const FoxAlarm(
          id: 'study',
          hour: 6,
          minute: 30,
          label: 'محاضرة الصبح',
          profile: AlarmProfile.study,
          repeat: AlarmRepeat.weekdays,
        ).toJson(),
      ]),
    });
    await renderScreen(tester, const AlarmScreen());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('المنبّه'), findsOneWidget);
    expect(find.textContaining('القادم'), findsOneWidget);
    expect(find.text('أيام الأسبوع'), findsWidgets);
    // الملفات كلها في صف واحد مرتب كما التصور المعتمد.
    final allDy = tester.getTopLeft(find.text('الكل')).dy;
    expect(tester.getTopLeft(find.text('دراسة')).dy, closeTo(allDy, 3));
    expect(tester.getTopLeft(find.text('عام')).dy, closeTo(allDy, 3));
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('النوم والإجازة'), findsOneWidget);
    expect(find.byKey(const ValueKey('alarm-add')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}
