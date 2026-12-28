// سجل الأخطاء والإبلاغ عن مشكلة: التنقيح قبل التخزين/العرض/المشاركة،
// تجميع المتكرر، والشاشة بالعربي والإنجليزي. مفيش إرسال تلقائي في أي
// مسار — المشاركة بضغطة صريحة بس (مش متغطية هنا لأنها مشاركة نظام).

// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/error_log.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/more/system/error_log_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  group('redactSensitive', () {
    test('يشيل مسارات الجهاز وروابط الملفات والمحتوى', () {
      final out = ErrorLog.redactSensitive(
        'FileSystemException: Cannot open file, path = '
        "'/data/user/0/com.thalab.app/files/vault/مذكراتي.txt' "
        '(file:///storage/emulated/0/DCIM/secret.jpg) '
        'content://media/external/images/123',
      );
      expect(out, isNot(contains('/data/user')));
      expect(out, isNot(contains('مذكراتي')));
      expect(out, isNot(contains('secret.jpg')));
      expect(out, isNot(contains('content://')));
      expect(out, contains('FileSystemException'));
    });

    test('يشيل الرموز: Bearer وJWT ومعاملات الرابط والقيم الموسومة', () {
      final out = ErrorLog.redactSensitive(
        'GET https://api.example.com/x?token=abc123secret&ok=1 failed '
        'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.signaturepart '
        'password=hunter2 pin: 4821 api_key=xyz987',
      );
      expect(out, isNot(contains('abc123secret')));
      expect(out, isNot(contains('eyJhbGci')));
      expect(out, isNot(contains('hunter2')));
      expect(out, isNot(contains('4821')));
      expect(out, isNot(contains('xyz987')));
      expect(out, contains('ok=1'));
    });

    test('يشيل الرقم السري الموسوم بالعربي وإحداثيات الموقع', () {
      final out = ErrorLog.redactSensitive(
        'الرقم السري 1234 غلط عند 30.044420, 31.235712 lat=29.979200',
      );
      expect(out, isNot(contains('1234')));
      expect(out, isNot(contains('30.044420')));
      expect(out, isNot(contains('31.235712')));
      expect(out, isNot(contains('29.979200')));
    });

    test('يشيل البريد وسلاسل الأرقام الطويلة والرموز الطويلة', () {
      final out = ErrorLog.redactSensitive(
        'user ahmed.test@example.com phone 01012345678 '
        'card 4111 1111 1111 1111 key a1b2c3d4e5f6a7b8c9d0e1f2a3b4c5d6',
      );
      expect(out, isNot(contains('ahmed.test@example.com')));
      expect(out, isNot(contains('01012345678')));
      expect(out, isNot(contains('4111')));
      expect(out, isNot(contains('a1b2c3d4e5f6')));
    });

    test('يحافظ على رسالة خطأ عادية وتتبّع package:', () {
      const msg =
          'Null check operator used on a null value\n'
          '#0 Home.build (package:thalab_app/features/home.dart:42:7)';
      expect(ErrorLog.redactSensitive(msg), msg);
    });
  });

  group('groupErrorEntries', () {
    test('يجمّع المتطابق بعدّاد وأحدث/أول وقت، والأحدث أولًا', () {
      final groups = groupErrorEntries([
        {
          't': '2026-12-13T10:00:00',
          'k': 'flutter',
          'm': 'Boom\nتفاصيل',
          's': 'stack-new',
        },
        {'t': '2026-12-13T09:00:00', 'k': 'async', 'm': 'Other', 's': ''},
        {
          't': '2026-12-13T08:00:00',
          'k': 'flutter',
          'm': 'Boom\nأقدم',
          's': 'stack-old',
        },
      ]);
      expect(groups.length, 2);
      expect(groups.first.message, startsWith('Boom'));
      expect(groups.first.count, 2);
      expect(groups.first.latestTime, '2026-12-13T10:00:00');
      expect(groups.first.firstTime, '2026-12-13T08:00:00');
      expect(groups.first.stack, 'stack-new');
      expect(groups.last.count, 1);
    });

    test('نفس الرسالة بنوع مختلف ما تتجمعش، والفارغ يرجع فارغ', () {
      expect(groupErrorEntries(const []), isEmpty);
      final groups = groupErrorEntries([
        {'t': '2026-12-13T10:00:00', 'k': 'flutter', 'm': 'Boom', 's': ''},
        {'t': '2026-12-13T09:00:00', 'k': 'async', 'm': 'Boom', 's': ''},
      ]);
      expect(groups.length, 2);
    });
  });

  group('ErrorLog storage', () {
    setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

    test('record يخزّن منقّحًا، وentries/exportText ما يسرّبوش', () async {
      await ErrorLog.instance.record(
        'failed /data/user/0/app/vault/note.txt pin: 9999',
        StackTrace.fromString('#0 f (file:///data/user/0/app/x.dart:1)'),
        kind: 'async',
      );
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('error_log_v1')!;
      expect(raw, isNot(contains('note.txt')));
      expect(raw, isNot(contains('9999')));

      final items = await ErrorLog.instance.entries();
      expect(items.single['m'], contains(ErrorLog.redactedMark));
      final text = await ErrorLog.instance.exportText();
      expect(text, isNot(contains('/data/user')));
    });

    test('سجل قديم غير منقّح يتنقّح عند القراءة والتصدير', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'error_log_v1': jsonEncode([
          {
            't': '2026-01-01T00:00:00',
            'k': 'error',
            'm': 'old /storage/emulated/0/vault.txt token=leakme',
            's': '',
          },
        ]),
      });
      final items = await ErrorLog.instance.entries();
      expect(items.single['m'], isNot(contains('vault.txt')));
      expect(items.single['m'], isNot(contains('leakme')));
      final text = await ErrorLog.instance.exportText(title: 'Log');
      expect(text, startsWith('Log (1)'));
      expect(text, isNot(contains('leakme')));
    });

    test('السقف 50 والمسح يفضّي، والتصدير الفارغ بنصه', () async {
      for (var i = 0; i < 55; i++) {
        await ErrorLog.instance.record('err $i', null);
      }
      final items = await ErrorLog.instance.entries();
      expect(items.length, ErrorLog.maxEntries);
      expect(items.first['m'], 'err 54');
      await ErrorLog.instance.clear();
      expect(await ErrorLog.instance.entries(), isEmpty);
      expect(await ErrorLog.instance.exportText(emptyText: 'EMPTY'), 'EMPTY');
    });
  });

  group('ErrorLogScreen', () {
    setUpAll(loadFonts);

    Future<void> pump(
      WidgetTester t, {
      Locale locale = const Locale('ar'),
    }) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const ErrorLogScreen(),
        ),
      );
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    // تفريغ الشجرة داخل الاختبار: callback خطوط النظام بيتحجز في أول
    // اختبار واجهة، ولو فضل لآخر الاختبار بيوقع الإغلاق.
    Future<void> finish(WidgetTester t) async {
      // رسالة خطوط النظام بتوصل async حقيقي وبتحجز frame callback؛
      // بندّيها فرصة توصل وبعدين نفرّغها قبل إغلاق الاختبار.
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump();
      await t.pumpWidget(const SizedBox());
      await t.pump();
    }

    testWidgets('حالة فارغة بالعربي وأزرار معطّلة', (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await pump(t);
      expect(find.text('مفيش أخطاء مسجلة'), findsOneWidget);
      final share = t.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.ios_share_rounded),
          matching: find.byType(IconButton),
        ),
      );
      expect(share.onPressed, isNull);
      await finish(t);
    });

    testWidgets('ملخص وتجميع وخصوصية، ومن غير تسريب مسار', (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'error_log_v1': jsonEncode([
          {
            't': '2026-12-13T10:00:00',
            'k': 'flutter',
            'm': 'Boom /data/user/0/vault.txt',
            's': '#0 f',
          },
          {
            't': '2026-12-13T09:00:00',
            'k': 'flutter',
            'm': 'Boom /data/user/0/vault.txt',
            's': '#0 f',
          },
          {'t': '2026-12-13T08:00:00', 'k': 'async', 'm': 'Other', 's': ''},
        ]),
      });
      await pump(t);
      expect(find.text('3 خطأ مسجل'), findsOneWidget);
      expect(find.text('2 نوع مختلف'), findsOneWidget);
      expect(find.textContaining('تكرر 2 مرة'), findsOneWidget);
      expect(find.textContaining('مش بيتبعت لأي مكان'), findsOneWidget);
      expect(find.textContaining('vault.txt'), findsNothing);
      await finish(t);
    });

    testWidgets('بالإنجليزي عند اختيارها', (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await pump(t, locale: const Locale('en'));
      expect(find.text('Error log'), findsOneWidget);
      expect(find.text('No errors recorded'), findsOneWidget);
      await finish(t);
    });
  });
}
