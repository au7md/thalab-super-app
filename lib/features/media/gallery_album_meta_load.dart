import 'dart:math' as math;

/// توازي تحميل بيانات الألبومات (GAL-05، تدقيق 2026-12-27).
///
/// عدد كل ألبوم وغلافه كانا يُجلبان متتابعين ألبومًا بعد
/// ألبوم، فزمن ظهور قائمة الألبومات مجموع زمن كل ألبوم على
/// حدة. التوازي الكامل بلا سقف يغرق قناة الوسائط بطلبات
/// متزامنة بعدد الألبومات كلها؛ السقف هنا صغير ثابت: عدة
/// ألبومات معًا فينقسم الزمن، ولا يتجاوز الحمل المتزامن
/// الحد مهما كثرت الألبومات.
const int galleryAlbumMetaConcurrency = 4;

/// يطبّق [task] على [items] بتوازٍ لا يتجاوز [concurrency]
/// مهمة جارية في اللحظة الواحدة، ويعيد النتائج بترتيب
/// الإدخال نفسه مهما اختلف زمن إكمال كل مهمة — ففرز
/// الألبومات بعدها يرى نفس ما كانت تراه الحلقة المتتابعة.
///
/// سقف غير صالح (صفر أو سالب) يُقصّ إلى عامل واحد بدل
/// تجميد التحميل، وسقف أكبر من العناصر لا يصنع عمالًا زائدين.
/// خطأ مهمة ينتشر كما هو؛ عزل فشل عنصر واحد مسؤولية [task]
/// نفسها (تحميل الألبوم يبتلع خطأه ويعيد null).
Future<List<R>> galleryMapBounded<T, R>(
  List<T> items, {
  required int concurrency,
  required Future<R> Function(T item) task,
}) async {
  if (items.isEmpty) return <R>[];
  final results = List<R?>.filled(items.length, null);
  var next = 0;
  Future<void> worker() async {
    while (next < items.length) {
      final index = next++;
      results[index] = await task(items[index]);
    }
  }

  final workers = math.min(math.max(concurrency, 1), items.length);
  await Future.wait([for (var i = 0; i < workers; i++) worker()]);
  return [for (final result in results) result as R];
}
