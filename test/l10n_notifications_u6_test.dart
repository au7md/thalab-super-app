// توطين إشعارات رفيق (U6): العربية حرفيًا كما كانت، والإنجليزية
// بلا عربية، وخيارات الصوت المدمجة المرخّصة والافتراضي.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/adhan_sounds.dart';
import 'package:thalab_app/core/muezzin_catalog.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('نصوص الإشعارات العربية كما كانت', () {
    expect(
      ar.notifBeforePrayerTitle('الفجر', ' يا أحمد'),
      'اقتربت صلاة الفجر يا أحمد',
    );
    expect(
      ar.notifBeforePrayerBody(15, 'الفجر'),
      'متبقي 15 دقيقة على أذان الفجر — استعد للوضوء والصلاة.',
    );
    expect(
      ar.notifAdhanTitle('الفجر', ar.notifFajrNote),
      'حان الآن موعد أذان الفجر • الصلاة خير من النوم',
    );
    expect(
      ar.notifAdhanBody(' يا أحمد', 'تنبيه النظام الافتراضي'),
      'أقم صلاتك يا أحمد (تنبيه النظام الافتراضي)',
    );
    expect(ar.notifIqamaTitle('الظهر'), 'حان موعد إقامة صلاة الظهر');
    expect(ar.notifMorningTitle(' يا أحمد'), 'أذكار الصباح يا أحمد');
    expect(ar.notifChannelPrayersName, 'مواقيت الصلاة - رفيق');
    expect(ar.notifChannelAzkarName, 'الأذكار اليومية - رفيق');
    expect(ar.notifEveningTitle(''), 'أذكار المساء');
    expect(ar.notifEveningTitle(' يا أحمد'), 'أذكار المساء يا أحمد');
  });

  test('الإنجليزية بلا عربية', () {
    for (final text in [
      en.notifBeforePrayerTitle('Fajr', ', Ahmed'),
      en.notifBeforePrayerBody(15, 'Fajr'),
      en.notifAdhanTitle('Fajr', en.notifFajrNote),
      en.notifAdhanBody(', Ahmed', 'Default system alert'),
      en.notifIqamaBody(', Ahmed'),
      en.notifMorningTitle(''),
      en.notifEveningBody,
      en.notifSleepBody,
      en.notifWirdBody,
      en.notifChannelEventsName,
      en.notifHijriBody(', Ahmed', en.notifHijriTimingTomorrow),
    ]) {
      expect(arabic.hasMatch(text), isFalse, reason: text);
    }
  });

  test('خيارات الصوت: 14 مؤذنًا مدمجًا والافتراضي', () {
    final options = RafiqNotificationsService.muezzinOptions;
    expect(options.map((m) => m.id), ['default']);
    expect(AdhanSounds.bundledIds.length, 14);
    expect(MuezzinCatalog.bundled.where((e) => !e.fajrOnly).length, 12);
    expect(MuezzinCatalog.bundled.where((e) => e.fajrOnly).length, 2);
    expect(options.last.nameFor(ar), 'تنبيه النظام الافتراضي');
    expect(options.last.descriptionFor(ar), 'نغمة إشعار قياسية');
    for (final m in options) {
      expect(arabic.hasMatch(m.nameFor(en)), isFalse, reason: m.id);
      expect(arabic.hasMatch(m.descriptionFor(en)), isFalse, reason: m.id);
      expect(m.nameFor(en).trim(), isNotEmpty, reason: m.id);
    }
  });

  test('خطة المناسبات الهجرية بلغة الواجهة', () {
    final now = DateTime(2026, 12, 13);
    final arPlan = hijriReminderPlan(now, 0, ar);
    final enPlan = hijriReminderPlan(now, 0, en);
    expect(arPlan.length, enPlan.length);
    expect(arPlan, isNotEmpty);
    for (final r in enPlan) {
      expect(arabic.hasMatch(r.label), isFalse, reason: r.label);
    }
    // نفس المواعيد في اللغتين.
    for (var i = 0; i < arPlan.length; i++) {
      expect(enPlan[i].notifyAt, arPlan[i].notifyAt);
      expect(enPlan[i].startsTomorrow, arPlan[i].startsTomorrow);
    }
  });
}
