// حارس توطين أندرويد الأصلي (U11): الأسطح التي تعمل والتطبيق
// مقفول (الأذان/التشغيل/التسجيل/الودجات) تقرأ لغة التطبيق نفسها
// من تفضيل Flutter، وموارد المانيفست/الودجات تتبع لغة الجهاز:
// values-ar عربي كامل، وvalues الافتراضية إنجليزي كامل
// (اسم التطبيق «الثعلب» عربيًا وAlthalab إنجليزيًا) فلا
// values-en/strings.xml مكررًا حرفيًا ينحرف عنه. أي نص
// عربي أصلي جديد لازم يمر بـ ThalabLocale.pick أو مورد
// values-ar + values، لا يرجع صلبًا في Kotlin/XML.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _arabic = RegExp(r'[\u0600-\u06FF]');
final _stringEntry = RegExp(r'<string name="([^"]+)">([^<]*)</string>');
final _kotlinLiteral = RegExp(r'"((?:\\.|[^"\\])*)"');

Map<String, String> _resources(
  String dir, [
  List<String> names = const ['strings.xml', 'widget_strings.xml'],
]) {
  final out = <String, String>{};
  for (final name in names) {
    final file = File('$dir/$name');
    expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');
    for (final match in _stringEntry.allMatches(file.readAsStringSync())) {
      out[match.group(1)!] = match.group(2)!;
    }
  }
  return out;
}

void main() {
  group('U11 native Android localization', () {
    test('Arabic and English Android resources have identical keys', () {
      final arabic = _resources('android/app/src/main/res/values-ar');
      // الإنجليزية هي الافتراضية values نفسها؛ values-en
      // يحمل widget_strings فقط ولا strings مكررًا.
      expect(
        File('android/app/src/main/res/values-en/strings.xml').existsSync(),
        isFalse,
      );
      final english = {
        ..._resources('android/app/src/main/res/values'),
        ..._resources('android/app/src/main/res/values-en', [
          'widget_strings.xml',
        ]),
      };
      final fallback = _resources('android/app/src/main/res/values');

      expect(english.keys.toSet(), arabic.keys.toSet());
      expect(fallback.keys.toSet(), arabic.keys.toSet());
      expect(arabic.values.every((v) => v.trim().isNotEmpty), isTrue);
      expect(english.values.every((v) => v.trim().isNotEmpty), isTrue);
      // English/default resources carry no Arabic at all.
      expect(english.values.any((v) => _arabic.hasMatch(v)), isFalse);
      expect(fallback.values.any((v) => _arabic.hasMatch(v)), isFalse);
      // The default fallback is the English set itself, so a
      // non-Arabic device never falls back to Arabic labels.
      expect(fallback.entries.every((e) => english[e.key] == e.value), isTrue);

      // App name follows the device language: الثعلب / Althalab.
      expect(arabic['app_name'], 'الثعلب');
      expect(english['app_name'], 'Althalab');
      expect(fallback['app_name'], 'Althalab');
      expect(arabic['widget_prayer_label'], 'مواقيت الصلاة');
      expect(arabic.containsKey('widget_music_label'), isFalse);
      expect(arabic['widget_single_quran_label'], 'القرآن');
      expect(arabic['widget_single_alarm_label'], 'المنبّه');
      expect(arabic.containsKey('widget_ramadan_label'), isFalse);
      expect(arabic.containsKey('widget_tasbih_label'), isFalse);
      expect(arabic['widget_shortcuts_label'], 'اختصارات الثعلب');
      expect(arabic.containsKey('widget_rafiqi_label'), isFalse);
    });

    test('manifest and widget layouts reference string resources', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:label="@string/app_name"'));
      expect(manifest, contains('android:label="@string/widget_prayer_label"'));
      expect(
        manifest,
        contains('android:label="@string/widget_shortcuts_label"'),
      );
      expect(manifest, contains('ThalabRafiqiWidgetReceiver'));

      // تخطيطات الويدجت الثلاث ومعايناتها بلا نص عربي صلب؛
      // النصوص من Kotlin عبر ThalabLocale.pick أو موارد
      // values-ar/values، فتتناسق العربية والإنجليزية.
      for (final layout in [
        'widget_prayer_wide.xml',
        'widget_prayer_square.xml',
        'widget_prayer_strip.xml',
        'widget_prayer_preview.xml',
        'widget_shortcuts_square.xml',
        'widget_shortcuts_wide.xml',
        'widget_shortcuts_strip.xml',
        'widget_shortcuts_preview.xml',
        'widget_single.xml',
        'widget_single_quran_preview.xml',
        'widget_fallback.xml',
      ]) {
        final xml = File('android/app/src/main/res/layout/$layout')
            .readAsStringSync();
        expect(_arabic.hasMatch(xml), isFalse, reason: layout);
      }
    });

    test('native runtime follows the in-app locale preference', () {
      final locale = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabLocale.kt',
      ).readAsStringSync();
      expect(locale, contains('"FlutterSharedPreferences"'));
      expect(locale, contains('"flutter.app_locale"'));
      expect(locale, contains('== "en"'));
      expect(locale, contains('fun pick('));

      final store = File(
        'android/app/src/main/kotlin/com/au7md/thalab_app/ThalabWidgetStore.kt',
      ).readAsStringSync();
      expect(store, contains('SimpleDateFormat("h:mm a", Locale.US)'));
      expect(store, contains('Locale.ENGLISH'));
      expect(store, contains('ThalabLocale.isEnglish(context)'));
    });

    test('no hard-coded Arabic Kotlin UI literal bypasses pick', () {
      final dir = Directory('android/app/src/main/kotlin/com/au7md/thalab_app');
      final offenders = <String>[];
      var pickCount = 0;

      for (final entity in dir.listSync().whereType<File>()) {
        if (!entity.path.endsWith('.kt')) continue;
        final lines = entity.readAsLinesSync();
        // نداء pick قد يمتد أسطرًا (نص عربي طويل + مقابل إنجليزي):
        // الحارس يتتبع قوس النداء حتى إغلاقه، فالعربية مسموحة
        // داخل نطاق pick فقط لا خارجه.
        final pickLines = <int>{};
        var depth = 0;
        var inPick = false;
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (!inPick && line.contains('ThalabLocale.pick(')) {
            inPick = true;
            depth = 0;
          }
          if (inPick) {
            pickLines.add(i);
            var inString = false;
            for (var j = 0; j < line.length; j++) {
              final ch = line[j];
              if (ch == '"' && (j == 0 || line[j - 1] != r'\')) {
                inString = !inString;
              }
              if (inString) continue;
              if (ch == '(') depth++;
              if (ch == ')') depth--;
            }
            if (depth <= 0) inPick = false;
          }
        }
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          pickCount += 'ThalabLocale.pick('.allMatches(line).length;
          if (pickLines.contains(i)) continue;
          final trimmed = line.trimLeft();
          // Quoted Arabic inside Kotlin comments documents behaviour;
          // it is not a user-facing literal.
          if (trimmed.startsWith('//') ||
              trimmed.startsWith('/*') ||
              trimmed.startsWith('*')) {
            continue;
          }
          final code = line.split(' //').first;
          for (final match in _kotlinLiteral.allMatches(code)) {
            final literal = match.group(1)!;
            if (!_arabic.hasMatch(literal)) continue;
            // AM/PM markers are selected only inside the Arabic branch
            // of ThalabWidgetStore.timeText; English uses h:mm a.
            if (literal == 'ص' || literal == 'م') continue;
            offenders.add('${entity.path}:${i + 1}: $literal');
          }
        }
      }

      expect(offenders, isEmpty, reason: offenders.join('\n'));
      expect(pickCount, greaterThanOrEqualTo(50));
    });
  });
}
