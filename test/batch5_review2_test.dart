// إصلاحات المراجعة الشاملة الثانية (محليًا في batch5):
// سلوك نقي حيث أمكن، وعقود مصدرية حيث الواجهة/الأصلي
// يحتاجان جهازًا. كل بند برقمه في اسم مجموعته.
import 'dart:convert';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/backup_reminder.dart';
import 'package:thalab_app/core/double_push_guard.dart';
import 'package:thalab_app/core/labelled_switch.dart';
import 'package:thalab_app/core/payload_route_guard.dart';
import 'package:thalab_app/features/media/media_file_info.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';

String src(String path) => File(path).readAsStringSync();

void main() {
  group('2 حارس الدفع المزدوج', () {
    test('أول ضغطة تمر وداخل 600ms تُبتلع وبعدها تمر', () {
      final guard = DoublePushGuard();
      final t0 = DateTime(2027, 1, 2, 12);
      expect(guard.allow(t0), isTrue);
      expect(guard.allow(t0.add(const Duration(milliseconds: 599))), isFalse);
      expect(guard.allow(t0.add(const Duration(milliseconds: 600))), isTrue);
    });

    test('أبواب رفيق وبطاقات المزيد موصولة بالحارس', () {
      expect(
        src('lib/features/rafiq/rafiq_tab_logic.dart'),
        contains('_doorPushGuard.allow()'),
      );
      final more = src('lib/features/more/more_hub_screen.dart');
      expect('_cardPushGuard.allow()'.allMatches(more).length, 3);
    });
  });

  group('6 تذكير النسخ المتأخر', () {
    test('المتأخر لغد 10 صباحًا ومزامنتان لا ترحّلان', () {
      final now = DateTime(2027, 1, 2, 15, 30);
      final first = backupReminderNext(now, DateTime(2026, 1, 1));
      final second = backupReminderNext(
        now.add(const Duration(hours: 3)),
        DateTime(2026, 1, 1),
      );
      expect(first, DateTime(2027, 1, 3, 10));
      expect(second, first);
    });

    test('غير المتأخر بعد 30 يومًا من آخر نسخة', () {
      expect(
        backupReminderNext(DateTime(2027, 1, 2, 12), DateTime(2026, 12, 25)),
        DateTime(2027, 1, 24, 10),
      );
      expect(
        backupReminderNext(DateTime(2027, 1, 2, 12), null),
        DateTime(2027, 2, 1, 10),
      );
    });

    test('الموضعان من مصدر حساب واحد', () {
      expect(
        src('lib/core/rafiq_notifications_capsule.dart'),
        contains('backupReminderNext(DateTime.now(), last)'),
      );
      expect(
        src('lib/features/more/backup/backup_screen.dart'),
        contains("export '../../../core/backup_reminder.dart'"),
      );
    });
  });

  group('11+12+13 مساحة المصحف واسم آمن وتنظيف', () {
    test('بوابة المساحة بالتقريبي وهامش أمان', () {
      final need = mushafApproxDownloadBytes(604);
      expect(mushafDownloadRequiredBytes(need), need + need ~/ 10);
      expect(mushafDownloadFits(need, need), isFalse);
      expect(mushafDownloadFits(need + need ~/ 10, need), isTrue);
      expect(mushafDownloadFits(null, need), isTrue);
      // نطاق صغير: هامش أدنى 1MiB.
      final small = mushafApproxDownloadBytes(1);
      expect(mushafDownloadRequiredBytes(small), small + 1024 * 1024);
      expect(mushafDownloadRequiredBytes(0), 0);
    });

    test('safeShareFileName يقص الأساس الطويل', () {
      final name = safeShareFileName('${'a' * 300}.jpg', 'jpg');
      expect(name.length, lessThanOrEqualTo(80 + '_safe.jpg'.length));
      expect(name, endsWith('_safe.jpg'));
      expect(safeShareFileName('IMG 1234.heic', 'jpg'), 'IMG_1234_safe.jpg');
    });

    test('kMushafPageApproxBytes والتعليق اليتيم وvalues-en محذوفة', () {
      expect(
        src('lib/features/rafiq/quran_mushaf_logic.dart'),
        isNot(contains('kMushafPageApproxBytes')),
      );
      expect(
        src('lib/home_widgets/widget_data.dart'),
        isNot(contains('خطوة رفيقي الجاية')),
      );
      expect(
        File('android/app/src/main/res/values-en/strings.xml').existsSync(),
        isFalse,
      );
      // الافتراضي إنجليزي حرفيًا فلا حاجة للنسخة المكررة.
      expect(
        src('android/app/src/main/res/values/strings.xml'),
        contains('<string name="app_name">Althalab</string>'),
      );
    });
  });

  group('14 مفاتيح مسماة', () {
    test('21 موضع LabelledSwitch ولا Switch خام خارج التنفيذين', () {
      var labelled = 0;
      final raw = <String>[];
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final text = f.readAsStringSync();
        labelled += 'LabelledSwitch('.allMatches(text).length;
        if (f.path.endsWith('labelled_switch.dart') ||
            f.path.endsWith('notifications_hub_widgets.dart')) {
          continue;
        }
        if (RegExp(r'(?<!Labelled)\bSwitch\(').hasMatch(text)) {
          raw.add(f.path);
        }
      }
      // 21 موضع استعمال + تعريف المنشئ نفسه.
      expect(labelled, 22);
      expect(raw, isEmpty, reason: raw.join('\n'));
    });

    testWidgets('المفتاح يصل قارئ الشاشة باسمه وحالته', (t) async {
      final handle = t.ensureSemantics();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LabelledSwitch(
              label: 'تكرار الفيديو',
              value: true,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('تكرار الفيديو'), findsOneWidget);
      handle.dispose();
    });
  });

  group('16 حمولة أثناء تحرير أو حوار', () {
    test('القرار: حوار أو PopScope مانع يعني الدفع فوق الحالي', () {
      expect(
        payloadShouldPushAbove(
          hasPopupAboveRoot: true,
          hasBlockingPopScopeAboveRoot: false,
        ),
        isTrue,
      );
      expect(
        payloadShouldPushAbove(
          hasPopupAboveRoot: false,
          hasBlockingPopScopeAboveRoot: true,
        ),
        isTrue,
      );
      expect(
        payloadShouldPushAbove(
          hasPopupAboveRoot: false,
          hasBlockingPopScopeAboveRoot: false,
        ),
        isFalse,
      );
    });

    test('المراقب موصول وpopUntil محروس به', () {
      final main = src('lib/main.dart');
      expect(
        main,
        contains('navigatorObservers: [PayloadRouteGuard.instance]'),
      );
      expect(
        'PayloadRouteGuard.instance.shouldPushAbove'.allMatches(main).length,
        2,
      );
    });
  });

  group('9 مفاتيح ARB ميتة وحارس بلا استعمال', () {
    const dead = [
      'agePickHint',
      'backupIncludes',
      'backupRestoreBody',
      'backupRestoreHint',
      'mushafCardGoldFrame',
      'mushafCompletePage',
      'mushafCompletePageNumber',
      'mushafPageOf',
      'mushafPageVersesStrip',
      'qiblaDialE',
      'qiblaDialW',
      'quranAudioRangeJuz',
      'quranAudioRangeVerse',
      'settingsLanguageGroup',
      'settingsSearchHint',
      'settingsSourcesRightsSub',
      'trimmerRetry',
      'vaultPinReenter',
    ];

    test('الـ18 محذوفة من ARB والمولّد', () {
      for (final path in [
        'lib/l10n/app_ar.arb',
        'lib/l10n/app_en.arb',
        'lib/l10n/app_localizations.dart',
        'lib/l10n/app_localizations_ar.dart',
        'lib/l10n/app_localizations_en.dart',
      ]) {
        final text = src(path);
        for (final key in dead) {
          expect(
            RegExp('\\b$key\\b').hasMatch(text),
            isFalse,
            reason: '$path → $key',
          );
        }
      }
    });

    test('كل مفتاح ARB مستعمل في lib إلا استثناءين موثقين', () {
      // خارج قائمة المراجعة الثانية، يُتركان لقرار لاحق:
      // qiblaDialS (القرص يعرض الشمال فقط) وكلمات بحث رفيقي
      // المحذوف. أي مفتاح ميت جديد يكسر هذا الحارس.
      const allowlist = {'qiblaDialS', 'rafiqSearchKeywordsRafiqi'};
      final arb =
          jsonDecode(src('lib/l10n/app_en.arb')) as Map<String, dynamic>;
      final keys = arb.keys.where((k) => !k.startsWith('@')).toSet();
      final tokens = <String>{};
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.path.contains('lib/l10n/')) continue;
        tokens.addAll(
          RegExp(r'[A-Za-z_][A-Za-z0-9_]*')
              .allMatches(f.readAsStringSync())
              .map((m) => m.group(0)!),
        );
      }
      final unused = keys.difference(tokens).difference(allowlist);
      expect(unused, isEmpty, reason: 'مفاتيح بلا استعمال: $unused');
    });
  });

  group('عقود مصدرية لبقية البنود', () {
    test('1 ورقة الفيديو: صف يبدّل وحارس setSheet وعنوان مقصوص', () {
      final sheet = src(
        'lib/features/media/media_viewer_video_options_part.dart',
      );
      expect(sheet, contains('final v = !_isLooping;'));
      expect(sheet, contains('final v = !_isZoomFill;'));
      expect(sheet, contains('if (ctx.mounted) setSheet(() {});'));
      expect(sheet, contains('overflow: TextOverflow.ellipsis'));
      expect(sheet, contains('label: l10n.galleryViewerLoopVideo'));
      expect(sheet, contains('label: l10n.galleryViewerFillScreen'));
    });

    test('3 تباين المواضع الستة', () {
      final sheet = src(
        'lib/features/media/media_viewer_video_options_part.dart',
      );
      expect(sheet, contains('ThalabPalette.onAccent(ctx)'));
      expect(
        src('lib/features/media/pro_video_studio_views.dart'),
        contains('ThalabPalette.onAccent(context)'),
      );
      expect(
        src('lib/features/more/alarm/alarm_design.dart'),
        contains('foregroundColor: ThalabPalette.ink'),
      );
      expect(
        src('lib/features/rafiq/recitations_tabs.dart'),
        contains('foregroundColor: RecitationsPalette.ink'),
      );
      expect(
        src('lib/features/onboarding/onboarding_chrome.dart'),
        contains('foregroundColor: ThalabPalette.ink'),
      );
      expect(
        src('lib/features/more/vault2/password_generator_screen.dart'),
        contains('backgroundColor: const Color(0xFF256F66)'),
      );
    });

    test('4 معاينة صورة الخزنة بسقف فك ترميز', () {
      expect(
        src('lib/features/more/vault2/vault2_helpers.dart'),
        contains('Image.memory(bytes, cacheWidth: 2048)'),
      );
    });

    test('5 منتقي الخزنة: ميزانية وتخطٍّ وحد 40MB', () {
      final kt = src(
        'android/app/src/main/kotlin/com/au7md/thalab_app/Vault2Picker.kt',
      );
      expect(kt, contains('MAX_TOTAL_COPY_BYTES'));
      expect(kt, contains('"maxTotalBytes"'));
      expect(kt, contains('"skipped" to skipped'));
      expect(kt, contains('skipped++'));
      final actions = src('lib/features/more/vault2/vault2_actions_part.dart');
      expect(actions, contains('maxBytes: Vault2Store.maxFileBytes'));
      expect(actions, isNot(contains('maxBytes: 200 * 1024 * 1024')));
      expect(actions, contains('vaultImportSkipped(skipped)'));
      expect(
        src('lib/features/more/vault2/vault2_picker.dart'),
        contains('pickDetailed'),
      );
    });

    test('7 البثوث الستة والمصادر والمجالس العشرة', () {
      final tool = src('tools/check_radio_streams.py');
      for (final url in [
        'https://stream.radiojar.com/8s5u5tpdtwzuv',
        'https://backup.qurango.net/radio/athkar_sabah',
        'https://backup.qurango.net/radio/athkar_masa',
        'https://backup.qurango.net/radio/roqiah',
        'https://backup.qurango.net/radio/eid',
        'https://backup.qurango.net/radio/mix',
      ]) {
        expect(tool, contains(url), reason: url);
      }
      expect(tool, isNot(contains('SEED_STATIONS')));
      final doc = src('docs/RELIGIOUS_RADIO_SOURCES.md');
      expect(doc, contains('RadioJar'));
      expect(doc, isNot(contains('51 station')));
      final sources = src('lib/features/more/sources_rights_screen.dart');
      expect(sources, contains('المجالس: 10'));
      expect(sources, contains('ten verified catalogs'));
      expect(sources, contains('kCairoQuranRadioStreamUrl'));
      expect(sources, contains('RadioJar'));
    });

    test('8 لا نص استثناء خام للمستخدم في المواضع الأربعة', () {
      for (final path in [
        'lib/features/more/vault2/vault2_actions_part.dart',
        'lib/features/more/vault2/vault2_lock_part.dart',
        'lib/features/more/system/profile_and_settings.dart',
        'lib/features/media/gallery_trash_screen.dart',
      ]) {
        final text = src(path);
        expect(text, isNot(contains("_toast('\$e')")), reason: path);
        expect(text, isNot(contains("Text('\$e')")), reason: path);
        expect(text, isNot(contains('(\$e)')), reason: path);
        expect(text, contains('ErrorLog.instance.record('), reason: path);
      }
    });

    test('10 gitignore يستثني تقارير المراجعة والحزم', () {
      final ignore = src('.gitignore');
      expect(ignore, contains('/AUDIT-REPORT.md'));
      expect(ignore, contains('/audit-parts/'));
      expect(ignore, contains('/BATCH*-REPORT.md'));
    });

    test('15 نمط بنقر مسمى ونقاط رقم سري بالعدد فقط', () {
      final setup = src('lib/features/more/vault2/vault2_setup_part.dart');
      expect(setup, contains('vaultPatternPoint('));
      expect(setup, contains('CustomSemanticsAction'));
      expect(setup, contains('vaultPinEnteredCount('));
      expect(setup, contains('liveRegion: true'));
    });

    test('17 مشاركة جماعية بحوار آمنة/أصل', () {
      final selection = src('lib/features/media/gallery_screen_selection.dart');
      expect(selection, contains("ValueKey('gallery-share-original')"));
      expect(selection, contains("ValueKey('gallery-share-safe')"));
      expect(selection, contains('prepareSafeShareFile(a, dir)'));
      expect(selection, contains('galleryViewerShareOriginalSub'));
    });

    test('18 نسخ الأسرار بعلم الحساسية', () {
      final kt = src(
        'android/app/src/main/kotlin/com/au7md/thalab_app/MainActivity.kt',
      );
      expect(kt, contains('ClipDescription.EXTRA_IS_SENSITIVE'));
      expect(kt, contains('sensitive_clipboard'));
      expect(
        src('lib/features/more/vault2/vault2_actions_part.dart'),
        contains('SensitiveClipboard.copy(value)'),
      );
      expect(
        src('lib/features/more/vault2/password_generator_screen.dart'),
        contains('SensitiveClipboard.copy(copied)'),
      );
      expect(
        src('lib/features/more/backup/backup_screen.dart'),
        contains('SensitiveClipboard.copy(json)'),
      );
    });

    test('19 الاستعادة تعيد تحميل المتحكمات وتدفع لقطة', () {
      final backup = src('lib/features/more/backup/backup_screen.dart');
      expect(backup, contains('ThemeController.instance.load()'));
      expect(backup, contains('LocaleController.instance.load()'));
      expect(backup, contains('WidgetSnapshotService.push()'));
    });

    test('20 مهلة خمول للتدفقات الثلاثة', () {
      expect(
        src('lib/features/rafiq/recitations_controller.dart'),
        contains('response.timeout('),
      );
      expect(
        src('lib/features/rafiq/quran_reader.dart'),
        contains('response.timeout('),
      );
      expect(
        src('lib/features/rafiq/quran_reader_settings.dart'),
        contains('response.timeout('),
      );
      // لا تدفق شبكة بلا مهلة خمول باقيًا في lib.
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final text = f.readAsStringSync();
        expect(
          text.contains('await for (final chunk in response)'),
          isFalse,
          reason: f.path,
        );
        expect(
          text.contains('await for (final chunk in res)'),
          isFalse,
          reason: f.path,
        );
      }
    });

    test('21 منزلقات بقيم دلالية مفهومة', () {
      expect(
        src('lib/features/rafiq/recitations_screen.dart'),
        contains('semanticFormatterCallback'),
      );
      expect(
        src('lib/features/rafiq/quran_reader.dart'),
        contains('semanticFormatterCallback'),
      );
      final collage = src('lib/features/media/gallery_collage_screen.dart');
      expect('semanticFormatterCallback'.allMatches(collage).length, 2);
    });
  });
}
