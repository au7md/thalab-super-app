// GAL-17: حذف العارض كان نهائيًا مباشرًا وتنظيفه ناقصًا — حوار المعرض
// يعرض النقل لسلة النظام (قابل للاستعادة) أو الحذف النهائي، وينظّف
// المصغّرات والوسوم والمفضلة عند النهائي، بينما العارض كان يحذف
// نهائيًا فورًا ولا ينظّف إلا المفضلة (وحتى هي تضيع لو كان آخر عنصر).
// العقد: مسار حذف واحد — نفس الخيارين ونفس التنظيف في العارض.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final actions = File('lib/features/media/media_viewer_actions.dart')
      .readAsStringSync();
  final screen = File('lib/features/media/media_viewer_screen.dart')
      .readAsStringSync();
  final trash = File('lib/features/media/gallery_trash.dart')
      .readAsStringSync();
  final helperFrom = trash.indexOf(
    'Future<BulkOutcome> moveAssetsToTrashWithJournal',
  );
  final helper = helperFrom >= 0 ? trash.substring(helperFrom) : '';

  final from = actions.indexOf('Future<void> _deleteCurrent');
  final to = actions.indexOf('void _goToNext', from);
  final body = (from >= 0 && to > from) ? actions.substring(from, to) : '';

  test('حوار العارض يعرض السلة والنهائي كنفس حوار المعرض', () {
    expect(body, isNotEmpty, reason: 'missing _deleteCurrent');
    expect(body, contains('Platform.isAndroid'));
    expect(body, contains('galleryMoveToTrash'));
    expect(body, contains('galleryMoveToTrashHint'));
    expect(body, contains('galleryTrashDeleteForever'));
    expect(body, contains('galleryDeleteForeverHint'));
    // لا نص «سيُحذف نهائيًا» وحده: لم يعد الحذف النهائي هو الطريق الوحيد.
    expect(body, isNot(contains('galleryViewerDeletePhotoBody')));
    expect(body, isNot(contains('galleryViewerDeleteVideoBody')));
  });

  test('النقل للسلة يسجّل السجل وينظّف المصغّرات ويبقي التنظيم', () {
    // GAL-15: التسجيل انتقل للمساعد المشترك مع المعرض، فالعارض
    // يستدعيه ولا يكتب السجل بنفسه بعد النقل كما كان.
    expect(body, contains('moveAssetsToTrashWithJournal'));
    expect(body, contains('moveToTrash'));
    expect(body, contains('TrashJournalWriteException'));
    expect(body, contains('ThumbCache.instance.invalidate'));
    expect(body, contains('galleryTrashUnsupported'));
    expect(body, contains('galleryTrashedNone'));
    // داخل المساعد: السجل المعلّق يُكتب قبل طلب نقل النظام (لا
    // بعده كما كان، حتى لا يضيع لو انقطع العمل بينهما)، ثم
    // يُحسم بعد رد النظام.
    expect(helper, isNotEmpty, reason: 'missing trash journal helper');
    expect(helper, contains('GalleryTrashStore'));
    expect(helper, contains('TrashRecord.fromAsset'));
    expect(helper, contains('pending: true'));
    expect(
      helper.indexOf('addPending'),
      lessThan(helper.indexOf('await moveToTrash(items)')),
    );
    expect(
      helper.indexOf('await moveToTrash(items)'),
      lessThan(helper.indexOf('settlePending')),
    );
  });

  test('الحذف النهائي يمر بالتنظيف المشترك كاملًا', () {
    expect(body, contains('deleteWithIds'));
    expect(body, contains('cleanupDeletedForever'));
    expect(
      body.indexOf('deleteWithIds'),
      lessThan(body.indexOf('cleanupDeletedForever')),
    );
  });

  test('التنظيف يسبق إزالة العنصر فلا يضيع مع آخر عنصر', () {
    // الإزالة عبر _removeItem المشترك (يغلق العارض عند آخر عنصر)
    // بعد التنظيف، لا خروج مبكر قبل تنظيف المفضلة كما كان.
    expect(body, contains('_removeItem(asset.id)'));
    expect(body, isNot(contains('Navigator.pop(context);\n      return;')));
    expect(
      body.indexOf('cleanupDeletedForever'),
      lessThan(body.indexOf('_removeItem(asset.id)')),
    );
  });

  test('العارض يستورد مسار السلة والتنظيف المشترك وكاش المصغّرات', () {
    expect(screen, contains("import 'gallery_trash.dart';"));
    expect(screen, contains("import 'media_thumb_cache.dart';"));
  });
}
