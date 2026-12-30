import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/media/gallery_trash.dart';

TrashRecord _record(
  String id, {
  int trashedAtMs = 1000,
  int typeInt = 1,
  bool pending = false,
}) => TrashRecord(
  id: id,
  typeInt: typeInt,
  title: 'IMG_$id.jpg',
  width: 100,
  height: 200,
  trashedAtMs: trashedAtMs,
  pending: pending,
);

AssetEntity _asset(String id) => AssetEntity(
  id: id,
  typeInt: 1,
  width: 100,
  height: 200,
  title: 'IMG_$id.jpg',
);

/// مخزن يفشل في كتابة السجل المعلّق: يجب ألا يُطلب نقل النظام أصلًا.
class _JournalFailStore extends GalleryTrashStore {
  const _JournalFailStore();

  @override
  Future<List<TrashRecord>> addPending(List<TrashRecord> records) async =>
      throw StateError('journal write failed');
}

/// مخزن يفشل في التأكيد بعد نجاح النقل (يحاكي قتل التطبيق بعده):
/// المعلّق يبقى ليسترده فتح السلة، ولا تُعلن العملية فاشلة.
class _SettleFailStore extends GalleryTrashStore {
  const _SettleFailStore();

  @override
  Future<List<TrashRecord>> settlePending(
    List<TrashRecord> journal,
    BulkOutcome outcome, {
    DateTime? now,
  }) async => throw StateError('settle failed');
}

void main() {
  group('bulkOutcome — نتيجة جماعية صادقة', () {
    test('نجاح كامل', () {
      final o = bulkOutcome(['1', '2'], ['2', '1']);
      expect(o.allDone, isTrue);
      expect(o.done, 2);
      expect(o.remaining, 0);
    });

    test('نجاح جزئي: الباقي يظهر ولا يُخفى', () {
      final o = bulkOutcome(['1', '2', '3'], ['2']);
      expect(o.partial, isTrue);
      expect(o.doneIds, ['2']);
      expect(o.remainingIds, ['1', '3']);
    });

    test('رفض موافقة النظام = لا شيء نجح', () {
      final o = bulkOutcome(['1', '2'], const []);
      expect(o.noneDone, isTrue);
      expect(o.remainingIds, ['1', '2']);
    });

    test('تكرارات ونجاحات غير مطلوبة تُتجاهل', () {
      final o = bulkOutcome(['1', '1', '2'], ['1', '1', '99']);
      expect(o.requested, 2);
      expect(o.doneIds, ['1']);
      expect(o.remainingIds, ['2']);
    });

    test('طلب فارغ ليس نجاحًا كاملًا', () {
      final o = bulkOutcome(const [], const []);
      expect(o.allDone, isFalse);
      expect(o.noneDone, isTrue);
    });
  });

  group('سجلات السلة — ترميز وفك متسامح', () {
    test('ذهاب وعودة يحفظ الحقول', () {
      final decoded = decodeTrashRecords(
        encodeTrashRecords([
          _record('7', trashedAtMs: 5000, typeInt: AssetType.video.index),
        ]),
      );
      expect(decoded, hasLength(1));
      expect(decoded.single.id, '7');
      expect(decoded.single.isVideo, isTrue);
      expect(decoded.single.title, 'IMG_7.jpg');
      expect(decoded.single.width, 100);
    });

    test('نص تالف أو فارغ = سلة فارغة لا انهيار', () {
      expect(decodeTrashRecords(null), isEmpty);
      expect(decodeTrashRecords(''), isEmpty);
      expect(decodeTrashRecords('not json'), isEmpty);
      expect(decodeTrashRecords('{"a":1}'), isEmpty);
    });

    test('سجل مشوّه يُتخطى وحده وباقي السلة سليم', () {
      final decoded = decodeTrashRecords(
        '[{"id":"","trashedAt":1},{"trashedAt":1},{"id":"9"},'
        '{"id":"8","type":1,"title":"a.jpg","trashedAt":2000}]',
      );
      expect(decoded.map((r) => r.id), ['8']);
    });

    test('تكرار المعرّف: الأحدث نقلًا يفوز والترتيب الأحدث أولًا', () {
      final decoded = decodeTrashRecords(
        encodeTrashRecords([
          _record('1', trashedAtMs: 1000),
          _record('2', trashedAtMs: 3000),
          _record('1', trashedAtMs: 2000),
        ]),
      );
      expect(decoded.map((r) => r.id), ['2', '1']);
      expect(decoded.last.trashedAtMs, 2000);
    });

    test('دمج وإزالة بالمعرّفات', () {
      final merged = mergeTrashRecords([_record('1')], [_record('2')]);
      expect(merged.map((r) => r.id).toSet(), {'1', '2'});
      expect(removeTrashRecords(merged, ['1']).map((r) => r.id), ['2']);
      expect(removeTrashRecords(merged, ['nope']), hasLength(2));
    });

    test('تقدير الأيام المتبقية لا يسلب ولا يتجاوز مدة الاحتفاظ', () {
      final now = DateTime.fromMillisecondsSinceEpoch(40 * 24 * 3600 * 1000);
      final old = _record('1', trashedAtMs: 0);
      expect(old.daysInTrash(now), 40);
      expect(old.estimatedDaysLeft(now), 0);
      final fresh = _record('2', trashedAtMs: now.millisecondsSinceEpoch);
      expect(fresh.estimatedDaysLeft(now), galleryTrashRetentionDays);
      // ساعة جهاز رجعت للخلف: لا أيام سالبة
      final future = _record(
        '3',
        trashedAtMs: now.millisecondsSinceEpoch + 86400000,
      );
      expect(future.daysInTrash(now), 0);
    });

    test('إعادة بناء الكيان تحمل المعرّف والنوع اللازمين للاستعادة', () {
      final asset = _record('42', typeInt: AssetType.video.index).toAsset();
      expect(asset.id, '42');
      expect(asset.type, AssetType.video);
      expect(asset.isTrashed, isTrue);
    });
  });

  group('مخزن السلة والنسخ الاحتياطي', () {
    test('إضافة وإزالة عبر SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      const store = GalleryTrashStore();
      await store.add([_record('1'), _record('2')]);
      expect((await store.load()).map((r) => r.id).toSet(), {'1', '2'});
      await store.removeIds(['1']);
      expect((await store.load()).map((r) => r.id), ['2']);
      await store.removeIds(['2']);
      expect(await store.load(), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(galleryTrashKey), isFalse);
    });

    test(
      'مفتاح السلة مستثنى من النسخة الاحتياطية تصديرًا واستيرادًا',
      () async {
        expect(isBackupSecretKey(galleryTrashKey), isTrue);
        SharedPreferences.setMockInitialValues({
          galleryTrashKey: encodeTrashRecords([_record('5')]),
          'prayer_method_override': 'ummalqura',
        });
        final prefs = await SharedPreferences.getInstance();
        final snapshot = backupSnapshotPrefs(prefs);
        expect(snapshot.containsKey(galleryTrashKey), isFalse);
        expect(snapshot['prayer_method_override'], 'ummalqura');
        final applied = await applyPlannedPrefs(
          prefs,
          planRestoreBackupPrefs({
            galleryTrashKey: '[{"id":"999","trashedAt":1}]',
          }),
        );
        expect(applied, 0);
        expect(
          decodeTrashRecords(prefs.getString(galleryTrashKey)).single.id,
          '5',
        );
      },
    );
  });

  group('GAL-15 — سجل معلّق قبل نقل النظام', () {
    test('المعلّق يذهب ويعود، والسجل القديم بلا علم = مؤكد', () {
      final decoded = decodeTrashRecords(
        encodeTrashRecords([_record('1', pending: true), _record('2')]),
      );
      expect(decoded.firstWhere((r) => r.id == '1').pending, isTrue);
      expect(decoded.firstWhere((r) => r.id == '2').pending, isFalse);
      final legacy = decodeTrashRecords(
        '[{"id":"3","type":1,"title":"a.jpg","trashedAt":2000}]',
      );
      expect(legacy.single.pending, isFalse);
    });

    test('تكرار المعرّف: المؤكد يغلب معلّقًا أحدث فلا يُنزَّل', () {
      final decoded = decodeTrashRecords(
        encodeTrashRecords([
          _record('1', trashedAtMs: 1000),
          _record('1', trashedAtMs: 9000, pending: true),
        ]),
      );
      expect(decoded, hasLength(1));
      expect(decoded.single.pending, isFalse);
    });

    test('السجل المعلّق مكتوب قبل طلب النقل، والنجاح الجزئي يؤكد '
        'الناجح وحده وينظّف الباقي', () async {
      SharedPreferences.setMockInitialValues({});
      const store = GalleryTrashStore();
      var journalSeenBeforeMove = false;
      final outcome = await moveAssetsToTrashWithJournal(
        items: [_asset('1'), _asset('2')],
        store: store,
        moveToTrash: (items) async {
          final during = await store.load();
          journalSeenBeforeMove =
              during.length == 2 && during.every((r) => r.pending);
          return ['2'];
        },
      );
      expect(journalSeenBeforeMove, isTrue);
      expect(outcome.doneIds, ['2']);
      expect(outcome.remainingIds, ['1']);
      final after = await store.load();
      expect(after.map((r) => r.id), ['2']);
      expect(after.single.pending, isFalse);
    });

    test('رفض موافقة النظام (قائمة فارغة) ينظّف المعلّق كله', () async {
      SharedPreferences.setMockInitialValues({});
      const store = GalleryTrashStore();
      final outcome = await moveAssetsToTrashWithJournal(
        items: [_asset('1')],
        store: store,
        moveToTrash: (_) async => const [],
      );
      expect(outcome.noneDone, isTrue);
      expect(await store.load(), isEmpty);
    });

    test('استثناء النقل يتراجع عن المعلّق ولا يمس مؤكدًا سابقًا', () async {
      SharedPreferences.setMockInitialValues({});
      const store = GalleryTrashStore();
      await store.add([_record('1'), _record('9')]);
      await expectLater(
        moveAssetsToTrashWithJournal(
          items: [_asset('1'), _asset('2')],
          store: store,
          moveToTrash: (_) async => throw StateError('system refused'),
        ),
        throwsStateError,
      );
      final after = await store.load();
      expect(after.map((r) => r.id).toSet(), {'1', '9'});
      expect(after.every((r) => !r.pending), isTrue);
    });

    test('فشل كتابة المعلّق يمنع طلب نقل النظام أصلًا', () async {
      SharedPreferences.setMockInitialValues({});
      var moveCalled = false;
      await expectLater(
        moveAssetsToTrashWithJournal(
          items: [_asset('1')],
          store: const _JournalFailStore(),
          moveToTrash: (_) async {
            moveCalled = true;
            return ['1'];
          },
        ),
        throwsA(isA<TrashJournalWriteException>()),
      );
      expect(moveCalled, isFalse);
    });

    test('فشل التأكيد بعد نجاح النقل لا يفقد السجل: المعلّق يبقى '
        'والاسترداد يؤكده بلا تكرار', () async {
      SharedPreferences.setMockInitialValues({});
      final outcome = await moveAssetsToTrashWithJournal(
        items: [_asset('1')],
        store: const _SettleFailStore(),
        moveToTrash: (_) async => ['1'],
      );
      expect(outcome.allDone, isTrue);
      const store = GalleryTrashStore();
      expect((await store.load()).single.pending, isTrue);
      final recovered = await store.recoverPending(
        isTrashedLookup: (_) async => true,
      );
      expect(recovered, hasLength(1));
      expect(recovered.single.pending, isFalse);
      // استرداد ثانٍ لا يكرر ولا يغير شيئًا.
      final again = await store.recoverPending(
        isTrashedLookup: (_) async => true,
      );
      expect(again, hasLength(1));
      expect(again.single.pending, isFalse);
    });

    test('الاسترداد: حيّ غير منقول يُحذف معلّقه، والمجهول يبقى مؤكدًا، '
        'وخطأ الفحص يبقيه معلّقًا لمحاولة لاحقة', () async {
      SharedPreferences.setMockInitialValues({});
      const store = GalleryTrashStore();
      await store.addPending([
        _record('alive'),
        _record('unknown'),
        _record('error'),
      ]);
      await store.add([_record('confirmed')]);
      final recovered = await store.recoverPending(
        isTrashedLookup: (id) async {
          if (id == 'alive') return false;
          if (id == 'error') throw StateError('no permission');
          return null;
        },
      );
      final byId = {for (final r in recovered) r.id: r};
      expect(byId.keys.toSet(), {'unknown', 'error', 'confirmed'});
      expect(byId['unknown']!.pending, isFalse);
      expect(byId['error']!.pending, isTrue);
      expect(byId['confirmed']!.pending, isFalse);
    });
  });
}
