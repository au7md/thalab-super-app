// R-02 (تدقيق 2026-12-27): سباق مضلعات المصحف.
//
// التسلسل الخطر: تحميل مضلعات صفحة (أ) جارٍ، ثم تتغيّر
// الصفحة المعروضة في نفس State إلى صفحة (ب) مضلعاتها
// جاهزة (مخزّنة أو افتتاحية ١/٢). كان `_loadPolygons`
// يرجع مبكرًا عند `_hasRealPolygons` قبل رفع الجيل، فلا
// يُبطل تحميل (أ)؛ وعند اكتماله كان فحص الجيل وحده يمرّ
// فيركّب مضلعات (أ) على (ب)، وضغطة آية على (ب) تنسخ أو
// تشارك آية من (أ). وبنفس العائلة: تحميل بائت يفشل أو
// يرجع فارغًا كان يمسح `_pendingTap` الأحدث بلا فحص.
//
// `_ScannedMushafPage` خاص داخل مكتبة القارئ، وPageView
// الحالي يبني عناصره بمفتاح الفهرس (قفزة بعيدة = init
// جديد وdispose للقديم، تحقّق تجريبيًا) فلا يُعاد استخدام
// State عبر الصفحات اليوم؛ لكن `didUpdateWidget` نفسه
// يعالج تغيّر الصفحة، فالمسار كامن ويجب أن يكون سليمًا.
// لذلك يُثبَّت الحارس بعقد مصدر: رفع الجيل دائمًا أولًا،
// وفحص جيل+صفحة بعد كل انتظار وقبل أي مساس بالحالة.

import 'package:flutter_test/flutter_test.dart';

import 'support/lib_source.dart';

void main() {
  final src = libSource('lib/features/rafiq/quran_reader_page.dart');
  final start = src.indexOf('Future<void> _loadPolygons()');
  final end = src.indexOf('void _selectAt(', start);
  final body = src.substring(start, end);

  test('R-02: رفع الجيل قبل الرجوع المبكر لمضلعات جاهزة', () {
    final bump = body.indexOf('++_loadGeneration');
    final earlyReturn = body.indexOf('if (_hasRealPolygons) return;');
    expect(bump, isNonNegative);
    expect(earlyReturn, isNonNegative);
    expect(
      bump,
      lessThan(earlyReturn),
      reason:
          'الانتقال لصفحة مضلعاتها جاهزة يجب أن يُبطل تحميل '
          'الصفحة السابقة، لا أن يرجع قبل رفع الجيل',
    );
  });

  test('R-02: فحص جيل وصفحة معًا بعد كل انتظار', () {
    // الحارس نفسه: الجيل والصفحة الحالية معًا، لا الجيل وحده.
    expect(src, contains('bool _isCurrentLoad(int generation, int pageNum)'));
    expect(src, contains('generation == _loadGeneration'));
    expect(src, contains('widget.pageNum == pageNum'));
    // يُستدعى بعد انتظار الملف، وقبل الشبكة، وقبل التطبيق،
    // وفي مسار الخطأ: أربع نقاط على الأقل داخل التحميل.
    final guards = '_isCurrentLoad(generation, pageNum)'.allMatches(body);
    expect(guards.length, greaterThanOrEqualTo(4));
    // التطبيق على الشاشة محروس بالتركيب والحارس معًا.
    expect(
      body,
      contains('if (!mounted || !_isCurrentLoad(generation, pageNum)) return;'),
    );
  });

  test('R-02: تحميل بائت لا يمسح ضغطة معلّقة أحدث', () {
    final catchStart = body.indexOf('} catch');
    expect(catchStart, isNonNegative);
    final catchBody = body.substring(catchStart);
    final guardAt = catchBody.indexOf('_isCurrentLoad(generation, pageNum)');
    final clearAt = catchBody.indexOf('_pendingTap = null');
    expect(guardAt, isNonNegative);
    expect(clearAt, isNonNegative);
    expect(
      guardAt,
      lessThan(clearAt),
      reason: 'مسح الضغطة المعلّقة في الخطأ يجب أن يكون محروسًا',
    );
    // والفارغ البائت يرجع عند حارس التطبيق قبل أي مسح.
    final applyGuard = body.indexOf(
      'if (!mounted || !_isCurrentLoad(generation, pageNum)) return;',
    );
    final emptyClear = body.indexOf('_pendingTap = null');
    expect(applyGuard, isNonNegative);
    expect(emptyClear, greaterThan(applyGuard));
  });

  test('R-02: الكاش يبقى بمفتاح صفحة التحميل نفسها', () {
    // نتيجة بائتة للعرض ما تزال صالحة لصفحتها في الكاش،
    // بمفتاحها هي لا بمفتاح الصفحة المعروضة الآن.
    expect(body, contains('_cache[pageNum] = parsed;'));
  });
}
