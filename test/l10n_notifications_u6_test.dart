// توطين إشعارات رفيق (U6): العربية حرفيًا كما كانت، والإنجليزية
// بلا عربية، وأسماء المؤذنين من كتالوج الأذان الموحّد.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/rafiq_notifications_service.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  final ar = lookupAppLocalizations(const Locale('ar'));
  final en = lookupAppLocalizations(const Locale('en'));
  final arabic = RegExp(r'[\u0600-\u06FF]');

  test('نصوص الإشعارات العربية كما كانت', () {
    expect(
      ar.notifBeforePrayerTitle('الفجر', 'أحمد'),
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
      ar.notifAdhanBody('أحمد', 'أذان الحرم المكي'),
      'أقم صلاتك يا أحمد (أذان الحرم المكي)',
    );
    expect(ar.notifIqamaTitle('الظهر'), 'حان موعد إقامة صلاة الظهر');
    expect(ar.notifMorningTitle('أحمد'), 'أذكار الصباح يا أحمد');
    expect(ar.notifChannelPrayersName, 'مواقيت الصلاة - رفيق');
    expect(ar.notifChannelAzkarName, 'الأذكار اليومية - رفيق');
    expect(ar.notifDefaultName, 'صديقي');
  });

  test('الإنجليزية بلا عربية', () {
    for (final text in [
      en.notifBeforePrayerTitle('Fajr', 'Ahmed'),
      en.notifBeforePrayerBody(15, 'Fajr'),
      en.notifAdhanTitle('Fajr', en.notifFajrNote),
      en.notifAdhanBody('Ahmed', 'Adhan of the Grand Mosque (Makkah)'),
      en.notifIqamaBody('Ahmed'),
      en.notifMorningBody,
      en.notifEveningBody,
      en.notifSleepBody,
      en.notifWirdBody,
      en.notifChannelRafiqName,
      en.notifChannelEventsName,
      en.notifHijriBody('Ahmed', en.notifHijriTimingTomorrow),
    ]) {
      expect(arabic.hasMatch(text), isFalse, reason: text);
    }
  });

  test('المؤذنون: أسماء ووصف باللغتين والعربي كما كان', () {
    final fajr = RafiqNotificationsService.fajrMuezzins;
    final general = RafiqNotificationsService.generalMuezzins;
    expect(fajr.first.nameFor(ar), 'أذان الحرم المكي');
    expect(fajr.first.descriptionFor(ar), 'مدمج في التطبيق — يعمل بدون إنترنت');
    expect(fajr[2].descriptionFor(ar), 'أذان الفجر الكويتي الهادئ');
    expect(general[2].descriptionFor(ar), 'روحانية المسجد الحرام');
    expect(general.first.nameFor(ar), 'الشيخ مشاري العفاسي');
    expect(general.last.nameFor(ar), 'تنبيه النظام الافتراضي');
    expect(general.last.descriptionFor(ar), 'نغمة إشعار قياسية');
    for (final m in [...fajr, ...general]) {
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
