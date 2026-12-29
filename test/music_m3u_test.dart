import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/music/m3u_playlist.dart';

M3uTrackRef track(
  String id,
  String path, {
  String title = '',
  String artist = '',
  int durationSeconds = 0,
}) => M3uTrackRef(
  id: id,
  path: path,
  title: title,
  artist: artist,
  durationSeconds: durationSeconds,
);

void main() {
  group('تحليل M3U', () {
    test('EXTM3U وEXTINF وPLAYLIST ومداخل بترتيبها', () {
      final r = parseM3u(
        '#EXTM3U\n'
        '#PLAYLIST:سفر\n'
        '#EXTINF:180,أغنية أولى\n'
        '/storage/emulated/0/Music/one.mp3\n'
        '#EXTINF:-1,ثانية, بفاصلة\n'
        'relative/two.mp3\n',
      );
      expect(r.playlistName, 'سفر');
      expect(r.entries.length, 2);
      expect(r.entries[0].durationSeconds, 180);
      expect(r.entries[0].title, 'أغنية أولى');
      expect(r.entries[1].durationSeconds, isNull); // ‎-1‎ = غير معروفة
      expect(r.entries[1].title, 'ثانية, بفاصلة');
      expect(r.entries[1].location, 'relative/two.mp3');
    });

    test('CRLF وCR وBOM وأسطر فارغة وتعليقات', () {
      final r = parseM3u(
        '\uFEFF#EXTM3U\r\n'
        '# تعليق حر\r\n'
        '#EXTGRP:مجموعة\r'
        '\r\n'
        '/a/one.mp3\r\n'
        '  /a/two.mp3  \n',
      );
      expect(r.entries.map((e) => e.location), ['/a/one.mp3', '/a/two.mp3']);
      expect(r.ignoredDirectives, 3); // EXTM3U + تعليق + EXTGRP
    });

    test('بلا ترويسة: مسارات عادية فقط (M3U بسيط)', () {
      final r = parseM3u('one.mp3\ntwo.flac\n');
      expect(r.entries.length, 2);
      expect(r.entries.first.title, isNull);
      expect(r.playlistName, isNull);
    });

    test('EXTINF بخصائص مقتبسة فيها فاصلة ومدة عشرية', () {
      final r = parseM3u(
        '#EXTM3U\n'
        '#EXTINF:187.6 tvg-id="a,b" group-title="x",العنوان الحقيقي\n'
        '/a/one.mp3\n',
      );
      expect(r.entries.single.durationSeconds, 188);
      expect(r.entries.single.title, 'العنوان الحقيقي');
    });

    test('EXTINF مشوّه أو بلا موقع بعده لا يلتصق بمدخل بعيد', () {
      final r = parseM3u(
        '#EXTINF:مش رقم\n'
        '/a/one.mp3\n'
        '#EXTINF:100,عنوان يتيم\n'
        '# تعليق يقطع الارتباط\n'
        '/a/two.mp3\n'
        '#EXTINF:50,بلا موقع أصلًا\n',
      );
      expect(r.entries.length, 2);
      expect(r.entries[0].durationSeconds, isNull);
      expect(r.entries[0].title, isNull);
      expect(r.entries[1].title, isNull);
    });

    test('اقتباس محيط وfile:// مرمّز يُفكّان لمسار حقيقي', () {
      final r = parseM3u(
        '"/a/my song.mp3"\n'
        'file:///storage/emulated/0/Music/my%20song.mp3\n',
      );
      expect(r.entries[0].location, '/a/my song.mp3');
      expect(r.entries[1].location, '/storage/emulated/0/Music/my song.mp3');
    });

    test('سقف المداخل يُبلَّغ ولا يبتلع بصمت', () {
      final r = parseM3u('a.mp3\nb.mp3\nc.mp3\n', maxEntries: 2);
      expect(r.entries.length, 2);
      expect(r.truncatedEntries, 1);
    });

    test('محتوى فارغ أو تعليقات فقط = صفر مداخل', () {
      expect(parseM3u('').entries, isEmpty);
      expect(parseM3u('#EXTM3U\n# لا شيء\n').entries, isEmpty);
    });
  });

  group('فكّ ترميز البايتات', () {
    test('UTF-8 عربي سليم', () {
      expect(
        decodeM3uBytes(utf8.encode('#EXTINF:1,تلاوة\n/a.mp3')),
        contains('تلاوة'),
      );
    });

    test('UTF-16LE بعلامة BOM (تصدير ويندوز)', () {
      final text = '#EXTM3U\n/a/one.mp3\n';
      final bytes = <int>[0xFF, 0xFE];
      for (final unit in text.codeUnits) {
        bytes.addAll([unit & 0xFF, unit >> 8]);
      }
      expect(decodeM3uBytes(bytes), text);
    });

    test('بايتات ليست UTF-8 تسقط إلى Latin-1 وتبقى المسارات مقروءة', () {
      final bytes = <int>[
        ...latin1.encode('/a/caf'),
        0xE9,
        ...latin1.encode('.mp3'),
      ];
      expect(decodeM3uBytes(bytes), '/a/café.mp3');
    });
  });

  group('تصدير M3U', () {
    final library = [
      track(
        '1',
        '/storage/emulated/0/Music/one.mp3',
        title: 'أولى',
        artist: 'فنان',
        durationSeconds: 180,
      ),
      track('2', '/data/files/rec.m4a', title: 'تسجيل'),
    ];

    test('صيغة كاملة: ترويسة واسم وEXTINF ومسارات بترتيب القائمة', () {
      final r = buildM3uExport(
        playlistName: 'سفر',
        ids: ['2', '1'],
        library: library,
      );
      expect(r.exportedCount, 2);
      expect(r.skippedCount, 0);
      expect(
        r.content,
        '\uFEFF#EXTM3U\n'
        '#PLAYLIST:سفر\n'
        '#EXTINF:-1,تسجيل\n'
        '/data/files/rec.m4a\n'
        '#EXTINF:180,فنان - أولى\n'
        '/storage/emulated/0/Music/one.mp3\n',
      );
    });

    test('غير المتاح يُعدّ متخطّى ولا يُخترع له مسار', () {
      final r = buildM3uExport(
        playlistName: 'ق',
        ids: ['1', 'محذوف', 'أيضًا محذوف'],
        library: library,
      );
      expect(r.exportedCount, 1);
      expect(r.skippedCount, 2);
      expect(r.content, isNot(contains('محذوف')));
    });

    test('أسطر جديدة في الاسم والعنوان لا تكسّر بنية الملف', () {
      final r = buildM3uExport(
        playlistName: 'اسم\n#EXTINF:1,حقن',
        ids: ['9'],
        library: [track('9', '/a/x.mp3', title: 'عنوان\r\nشرير')],
      );
      final lines = r.content.trim().split('\n');
      expect(lines.length, 4);
      expect(lines.where((l) => l.startsWith('#EXTINF')).length, 1);
      // وإعادة تحليل الناتج تعطي مدخلًا واحدًا بمساره الصحيح.
      expect(parseM3u(r.content).entries.single.location, '/a/x.mp3');
    });

    test('عنوان فارغ يسقط لاسم الملف، واسم قائمة فارغ بلا PLAYLIST', () {
      final r = buildM3uExport(
        playlistName: '  ',
        ids: ['3'],
        library: [track('3', '/a/y.mp3')],
      );
      expect(r.content, '\uFEFF#EXTM3U\n#EXTINF:-1,y.mp3\n/a/y.mp3\n');
    });

    test('التصدير M3U8: BOM في أول بايتات UTF-8 والعربي ينجو ذهابًا وعودة', () {
      final r = buildM3uExport(
        playlistName: 'سفر',
        ids: ['1'],
        library: library,
      );
      expect(utf8.encode(r.content).take(3), [0xEF, 0xBB, 0xBF]);
      final parsed = parseM3u(decodeM3uBytes(utf8.encode(r.content)));
      expect(parsed.playlistName, 'سفر');
      expect(parsed.entries.single.title, 'فنان - أولى');
      expect(
        parsed.entries.single.location,
        '/storage/emulated/0/Music/one.mp3',
      );
    });

    test('نسبة مئوية حرفية في مسار مطلق تنجو: ‎%20‎ ليست مسافة', () {
      final pctLibrary = [
        track('pct', '/storage/emulated/0/Music/100%20song.mp3'),
        track('space', '/storage/emulated/0/Music/100 song.mp3'),
      ];
      final exported = buildM3uExport(
        playlistName: 'ق',
        ids: ['pct', 'space'],
        library: pctLibrary,
      );
      final match = matchM3uEntries(
        parseM3u(exported.content).entries,
        pctLibrary,
      );
      expect(match.matchedIds, ['pct', 'space']);
      expect(match.ambiguousLocations, isEmpty);
      expect(match.unmatchedLocations, isEmpty);
    });

    test('ذهاب وعودة: تصدير ثم استيراد على نفس المكتبة يطابق الكل', () {
      final exported = buildM3uExport(
        playlistName: 'سفر',
        ids: ['1', '2'],
        library: library,
      );
      final match = matchM3uEntries(
        parseM3u(exported.content).entries,
        library,
      );
      expect(match.matchedIds, ['1', '2']);
      expect(match.unmatchedLocations, isEmpty);
    });
  });

  group('مطابقة الاستيراد بمكتبة الجهاز', () {
    final library = [
      track('1', '/storage/emulated/0/Music/one.mp3', title: 'أولى'),
      track(
        '2',
        '/storage/emulated/0/Music/two.mp3',
        title: 'ثانية',
        artist: 'فنان',
      ),
      track('3', '/storage/ABCD-1234/Podcasts/ep1.mp3', title: 'حلقة'),
      track('4', '/storage/emulated/0/Download/ep1.mp3', title: 'حلقة أخرى'),
    ];

    M3uMatchResult match(String content) =>
        matchM3uEntries(parseM3u(content).entries, library);

    test('مسار كامل مطابق ومسار جهاز آخر بلاحقة مجلد+ملف', () {
      final r = match(
        '/storage/emulated/0/Music/one.mp3\n'
        '/storage/9999-FFFF/Music/two.mp3\n',
      );
      expect(r.matchedIds, ['1', '2']);
    });

    test('مسارات نسبية: مجلد+ملف، واسم ملف وحده، و../', () {
      final r = match('Music/one.mp3\ntwo.mp3\n../Music/one.mp3\n');
      // الثالث مكرر للأول بعد المطابقة.
      expect(r.matchedIds, ['1', '2']);
      expect(r.duplicateCount, 1);
    });

    test('مسار ويندوز بشرطات معكوسة وحرف محرك', () {
      final r = match('C:\\Users\\x\\Music\\one.mp3\n');
      expect(r.matchedIds, ['1']);
    });

    test('اسم ملف مكرر في مجلدين = ملتبس لا اختيار عشوائي', () {
      final r = match('ep1.mp3\n');
      expect(r.matchedIds, isEmpty);
      expect(r.ambiguousLocations, ['ep1.mp3']);
    });

    test('اللاحقة تحسم التباس اسم الملف، والعنوان يحسم عند غيابها', () {
      expect(match('/elsewhere/Podcasts/ep1.mp3\n').matchedIds, ['3']);
      final byTitle = match('#EXTINF:60,حلقة أخرى\nep1.mp3\n');
      expect(byTitle.matchedIds, ['4']);
    });

    test('عنوان فريد وحده يكفي عند اختلاف المسار واسم الملف', () {
      final r = match('#EXTINF:60,فنان - ثانية\n/old/phone/renamed.mp3\n');
      expect(r.matchedIds, ['2']);
      // وبالعكس: عنوان الملف بلا فنان يقابل «فنان - عنوان» عندنا.
      expect(match('#EXTINF:60,ثانية\n/old/x.mp3\n').matchedIds, ['2']);
    });

    test(
      'روابط ومسارات غائبة تُبلَّغ غير مطابَقة، والعدّادات تجمع للإجمالي',
      () {
        final r = match(
          'https://example.com/stream.mp3\n'
          '/storage/emulated/0/Music/one.mp3\n'
          '/storage/emulated/0/Music/one.mp3\n'
          'ep1.mp3\n'
          '/nowhere/ghost.mp3\n',
        );
        expect(r.matchedIds, ['1']);
        expect(r.duplicateCount, 1);
        expect(r.ambiguousLocations.length, 1);
        expect(r.unmatchedLocations, [
          'https://example.com/stream.mp3',
          '/nowhere/ghost.mp3',
        ]);
        expect(
          r.matchedCount +
              r.unmatchedLocations.length +
              r.ambiguousLocations.length +
              r.duplicateCount,
          r.totalEntries,
        );
        expect(r.totalEntries, 5);
      },
    );

    test('مسار مطلق لا يُفكّ ترميزه النسبي، والنسبي المرمّز يُفكّ', () {
      final pctLibrary = [
        track('pct', '/storage/emulated/0/Music/100%20song.mp3'),
        track('space', '/storage/emulated/0/Music/100 song.mp3'),
      ];
      M3uMatchResult m(String c) =>
          matchM3uEntries(parseM3u(c).entries, pctLibrary);
      // مطلق حرفي: ‎%20‎ جزء من اسم الملف لا ترميز لمسافة.
      expect(m('/storage/emulated/0/Music/100%20song.mp3\n').matchedIds, [
        'pct',
      ]);
      expect(
        m(
          r'C:\Music\100%20song.mp3'
          '\n',
        ).matchedIds,
        ['pct'],
      );
      // نسبي مرمّز من مصدِّر آخر: يُفكّ فيقابل ملف المسافة.
      expect(m('Music/100%20song.mp3\n').matchedIds, ['space']);
    });

    test('مكتبة فارغة: الكل غير مطابَق بلا انهيار', () {
      final r = matchM3uEntries(parseM3u('/a/one.mp3\n').entries, const []);
      expect(r.unmatchedLocations, ['/a/one.mp3']);
    });
  });

  group('تطبيق الاستيراد وتسمية الملفات', () {
    M3uMatchResult fakeMatch(List<String> ids) => M3uMatchResult(
      matchedIds: ids,
      unmatchedLocations: const [],
      ambiguousLocations: const [],
      duplicateCount: 0,
      totalEntries: ids.length,
    );

    test('بلا مطابقة لا تُنشأ قائمة فارغة', () {
      final playlists = <String, List<String>>{};
      expect(
        applyM3uImport(
          playlists,
          desiredName: 'سفر',
          fallbackName: 'مستوردة',
          match: fakeMatch(const []),
        ),
        isNull,
      );
      expect(playlists, isEmpty);
    });

    test('اسم مكرر يُفرَّد برقم ولا يدهس الموجودة', () {
      final playlists = <String, List<String>>{
        'سفر': ['9'],
        'سفر (2)': ['8'],
      };
      final name = applyM3uImport(
        playlists,
        desiredName: ' سفر ',
        fallbackName: 'مستوردة',
        match: fakeMatch(['1', '2']),
      );
      expect(name, 'سفر (3)');
      expect(playlists['سفر'], ['9']);
      expect(playlists['سفر (3)'], ['1', '2']);
    });

    test('اسم فارغ يسقط للاحتياطي', () {
      expect(uniquePlaylistName({}, '   ', 'مستوردة'), 'مستوردة');
      expect(uniquePlaylistName({'مستوردة': []}, '', 'مستوردة'), 'مستوردة (2)');
    });

    test('اسم ملف التصدير آمن وبسقف طول وبلاحقة m3u8', () {
      expect(m3uFileNameFor('سفر/صيف: 2026'), 'سفر صيف 2026.m3u8');
      expect(m3uFileNameFor('...'), 'playlist.m3u8');
      expect(m3uFileNameFor(''), 'playlist.m3u8');
      final long = m3uFileNameFor('أ' * 200);
      expect(long.runes.length, 85); // 80 + ‎.m3u8‎
      expect(long.endsWith('.m3u8'), isTrue);
    });
  });
}
