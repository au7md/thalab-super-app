import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/l10n/app_localizations.dart';
import 'package:thalab_app/core/app_info.dart';
import 'package:thalab_app/core/release_notes.dart';

void main() {
  test('الإصدار الافتراضي في AppInfo يطابق pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)', multiLine: true)
        .firstMatch(pubspec);
    expect(match, isNotNull, reason: 'مفيش سطر version في pubspec.yaml');
    expect(AppInfo.version, match!.group(1),
        reason: 'ارفع الإصدار في pubspec.yaml وlib/core/app_info.dart مع بعض');
  });

  test('لكل إصدار حالي نصوص «الجديد في النسخة»', () {
    expect(releaseNotesFor(AppInfo.version, lookupAppLocalizations(const Locale('ar'))), isNotNull,
        reason: 'ضيف نصوص الإصدار ${AppInfo.version} في kWhatIsNew');
  });

  test('مقارنة الإصدارات', () {
    expect(compareVersions('1.1.0', '1.1.1'), lessThan(0));
    expect(compareVersions('1.1.1', '1.1.1'), 0);
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('2.0', '1.9.9'), greaterThan(0));
  });

  test('كشف النسخة الجديدة بعد التحديث', () {
    expect(isNewVersion(null), isFalse);
    expect(isNewVersion(''), isFalse);
    expect(isNewVersion(AppInfo.version), isFalse);
    expect(isNewVersion('1.0.9'), isTrue);
  });

  test('رقم البناء في pubspec أعلى من أعلى رقم متثبت عند المستخدمين', () {
    final raw = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*[0-9.]+\+([0-9]+)', multiLine: true).firstMatch(raw);
    expect(m, isNotNull, reason: 'سطر version في pubspec لازم يكون فيه +build');
    final build = int.parse(m!.group(1)!);
    // 1.1.0 اتبنى بـuniversal 9201 وarm64 9101 — أي رقم أقل معناه
    // إن أندرويد هيرفض التحديث فوق النسخة المتثبتة.
    expect(build, greaterThan(9201),
        reason: 'رقم البناء $build أقل من 9201: التحديث فوق 1.1.0 هيفشل');
  });

  test('أرضية ما بعد 1.1.1 فوق أعلى كود مقسوم', () {
    final raw = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*([0-9.]+)\+([0-9]+)', multiLine: true)
        .firstMatch(raw);
    expect(m, isNotNull, reason: 'سطر version في pubspec لازم يكون X.Y.Z+BUILD');
    final version = m!.group(1)!;
    final build = int.parse(m.group(2)!);
    // أكواد 1.1.1 المقسومة الفعلية (تقارير release-notes): الأساس 9300
    // هو الـuniversal، والمقسوم بيضيف +1000/+2000/+4000 حسب المعمارية
    // فبيطلع 10300/11300/13300. أي إصدار بعد 1.1.1 أساسه لازم يعدّي
    // 13300، وإلا الـuniversal الجديد مش هيحدّث فوق نسخة مقسومة متثبتة.
    if (version != '1.1.1') {
      expect(build, greaterThan(13300),
          reason:
              'رقم البناء $build للإصدار $version لازم يعدّي 13300 (أعلى كود مقسوم في 1.1.1)');
    }
  });
}
