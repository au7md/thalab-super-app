import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:thalab_app/features/media/gallery_compare.dart';
import 'package:thalab_app/features/media/gallery_compare_screen.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

AssetEntity _asset(String id) =>
    AssetEntity(id: id, typeInt: 1, width: 100, height: 100);

// PNG 1x1 صالحة للعرض في الاختبار.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=',
);

void main() {
  group('جلسة فرز نقية', () {
    test('قرار وتخطٍّ وتراجع حتى بعد النهاية', () {
      var session = const CullSession(ids: ['a', 'b', 'c']);
      session = session.decide(CullDecision.keep);
      session = session.skip();
      expect(session.currentId, 'c');
      expect(session.reviewedIds, ['a', 'b']); // قرار + تخطٍّ، وc لم تُراجَع
      session = session.decide(CullDecision.trash);
      expect(session.isDone, isTrue);
      expect(session.trashIds, ['c']);
      // قرار بعد النهاية لا يغيّر شيئًا.
      expect(session.decide(CullDecision.keep).keepCount, 1);
      session = session.undo();
      expect(session.currentId, 'c');
      expect(session.trashCount, 0);
      session = session.undo().undo();
      expect(session.currentId, 'a');
      expect(session.decidedCount, 0);
      expect(session.undo().index, 0);
    });

    test('قرار بالمعرّف من المقارنة وتبديله ومسحه', () {
      var session = const CullSession(ids: ['a', 'b']);
      session = session.decideId('b', CullDecision.trash);
      expect(session.index, 0);
      expect(session.trashIds, ['b']);
      session = session.decideId('b', null);
      expect(session.trashCount, 0);
      expect(session.decideId('zzz', CullDecision.keep).decidedCount, 0);
    });

    test('شبكات مقارنة 2-4 فقط وبلا تداخل', () {
      expect(canCompare(1), isFalse);
      expect(canCompare(2), isTrue);
      expect(canCompare(4), isTrue);
      expect(canCompare(5), isFalse);
      for (final count in [2, 3, 4]) {
        final cells = compareCells(count);
        expect(cells, hasLength(count));
        final area = cells.fold<double>(0, (sum, c) => sum + c.w * c.h);
        expect(area, closeTo(1.0, 0.001));
      }
      expect(compareCells(5), isEmpty);
    });
  });

  group('اكتشاف وبحث ومفضلة', () {
    test('في السجل ويُبحث بالعربية والإنجليزية', () {
      final tool = MoreRegistry.byId('compare_cull');
      expect(tool, isNotNull);
      expect(tool!.matches('قارن'), isTrue);
      expect(tool.matches('فرز صور'), isTrue);
      expect(tool.matches('compare photos'), isTrue);
      expect(tool.matches('cull'), isTrue);
    });
  });

  group('شاشة بلغتين', () {
    Future<void> pump(
      WidgetTester tester,
      Locale locale, {
      required int count,
      Future<List<String>> Function(List<AssetEntity>)? onTrash,
    }) async {
      await tester.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GalleryCompareScreen(
          assets: [for (var i = 0; i < count; i++) _asset('$i')],
          onTrash: onTrash,
          imageLoader: (_, __) async => _png,
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('عربي مقارنة: تكبير متزامن وأزرار قرار لكل صورة',
        (tester) async {
      await pump(tester, const Locale('ar'), count: 2);
      expect(find.textContaining('قارن وصفِّ'), findsWidgets);
      expect(find.text('تكبير متزامن'), findsOneWidget);
      // متحكم تحويل واحد مشترك = تكبير متزامن فعلي لا وعد.
      final viewers = tester
          .widgetList<InteractiveViewer>(find.byType(InteractiveViewer))
          .toList();
      expect(viewers, hasLength(2));
      expect(
        identical(viewers[0].transformationController,
            viewers[1].transformationController),
        isTrue,
      );
    });

    testWidgets('فرز: احتفظ ثم للسلة ثم تنفيذ بعد تأكيد', (tester) async {
      List<AssetEntity>? trashedItems;
      await pump(
        tester,
        const Locale('ar'),
        count: 5,
        onTrash: (items) async {
          trashedItems = items;
          return items.map((a) => a.id).toList();
        },
      );
      expect(find.text('احتفظ'), findsOneWidget);
      await tester.tap(find.text('احتفظ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('للسلة').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('احتفظت بـ1'), findsOneWidget);
      await tester.tap(find.text('انقل 1 للسلة'));
      await tester.pumpAndSettle();
      // تأكيد صريح قبل أي نقل.
      expect(find.textContaining('سلة النظام القابلة للاستعادة'), findsWidgets);
      await tester.tap(find.text('للسلة').last);
      await tester.pumpAndSettle();
      expect(trashedItems?.map((a) => a.id), ['1']);
    });

    testWidgets('إنجليزي: أوضاع وقرارات موطّنة', (tester) async {
      await pump(tester, const Locale('en'), count: 3);
      expect(find.text('Compare'), findsOneWidget);
      expect(find.text('Sync zoom'), findsOneWidget);
      await tester.tap(find.text('Quick cull'));
      await tester.pumpAndSettle();
      expect(find.text('Keep'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
    });
  });
}
