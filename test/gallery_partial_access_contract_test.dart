import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقد الوصول الجزئي للصور (GAL-01 من تدقيق 2026-12-27).
///
/// الخلل: photo_manager تطلب READ_MEDIA_VISUAL_USER_SELECTED
/// على Android 14+ وتعيد PermissionState.limited عند اختيار
/// المستخدم صورًا بعينها، لكن المانيفست لم يكن يعلن الإذن،
/// فلا يعرض النظام خيار «اختيار صور» أصلًا ويبدو المعرض
/// فاقدًا للإذن مرارًا رغم استعداد الواجهة للحالة المحدودة
/// (بانر إدارة الوصول وpresentLimited).
///
/// العقد مصدري لأن منح الوصول الجزئي سلوك نظام لا يثبت إلا
/// بهاتف Android 14؛ ما يثبته الاختبار أن الإذن معلن وأن كل
/// مواضع الطلب تعامل limited كوصول حقيقي لا كرفض.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();
  final load = File('lib/features/media/gallery_screen_load.dart')
      .readAsStringSync();
  final sections = File('lib/features/media/gallery_screen_sections.dart')
      .readAsStringSync();
  final chrome = File('lib/features/media/gallery_screen_chrome.dart')
      .readAsStringSync();
  final ar = File('lib/l10n/app_ar.arb').readAsStringSync();
  final en = File('lib/l10n/app_en.arb').readAsStringSync();

  test('المانيفست يعلن إذن الوصول الجزئي بجانب الصور والفيديو', () {
    expect(
      manifest,
      contains('android.permission.READ_MEDIA_VISUAL_USER_SELECTED'),
    );
    expect(manifest, contains('android.permission.READ_MEDIA_IMAGES'));
    expect(manifest, contains('android.permission.READ_MEDIA_VIDEO'));
  });

  test('تحميل المعرض يعامل limited كوصول ويظهر حالته', () {
    // الرفض وحده يوقف التحميل؛ limited يمر ويحمّل المختار فقط.
    expect(load, contains('if (!ps.isAuth && !ps.hasAccess)'));
    expect(load, contains('_isLimited = ps == PermissionState.limited'));
  });

  test('زر منح الإذن لا يرسل صاحب الوصول الجزئي للإعدادات', () {
    expect(sections, contains('if (!ps.isAuth && !ps.hasAccess)'));
    expect(sections, contains('PhotoManager.openSetting()'));
  });

  test('بانر الوصول المحدود يدير الاختيار بنصين عربي وإنجليزي', () {
    expect(chrome, contains('PhotoManager.presentLimited()'));
    expect(chrome, contains('l10n.galleryLimitedAccess'));
    expect(chrome, contains('l10n.galleryManageAccess'));
    expect(ar, contains('"galleryLimitedAccess"'));
    expect(ar, contains('"galleryManageAccess"'));
    expect(en, contains('"galleryLimitedAccess"'));
    expect(en, contains('"galleryManageAccess"'));
  });
}
