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
    final match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'مفيش سطر version في pubspec.yaml');
    expect(
      AppInfo.version,
      match!.group(1),
      reason: 'ارفع الإصدار في pubspec.yaml وlib/core/app_info.dart مع بعض',
    );
  });

  test('لكل إصدار حالي نصوص «الجديد في النسخة»', () {
    expect(
      releaseNotesFor(
        AppInfo.version,
        lookupAppLocalizations(const Locale('ar')),
      ),
      isNotNull,
      reason: 'ضيف نصوص الإصدار ${AppInfo.version} في kWhatIsNew',
    );
  });

  test('مقارنة الإصدارات', () {
    expect(compareVersions('1.1.0', '1.1.1'), lessThan(0));
    expect(compareVersions('1.1.1', '1.1.1'), 0);
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('2.0', '1.9.9'), greaterThan(0));
  });

  test('رقم البناء في pubspec أعلى من أعلى رقم متثبت عند المستخدمين', () {
    final raw = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(
      r'^version:\s*[0-9.]+\+([0-9]+)',
      multiLine: true,
    ).firstMatch(raw);
    expect(m, isNotNull, reason: 'سطر version في pubspec لازم يكون فيه +build');
    final build = int.parse(m!.group(1)!);
    // 1.1.0 اتبنى بـuniversal 9201 وarm64 9101 — أي رقم أقل معناه
    // إن أندرويد هيرفض التحديث فوق النسخة المتثبتة.
    expect(
      build,
      greaterThan(9201),
      reason: 'رقم البناء $build أقل من 9201: التحديث فوق 1.1.0 هيفشل',
    );
  });

  test('أرضية 1.2.0 فوق كل أكواد 1.2.1 التجريبية', () {
    final raw = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(
      r'^version:\s*([0-9.]+)\+([0-9]+)',
      multiLine: true,
    ).firstMatch(raw);
    expect(
      m,
      isNotNull,
      reason: 'سطر version في pubspec لازم يكون X.Y.Z+BUILD',
    );
    final version = m!.group(1)!;
    final build = int.parse(m.group(2)!);
    // أكواد 1.1.1 المقسومة: الأساس 9300 والمقسوم +1000/+2000/+4000
    // فبيطلع 10300/11300/13300، وأكواد 1.2.0: الأساس 13400 فبيطلع
    // 14400/15400/17400، وأكواد 1.2.1: الأساس 17500 فبيطلع
    // 18500/19500/21500. أرضية كل إصدار هي أعلى كود مقسوم للإصدار
    // السابق، وإلا الـuniversal الجديد مش هيحدّث فوق نسخة مقسومة
    // متثبتة. الإصدار الرسمي 1.2.0 جاء بعد تجارب 1.2.1، فأرضيته
    // 21500 لا 13300؛ و1.2.1 نفسه أرضيته 17400.
    if (version == '1.2.0') {
      expect(
        build,
        greaterThan(21500),
        reason:
            'رقم البناء $build للإصدار $version لازم يعدّي 21500 (أعلى كود تجريبي في 1.2.1)',
      );
    } else if (version == '1.2.1') {
      expect(
        build,
        greaterThan(17400),
        reason:
            'رقم البناء $build للإصدار $version لازم يعدّي 17400 (أعلى كود مقسوم في 1.2.0)',
      );
    } else if (version != '1.1.1') {
      expect(
        build,
        greaterThan(21500),
        reason:
            'رقم البناء $build للإصدار $version لازم يعدّي 21500 (أعلى كود مقسوم في 1.2.1)',
      );
    }
  });
}
