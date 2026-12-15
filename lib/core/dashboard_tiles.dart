/// «لوحتي» (Mo5): بلاطات حالة حية قراءة فقط من مصادرها القائمة.
///
/// لا حالة مكررة هنا: كل بلاطة تقرأ مصدر ركنها الأصلي عند فتح
/// الشاشة (عادات/تركيز المركز، أدوية،
/// ألبومات ذكية، إحصاء استماع) ونقرها يفتح الركن نفسه. الشيء
/// الوحيد المحفوظ هو ترتيب البلاطات الذي رتّبه المستخدم بالسحب.
/// بلاطات الصلاة/الورد/الحفظ حُذفت مع أركانها؛ معرّفاتها القديمة
/// في ترتيب محفوظ تُتجاهل عرضًا كأي معرّف مجهول.
///
/// قرار النسخة الاحتياطية (موثّق ومختبَر في dashboard_test):
/// ترتيب البلاطات ([DashboardTiles.orderKey]) يدخل النسخة عمدًا —
/// تنظيم اختاره المستخدم صراحةً كالمفضلة، قيمته معرّفات بلاطات
/// فقط بلا محتوى ولا أوقات ولا أسماء أدوية. بيانات البلاطات نفسها
/// لا تُنسخ هنا أصلًا، فقرار كل مصدر (كالاستبعاد الافتراضي
/// للأدوية) يبقى حاكمًا كما هو.
///
/// بلاطتا التصميم المؤجلتان بصدق: «مصروف الشهر» تنتظر ركن
/// المصروفات (Mo1) المؤجل لقرار أحمد، و«آخر صورة/مقطع» تحتاج
/// تحميل مكتبة وسائط وأذونات لا تطلبها لوحة — بدلًا منهما بلاطتا
/// الألبومات الذكية وإجمالي الاستماع تقرآن تفضيلات محفوظة فقط.
enum DashboardTileId {
  habits,
  focus,
  medication,
  smartAlbums,
  listening,
}

abstract final class DashboardTiles {
  /// مفتاح ترتيب البلاطات في SharedPreferences (قائمة معرّفات).
  static const String orderKey = 'dashboard_tile_order_v1';

  /// الترتيب الافتراضي قبل أي سحب: صلاة وورد أولًا ثم اليومي.
  static const List<DashboardTileId> defaultOrder = DashboardTileId.values;

  static DashboardTileId? byName(String name) {
    for (final id in DashboardTileId.values) {
      if (id.name == name) return id;
    }
    return null;
  }

  /// ترتيب العرض من قيمة مخزّنة/مستوردة: المعروف بترتيبه المحفوظ
  /// أولًا، ثم أي بلاطة جديدة لم تكن في القائمة بترتيبها الافتراضي
  /// (إصدار أحدث أضاف بلاطة لا يخفيها ترتيب قديم)، وبلا تكرار.
  /// المعرّفات المجهولة تُتجاهل عرضًا وتُحفظ تخزينًا (انظر [stored]).
  static List<DashboardTileId> resolve(Iterable<String> storedIds) {
    final out = <DashboardTileId>[];
    for (final raw in storedIds) {
      final id = byName(raw.trim());
      if (id != null && !out.contains(id)) out.add(id);
    }
    for (final id in defaultOrder) {
      if (!out.contains(id)) out.add(id);
    }
    return out;
  }

  /// القيمة التي تُكتب بعد إعادة ترتيب: ترتيب العرض الجديد،
  /// ومعه أي معرّفات مجهولة كانت مخزّنة (بلاطة إصدار أحدث قرأها
  /// إصدار أقدم) حتى لا يمحو السحب ما لا يعرفه هذا الإصدار.
  static List<String> stored(
    List<DashboardTileId> order,
    Iterable<String> previousStoredIds,
  ) {
    final known = order.map((e) => e.name).toSet();
    final unknown = <String>[];
    for (final raw in previousStoredIds) {
      final id = raw.trim();
      if (id.isEmpty || known.contains(id) || unknown.contains(id)) continue;
      if (byName(id) == null) unknown.add(id);
    }
    return <String>[...order.map((e) => e.name), ...unknown];
  }

  /// إعادة ترتيب بمعنى onReorderItem: [newIndex] هو الموضع النهائي
  /// بعد الإزالة. خارج النطاق يُقصّ لحدود القائمة.
  static List<DashboardTileId> reorder(
    List<DashboardTileId> order,
    int oldIndex,
    int newIndex,
  ) {
    if (oldIndex < 0 || oldIndex >= order.length) return List.of(order);
    final target = newIndex.clamp(0, order.length - 1);
    final out = List<DashboardTileId>.of(order);
    final moved = out.removeAt(oldIndex);
    out.insert(target, moved);
    return out;
  }
}
