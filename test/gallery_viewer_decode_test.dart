import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/viewer_decode_logic.dart';

/// GAL-06: عارض المعرض كان يفك الصورة الأصلية كاملة
/// (`Image.file` بلا سقف في media_viewer_zoom_page.dart) ومعها
/// الجيران الذين يبنيهم PageView، فصورة ضخمة واحدة قد تستهلك
/// مئات الميغابايت وتقتل التطبيق (OOM). الإصلاح: فك بمقاس
/// الشاشة للعرض والجيران، وترقية طبقة الفك مع التكبير الفعلي
/// بسقف بكسلات/أبعاد صلب، بلا فقد حدة عند التكبير المعتاد.
void main() {
  // شاشة هاتف نموذجية بالبكسل الفيزيائي.
  const vw = 1080.0;
  const vh = 2400.0;

  ({int width, int height}) size({
    int sw = 12000,
    int sh = 9000,
    double scale = 1,
    bool active = true,
  }) => viewerDecodeSize(
    sourceWidth: sw,
    sourceHeight: sh,
    viewportWidthPx: vw,
    viewportHeightPx: vh,
    zoomScale: scale,
    isActivePage: active,
  );

  test('صورة ضخمة عند العرض: فك بمقاس الشاشة لا الأصل كاملًا', () {
    final s = size();
    expect(s.width, 1080);
    expect(s.height, 810);
    // 108 ميغابكسل أصلًا صارت أقل من ميغابكسل واحد مفكوكًا.
    expect(s.width * s.height, lessThan(12000 * 9000 ~/ 50));
  });

  test('الجار لا يترقى أبدًا مهما كانت حالة تكبيره المحفوظة', () {
    final neighbor = size(scale: 6, active: false);
    final base = size();
    expect(neighbor, base);
  });

  test('تكبير النقرة المزدوجة (2.6) يفك بحدة كاملة لا أقل', () {
    final s = size(scale: 2.6);
    // العرض المعروض عند 2.6 هو 1080*2.6؛ الفك لا يقل عنه.
    expect(s.width, greaterThanOrEqualTo((vw * 2.6).ceil()));
    expect(s.height, greaterThanOrEqualTo((810 * 2.6).ceil()));
  });

  test('أقصى تكبير (6) لصورة ضخمة: ترقية حقيقية بسقف صلب', () {
    final s = size(scale: 6);
    final tier4 = size(scale: 4);
    expect(s.width, greaterThan(tier4.width));
    expect(s.width * s.height, lessThanOrEqualTo(viewerDecodeMaxPixels));
    expect(s.width, lessThanOrEqualTo(viewerDecodeMaxDimension));
    expect(s.height, lessThanOrEqualTo(viewerDecodeMaxDimension));
  });

  test('صورة صغيرة لا تُكبَّر فكًّا فوق أصلها', () {
    expect(size(sw: 800, sh: 600, scale: 6), (width: 800, height: 600));
  });

  test('لقطة شاشة طويلة جدًا تُسقَّف بالارتفاع عند العرض', () {
    final s = size(sw: 1080, sh: 20000);
    expect(s.height, 2400);
    expect(s.width, lessThan(200));
  });

  test('أبعاد أصل مجهولة: صندوق الشاشة مسقوفًا بالبكسلات أيضًا', () {
    final base = size(sw: 0, sh: 0);
    expect(base.width, 1080);
    expect(base.height, 2400);
    final zoomed = size(sw: 0, sh: 0, scale: 6);
    expect(
      zoomed.width * zoomed.height,
      lessThanOrEqualTo(viewerDecodeMaxPixels),
    );
  });

  test('طبقات التكبير درجات ثابتة لا فك مع كل إطار قرص', () {
    expect(viewerZoomDecodeTier(1), 1);
    expect(viewerZoomDecodeTier(1.02), 1);
    expect(viewerZoomDecodeTier(1.2), 1.5);
    expect(viewerZoomDecodeTier(2.6), 3);
    expect(viewerZoomDecodeTier(6), 6);
    expect(viewerZoomDecodeTier(99), 6);
  });

  test('عقد العارض: فك مسقوف بترقية، والجار يعرف أنه غير نشط', () {
    final zoom = File('lib/features/media/media_viewer_zoom_page.dart')
        .readAsStringSync();
    expect(zoom, contains('viewerDecodeSize'));
    expect(zoom, contains('ResizeImage'));
    expect(
      zoom,
      isNot(contains('Image.file(')),
      reason: 'Image.file بلا سقف يفك الأصل كاملًا (GAL-06)',
    );
    final screen = File('lib/features/media/media_viewer_screen.dart')
        .readAsStringSync();
    expect(screen, contains('isActivePage: index == _currentIndex'));
  });
}
