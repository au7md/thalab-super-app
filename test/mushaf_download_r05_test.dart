// R-05 (P3): تنزيل المصحف بلا إلغاء/حجم/مساحة وحالة تختفي.
// إلغاء حقيقي من المحرك (الجاري والمُنتظِر في الطابور)، حجم
// تقريبي معلن قبل البدء، بوابة مساحة حرة قبل أي تنزيل، وحالة
// محفوظة في المحرك لا تموت بإغلاق اللوحة أو مغادرة الشاشة.

// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/features/rafiq/quran_screen.dart';

import 'support/screen_harness.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String path;
  _FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

Directory _emptyDocs() {
  final dir = Directory.systemTemp.createTempSync('thalab_r05_test_');
  final original = PathProviderPlatform.instance;
  PathProviderPlatform.instance = _FakePathProvider(dir.path);
  addTearDown(() {
    PathProviderPlatform.instance = original;
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });
  return dir;
}

void main() {
  setUpAll(loadFonts);

  group('حجم تقريبي وبوابة مساحة', () {
    test('الحجم يتناسب مع الصفحات الناقصة وصفر لصفر', () {
      expect(mushafApproxDownloadBytes(0), 0);
      expect(mushafApproxDownloadBytes(-3), 0);
      expect(
        mushafApproxDownloadBytes(604),
        mushafApproxDownloadBytes(302) * 2,
      );
      final fullDownload = mushafApproxDownloadBytes(604);
      final onePageRange = mushafApproxDownloadBytes(1);
      expect(fullDownload, kMushafFullDownloadBytes);
      expect(fullDownload, 88916808);
      expect(onePageRange, (88916808 / 604).round());
      expect(onePageRange / fullDownload, lessThan(0.002));
      // الحجم الحقيقي الكلي 84.8 م.ب، لا التقدير المضخم 177.
      final fullMb = mushafApproxDownloadBytes(604) / (1024 * 1024);
      expect(fullMb, closeTo(84.8, 0.1));
      expect(fullMb, lessThan(100));
      // جزء واحد (~20 صفحة) مرحلة خفيفة بضعة ميجا فقط.
      expect(mushafApproxDownloadBytes(20) / (1024 * 1024), lessThan(3));
    });

    test('مساحة مجهولة لا تمنع، وناقصة تمنع، وكافية بهامشها تمر', () {
      final need = mushafApproxDownloadBytes(604);
      expect(mushafDownloadFits(null, need), isTrue);
      expect(mushafDownloadFits(need - 1, need), isFalse);
      // التقريبي وحده لا يكفي: هامش أمان 10% فوقه قبل البدء.
      expect(mushafDownloadFits(need, need), isFalse);
      expect(
        mushafDownloadFits(mushafDownloadRequiredBytes(need), need),
        isTrue,
      );
      expect(mushafDownloadFits(0, 0), isTrue);
    });
  });

  group('إلغاء المحرك', () {
    test('نتيجة ملغاة ليست مكتملة ولا فشل شبكة', () {
      const cancelled = MushafDownloadResult(
        fromPage: 1,
        toPage: 604,
        downloaded: 10,
        missing: 594,
        cancelled: true,
      );
      expect(cancelled.complete, isFalse);
      const normal = MushafDownloadResult(
        fromPage: 1,
        toPage: 604,
        downloaded: 604,
        missing: 0,
      );
      expect(normal.cancelled, isFalse);
      expect(normal.insufficientSpace, isFalse);
    });

    test('إلغاء أثناء الجولة يوقفها ويُبقي حالة صادقة', () async {
      _emptyDocs();
      final run = MushafDownloadEngine.downloadRange(fromPage: 1, toPage: 604);
      // الشبكة في الاختبار محاكاة فاشلة سريعة؛ الإلغاء يجب أن
      // يقطع قبل استنفاد محاولات الصفحات الأولى وإعاداتها.
      await Future<void>.delayed(const Duration(milliseconds: 150));
      MushafDownloadEngine.cancelDownloads();
      final result = await run.timeout(const Duration(seconds: 20));
      expect(result.cancelled, isTrue);
      expect(result.complete, isFalse);
      expect(result.downloaded + result.missing, 604);
      expect(MushafDownloadEngine.isDownloading, isFalse);
      // الحالة محفوظة في المحرك بعد انتهاء الجولة: لا تختفي
      // بإغلاق اللوحة التي بدأت التنزيل.
      final status = MushafDownloadEngine.status.value;
      expect(status, isNotNull);
      expect(status!.running, isFalse);
      expect(status.result?.cancelled, isTrue);
    });

    test('طلب مُنتظِر في الطابور يُلغى ولا يبدأ بعده تنزيل جديد', () async {
      _emptyDocs();
      final first = MushafDownloadEngine.downloadRange(
        fromPage: 1,
        toPage: 604,
      );
      final queued = MushafDownloadEngine.downloadRange(
        fromPage: 1,
        toPage: 20,
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      MushafDownloadEngine.cancelDownloads();
      final queuedResult = await queued.timeout(const Duration(seconds: 20));
      expect(queuedResult.cancelled, isTrue);
      expect(queuedResult.downloaded, 0);
      expect(queuedResult.missing, 20);
      final firstResult = await first.timeout(const Duration(seconds: 20));
      expect(firstResult.cancelled, isTrue);
    });
  });

  testWidgets('بطاقة التنزيل: حجم تقريبي وزر إلغاء أثناء الجولة', (
    tester,
  ) async {
    _emptyDocs();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'quran_last_page': 1,
      'mushaf_offline_downloaded': false,
      'mushaf_asked_offline_download': true,
      'mushaf_legacy_png_cleared': true,
    });
    var started = false;
    Future<MushafDownloadResult> hanging({
      void Function(int, int)? onProgress,
    }) {
      started = true;
      onProgress?.call(3, 604);
      // جولة لا تنتهي أثناء الاختبار: زر الإلغاء يجب أن يظهر
      // ما دامت البطاقة مشغولة، لا بعد انتهائها.
      return Completer<MushafDownloadResult>().future;
    }

    await renderScreen(
      tester,
      QuranPageReaderScreen(initialPage: 1, onDownloadAllRequested: hanging),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.byKey(const Key('mushaf_more_lines')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const Key('mushaf_download_card')), findsOneWidget);
    // الحجم التقريبي معلن قبل الضغط، لا مفاجأة بعد البدء.
    expect(
      find.byKey(const Key('mushaf_download_approx_size')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('mushaf_download_cancel')), findsNothing);

    await tester.tap(find.byKey(const Key('mushaf_download_full')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(started, isTrue);
    expect(find.byKey(const Key('mushaf_download_cancel')), findsOneWidget);
    await tester.tap(find.byKey(const Key('mushaf_download_cancel')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    await unmountScreen(tester);
  });
}
