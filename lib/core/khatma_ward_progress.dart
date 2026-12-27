/// حساب قطعة ورد الختمة الحالية وتقدمها، مصدر واحد للمصحف
/// و«رفيقي» ولقطة الويدجت.
///
/// القطعة ثابتة من تسلسل القراءة بدءًا من صفحة بداية الختمة
/// (مع الالتفاف بعد ٦٠٤)، بطول صفحات الورد اليومي، وهي
/// القطعة التي فيها أول صفحة غير منجزة؛ آخر قطعة قد تقصر
/// عند نهاية المصحف. المنجز يُعدّ داخل هذه القطعة نفسها،
/// لا `completedPages.length % pagesPerDay`: ذاك لا يصح إلا
/// لإنجاز متسلسل من الصفحة ١، ويكذب لختمة تبدأ من صفحة
/// لاحقة (ما قبلها محسوب سلفًا) أو لإنجاز بغير ترتيب.
List<int> khatmaCurrentWardChunkPages({
  required int startPage,
  required int pagesPerDay,
  required Set<int> completedPages,
}) {
  if (pagesPerDay <= 0) return const [];
  final start = startPage.clamp(1, 604);
  final sequence = List<int>.generate(604, (i) => ((start - 1 + i) % 604) + 1);
  final firstPending = sequence.indexWhere(
    (page) => !completedPages.contains(page),
  );
  if (firstPending < 0) return const [];
  final chunkStart = (firstPending ~/ pagesPerDay) * pagesPerDay;
  final chunkEnd = (chunkStart + pagesPerDay).clamp(0, sequence.length);
  return sequence.sublist(chunkStart, chunkEnd);
}

/// منجز الورد الحالي ومجموعه: المنجز داخل القطعة الحالية،
/// والمجموع طولها الفعلي (أقصر في آخر قطعة). ختمة منتهية:
/// آخر قطعة كاملة، فلا يظهر منجز modulo وهمي بعد الإتمام.
({int done, int total}) khatmaCurrentWardProgress({
  required int startPage,
  required int pagesPerDay,
  required Set<int> completedPages,
}) {
  if (pagesPerDay <= 0) return (done: 0, total: 0);
  final chunk = khatmaCurrentWardChunkPages(
    startPage: startPage,
    pagesPerDay: pagesPerDay,
    completedPages: completedPages,
  );
  if (chunk.isEmpty) {
    final lastChunkLength = 604 - (603 ~/ pagesPerDay) * pagesPerDay;
    return (done: lastChunkLength, total: lastChunkLength);
  }
  return (
    done: chunk.where(completedPages.contains).length,
    total: chunk.length,
  );
}
