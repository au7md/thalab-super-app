import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/home_widgets/widget_data.dart';

import 'support/lib_source.dart';

/// عقود إصلاحات التدقيق النهائي: H1/H2/M1/M5/M8 + وثائق قديمة.
/// أغلبها فحص مصدر لأن السلوك (إلغاء جماعي، مؤقّت حافظة، دفع
/// شاشة) يحتاج منصة حقيقية؛ العقد يثبّت نقطة الإصلاح نفسها.
void main() {
  String read(String path) => libSource(path);

  group('H1 مزامنة الإشعارات لا تمسح الكبسولات والتركيز', () {
    final service = read('lib/core/rafiq_notifications_service.dart');

    test('الاستعادة تُستدعى بعد cancelAll مباشرة', () {
      final cancel = service.indexOf('await _plugin.cancelAll();');
      final restore = service.indexOf(
        'await _restoreForeignNotificationsAfterCancelAll();',
      );
      expect(cancel, greaterThanOrEqualTo(0));
      expect(restore, greaterThan(cancel));
      // قبل خروج «الإشعارات مقفولة» المبكر حتى لا يضيع التركيز.
      final masterOff = service.indexOf(
        "if (!(prefs.getBool('notif_master_enabled')",
        cancel,
      );
      expect(restore, lessThan(masterOff));
    });

    test('الكبسولات تُعاد بفرض الجدولة من خريطتها المحفوظة', () {
      expect(service, contains('forceReschedule: true'));
      expect(service, contains('if (!forceReschedule &&'));
      expect(service, contains('_decodePocketCapsuleMap(raw)'));
    });

    test('التركيز يُعاد بنفس معرّفه وحمولته من حالته المحفوظة', () {
      expect(service, contains("prefs.getString('focus_timer_state_v1')"));
      expect(service, contains("payload: 'pomodoro'"));
      expect(service, contains('3900,'));
      // مرحلة موقوفة/منتهية لا تُبعث من جديد.
      expect(service, contains("state['running'] != true"));
    });
  });

  group('H2 مؤقّت مسح الحافظة ينجو من dispose', () {
    test('الجيب لا يلغي مؤقّت المسح عند الإغلاق', () {
      final vault = read('lib/features/more/vault2/vault2_screen.dart');
      final dispose = vault.substring(vault.indexOf('void dispose()'));
      expect(
        dispose.substring(0, dispose.indexOf('super.dispose()')),
        isNot(contains('_clipTimer?.cancel()')),
      );
    });

    test('مولّد كلمات المرور لا يلغي مؤقّت المسح عند الإغلاق', () {
      final pw = read(
        'lib/features/more/utilities/quick_tool_bodies_password.dart',
      );
      final dispose = pw.substring(pw.indexOf('void dispose()'));
      expect(
        dispose.substring(0, dispose.indexOf('super.dispose()')),
        isNot(contains('_clipboardClearTimer?.cancel()')),
      );
      // المؤقّت نفسه ما زال يُسلَّح عند النسخ.
      expect(pw, contains('_clipboardClearTimer = Timer('));
    });
  });

  group('M1 حمولتا التركيز وأذكار الصلاة تصلان وجهتهما', () {
    final main = read('lib/main.dart');

    test('الحمولتان معروفتان في موجّه الإشعارات', () {
      expect(main, contains("'pomodoro',"));
      expect(main, contains("'adhkar:salah',"));
      expect(main, contains("'pomodoro' => const PomodoroProScreen()"));
    });

    test('أذكار الصلاة تفتح قسمها داخل مركز الأذكار', () {
      expect(RafiqNotificationsService.payloadForId(900), 'adhkar:salah');
      expect(main, matches(RegExp(r'AdhkarHubScreen\(\s*initialCategoryKey:')));
    });

    test('قائمة الويدجت المغلقة لم تتسع بالحمولتين', () {
      // وجهات ويدجت ≠ وجهات إشعار: pomodoro/adhkar:salah ليستا
      // وجهتي ويدجت، وتوسيع القائمة يكسر عقد Kotlin.
      expect(isWidgetPayload('pomodoro'), isFalse);
      expect(isWidgetPayload('adhkar:salah'), isFalse);
    });
  });

  group('M8 حارس الدفع المزدوج في _openScreen', () {
    test('دفع ثانٍ داخل النافذة يُتجاهل', () {
      final main = read('lib/main.dart');
      final open = main.substring(main.indexOf('Future<void> _openScreen'));
      final body = open.substring(0, open.indexOf('Navigator.push'));
      expect(body, contains('_lastOpenScreenAt'));
      expect(body, contains('Duration(milliseconds: 600)'));
    });
  });

  group('M5 سقف استيراد النسخة وتمرير الخام', () {
    final backup = read('lib/features/more/backup/backup_screen.dart');

    test('السقف 10 ميجابايت لا 50', () {
      expect(backup, contains('_maxImportBytes = 10 * 1024 * 1024'));
      expect(backup, isNot(contains('50 * 1024 * 1024')));
    });

    test('الملف يمر خامًا لا عبر حقل اللصق', () {
      expect(backup, contains('await _restore(raw);'));
      expect(backup, isNot(contains('_pasteCtrl.text = raw')));
    });
  });

  group('وثائق قديمة', () {
    test('CHANGELOG وREADME على 4 ويدجت و14 أذان + 3', () {
      final changelog = read('CHANGELOG.md');
      final readme = read('README.md');
      expect(changelog, contains('4 ويدجت'));
      expect(changelog, contains('أذان مدمج 14 + منبّه قبل الفجر 3'));
      expect(changelog, isNot(contains('9 ويدجت')));
      expect(changelog, isNot(contains('أذان مدمج 18')));
      expect(readme, contains('4 ويدجت للشاشة الرئيسية'));
      expect(readme, isNot(contains('9 ويدجت')));
    });

    test('pubspec: أرضية sdk فعلية وتعليق أذان صادق', () {
      final pubspec = read('pubspec.yaml');
      expect(pubspec, contains("sdk: '>=3.14.0 <4.0.0'"));
      expect(pubspec, isNot(contains('لا تسجيلات أذان مدمجة')));
      expect(pubspec, contains('14 + 3 قبل الفجر'));
    });

    test('أرضية الإصدار التالي فوق 17400', () {
      final versionTest = read('test/version_test.dart');
      expect(versionTest, contains('greaterThan(17400)'));
    });
  });
}
