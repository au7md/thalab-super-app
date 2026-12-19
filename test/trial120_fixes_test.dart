import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/birthday_reminder.dart';
import 'package:thalab_app/core/fajr_pre_alarm.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/muezzin_catalog.dart';
import 'package:thalab_app/core/theme.dart';

void main() {
  group('ويدجت RemoteViews', () {
    // العناصر المسموح تضخيمها في RemoteViews فقط؛ أي عنصر آخر
    // (مثل <View> الفاصل) يفشل عند اللانشر فيعرض
    // «An error occurred when loading widget».
    const allowed = {
      'AdapterViewFlipper',
      'Button',
      'Chronometer',
      'FrameLayout',
      'GridLayout',
      'GridView',
      'ImageButton',
      'ImageView',
      'LinearLayout',
      'ListView',
      'ProgressBar',
      'RadioButton',
      'RadioGroup',
      'RelativeLayout',
      'StackView',
      'TextView',
      'ViewFlipper',
      'ViewStub',
    };
    test('كل تخطيطات الويدجت بعناصر مسموحة فقط', () {
      final dir = Directory('android/app/src/main/res/layout');
      final layouts = dir.listSync().whereType<File>().where(
        (f) => f.path.contains('widget_'),
      );
      expect(layouts, isNotEmpty);
      for (final f in layouts) {
        final tags = RegExp(r'<([A-Za-z][A-Za-z0-9_.]*)')
            .allMatches(f.readAsStringSync())
            .map((m) => m.group(1)!)
            .where((t) => t != '?xml');
        for (final t in tags) {
          expect(
            allowed,
            contains(t),
            reason: '${f.path} يستخدم <$t> غير المسموح في RemoteViews',
          );
        }
      }
    });

    test('كل مستقبل ويدجت في المانيفست له صنف Kotlin', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      final kotlin =
          Directory('android/app/src/main/kotlin/com/au7md/thalab_app')
              .listSync()
              .whereType<File>()
              .map((f) => f.readAsStringSync())
              .join('\n');
      final receivers = RegExp(
        r'android:name="com\.au7md\.thalab_app\.(Thalab\w*WidgetReceiver)"',
      ).allMatches(manifest).map((m) => m.group(1)!).toSet();
      expect(receivers.length, greaterThanOrEqualTo(24));
      for (final r in receivers) {
        expect(kotlin, contains('class $r'), reason: 'المستقبل $r بلا صنف');
      }
    });
  });

  group('منبه قبل الفجر الافتراضي', () {
    test('مفعّل افتراضيًا قبل الفجر بـ15 دقيقة بلا اختيار محفوظ', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final s = FajrPreAlarmSettings.load(prefs);
      expect(s.enabled, isTrue);
      expect(s.minutesBefore, 15);
      expect(s.isSchedulable, isTrue);
      const d = FajrPreAlarmSettings();
      expect(d.enabled, isTrue);
      expect(d.minutesBefore, 15);
    });

    test('اختيار المستخدم السابق يُحترم كما هو', () async {
      SharedPreferences.setMockInitialValues({
        'fajr_pre_enabled': false,
        'fajr_pre_minutes': 45,
      });
      final prefs = await SharedPreferences.getInstance();
      final s = FajrPreAlarmSettings.load(prefs);
      expect(s.enabled, isFalse);
      expect(s.minutesBefore, 45);
    });

    test('الخطة تجدول قبل الفجر بـ15 دقيقة', () {
      final plan = fajrPreAlarmPlan(
        fajrTimes: [DateTime(2026, 12, 19, 5, 15)],
        settings: const FajrPreAlarmSettings(),
        now: DateTime(2026, 12, 18, 22),
      );
      expect(plan, [DateTime(2026, 12, 19, 5, 0)]);
    });
  });

  group('تذكير يوم الميلاد', () {
    test('الموعد القادم سنويًا في الوقت المختار', () {
      final next = BirthdayReminder.nextOccurrence(
        birth: DateTime(2005, 1, 2),
        hour: 9,
        minute: 30,
        now: DateTime(2026, 12, 18, 17),
      );
      expect(next, DateTime(2027, 1, 2, 9, 30));
      expect(BirthdayReminder.turningAge(DateTime(2005, 1, 2), next), 22);
    });

    test('إن مرّ وقت اليوم انتقل للسنة التالية', () {
      final next = BirthdayReminder.nextOccurrence(
        birth: DateTime(2000, 6, 10),
        hour: 9,
        minute: 0,
        now: DateTime(2026, 6, 10, 10),
      );
      expect(next, DateTime(2027, 6, 10, 9));
    });

    test('29 فبراير يُحتفل به 28 في غير الكبيسة', () {
      final next = BirthdayReminder.nextOccurrence(
        birth: DateTime(2004, 2, 29),
        hour: 9,
        minute: 0,
        now: DateTime(2027, 1, 1),
      );
      expect(next, DateTime(2027, 2, 28, 9));
    });
  });

  group('المؤذنون', () {
    test('الفجر فقط إسلام صبحي والعفاسي، ورفعت والدغريري والزهراني عامون', () {
      expect(MuezzinCatalog.fajrOnlyEntries.map((e) => e.id).toSet(), {
        'catalog_fajr_islam_sobhi',
        'catalog_fajr_afasy',
      });
      for (final id in [
        'catalog_fajr_refaat',
        'catalog_fajr_daghreeri',
        'catalog_fajr_mansour_zahrani',
      ]) {
        expect(MuezzinCatalog.byId(id)!.fajrOnly, isFalse, reason: id);
        expect(MuezzinCatalog.allowedFor(id, 'isha'), isTrue, reason: id);
      }
    });

    test('الأربعة المحذوفون غائبون والافتراضيات موجودة', () {
      for (final id in [
        'catalog_minshawi',
        'catalog_ibrahim_jabr',
        'catalog_naji_qazzaz',
        'catalog_yasser_dosari',
      ]) {
        expect(MuezzinCatalog.byId(id), isNull, reason: id);
      }
      expect(MuezzinCatalog.all.length, 14);
      for (final id in AdhanSounds.defaultMuezzinByPrayer.values) {
        expect(MuezzinCatalog.byId(id), isNotNull, reason: id);
      }
    });
  });

  group('ليلي هادئ', () {
    test('تدرّج البطل الداكن أهدأ من البرتقالي الخام ومقدمته مقروءة', () {
      for (final preset in ThalabAccentPreset.values) {
        final dark = preset.surfaces(true);
        for (final c in dark.heroGradient.colors) {
          expect(
            c.computeLuminance(),
            lessThan(preset.primary.computeLuminance()),
            reason: '${preset.name} بطل داكن صارخ',
          );
          final l1 = dark.onHero.computeLuminance();
          final l2 = c.computeLuminance();
          final ratio =
              (l1 > l2 ? l1 + 0.05 : l2 + 0.05) /
              (l1 > l2 ? l2 + 0.05 : l1 + 0.05);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${preset.name} مقدمة البطل الداكن',
          );
        }
      }
    });
  });
}
