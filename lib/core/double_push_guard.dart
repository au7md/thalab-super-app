/// حارس دفع مزدوج بنمط حارس الشاشة الرئيسية في main
/// (600ms): ضغطة مزدوجة سريعة على باب/بطاقة كانت تدفع
/// الشاشة مرتين فوق بعضها. أول ضغطة تمر وتُختم، وما يليها
/// داخل النافذة يُبتلع، وبعدها يعود الفتح طبيعيًا.
class DoublePushGuard {
  DoublePushGuard({this.window = const Duration(milliseconds: 600)});

  final Duration window;
  DateTime? _lastAllowedAt;

  /// هل يُسمح بهذا الفتح الآن؟ [now] قابل للحقن للاختبار.
  bool allow([DateTime? now]) {
    final at = now ?? DateTime.now();
    final last = _lastAllowedAt;
    if (last != null && at.difference(last) < window) return false;
    _lastAllowedAt = at;
    return true;
  }
}
