/// GAL-02 (تدقيق 2026-12-27): قرار إعادة فحص إذن المعرض عند
/// عودة التطبيق للمقدمة (resumed) — مثلًا بعد منح الإذن من
/// إعدادات النظام. بلا هذا الفحص كان المعرض يبقى على شاشة
/// «امنح الإذن» رغم المنح حتى يُغلق ويُفتح من جديد.
enum GalleryResumeAction {
  /// إذن كامل أصلًا (تغيرات الوسائط يلتقطها إشعار النظام)،
  /// أو تحميل جارٍ يقرأ الإذن الحالي بنفسه.
  none,

  /// لا إذن: إعادة تحميل كاملة تُظهر المعرض فور المنح.
  reload,

  /// وصول محدود: تحديث صامت يلتقط ترقية الإذن لكامل أو
  /// تغيير مجموعة الصور المختارة من الإعدادات.
  silentReload,
}

GalleryResumeAction galleryResumeAction({
  required bool hasPermission,
  required bool isLimited,
  required bool isLoading,
}) {
  if (isLoading) return GalleryResumeAction.none;
  if (!hasPermission) return GalleryResumeAction.reload;
  if (isLimited) return GalleryResumeAction.silentReload;
  return GalleryResumeAction.none;
}
