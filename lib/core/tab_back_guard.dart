/// يخبر الغلاف الرئيسي أن تبويباً معيّناً «مشغول» بمعالجة زر الرجوع بنفسه
/// (وضع التحديد، البحث، ألبوم مفتوح…) فلا يتدخّل الغلاف بنقل المستخدم لتبويب رفيق.
class TabBackGuard {
  TabBackGuard._();
  static final Set<int> _busy = <int>{};

  static void mark(int tab, bool busy) {
    if (busy) {
      _busy.add(tab);
    } else {
      _busy.remove(tab);
    }
  }

  static bool isBusy(int tab) => _busy.contains(tab);
}
