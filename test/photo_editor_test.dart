// محرر الصور: منطق نقي (حالة/سجل تراجع/قص/خطة حفظ) + ويدجت الشاشة.
// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as imglib;

import 'package:thalab_app/features/media/photo_editor_logic.dart';
import 'package:thalab_app/features/media/photo_editor_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('مصفوفات الألوان', () {
    test('الهوية والفلتر الأصلي لا يغيّران شيئًا', () {
      expect(filterMatrix(0), identityMatrix());
      expect(const PhotoEditState().matrix, identityMatrix());
    });

    test('ضرب المصفوفات: b أولًا ثم a', () {
      // سطوع +0.1 ثم تباين 2: الإزاحة = 2*(0.1*255) + 128*(1-2)
      final m = multiplyMatrix(contrastMatrix(2), brightnessMatrix(0.1));
      expect(m[0], 2);
      expect(m[4], closeTo(2 * 25.5 - 128, 1e-9));
    });

    test('أبيض وأسود: تشبع صفر داخل الفلتر', () {
      final m = filterMatrix(4);
      // صفوف RGB متساوية المعاملات (رمادي) عدا الإزاحة المشتركة
      expect(m[0], closeTo(m[5], 1e-9));
      expect(m[1], closeTo(m[6], 1e-9));
    });

    test('مصفغّرة الفلتر تشمل بقية التعديلات', () {
      const s = PhotoEditState(brightness: 0.2);
      expect(s.matrixWithFilter(0), isNot(identityMatrix()));
      expect(s.matrixWithFilter(0)[4], closeTo(0.2 * 255, 1e-9));
    });
  });

  group('حالة التعديل', () {
    test('الابتدائية غير متسخة، وأي تعديل يجعلها متسخة', () {
      expect(PhotoEditState.initial.isDirty, isFalse);
      expect(const PhotoEditState(flip: true).isDirty, isTrue);
      expect(const PhotoEditState(filterIdx: 3).isDirty, isTrue);
    });

    test('اختيار نسبة قص وحده لا يجعل الصورة معدَّلة', () {
      const s = PhotoEditState(aspectIdx: 1);
      expect(s.isDirty, isFalse);
    });

    test('التحسين التلقائي من إحصاءات الصورة لا إعداد ثابت', () {
      final dark = autoEnhanceValues(
        meanLuminance: 0.2,
        luminanceStdDev: 0.08,
        colorfulness: 0.1,
      );
      expect(dark.brightness, greaterThan(0));
      expect(dark.contrast, greaterThan(1));
      final bright = autoEnhanceValues(
        meanLuminance: 0.85,
        luminanceStdDev: 0.3,
        colorfulness: 0.8,
      );
      expect(bright.brightness, lessThan(0));
      expect(bright.saturation, lessThan(dark.saturation));
    });

    test('التصاق المنزلق بمحايده', () {
      expect(snapNeutral(0.015, 0, 0.02), 0);
      expect(snapNeutral(0.05, 0, 0.02), 0.05);
      expect(snapNeutral(0.99, 1, 0.02), 1);
    });

    test('نسبة أصلية وأكبر قص مركزي', () {
      const img = Size(400, 200);
      final s = PhotoEditState.initial.withAspect(2, img); // 1:1
      expect(s.crop.width, closeTo(0.5, 1e-9));
      expect(s.crop.height, closeTo(1, 1e-9));
      expect(s.crop.center, const Offset(0.5, 0.5));
    });

    test('اختيار «حر» لا يمحو القص الحالي', () {
      const s = PhotoEditState(
        aspectIdx: 2,
        crop: Rect.fromLTWH(0.25, 0, 0.5, 1),
      );
      final free = s.withAspect(0, const Size(400, 200));
      expect(free.crop, s.crop);
      expect(free.aspectIdx, 0);
    });

    test('تبديل نسبة القص يحفظ مركز القص الحالي لا يعيد توسيطه', () {
      const s = PhotoEditState(crop: Rect.fromLTWH(0.05, 0.1, 0.4, 0.4));
      final next = s.withAspect(2, const Size(400, 400)); // 1:1
      expect(next.crop.center.dx, closeTo(0.25, 1e-9));
      expect(next.crop.center.dy, closeTo(0.3, 1e-9));
      expect(next.crop.width, closeTo(next.crop.height, 1e-9));
    });

    test('شدة الفلتر تخلط بين الأصلي والفلتر الكامل', () {
      const zero = PhotoEditState(filterIdx: 4, filterStrength: 0);
      const full = PhotoEditState(filterIdx: 4, filterStrength: 1);
      expect(zero.matrix, identityMatrix());
      for (var i = 0; i < 20; i++) {
        expect(full.matrix[i], closeTo(filterMatrix(4)[i], 1e-9));
      }
      expect(const PhotoEditState(filterIdx: 4).filterStrength, 0.8);
    });

    test('التدوير الربعي يحافظ على منطقة القص', () {
      const s = PhotoEditState(crop: Rect.fromLTWH(0.1, 0.2, 0.3, 0.4));
      final cw = s.rotated(1, const Size(400, 200));
      expect(cw.quarter, 1);
      // (x,y) ← (1-y, x): L=1-0.6, T=0.1, R=1-0.2, B=0.4
      expect(cw.crop.left, closeTo(0.4, 1e-9));
      expect(cw.crop.top, closeTo(0.1, 1e-9));
      expect(cw.crop.right, closeTo(0.8, 1e-9));
      expect(cw.crop.bottom, closeTo(0.4, 1e-9));
      // أربع خطوات تعيد كل شيء
      var back = s;
      for (var i = 0; i < 4; i++) {
        back = back.rotated(1, const Size(400, 200));
      }
      expect(back.quarter, s.quarter);
      expect(back.crop.left, closeTo(s.crop.left, 1e-9));
      expect(back.crop.top, closeTo(s.crop.top, 1e-9));
      expect(back.crop.right, closeTo(s.crop.right, 1e-9));
      expect(back.crop.bottom, closeTo(s.crop.bottom, 1e-9));
      // وعكس عقارب الساعة يعكس معها
      final roundTrip = s
          .rotated(-1, const Size(400, 200))
          .rotated(1, const Size(400, 200));
      expect(roundTrip.quarter, s.quarter);
      expect(roundTrip.crop.left, closeTo(s.crop.left, 1e-9));
      expect(roundTrip.crop.bottom, closeTo(s.crop.bottom, 1e-9));
    });

    test('إطار التدوير الفردي يبدّل الأبعاد', () {
      expect(
        const PhotoEditState(quarter: 1).frameSize(const Size(400, 200)),
        const Size(200, 400),
      );
      expect(
        const PhotoEditState(quarter: 2).frameSize(const Size(400, 200)),
        const Size(400, 200),
      );
    });
  });

  group('سجل التراجع/الإعادة', () {
    test('التزام وتراجع وإعادة، والالتزام الجديد يمحو ذيل الإعادة', () {
      final h = PhotoEditHistory();
      expect(h.canUndo, isFalse);
      h.commit(const PhotoEditState(flip: true));
      h.commit(const PhotoEditState(flip: true, filterIdx: 2));
      expect(h.current.filterIdx, 2);
      expect(h.undo()!.filterIdx, 0);
      expect(h.canRedo, isTrue);
      h.commit(const PhotoEditState(brightness: 0.1));
      expect(h.canRedo, isFalse);
      expect(h.undo()!.flip, isTrue);
      expect(h.undo(), PhotoEditState.initial);
      expect(h.undo(), isNull);
    });

    test('التزام الحالة نفسها لا يضيف خطوة', () {
      final h = PhotoEditHistory();
      h.commit(PhotoEditState.initial);
      expect(h.length, 1);
      h.commit(const PhotoEditState(flip: true));
      h.commit(const PhotoEditState(flip: true));
      expect(h.length, 2);
    });

    test('السقف يحمي الذاكرة ويُبقي الأحدث', () {
      final h = PhotoEditHistory();
      for (var i = 1; i <= 80; i++) {
        h.commit(PhotoEditState(brightness: i / 1000));
      }
      expect(h.length, PhotoEditHistory.maxStates);
      expect(h.current.brightness, closeTo(0.08, 1e-9));
      expect(h.canUndo, isTrue);
    });
  });

  group('هندسة القص', () {
    const bounds = Size(400, 300);

    test('تحجيم حر يحترم الحدود والحد الأدنى', () {
      final r = resizeCropRect(
        const Rect.fromLTWH(100, 100, 100, 100),
        1,
        1,
        const Offset(500, 500),
        bounds,
        null,
      );
      expect(r.right, 400);
      expect(r.bottom, 300);
      final tiny = resizeCropRect(
        const Rect.fromLTWH(100, 100, 100, 100),
        -1,
        -1,
        const Offset(500, 500),
        bounds,
        null,
      );
      expect(tiny.width, greaterThanOrEqualTo(48));
      expect(tiny.height, greaterThanOrEqualTo(48));
    });

    test('مع نسبة ثابتة: السحب الخارج يُقلَّص لا يُرفض (لا علوق)', () {
      // مستطيل 1:1 قرب الحافة اليمنى، سحب كبير للخارج من الركن
      const start = Rect.fromLTWH(250, 50, 100, 100);
      final r = resizeCropRect(start, 1, 1, const Offset(200, 0), bounds, 1);
      expect(r, isNot(start));
      expect(r.width / r.height, closeTo(1, 1e-9));
      expect(r.right, lessThanOrEqualTo(bounds.width + 0.001));
      expect(r.bottom, lessThanOrEqualTo(bounds.height + 0.001));
      expect(r.left, start.left); // المرساة ثابتة
      expect(r.top, start.top);
    });

    test('مقبض حافة مع نسبة يبقي المركز', () {
      const start = Rect.fromLTWH(100, 100, 200, 100); // 2:1
      final r = resizeCropRect(start, 1, 0, const Offset(40, 0), bounds, 2);
      expect(r.width / r.height, closeTo(2, 1e-9));
      expect(r.center.dy, closeTo(start.center.dy, 1e-9));
    });

    test('نسبة ثابتة: السحب للداخل يقف عند الحد الأدنى لا يعلق', () {
      const start = Rect.fromLTWH(100, 100, 100, 100);
      final r = resizeCropRect(
        start,
        1,
        1,
        const Offset(-500, -500),
        bounds,
        1,
      );
      expect(r, isNot(start));
      expect(r.width, closeTo(48, 1e-9));
      expect(r.height, closeTo(48, 1e-9));
      expect(r.left, start.left);
      expect(r.top, start.top);
    });

    test('نسبة ثابتة: سحب الركن عموديًا وحده يحرّك الحجم', () {
      const start = Rect.fromLTWH(100, 50, 100, 100);
      final r = resizeCropRect(start, 1, 1, const Offset(0, 40), bounds, 1);
      expect(r.height, closeTo(140, 1e-9));
      expect(r.width, closeTo(140, 1e-9));
    });

    test('تكبير غطاء التدوير الدقيق: صيغة المحورين', () {
      expect(fineAngleCoverScale(const Size(400, 200), 0), 1);
      // مربع 45° يحتاج √2، وعريض 10° يحكمه محور الارتفاع
      expect(
        fineAngleCoverScale(const Size(100, 100), 45),
        closeTo(1.41421356, 1e-6),
      );
      const th = 10 * 3.141592653589793 / 180;
      expect(
        fineAngleCoverScale(const Size(400, 200), 10),
        closeTo(0.98480775 + 2 * 0.17364818, 1e-6),
      );
      expect(
        fineAngleCoverScale(const Size(200, 400), -10),
        closeTo(fineAngleCoverScale(const Size(400, 200), 10), 1e-9),
      );
      expect(th, greaterThan(0)); // الزاوية بالدرجات لا الراديان
    });

    test('التحريك محصور داخل الحدود', () {
      final r = moveCropRect(
        const Rect.fromLTWH(100, 100, 100, 100),
        const Offset(-500, 500),
        bounds,
      );
      expect(r.left, 0);
      expect(r.bottom, 300);
    });

    test('بكسل القص والإخراج', () {
      const s = PhotoEditState(crop: Rect.fromLTWH(0.25, 0, 0.5, 1));
      final out = cropPixels(s, const Size(400, 200));
      expect(out.width, 200);
      expect(out.height, 200);
      expect(out.cropPx.left, 100);
    });
  });

  group('خطة الحفظ الصادقة', () {
    PhotoSavePlan plan(
      String path, {
      bool dirty = true,
      Size size = const Size(1000, 800),
      PhotoSourceTraits traits = const PhotoSourceTraits(),
    }) => PhotoSavePlan.forSave(
      sourcePath: path,
      dirty: dirty,
      originalSize: size,
      maxSide: 4096,
      traits: traits,
    );

    test('PNG يبقى PNG بشفافيته', () {
      final p = plan('/x/a.PNG');
      expect(p.extension, 'png');
      expect(p.formatChanged, isFalse);
      expect(p.flattenOnWhite, isFalse);
    });

    test('JPEG يبقى JPEG، وWebP يتحول معلنًا ويُسطَّح على أبيض', () {
      expect(plan('/x/a.jpg').formatChanged, isFalse);
      final webp = plan('/x/a.webp');
      expect(webp.extension, 'jpg');
      expect(webp.formatChanged, isTrue);
      expect(webp.flattenOnWhite, isTrue);
    });

    test('بلا تعديلات يلزم تأكيد، والكبيرة تُعلن مصغّرة', () {
      expect(plan('/x/a.jpg', dirty: false).needsNoChangeConfirm, isTrue);
      expect(plan('/x/a.jpg').needsNoChangeConfirm, isFalse);
      expect(plan('/x/a.jpg', size: const Size(6000, 4000)).downscaled, isTrue);
    });

    test('GAL-07: مربعة داخل سقف الضلع لكن فوق سقف البكسلات تُعلن مصغّرة', () {
      // 4096×4096 = 16.8MP: الضلع داخل السقف لكن الذاكرة ضخمة.
      expect(plan('/x/a.jpg', size: const Size(4096, 4096)).downscaled, isTrue);
      // صورة هاتف معتادة 12MP لا تُصغَّر ولا تُعلن مصغّرة.
      expect(
        plan('/x/a.jpg', size: const Size(4000, 3000)).downscaled,
        isFalse,
      );
    });

    // GAL-08: التسطيح/نزع EXIF كان صامتًا عند الحفظ المعدَّل.
    test('حفظ عادي بلا سمات فقد لا يزعج بتحذير', () {
      final p = plan('/x/a.jpg');
      expect(p.needsLossyConfirm, isFalse);
      expect(p.losesAnimation, isFalse);
      expect(p.flattensTransparency, isFalse);
      expect(p.stripsMetadata, isFalse);
      // PNG شفاف ثابت بلا بيانات: الشفافية محفوظة فلا فقد يُحذَّر منه.
      final png = plan(
        '/x/a.png',
        traits: const PhotoSourceTraits(hasTransparency: true),
      );
      expect(png.flattensTransparency, isFalse);
      expect(png.needsLossyConfirm, isFalse);
    });

    test('EXIF في JPEG يلزم تحذيرًا قبل الحفظ المعدَّل', () {
      final jpeg = [
        0xFF, 0xD8, // SOI
        0xFF, 0xE1, 0x00, 0x10, // APP1 بطول 16
        ...'Exif\x00\x00GPSDATA!'.codeUnits,
        0xFF, 0xDA, // SOS: بعده بيانات مضغوطة لا تُمسح
      ];
      final traits = probePhotoSourceTraits(jpeg);
      expect(traits.hasMetadata, isTrue);
      final p = plan('/x/a.jpg', traits: traits);
      expect(p.stripsMetadata, isTrue);
      expect(p.needsLossyConfirm, isTrue);
      // JPEG بلا APP1/EXIF لا يُتَّهم ببيانات ليست فيه.
      expect(
        probePhotoSourceTraits([0xFF, 0xD8, 0xFF, 0xDA]).hasMetadata,
        isFalse,
      );
    });

    test('PNG متحركة ذات EXIF: حركة وبيانات تضيعان، شفافية تبقى', () {
      List<int> chunk(String type, List<int> data) => [
        (data.length >> 24) & 0xFF,
        (data.length >> 16) & 0xFF,
        (data.length >> 8) & 0xFF,
        data.length & 0xFF,
        ...type.codeUnits,
        ...data,
        0, 0, 0, 0, // CRC لا يقرأه الفحص
      ];
      final png = [
        137, 80, 78, 71, 13, 10, 26, 10,
        // IHDR: عرض/ارتفاع ثم عمق 8 ونوع لون 6 (RGBA شفاف)
        ...chunk('IHDR', [0, 0, 0, 2, 0, 0, 0, 2, 8, 6, 0, 0, 0]),
        ...chunk('acTL', [0, 0, 0, 3, 0, 0, 0, 0]),
        ...chunk('eXIf', [73, 73, 42, 0]),
        ...chunk('IDAT', [0]),
      ];
      final traits = probePhotoSourceTraits(png);
      expect(traits.isAnimated, isTrue);
      expect(traits.hasTransparency, isTrue);
      expect(traits.hasMetadata, isTrue);
      final p = plan('/x/a.png', traits: traits);
      expect(p.losesAnimation, isTrue);
      expect(p.stripsMetadata, isTrue);
      expect(p.flattensTransparency, isFalse);
      expect(p.needsLossyConfirm, isTrue);
    });

    test('WebP متحركة شفافة ذات EXIF تُسطَّح إلى JPEG ثابت', () {
      List<int> chunk(String type, List<int> data) => [
        ...type.codeUnits,
        data.length & 0xFF,
        (data.length >> 8) & 0xFF,
        (data.length >> 16) & 0xFF,
        (data.length >> 24) & 0xFF,
        ...data,
        if (data.length.isOdd) 0,
      ];
      // VP8X: بايت أعلام فيه EXIF(0x08)|Alpha(0x10)|Animation(0x02)
      final body = [
        ...'WEBP'.codeUnits,
        ...chunk('VP8X', [0x1A, 0, 0, 0, 1, 0, 0, 1, 0, 0]),
        ...chunk('EXIF', [73, 73, 42, 0]),
      ];
      final webp = [
        ...'RIFF'.codeUnits,
        body.length & 0xFF,
        (body.length >> 8) & 0xFF,
        0,
        0,
        ...body,
      ];
      final traits = probePhotoSourceTraits(webp);
      expect(traits.isAnimated, isTrue);
      expect(traits.hasTransparency, isTrue);
      expect(traits.hasMetadata, isTrue);
      final p = plan('/x/a.webp', traits: traits);
      expect(p.losesAnimation, isTrue);
      expect(p.flattensTransparency, isTrue);
      expect(p.stripsMetadata, isTrue);
      expect(p.needsLossyConfirm, isTrue);
    });

    test('GIF متحركة شفافة وHEIC ذات EXIF يلزمان تحذيرًا', () {
      final gif = [
        ...'GIF89a'.codeUnits,
        2, 0, 2, 0, 0, 0, 0, // LSD بلا جدول ألوان عام
        0x21, 0xFF, 11, ...'NETSCAPE2.0'.codeUnits, 3, 1, 0, 0, 0,
        0x21, 0xF9, 4, 0x01, 10, 0, 0, 0, // GCE بعلم شفافية
        0x3B,
      ];
      final gifTraits = probePhotoSourceTraits(gif);
      expect(gifTraits.isAnimated, isTrue);
      expect(gifTraits.hasTransparency, isTrue);
      expect(plan('/x/a.gif', traits: gifTraits).needsLossyConfirm, isTrue);

      // HEIC: صندوق ftyp بعلامة heic ثم عنصر Exif في meta.
      final heic = [
        0,
        0,
        0,
        24,
        ...'ftyp'.codeUnits,
        ...'heic'.codeUnits,
        0,
        0,
        0,
        0,
        ...'heic'.codeUnits,
        ...'mif1'.codeUnits,
        0,
        0,
        0,
        16,
        ...'Exif'.codeUnits,
        0,
        0,
        0,
        0,
        73,
        73,
        42,
        0,
      ];
      final heicTraits = probePhotoSourceTraits(heic);
      expect(heicTraits.hasMetadata, isTrue);
      final p = plan('/x/a.heic', traits: heicTraits);
      expect(p.formatChanged, isTrue);
      expect(p.stripsMetadata, isTrue);
      expect(p.needsLossyConfirm, isTrue);
      // HEIC بلا EXIF مكشوف ما تزال صيغته تتغير إلى JPEG معلنًا قبلها.
      expect(plan('/x/a.heic').needsLossyConfirm, isTrue);
    });
  });

  group('GAL-07: سقف بكسلات فك الترميز', () {
    test('داخل السقفين يُفك كما هو بلا تصغير', () {
      final t = editorDecodeTarget(4000, 3000);
      expect(t.width, 4000);
      expect(t.height, 3000);
      expect(t.downscaled, isFalse);
    });

    test('المربعة الضخمة تُصغَّر لسقف البكسلات مع حفظ النسبة', () {
      final t = editorDecodeTarget(4096, 4096);
      expect(t.downscaled, isTrue);
      expect(t.width, t.height);
      expect(t.width * t.height, lessThanOrEqualTo(photoEditorMaxPixels));
      expect(t.width, lessThan(4096));
    });

    test('الطويلة تُصغَّر لسقف الضلع والبكسلات معًا', () {
      final t = editorDecodeTarget(12000, 9000);
      expect(t.downscaled, isTrue);
      expect(t.width, lessThanOrEqualTo(photoEditorMaxSide));
      expect(t.height, lessThanOrEqualTo(photoEditorMaxSide));
      expect(t.width * t.height, lessThanOrEqualTo(photoEditorMaxPixels));
      expect(t.width / t.height, closeTo(4 / 3, 0.01));
    });

    test('بانوراما عريضة: الضلع وحده يحكم ولا تكبير أبدًا', () {
      final t = editorDecodeTarget(20000, 1000);
      expect(t.width, photoEditorMaxSide);
      expect(t.height, lessThan(1000));
      final small = editorDecodeTarget(800, 600);
      expect((small.width, small.height), (800, 600));
    });
  });

  group('التعليقات: رسم ونص وتمويه وممحاة', () {
    const stroke = PhotoAnnotation.stroke(
      points: [Offset(0.1, 0.2), Offset(0.5, 0.6)],
      colorValue: 0xFFFF7A1A,
      width: 0.01,
    );
    const text = PhotoAnnotation.text(
      text: 'سلام',
      center: Offset(0.25, 0.75),
      colorValue: 0xFFFFFFFF,
      fontSize: 0.07,
    );

    test('الإضافة تجعل الحالة متسخة، وغير الصالح يُرفض بلا تغيير', () {
      final s = PhotoEditState.initial.withAnnotation(stroke);
      expect(s.isDirty, isTrue);
      expect(s.annotations, [stroke]);
      expect(
        s.withAnnotation(
          const PhotoAnnotation.text(
            text: '   ',
            center: Offset(0.5, 0.5),
            colorValue: 0,
            fontSize: 0.07,
          ),
        ),
        s,
      );
      expect(
        s.withAnnotation(
          const PhotoAnnotation.blur(rect: Rect.fromLTWH(0.1, 0.1, 0.01, 0.5)),
        ),
        s,
      );
      expect(s.withoutAnnotations().isDirty, isFalse);
      expect(s.removeAnnotation(0).annotations, isEmpty);
      expect(s.removeAnnotation(9), s);
      expect(s.replaceAnnotation(0, text).annotations, [text]);
      expect(s.replaceAnnotation(9, text), s);
    });

    test('المساواة والبصمة تشملان النقاط والنص', () {
      const same = PhotoAnnotation.stroke(
        points: [Offset(0.1, 0.2), Offset(0.5, 0.6)],
        colorValue: 0xFFFF7A1A,
        width: 0.01,
      );
      expect(same, stroke);
      expect(same.hashCode, stroke.hashCode);
      expect(
        PhotoEditState.initial.withAnnotation(same),
        PhotoEditState.initial.withAnnotation(stroke),
      );
      expect(text.copyWith(text: 'أهلًا'), isNot(text));
    });

    test('تخفيف النقاط يحفظ الطرفين ويسقط المتقارب', () {
      final pts = [
        const Offset(0, 0),
        const Offset(0.0005, 0),
        const Offset(0.001, 0),
        const Offset(0.5, 0.5),
        const Offset(0.5005, 0.5),
        const Offset(1, 1),
      ];
      expect(simplifyStrokePoints(pts), [
        const Offset(0, 0),
        const Offset(0.5, 0.5),
        const Offset(1, 1),
      ]);
      expect(simplifyStrokePoints(const [Offset(0.2, 0.2)]), [
        const Offset(0.2, 0.2),
      ]);
      expect(clampNormPoint(const Offset(-1, 2)), const Offset(0, 1));
    });

    test('جامع نقاط السحب: قائمة نامية في مكانها ومسافة دنيا', () {
      final b = StrokePointsBuilder(const Offset(0, 0));
      final sameList = b.points;
      // أقرب من المسافة الدنيا: لا نمو ولا نسخ.
      expect(b.add(const Offset(0.0005, 0)), isFalse);
      expect(b.add(const Offset(0.001, 0)), isFalse);
      expect(b.points, [const Offset(0, 0)]);
      // أبعد منها: تُضاف في نفس القائمة بعينها (لا قائمة جديدة).
      expect(b.add(const Offset(0.5, 0.5)), isTrue);
      expect(identical(b.points, sameList), isTrue);
      expect(b.points, [const Offset(0, 0), const Offset(0.5, 0.5)]);
      // آخر نقطة خام تُحفظ عند الإنهاء ولو قربت، كتخفيف ما بعد السحب.
      expect(b.add(const Offset(0.5005, 0.5)), isFalse);
      expect(b.finish(), [
        const Offset(0, 0),
        const Offset(0.5, 0.5),
        const Offset(0.5005, 0.5),
      ]);
      // إنهاء بلا حركة: نقطة واحدة كما هي.
      expect(StrokePointsBuilder(const Offset(0.2, 0.2)).finish(), [
        const Offset(0.2, 0.2),
      ]);
    });

    test('جامع النقاط + التخفيف = تخفيف كل النقاط الخام كما كان', () {
      // مسار كثيف متعرج: النتيجة الملتزمة لا تتغير عن السلوك القديم.
      final raw = <Offset>[
        for (var i = 0; i <= 2000; i++)
          Offset(i / 2000, 0.5 + (i.isEven ? 0.0004 : -0.0004)),
      ];
      final b = StrokePointsBuilder(raw.first);
      for (final p in raw.skip(1)) {
        b.add(p);
      }
      expect(simplifyStrokePoints(b.finish()), simplifyStrokePoints(raw));
      // والكثافة انهارت أثناء السحب نفسه لا عند الإفلات فقط.
      expect(b.points.length, lessThan(raw.length ~/ 2));
    });

    test('عقد التوصيل: السحب لا ينسخ قائمة النقاط كل حركة', () {
      final draw = File('lib/features/media/photo_editor_draw.dart')
          .readAsStringSync();
      expect(draw, contains('StrokePointsBuilder'));
      expect(draw, isNot(contains('[...draft.points')));
      // القائمة النامية نفسها تحتاج عدّاد مراجعة حتى يعيد الرسّام
      // الرسم رغم ثبات هوية المسودة وقائمتها.
      final painters = File('lib/features/media/photo_editor_painters.dart')
          .readAsStringSync();
      expect(painters, contains('draftRevision'));
    });

    test('مستطيل التمويه: معكوس السحب صالح، والضئيل مرفوض', () {
      expect(
        normalizedBlurRect(const Offset(0.8, 0.7), const Offset(0.2, 0.3)),
        const Rect.fromLTRB(0.2, 0.3, 0.8, 0.7),
      );
      expect(
        normalizedBlurRect(const Offset(0.5, 0.5), const Offset(0.51, 0.9)),
        isNull,
      );
      expect(
        normalizedBlurRect(const Offset(-1, -1), const Offset(2, 2)),
        const Rect.fromLTRB(0, 0, 1, 1),
      );
    });

    test('اتجاه النص وإصابة النص الأعلى رسمًا', () {
      expect(annotationTextIsRtl('سلام'), isTrue);
      expect(annotationTextIsRtl('123 سلام'), isTrue);
      expect(annotationTextIsRtl('Hello سلام'), isFalse);
      expect(annotationTextIsRtl('123'), isFalse);
      const top = PhotoAnnotation.text(
        text: 'فوق',
        center: Offset(0.5, 0.5),
        colorValue: 0,
        fontSize: 0.07,
      );
      const under = PhotoAnnotation.text(
        text: 'تحت',
        center: Offset(0.5, 0.5),
        colorValue: 0,
        fontSize: 0.07,
      );
      expect(
        hitTextAnnotation([under, stroke, top], const Offset(0.52, 0.5), 0.05),
        2,
      );
      expect(hitTextAnnotation([under], const Offset(0.9, 0.9), 0.05), isNull);
    });

    test('التدوير الربعي ينقل التعليقات ويعيد ضبط حجمها النسبي', () {
      const size = Size(200, 100);
      final s = PhotoEditState.initial
          .withAnnotation(stroke)
          .withAnnotation(text)
          .withAnnotation(
            const PhotoAnnotation.blur(rect: Rect.fromLTRB(0.1, 0.2, 0.4, 0.6)),
          );
      final r = s.rotated(1, size);
      // (x,y) ← (1-y,x)، وعرض الإطار 200←100 فالحجم النسبي يتضاعف
      // ليبقى السمك وحجم الخط بالبكسل كما هما.
      expect(r.annotations[0].points[0].dx, closeTo(0.8, 1e-9));
      expect(r.annotations[0].points[0].dy, closeTo(0.1, 1e-9));
      expect(r.annotations[0].points[1].dx, closeTo(0.4, 1e-9));
      expect(r.annotations[0].points[1].dy, closeTo(0.5, 1e-9));
      expect(r.annotations[0].width, closeTo(0.02, 1e-9));
      expect(r.annotations[1].center.dx, closeTo(0.25, 1e-9));
      expect(r.annotations[1].center.dy, closeTo(0.25, 1e-9));
      expect(r.annotations[1].fontSize, closeTo(0.14, 1e-9));
      expect(r.annotations[2].rect.left, closeTo(0.4, 1e-9));
      expect(r.annotations[2].rect.top, closeTo(0.1, 1e-9));
      expect(r.annotations[2].rect.right, closeTo(0.8, 1e-9));
      expect(r.annotations[2].rect.bottom, closeTo(0.4, 1e-9));
      var back = s;
      for (var i = 0; i < 4; i++) {
        back = back.rotated(1, size);
      }
      expect(back.annotations[0].points[0].dx, closeTo(0.1, 1e-9));
      expect(back.annotations[0].points[1].dy, closeTo(0.6, 1e-9));
      expect(back.annotations[0].width, closeTo(stroke.width, 1e-9));
    });

    test('القلب يعكس الإحداثيات ويبقي النص مقروءًا، ومرتان تعيدان الأصل', () {
      final s = PhotoEditState.initial.withAnnotation(text);
      final f = s.flipped();
      expect(f.flip, isTrue);
      expect(f.annotations.single.center, const Offset(0.75, 0.75));
      expect(f.annotations.single.text, 'سلام');
      expect(f.flipped(), s);
    });

    test('القلب يعكس مستطيل القص نفسه لا التعليقات فقط', () {
      const s = PhotoEditState(crop: Rect.fromLTRB(0.1, 0.2, 0.4, 0.6));
      final f = s.flipped();
      expect(f.crop.left, closeTo(0.6, 1e-9));
      expect(f.crop.right, closeTo(0.9, 1e-9));
      expect(f.crop.top, closeTo(0.2, 1e-9));
      expect(f.crop.bottom, closeTo(0.6, 1e-9));
      expect(f.flipped().crop.left, closeTo(s.crop.left, 1e-9));
      expect(f.flipped().crop.right, closeTo(s.crop.right, 1e-9));
    });

    test('التدوير مع قلب نشط يعكس اتجاه القص والتعليقات', () {
      const size = Size(400, 200);
      final s = const PhotoEditState(
        flip: true,
        crop: Rect.fromLTRB(0.1, 0.2, 0.4, 0.6),
      ).withAnnotation(stroke);
      final r = s.rotated(1, size);
      expect(r.quarter, 1);
      // عكس عقارب الساعة للمحتوى المقلوب: (x,y) ← (y, 1-x)
      expect(r.crop.left, closeTo(0.2, 1e-9));
      expect(r.crop.top, closeTo(0.6, 1e-9));
      expect(r.crop.right, closeTo(0.6, 1e-9));
      expect(r.crop.bottom, closeTo(0.9, 1e-9));
      expect(r.annotations.single.points[0].dx, closeTo(0.2, 1e-9));
      expect(r.annotations.single.points[0].dy, closeTo(0.9, 1e-9));
      // أربع خطوات بالقلب تعيد القص والتعليق لمكانهما
      var back = s;
      for (var i = 0; i < 4; i++) {
        back = back.rotated(1, size);
      }
      expect(back.crop.left, closeTo(s.crop.left, 1e-9));
      expect(back.crop.bottom, closeTo(s.crop.bottom, 1e-9));
      expect(back.annotations.single.points[0].dx, closeTo(0.1, 1e-9));
      expect(back.annotations.single.points[0].dy, closeTo(0.2, 1e-9));
    });

    test('الممحاة تعليق صالح ونوعها مستقل عن الفرشاة', () {
      const eraser = PhotoAnnotation.eraser(
        points: [Offset(0.2, 0.2), Offset(0.4, 0.4)],
        width: 0.03,
      );
      expect(eraser.kind, PhotoAnnotationKind.eraser);
      expect(eraser.isValid, isTrue);
      expect(PhotoEditState.initial.withAnnotation(eraser).annotations, [
        eraser,
      ]);
    });

    test('نص مدوّر: الأسلوب في المساواة والإصابة والمقبض بالحدود', () {
      const rotated = PhotoAnnotation.text(
        text: 'صباح الخير',
        center: Offset(0.5, 0.5),
        colorValue: 0xFFFFFFFF,
        fontSize: 0.08,
        rotationDeg: 90,
        align: PhotoTextAlign.right,
        background: true,
        border: true,
        shadow: false,
      );
      expect(rotated.copyWith(background: false), isNot(rotated));
      expect(rotated.copyWith(rotationDeg: 45), isNot(rotated));
      // بعد تدوير 90 يمتد الصندوق رأسيًا: نقطة فوق المركز تصيبه.
      expect(
        hitRotatedTextAnnotation(
          [rotated],
          const Offset(0.5, 0.32),
          const Size(400, 400),
        ),
        0,
      );
      final handle = textHandleNorm(rotated, const Size(400, 400));
      expect(handle.dx, lessThan(0.5));
      expect(handle.dy, greaterThan(0.5));
      expect(normalizeTextRotation(270), -90);
    });

    test('التعليقات خطوات في سجل التراجع والإعادة كأي تعديل', () {
      final h = PhotoEditHistory();
      h.commit(PhotoEditState.initial.withAnnotation(stroke));
      h.commit(h.current.withAnnotation(text));
      expect(h.current.annotations.length, 2);
      expect(h.undo()!.annotations, [stroke]);
      expect(h.undo()!.annotations, isEmpty);
      expect(h.redo()!.annotations, [stroke]);
      h.commit(h.current.withoutAnnotations());
      expect(h.canRedo, isFalse);
    });
  });

  group('شاشة المحرر', () {
    late File png;

    setUpAll(() async {
      final dir = await Directory.systemTemp.createTemp('editor_test');
      final img = imglib.Image(width: 120, height: 80);
      imglib.fill(img, color: imglib.ColorRgb8(200, 120, 40));
      png = File('${dir.path}/sample.png')
        ..writeAsBytesSync(imglib.encodePng(img));
    });

    // فك ترميز الصورة عملية حقيقية خارج زمن الاختبار الوهمي: ننتظر
    // حتى تختفي عجلة التحميل بدل مدة ثابتة هشة.
    Future<void> waitLoaded(WidgetTester t) async {
      for (var i = 0; i < 50; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await t.pump();
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) return;
      }
    }

    Widget app({Locale locale = const Locale('ar'), File? file}) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // مفتاح بالمسار حتى لا تُعاد حالة محرر صورة سابقة لملف جديد.
      home: ProPhotoEditorScreen(
        key: ValueKey((file ?? png).path),
        imageFile: file ?? png,
      ),
    );

    Future<void> pumpEditor(
      WidgetTester t, {
      Locale locale = const Locale('ar'),
      File? file,
    }) async {
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(locale: locale, file: file));
      // فك ترميز الصورة عملية حقيقية خارج زمن الاختبار الوهمي
      await waitLoaded(t);
    }

    testWidgets('تفتح بالعربية مع تبويبات وملاحظة حفظ صادقة وتراجع معطّل', (
      t,
    ) async {
      await pumpEditor(t);
      expect(find.text('استوديو تحرير الصورة'), findsOneWidget);
      expect(find.text('قص وتدوير'), findsOneWidget);
      expect(find.text('رسم ونص'), findsNothing);
      // «قارن» عين فقط أعلى بلا اسم، واختصارات مصغّرة بلا أسماء:
      // تراجع/إعادة/إعادة ضبط/فرشاة/تمويه.
      expect(find.text('قارن'), findsNothing);
      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      expect(find.byIcon(Icons.restore_rounded), findsWidgets);
      expect(find.byIcon(Icons.brush_rounded), findsOneWidget);
      expect(find.byIcon(Icons.blur_on_rounded), findsOneWidget);
      expect(find.textContaining('لا يمسّ الأصل'), findsOneWidget);
      final undo = t.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.undo_rounded),
          matching: find.byType(IconButton),
        ),
      );
      expect(undo.onPressed, isNull);
    });

    testWidgets('فلتر ثم تراجع ثم إعادة', (t) async {
      await pumpEditor(t);
      await t.tap(find.text('فلاتر'));
      await t.pump();
      await t.tap(find.text('دافئ'));
      await t.pump();
      IconButton btn(IconData icon) => t.widget<IconButton>(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)),
      );
      expect(btn(Icons.undo_rounded).onPressed, isNotNull);
      await t.tap(find.byIcon(Icons.undo_rounded));
      await t.pump();
      expect(btn(Icons.redo_rounded).onPressed, isNotNull);
      await t.tap(find.byIcon(Icons.redo_rounded));
      await t.pump();
      expect(btn(Icons.undo_rounded).onPressed, isNotNull);
    });

    testWidgets('تبويب الرسم: سحبة فرشاة تدخل التراجع والإعادة', (t) async {
      await pumpEditor(t);
      // لا تبويب «رسم ونص»: اختصار الفرشاة تحت العنوان يفتح اللوحة.
      await t.tap(find.byIcon(Icons.brush_rounded).first);
      await t.pumpAndSettle();
      expect(find.text('فرشاة'), findsOneWidget);
      expect(find.text('إخفاء'), findsNothing);
      expect(find.text('ممحاة'), findsOneWidget);
      expect(find.text('تمويه'), findsOneWidget);
      IconButton btn(IconData icon) => t.widget<IconButton>(
        find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)),
      );
      expect(btn(Icons.undo_rounded).onPressed, isNull);
      final canvas = find.bySemanticsLabel(
        'لوحة الرسم فوق الصورة: اسحب للرسم أو التمويه حسب الأداة المختارة',
      );
      expect(canvas, findsOneWidget);
      await t.timedDrag(
        canvas,
        const Offset(90, 45),
        const Duration(milliseconds: 300),
      );
      await t.pumpAndSettle();
      expect(btn(Icons.undo_rounded).onPressed, isNotNull);
      await t.tap(find.byIcon(Icons.undo_rounded));
      await t.pump();
      expect(btn(Icons.redo_rounded).onPressed, isNotNull);
    });

    testWidgets('نص حي من اللوحة بلا حوار، و«تم» خطوة تراجع واحدة', (t) async {
      await pumpEditor(t);
      // لا تبويب «رسم ونص»: اختصار الفرشاة تحت العنوان يفتح اللوحة.
      await t.tap(find.byIcon(Icons.brush_rounded).first);
      await t.pumpAndSettle();
      await t.tap(find.text('نص'));
      await t.pumpAndSettle();
      // لا حوار منفصل: الحقل داخل اللوحة والنص يظهر فورًا.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('خلفية'), findsOneWidget);
      expect(find.text('حدّ'), findsOneWidget);
      expect(find.text('ظل'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'أهلًا بالعالم');
      await t.pump();
      await t.tap(find.text('تم'));
      await t.pumpAndSettle();
      final undo = t.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.undo_rounded),
          matching: find.byType(IconButton),
        ),
      );
      expect(undo.onPressed, isNotNull);
      await t.tap(find.byIcon(Icons.undo_rounded));
      await t.pump();
      final redo = t.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.redo_rounded),
          matching: find.byType(IconButton),
        ),
      );
      expect(redo.onPressed, isNotNull);
    });

    testWidgets('الحفظ بلا تعديلات يطلب تأكيدًا صريحًا قبل إعادة الترميز', (
      t,
    ) async {
      await pumpEditor(t);
      await t.tap(find.text('حفظ'));
      await t.pumpAndSettle();
      expect(find.text('لا تعديلات بعد'), findsOneWidget);
      expect(find.textContaining('EXIF/GPS'), findsWidgets);
      await t.tap(find.text('إلغاء'));
      await t.pumpAndSettle();
      expect(find.text('لا تعديلات بعد'), findsNothing);
    });

    testWidgets('GIF متحركة معدَّلة: تحذير فقد قبل الحفظ لا بعده', (t) async {
      // إطاران متحركان: الحركة تضيع في JPEG الثابت. (مرمّز GIF في
      // الاختبار يسقط ألفا أصلًا، فتسطيح الشفافية مغطى في وحدات
      // الفحص/الخطة أعلاه لا هنا.)
      imglib.Image frame(int r, int b) {
        final img = imglib.Image(width: 60, height: 40, numChannels: 4);
        imglib.fill(img, color: imglib.ColorRgba8(0, 0, 0, 0));
        for (var y = 10; y < 30; y++) {
          for (var x = 15; x < 45; x++) {
            img.setPixelRgba(x, y, r, 40, b, 255);
          }
        }
        return img;
      }

      final frame1 = frame(200, 40);
      final frame2 = frame(40, 200);
      frame1.addFrame(frame2);
      final gif = File('${png.parent.path}/animated.gif')
        ..writeAsBytesSync(imglib.encodeGif(frame1));
      await pumpEditor(t, file: gif);
      // تعديل فعلي أولًا حتى لا يكون هذا حوار «لا تعديلات».
      await t.tap(find.text('فلاتر'));
      await t.pump();
      await t.tap(find.text('دافئ'));
      await t.pump();
      await t.tap(find.text('حفظ'));
      await t.pumpAndSettle();
      expect(find.text('قبل الحفظ'), findsOneWidget);
      expect(find.textContaining('صورة ثابتة'), findsOneWidget);
      expect(find.textContaining('بصيغة JPEG'), findsOneWidget);
      // الإلغاء يبقي المستخدم في المحرر ولا يحفظ شيئًا.
      await t.tap(find.text('إلغاء'));
      await t.pumpAndSettle();
      expect(find.text('قبل الحفظ'), findsNothing);
      expect(find.text('استوديو تحرير الصورة'), findsOneWidget);
    });

    testWidgets('الإنجليزية تظهر باختيارها', (t) async {
      await pumpEditor(t, locale: const Locale('en'));
      expect(find.text('Photo editor studio'), findsOneWidget);
      expect(find.text('Crop & rotate'), findsOneWidget);
    });

    testWidgets('صورة تالفة: رسالة وزر إعادة محاولة لا شاشة صامتة', (t) async {
      final bad = File('${png.parent.path}/bad.png')
        ..writeAsBytesSync([1, 2, 3]);
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.75;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: ProPhotoEditorScreen(imageFile: bad),
        ),
      );
      await waitLoaded(t);
      expect(find.text('تعذّر فتح الصورة للتحرير'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
    });
  });
}
