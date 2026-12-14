// Mo2 ماسح المستندات + Mo3 صندوق الوارد: منطق نقي وتصنيف أمان
// وقرارات نسخة احتياطية وسجل المزيد وودجت الشاشتين.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/document_scanner.dart';
import 'package:thalab_app/features/more/inbox/share_inbox.dart';
import 'package:thalab_app/features/more/inbox/share_inbox_screen.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/more/scanner/document_scanner_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

Uint8List _sampleJpeg({int w = 400, int h = 300}) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(240, 240, 235));
  img.fillRect(image,
      x1: 40, y1: 40, x2: w - 40, y2: h - 40, color: img.ColorRgb8(30, 30, 30));
  return img.encodeJpg(image, quality: 90);
}

void main() {
  group('Mo2 أركان ومنظور', () {
    test('الإطار الكامل صالح ومساحته كبيرة', () {
      expect(ScanQuad.fullFrame.isValid, isTrue);
      expect(ScanQuad.fullFrame.area, greaterThan(0.8));
    });

    test('رباعي متقاطع (bow-tie) يُرفض', () {
      const bowTie = ScanQuad(
        topLeft: ScanPoint(0.1, 0.1),
        topRight: ScanPoint(0.9, 0.9),
        bottomRight: ScanPoint(0.9, 0.1),
        bottomLeft: ScanPoint(0.1, 0.9),
      );
      expect(bowTie.isValid, isFalse);
    });

    test('شريط رفيع يُرفض', () {
      const thin = ScanQuad(
        topLeft: ScanPoint(0.1, 0.49),
        topRight: ScanPoint(0.9, 0.49),
        bottomRight: ScanPoint(0.9, 0.51),
        bottomLeft: ScanPoint(0.1, 0.51),
      );
      expect(thin.isValid, isFalse);
    });

    test('أبعاد المخرجات من الحواف وبسقف', () {
      final size = ScanQuad.fullFrame.outputSize(4000, 3000);
      expect(size.width, lessThanOrEqualTo(2200));
      expect(size.height, lessThanOrEqualTo(2200));
      expect(size.width / size.height, closeTo(4 / 3, 0.05));
    });

    test('معالجة صفحة: قص منظور وتحسين يعيد JPEG بلا EXIF', () {
      final out = processScanPage(_sampleJpeg());
      expect(out, isNotNull);
      final decoded = img.decodeImage(out!);
      expect(decoded, isNotNull);
      expect(decoded!.exif.isEmpty, isTrue);
    });

    test('تدوير ربعي يبدّل الأبعاد', () {
      final out = processScanPage(_sampleJpeg(w: 400, h: 200),
          rotateQuarters: 1, enhance: ScanEnhance.original);
      final decoded = img.decodeImage(out!)!;
      expect(decoded.height, greaterThan(decoded.width));
    });

    test('صورة فاسدة أو رباعي فاسد يعيد null لا انهيار', () {
      expect(processScanPage(Uint8List.fromList([1, 2, 3])), isNull);
      expect(
        processScanPage(_sampleJpeg(),
            quad: const ScanQuad(
              topLeft: ScanPoint(0.5, 0.5),
              topRight: ScanPoint(0.5, 0.5),
              bottomRight: ScanPoint(0.5, 0.5),
              bottomLeft: ScanPoint(0.5, 0.5),
            )),
        isNull,
      );
    });

    test('بناء PDF متعدد الصفحات', () async {
      final page = processScanPage(_sampleJpeg())!;
      final pdf = await buildScanPdf([page, page], title: 'اختبار');
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      expect(pdf.length, greaterThan(1000));
    });

    test('اسم ملف آمن من عنوان بفواصل مسارات', () {
      expect(
          scanFileBaseName('../سر/مستند', fallbackMs: 1), isNot(contains('/')));
      expect(scanFileBaseName('  ', fallbackMs: 42), 'Thalab_Scan_42');
    });

    test('بيانات وصفية: بحث عربي ومفضلة أولًا وتجريد مسار', () {
      final docs = [
        const ScanDocument(
            id: 'a',
            title: 'عقد الإيجار',
            pageCount: 2,
            createdAtMs: 100,
            pdfFileName: 'a.pdf'),
        const ScanDocument(
            id: 'b',
            title: 'فاتورة',
            tags: ['كهرباء'],
            favorite: true,
            pageCount: 1,
            createdAtMs: 50,
            pdfFileName: 'b.pdf'),
      ];
      expect(filterScanDocuments(docs).first.id, 'b');
      expect(filterScanDocuments(docs, query: 'ايجار').single.id, 'a');
      expect(filterScanDocuments(docs, query: 'كهربا').single.id, 'b');
      expect(filterScanDocuments(docs, favoritesOnly: true).single.id, 'b');
      final restored = ScanDocument.fromJson({
        'id': 'x',
        't': 'عنوان',
        'file': '/storage/emulated/0/Download/secret.pdf',
        'pages': 3,
        'at': 7,
      });
      expect(restored!.pdfFileName, 'secret.pdf');
      expect(ScanDocument.fromJson({'id': 'x'}), isNull);
      expect(parseScanTags('عقود, مهم، عقود'), ['عقود', 'مهم']);
    });
  });

  group('Mo3 تصنيف وحجب', () {
    InboxItem? fromText(String text) =>
        inboxItemFromText(text, id: 'i1', createdAtMs: 1000);

    test('رابط https يصبح عنصر رابط قابلًا للفتح الآمن', () {
      final item = fromText('https://example.com/page')!;
      expect(item.kind, InboxKind.link);
      expect(item.openUri, 'https://example.com/page');
      expect(item.title, 'example.com');
    });

    test('رابط http يحمل تنبيه غير مشفّر', () {
      final item = fromText('http://example.com')!;
      expect(item.warnings, contains('insecureHttp'));
    });

    test('مخطط خطر يُحجب محتواه ولا يُفتح', () {
      final item = fromText('otpauth://totp/secret?secret=ABC123')!;
      expect(item.openUri, isNull);
      expect(item.redacted, isTrue);
      expect(item.body, isNot(contains('ABC123')));
      expect(jsonEncode(item.toJson()), isNot(contains('ABC123')));
    });

    test('كلمة سر الواي فاي لا تُخزَّن أبدًا', () {
      final item = fromText('WIFI:T:WPA;S:HomeNet;P:super-secret;;')!;
      expect(item.title, 'HomeNet');
      expect(item.redacted, isTrue);
      expect(jsonEncode(item.toJson()), isNot(contains('super-secret')));
    });

    test('نص عادي وموضوع مشاركة', () {
      final item = inboxItemFromText('تذكير بالاجتماع غدًا',
          subject: 'اجتماع', id: 'i2', createdAtMs: 5)!;
      expect(item.kind, InboxKind.text);
      expect(item.title, 'اجتماع');
      expect(inboxItemFromText('   ', id: 'x', createdAtMs: 0), isNull);
    });

    test('استيراد نسخة معدّلة: openUri خطر يُسقَط ومسار صورة يُجرَّد', () {
      final item = InboxItem.fromJson({
        'id': 'x',
        'k': 'link',
        't': 'عنوان',
        'b': 'نص',
        'uri': 'javascript:alert(1)',
        'img': '/data/user/0/app/inbox_images/pic.jpg',
        'at': 1,
      })!;
      expect(item.openUri, isNull);
      expect(item.imageFileName, 'pic.jpg');
    });

    test('فلترة: أرشيف ومفضلة وبحث عربي', () {
      final items = [
        const InboxItem(
            id: 'a',
            kind: InboxKind.text,
            title: 'وصفة',
            body: 'مكونات الكعكة',
            createdAtMs: 10),
        const InboxItem(
            id: 'b',
            kind: InboxKind.link,
            title: 'مقال',
            body: 'https://example.com',
            favorite: true,
            createdAtMs: 5),
        const InboxItem(
            id: 'c',
            kind: InboxKind.text,
            title: 'قديم',
            body: 'منتهي',
            archived: true,
            createdAtMs: 20),
      ];
      expect(filterInboxItems(items).map((i) => i.id), ['b', 'a']);
      expect(
          filterInboxItems(items, filter: InboxFilter.archived).single.id, 'c');
      expect(filterInboxItems(items, query: 'كعكه').single.id, 'a');
    });
  });

  group('مخزن ومنع تكرار ونسخة احتياطية', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('مشاركة مكررة لا تُحفظ مرتين والمؤرشف يعود', () async {
      final item =
          inboxItemFromText('https://example.com/a', id: 'i1', createdAtMs: 1)!;
      final (_, firstExisted) = await ShareInboxStore.add(item);
      expect(firstExisted, isFalse);
      final again =
          inboxItemFromText('https://example.com/a', id: 'i2', createdAtMs: 2)!;
      final (kept, existed) = await ShareInboxStore.add(again);
      expect(existed, isTrue);
      expect(kept.id, 'i1');
      await ShareInboxStore.upsert(kept.copyWith(archived: true));
      final (revived, _) = await ShareInboxStore.add(again);
      expect(revived.archived, isFalse);
      expect((await ShareInboxStore.load()).length, 1);
    });

    test('قرار النسخة: بيانات الماسح والصندوق تدخل، بلا مسارات', () async {
      final prefs = await SharedPreferences.getInstance();
      await ScannerStore.save([
        const ScanDocument(
            id: 's1',
            title: 'عقد',
            pageCount: 2,
            createdAtMs: 1,
            pdfFileName: 'contract.pdf'),
      ]);
      await ShareInboxStore.save([
        const InboxItem(
            id: 'i1',
            kind: InboxKind.link,
            title: 'مقال',
            body: 'https://example.com',
            openUri: 'https://example.com',
            createdAtMs: 1),
      ]);
      expect(isBackupSecretKey(ScannerStore.prefsKey), isFalse);
      expect(isBackupSecretKey(ShareInboxStore.prefsKey), isFalse);
      final snapshot = backupSnapshotPrefs(prefs);
      expect(snapshot[ScannerStore.prefsKey], isNotNull);
      expect(snapshot[ShareInboxStore.prefsKey], isNotNull);
      final encoded = jsonEncode(snapshot);
      expect(encoded, isNot(contains('/storage/')));
      expect(encoded, isNot(contains('/data/user/')));
    });
  });

  group('سجل المزيد والبحث', () {
    test('الركنان مسجلان ويُبحثان بالعربية والإنجليزية', () {
      final scanner = MoreRegistry.byId('document_scanner');
      final inbox = MoreRegistry.byId('share_inbox');
      expect(scanner, isNotNull);
      expect(inbox, isNotNull);
      expect(scanner!.matches('ماسح'), isTrue);
      expect(scanner.matches('scanner'), isTrue);
      expect(inbox!.matches('صندوق'), isTrue);
      expect(inbox.matches('inbox'), isTrue);
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(scanner.titleFor(ar), isNot(scanner.titleFor(en)));
      expect(inbox.titleFor(ar), isNot(inbox.titleFor(en)));
    });
  });

  group('ودجت الشاشتين', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Widget wrap(Widget child, Locale locale) => MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: child,
        );

    testWidgets('الماسح: حدود صادقة وحالة فارغة بالعربية والإنجليزية',
        (tester) async {
      await tester
          .pumpWidget(wrap(const DocumentScannerScreen(), const Locale('ar')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('بلا استخراج نص'), findsOneWidget);
      expect(find.text('لا مستندات بعد'), findsOneWidget);

      await tester
          .pumpWidget(wrap(const DocumentScannerScreen(), const Locale('en')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('no text extraction'), findsOneWidget);
      expect(find.text('No documents yet'), findsOneWidget);
    });

    testWidgets('الصندوق: لا جلب روابط وحالة فارغة', (tester) async {
      await tester
          .pumpWidget(wrap(const ShareInboxScreen(), const Locale('ar')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('لا نجلب محتوى الروابط'), findsOneWidget);
      expect(find.text('الصندوق فارغ'), findsOneWidget);
    });
  });
}
