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

  test('أرضية 27.1.2 فوق كل أكواد 1.2.0 المنشورة المقسومة', () {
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
    // فبيطلع 10300/11300/13300، وأكواد 1.2.0 التجريبية الأولى:
    // الأساس 13400 فبيطلع 14400/15400/17400، وتجارب 1.2.1: الأساس
    // 17500 فبيطلع 18500/19500/21500، والإصدار الرسمي 1.2.0
    // المنشور: الأساس 21600 فبيطلع 22600/23600/25600. أرضية كل
    // إصدار هي أعلى كود مقسوم وصل للمستخدمين قبله، وإلا
    // الـuniversal الجديد مش هيحدّث فوق نسخة مقسومة متثبتة.
    // فأرضية 27.1.2 هي 25600 وأساسه 25700 بأكواد مقسومة
    // 26700/27700/29700، وأي إصدار بعده أساسه لازم يعدّي 29700.
    if (version == '27.1.2') {
      expect(
        build,
        greaterThan(25600),
        reason:
            'رقم البناء $build للإصدار $version لازم يعدّي 25600 (أعلى كود مقسوم منشور في 1.2.0)',
      );
    } else if (version != '1.1.1') {
      expect(
        build,
        greaterThan(25600),
        reason:
            'رقم البناء $build للإصدار $version لازم يعدّي 25600 (أعلى كود مقسوم منشور في 1.2.0)',
      );
    }
  });
}
