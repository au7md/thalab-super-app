// GEN-33 (P3): فرز RTL فيزيائي وعربي صلب في settings_map وواجهة الصلاة.
//
// الفرز:
// - settings_map: العربي كلمات بحث ثنائية اللغة مقصودة (لا نص واجهة)،
//   وكل إدخال له كلمات عربية وإنجليزية معًا.
// - مدن prayer_times_ui: بيانات ثنائية اللغة تُعرض بلغة الواجهة.
// - باقي ملفات واجهة الصلاة: لا عربي صلب في الكود (النصوص من ARB).
// - المثبت فيزيائيًا ويُصلح: حشوتان غير متماثلتين، شيفرون أمامي خام
//   ينعكس مرتين، تدرّجان فيزيائيان، وإزاحة عنوان فيزيائية. الإصلاح
//   يحفظ مظهر العربية (RTL) كما هو ويعكس الإنجليزية مرآةً لها، عدا
//   الشيفرون فكان يشير للخلف في اللغتين معًا.

// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thalab_app/core/settings_map.dart';
import 'package:thalab_app/core/ui_kit.dart';
import 'package:thalab_app/features/rafiq/prayer_times_ui.dart';

String _src(String path) => File(path).readAsStringSync();

/// أسطر الكود بلا تعليقات `//` كاملة.
List<String> _codeLines(String path) =>
    _src(path)
        .split('\n')
        .where((l) => !l.trimLeft().startsWith('//'))
        .toList();

void main() {
  group('GEN-33 عربي صلب: فرز سليم لا يُمس', () {
    test('كل إدخال settings_map له كلمات بحث عربية وإنجليزية معًا', () {
      final arabic = RegExp(r'[\u0600-\u06FF]');
      final latin = RegExp(r'[A-Za-z]');
      expect(kSettingsMap, isNotEmpty);
      for (final e in kSettingsMap) {
        expect(
          e.keywords.any(arabic.hasMatch),
          isTrue,
          reason: '${e.id} بلا كلمة بحث عربية',
        );
        expect(
          e.keywords.any(latin.hasMatch),
          isTrue,
          reason: '${e.id} بلا كلمة بحث إنجليزية',
        );
      }
    });

    test('كل مدينة أوفلاين لها اسم وبلد بالعربية والإنجليزية معًا', () {
      final arabic = RegExp(r'[\u0600-\u06FF]');
      expect(offlineCityPresets, isNotEmpty);
      for (final c in offlineCityPresets) {
        expect(arabic.hasMatch(c.name), isTrue, reason: c.nameEn);
        expect(arabic.hasMatch(c.country), isTrue, reason: c.countryEn);
        expect(c.nameEn.trim(), isNotEmpty, reason: c.name);
        expect(c.countryEn.trim(), isNotEmpty, reason: c.country);
      }
    });

    test('لا عربي صلب في كود واجهة الصلاة خارج بيانات المدن', () {
      final arabic = RegExp(r'[\u0600-\u06FF]');
      const files = [
        'lib/features/rafiq/prayer_location_sheet.dart',
        'lib/features/rafiq/prayer_times_cards.dart',
        'lib/features/rafiq/prayer_times_location.dart',
        'lib/features/rafiq/prayer_times_nawafil.dart',
        'lib/features/rafiq/prayer_times_prayer_card.dart',
        'lib/features/rafiq/prayer_times_screen.dart',
        'lib/features/rafiq/prayer_times_settings_sheet.dart',
        'lib/features/rafiq/prayer_times_widget_prefs.dart',
        'lib/features/rafiq/notifications_hub_prayer_sheet.dart',
        'lib/features/rafiq/notifications_hub_prayers.dart',
      ];
      for (final f in files) {
        final offenders = _codeLines(f).where(arabic.hasMatch).toList();
        expect(offenders, isEmpty, reason: '$f: $offenders');
      }
    });
  });

  group('GEN-33 RTL فيزيائي مثبت', () {
    test('شيفرون الودجت في ورقة الإعدادات أمامي بالمساعد لا خام', () {
      // الخام chevron_left يحمل matchTextDirection فينعكس في RTL
      // ليشير يمينًا (للخلف)، وفي LTR يشير يسارًا (للخلف أيضًا).
      expect(Icons.chevron_left_rounded.matchTextDirection, isTrue);
      final src = _src('lib/features/rafiq/prayer_times_settings_sheet.dart');
      expect(src.contains('Icons.chevron_left_rounded'), isFalse);
      expect(src.contains('thalabForwardChevron(context)'), isTrue);
    });

    testWidgets('thalabForwardChevron هو chevron_right المنعكس تلقائيًا', (
      tester,
    ) async {
      late IconData icon;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            icon = thalabForwardChevron(context);
            return const SizedBox.shrink();
          },
        ),
      );
      expect(icon, Icons.chevron_right_rounded);
      expect(icon.matchTextDirection, isTrue);
    });

    test('حشوة رأس ورقة الإعدادات اتجاهية تحفظ مظهر RTL', () {
      // قبل: fromLTRB(18,0,8,4) — في RTL العنوان 8 من البداية وزر
      // الإغلاق 18 من النهاية، وفي LTR العكس. الاتجاهية بنفس قيم
      // RTL (بداية 8، نهاية 18) تحفظ العربية وتعكس الإنجليزية.
      final src = _src('lib/features/rafiq/prayer_times_settings_sheet.dart');
      expect(src.contains('EdgeInsets.fromLTRB(18, 0, 8, 4)'), isFalse);
      expect(
        src.contains('EdgeInsetsDirectional.fromSTEB(8, 0, 18, 4)'),
        isTrue,
      );
    });

    test('حشوة بطاقة الصلاة في مركز الإشعارات اتجاهية تحفظ RTL', () {
      // قبل: fromLTRB(14,10,10,14) — بداية المحتوى 10 في RTL و14
      // في LTR. الاتجاهية بقيم RTL (بداية 10، نهاية 14).
      final src = _src('lib/features/rafiq/notifications_hub_prayers.dart');
      expect(src.contains('EdgeInsets.fromLTRB(14, 10, 10, 14)'), isFalse);
      expect(
        src.contains('EdgeInsetsDirectional.fromSTEB(10, 10, 14, 14)'),
        isTrue,
      );
    });

    test('تدرّجا النوافل وبطاقة الصلاة اتجاهيان لا فيزيائيان', () {
      // topRight في RTL هو topStart نفسه، فالتحويل يحفظ العربية
      // تمامًا ويعكس الإنجليزية، كما في prayer_times_cards أصلًا.
      for (final f in [
        'lib/features/rafiq/prayer_times_nawafil.dart',
        'lib/features/rafiq/prayer_times_prayer_card.dart',
      ]) {
        final src = _src(f);
        expect(src.contains('Alignment.topRight'), isFalse, reason: f);
        expect(src.contains('Alignment.bottomLeft'), isFalse, reason: f);
        expect(
          src.contains('AlignmentDirectional.topStart'),
          isTrue,
          reason: f,
        );
        expect(
          src.contains('AlignmentDirectional.bottomEnd'),
          isTrue,
          reason: f,
        );
      }
    });

    test('إزاحة عنوان المواقيت اتجاهية تحفظ طلب أحمد في RTL', () {
      // قبل: Offset(10,0) فيزيائي يمينًا في اللغتين؛ في RTL نحو
      // حافة البداية وزر الرجوع، وفي LTR بعيدًا عنهما. الاتجاهية
      // تبقي +10 في العربية وتعكسها في الإنجليزية.
      final src = _src('lib/features/rafiq/prayer_times_screen.dart');
      expect(src.contains('const Offset(10, 0)'), isFalse);
      expect(src.contains('TextDirection.rtl ? 10 : -10'), isTrue);
    });
  });
}
