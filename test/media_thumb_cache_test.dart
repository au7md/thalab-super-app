import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/media_thumb_cache.dart';

/// بايتات JPEG التوقيع بحجم مطلوب (المحتوى بعد الترويسة حشو).
Uint8List jpeg(int bytes, [int fill = 0x11]) {
  final d = Uint8List(bytes)..fillRange(0, bytes, fill);
  d[0] = 0xFF;
  d[1] = 0xD8;
  d[2] = 0xFF;
  return d;
}

/// flutter_test يشغّل test() في منطقة FakeAsync تعلّق المؤقّتات وقرصًا
/// حقيقيًا؛ هذه الاختبارات تحتاج زمنًا وملفات حقيقية فتمر عبر runAsync.
void realTest(String name, Future<void> Function() body) {
  testWidgets(name, (tester) async => tester.runAsync(body),
      timeout: const Timeout(Duration(seconds: 20)));
}

void main() {
  group('ذاكرة محدودة', () {
    realTest('سقف البايتات يطرد الأقل استخدامًا لا الأحدث', () async {
      final cache = ThumbCache.testable(maxMemoryBytes: 100);
      Future<Uint8List?> load(String id) => cache.loadByKey(
            id: id,
            modifiedSecond: 1,
            size: 300,
            fetch: () async => jpeg(60),
          );
      await load('a');
      await load('b'); // 120 > 100 → تُطرد a
      expect(cache.memoryBytes, lessThanOrEqualTo(100));
      expect(cache.memoryEntryCount, 1);

      var fetches = 0;
      await cache.loadByKey(
        id: 'b',
        modifiedSecond: 1,
        size: 300,
        fetch: () async {
          fetches++;
          return jpeg(60);
        },
      );
      expect(fetches, 0, reason: 'b باقية في الذاكرة');
    });

    realTest('سقف العناصر وسقف حجم العنصر الواحد', () async {
      final cache = ThumbCache.testable(maxMemoryEntries: 2, maxEntryBytes: 50);
      for (final id in ['a', 'b', 'c']) {
        await cache.loadByKey(
          id: id,
          modifiedSecond: 1,
          size: 300,
          fetch: () async => jpeg(20),
        );
      }
      expect(cache.memoryEntryCount, 2);

      final big = await cache.loadByKey(
        id: 'big',
        modifiedSecond: 1,
        size: 300,
        fetch: () async => jpeg(80),
      );
      expect(big, isNotNull, reason: 'الأكبر من السقف يُعرض ولا يُحفظ');
      expect(cache.memoryEntryCount, 2);
    });

    realTest('تعديل الوسيط (modifiedSecond) مفتاح جديد لا قديم', () async {
      final cache = ThumbCache.testable();
      var fetches = 0;
      Future<Uint8List?> load(int mod) => cache.loadByKey(
            id: 'a',
            modifiedSecond: mod,
            size: 300,
            fetch: () async {
              fetches++;
              return jpeg(20, mod);
            },
          );
      expect((await load(1))![10], 1);
      expect((await load(2))![10], 2);
      expect(fetches, 2);
    });
  });

  group('دمج وتزامن وفشل', () {
    realTest('طلبات متطابقة متزامنة = جلب واحد', () async {
      final cache = ThumbCache.testable();
      var fetches = 0;
      final gate = Completer<Uint8List?>();
      Future<Uint8List?> load() => cache.loadByKey(
            id: 'a',
            modifiedSecond: 1,
            size: 300,
            fetch: () {
              fetches++;
              return gate.future;
            },
          );
      final f1 = load();
      final f2 = load();
      gate.complete(jpeg(20));
      expect(await f1, isNotNull);
      expect(await f2, isNotNull);
      expect(fetches, 1);
    });

    realTest('لا أكثر من الحد طلبات نظام معًا', () async {
      final cache = ThumbCache.testable(maxConcurrentFetches: 2);
      var active = 0;
      var peak = 0;
      Future<Uint8List?> load(String id) => cache.loadByKey(
            id: id,
            modifiedSecond: 1,
            size: 300,
            fetch: () async {
              active++;
              peak = active > peak ? active : peak;
              await Future<void>.delayed(const Duration(milliseconds: 30));
              active--;
              return jpeg(20);
            },
          );
      await Future.wait([for (var i = 0; i < 8; i++) load('a$i')]);
      expect(peak, 2);
    });

    realTest('الفشل مؤقت: لا إعادة داخل TTL وتُعاد بعدها', () async {
      var now = DateTime(2026, 1, 1);
      final cache = ThumbCache.testable(
        failureTtl: const Duration(minutes: 5),
        now: () => now,
      );
      var fetches = 0;
      Future<Uint8List?> load() => cache.loadByKey(
            id: 'a',
            modifiedSecond: 1,
            size: 300,
            fetch: () async {
              fetches++;
              return null;
            },
          );
      expect(await load(), isNull);
      final afterFirst = fetches; // محاولتان داخل الجلب الواحد
      expect(await load(), isNull);
      expect(fetches, afterFirst, reason: 'داخل TTL لا طلب نظام جديد');

      now = now.add(const Duration(minutes: 6));
      expect(await load(), isNull);
      expect(fetches, greaterThan(afterFirst), reason: 'بعد TTL يُعاد');
    });

    realTest('clearFailed يسمح بإعادة فورية', () async {
      final cache = ThumbCache.testable();
      var ok = false;
      Future<Uint8List?> load() => cache.loadByKey(
            id: 'a',
            modifiedSecond: 1,
            size: 300,
            fetch: () async => ok ? jpeg(20) : null,
          );
      expect(await load(), isNull);
      ok = true;
      expect(await load(), isNull, reason: 'ما زال في ذاكرة الفشل');
      cache.clearFailed();
      expect(await load(), isNotNull);
    });
  });

  group('قرص محدود وإبطال', () {
    ThumbCache diskCache(
      Directory dir, {
      int maxDiskBytes = 100000,
      int maxDiskEntries = 4000,
    }) =>
        ThumbCache.testable(
          maxDiskBytes: maxDiskBytes,
          maxDiskEntries: maxDiskEntries,
          diskDirProvider: () async => dir,
        );

    void diskTest(String name, Future<void> Function(Directory dir) body) {
      realTest(name, () async {
        final dir = await Directory.systemTemp.createTemp('thalab_thumbs_test');
        try {
          await body(dir);
        } finally {
          if (await dir.exists()) await dir.delete(recursive: true);
        }
      });
    }

    diskTest('كتابة ثم قراءة من القرص بلا جلب نظام (نسخة جديدة)', (dir) async {
      final first = diskCache(dir);
      await first.loadByKey(
        id: 'a',
        modifiedSecond: 7,
        size: 300,
        fetch: () async => jpeg(40, 0x22),
      );
      await first.flushDiskOps();
      expect(dir.listSync().whereType<File>().length, 1);

      var fetches = 0;
      final second = diskCache(dir);
      final data = await second.loadByKey(
        id: 'a',
        modifiedSecond: 7,
        size: 300,
        fetch: () async {
          fetches++;
          return jpeg(40, 0x33);
        },
      );
      expect(fetches, 0);
      expect(data![10], 0x22);
    });

    diskTest('ملف قرص تالف يُحذف ويُجلب من النظام', (dir) async {
      final name = ThumbCache.diskFileName('a', 7, 300);
      await File('${dir.path}/$name').writeAsBytes(List.filled(40, 0x00));
      final cache = diskCache(dir);
      final data = await cache.loadByKey(
        id: 'a',
        modifiedSecond: 7,
        size: 300,
        fetch: () async => jpeg(40, 0x44),
      );
      await cache.flushDiskOps();
      expect(data![10], 0x44);
      final onDisk = await File('${dir.path}/$name').readAsBytes();
      expect(ThumbCache.looksLikeImage(onDisk), isTrue);
    });

    diskTest('تقليم القرص يحترم سقف البايتات ويبقي الأحدث', (dir) async {
      final cache = diskCache(dir, maxDiskBytes: 100);
      for (var i = 0; i < 4; i++) {
        await cache.loadByKey(
          id: 'a$i',
          modifiedSecond: 1,
          size: 300,
          fetch: () async => jpeg(60),
        );
        await cache.flushDiskOps();
        // فرّق أوقات التعديل حتى يكون ترتيب الأقدم حتميًا.
        final f = File('${dir.path}/${ThumbCache.diskFileName('a$i', 1, 300)}');
        await f.setLastModified(DateTime.now().subtract(Duration(days: 4 - i)));
      }
      await cache.pruneDisk();
      final files = dir.listSync().whereType<File>().toList();
      final total = files.fold<int>(0, (s, f) => s + f.lengthSync());
      expect(total, lessThanOrEqualTo(100));
      expect(
        File('${dir.path}/${ThumbCache.diskFileName('a3', 1, 300)}')
            .existsSync(),
        isTrue,
        reason: 'الأحدث يبقى',
      );
    });

    diskTest('invalidate يمسح كل أحجام الوسيط من الذاكرة والقرص فقط',
        (dir) async {
      final cache = diskCache(dir);
      for (final size in [240, 480]) {
        await cache.loadByKey(
          id: 'gone',
          modifiedSecond: 1,
          size: size,
          fetch: () async => jpeg(30),
        );
      }
      await cache.loadByKey(
        id: 'kept',
        modifiedSecond: 1,
        size: 240,
        fetch: () async => jpeg(30),
      );
      await cache.flushDiskOps();
      expect(cache.memoryEntryCount, 3);

      cache.invalidate('gone');
      await cache.flushDiskOps();
      expect(cache.memoryEntryCount, 1);
      final names = dir.listSync().whereType<File>().map(
            (f) => f.uri.pathSegments.last,
          );
      expect(names.length, 1);
      expect(names.single, ThumbCache.diskFileName('kept', 1, 240));
    });

    diskTest('طلب اكتمل بعد invalidate لا يعيد زرع المصغّرة', (dir) async {
      final cache = diskCache(dir);
      final gate = Completer<Uint8List?>();
      final pending = cache.loadByKey(
        id: 'gone',
        modifiedSecond: 1,
        size: 300,
        fetch: () => gate.future,
      );
      cache.invalidate('gone');
      gate.complete(jpeg(30));
      expect(await pending, isNotNull, reason: 'المنتظر يأخذ نتيجته');
      await cache.flushDiskOps();
      expect(cache.memoryEntryCount, 0);
      expect(dir.listSync().whereType<File>(), isEmpty);
    });

    diskTest('invalidateAll يفرغ الذاكرة والقرص والفشل', (dir) async {
      final cache = diskCache(dir);
      await cache.loadByKey(
        id: 'a',
        modifiedSecond: 1,
        size: 300,
        fetch: () async => jpeg(30),
      );
      await cache.loadByKey(
        id: 'b',
        modifiedSecond: 1,
        size: 300,
        fetch: () async => null,
      );
      await cache.flushDiskOps();
      cache.invalidateAll();
      await cache.flushDiskOps();
      expect(cache.memoryEntryCount, 0);
      expect(cache.failedCount, 0);
      expect(dir.listSync().whereType<File>(), isEmpty);
    });

    diskTest('خطأ مجلد القرص لا يُفشل التحميل', (dir) async {
      final cache = ThumbCache.testable(
        diskDirProvider: () async => throw const FileSystemException('nope'),
      );
      final data = await cache.loadByKey(
        id: 'a',
        modifiedSecond: 1,
        size: 300,
        fetch: () async => jpeg(30),
      );
      await cache.flushDiskOps();
      expect(data, isNotNull);
    });
  });

  test('أسماء ملفات القرص ثابتة ومميزة ولا تحمل معرّف الوسيط', () {
    final a = ThumbCache.diskFileName('/storage/emulated/0/DCIM/x.jpg', 5, 300);
    expect(
      a,
      ThumbCache.diskFileName('/storage/emulated/0/DCIM/x.jpg', 5, 300),
    );
    expect(a, isNot(contains('DCIM')));
    expect(
      a,
      isNot(ThumbCache.diskFileName('/storage/emulated/0/DCIM/x.jpg', 6, 300)),
    );
    expect(
      a,
      isNot(ThumbCache.diskFileName('/storage/emulated/0/DCIM/x.jpg', 5, 480)),
    );
    expect(RegExp(r'^[0-9a-f_]+[.]bin$').hasMatch(a), isTrue);
  });

  test('looksLikeImage يميز التوقيعات', () {
    expect(ThumbCache.looksLikeImage(jpeg(20)), isTrue);
    expect(ThumbCache.looksLikeImage(Uint8List(20)), isFalse);
    expect(ThumbCache.looksLikeImage(jpeg(5)), isFalse);
  });
}
