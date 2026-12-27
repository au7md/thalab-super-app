import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/media/gallery_permission_resume.dart';

/// GAL-02 (تدقيق 2026-12-27): زر منح الإذن كان يفتح إعدادات
/// النظام ثم يستدعي التحميل فورًا قبل أن يمنح المستخدم شيئًا،
/// وعند عودته من الإعدادات (resumed) لا إعادة فحص إطلاقًا —
/// فيبقى على شاشة «امنح الإذن» رغم أنه منحه، حتى يخرج من
/// المعرض ويعود. الإصلاح: فحص عند العودة، والزر لا يحمّل
/// قبل العودة من الإعدادات.
void main() {
  group('قرار إعادة الفحص عند العودة من الإعدادات', () {
    test('بلا إذن: إعادة تحميل كاملة تظهر المعرض فور المنح', () {
      expect(
        galleryResumeAction(
          hasPermission: false,
          isLimited: false,
          isLoading: false,
        ),
        GalleryResumeAction.reload,
      );
    });

    test('وصول محدود: تحديث صامت يلتقط ترقية الإذن أو تغيير الاختيار', () {
      expect(
        galleryResumeAction(
          hasPermission: true,
          isLimited: true,
          isLoading: false,
        ),
        GalleryResumeAction.silentReload,
      );
    });

    test('إذن كامل: لا إعادة تحميل عند كل عودة', () {
      expect(
        galleryResumeAction(
          hasPermission: true,
          isLimited: false,
          isLoading: false,
        ),
        GalleryResumeAction.none,
      );
    });

    test('تحميل جارٍ: لا تحميل مزدوج فوقه', () {
      expect(
        galleryResumeAction(
          hasPermission: false,
          isLimited: false,
          isLoading: true,
        ),
        GalleryResumeAction.none,
      );
      expect(
        galleryResumeAction(
          hasPermission: true,
          isLimited: true,
          isLoading: true,
        ),
        GalleryResumeAction.none,
      );
    });
  });

  group('توصيل دورة الحياة والزر (عقد مصدري)', () {
    final screen = File('lib/features/media/gallery_screen.dart')
        .readAsStringSync();
    final sections = File('lib/features/media/gallery_screen_sections.dart')
        .readAsStringSync();

    test('الشاشة تراقب دورة الحياة وتفك المراقبة عند الإغلاق', () {
      expect(screen, contains('with WidgetsBindingObserver'));
      expect(screen, contains('WidgetsBinding.instance.addObserver(this)'));
      expect(screen, contains('WidgetsBinding.instance.removeObserver(this)'));
      expect(screen, contains('didChangeAppLifecycleState'));
      expect(screen, contains('AppLifecycleState.resumed'));
      expect(screen, contains('galleryResumeAction('));
    });

    test('زر الإذن لا يحمّل قبل العودة من الإعدادات', () {
      // فرع الرفض يفتح الإعدادات ويعود؛ التحميل بعده للمنح فقط،
      // وإعادة الفحص عند resumed تتكفل بمن منح من الإعدادات.
      final grant = sections.indexOf('PhotoManager.openSetting()');
      expect(grant, greaterThan(-1));
      final after = sections.substring(grant, grant + 220);
      expect(after, contains('return;'));
      expect(after.indexOf('return;'), lessThan(after.indexOf('_loadAssets')));
    });
  });
}
