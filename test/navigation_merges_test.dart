// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/app_routes.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/more/vault/vault_screen.dart';
import 'package:thalab_app/features/more/vault2/vault2_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

/// دمج الأركان في التنقّل (Task C) بعد تقليص رفيق لستة أبواب:
/// الأركان المحذوفة خارج السجل نهائيًا، والمدمجة الباقية روابطها
/// العميقة (مفضلة/أخيرة) تعمل.
void main() {
  group('أدوات: GIS + سريعة + زكاة تحت تصنيف واحد', () {
    test('لا تصنيف GIS، وكلها في «أدوات»', () {
      expect(MoreCategory.values, [MoreCategory.tools, MoreCategory.faith]);
      for (final id in [
        'units',
        'coords',
        'utm',
        'bearing',
        'polygon_area',
        'leveling',
        'scale',
        'age',
        'password',
        'text',
        'percent',
        'date_diff',
        'zakat',
      ]) {
        expect(MoreRegistry.byId(id)!.category, MoreCategory.tools, reason: id);
        expect(MoreRegistry.byId(id)!.isTopLevel, isTrue, reason: id);
      }
      final ar = lookupAppLocalizations(const Locale('ar'));
      expect(MoreCategory.tools.labelFor(ar), 'أدوات');
    });
  });

  group('أركان مدمجة داخل مضيفها (parentId) وروابطها العميقة باقية', () {
    const expected = <String, String>{
      'collage': 'gallery',
      'practice_studio': 'voice_studio',
      'transcript_desk': 'voice_studio',
      'library_radio': 'music_library',
      'long_shelf': 'music_library',
      'share_inbox': 'sharing',
      'dashboard': 'more_home',
      'error_log': 'settings',
    };

    test('كل ركن في السجل بمضيفه، وخارج شبكة المزيد', () {
      final gridIds = MoreRegistry.tools.map((t) => t.id).toSet();
      for (final e in expected.entries) {
        final tool = MoreRegistry.byId(e.key);
        expect(tool, isNotNull, reason: e.key);
        expect(tool!.parentId, e.value, reason: e.key);
        expect(gridIds.contains(e.key), isFalse, reason: e.key);
        // البحث الشامل ما زال يجده بعنوانه (رابط عميق).
        expect(MoreRegistry.all.any((t) => t.id == e.key), isTrue);
      }
    });

    test('childrenOf تجمع أركان كل مضيف', () {
      expect(MoreRegistry.childrenOf('gallery').map((t) => t.id),
          containsAll(['collage']));
      expect(MoreRegistry.childrenOf('voice_studio').map((t) => t.id),
          containsAll(['practice_studio', 'transcript_desk']));
      expect(MoreRegistry.childrenOf('music_library').map((t) => t.id),
          containsAll(['library_radio', 'long_shelf']));
      expect(MoreRegistry.childrenOf('adhkar'), isEmpty);
      expect(MoreRegistry.childrenOf('calendar'), isEmpty);
      expect(MoreRegistry.childrenOf('sharing').single.id, 'share_inbox');
      expect(MoreRegistry.childrenOf('more_home').single.id, 'dashboard');
      expect(MoreRegistry.childrenOf('settings').single.id, 'error_log');
    });

    test('المضيفون الظاهرون في الشبكة/الرئيسية موجودون', () {
      // استوديو الصوت والأذكار والتقويم بلاطات ظاهرة.
      for (final id in ['voice_studio', 'adhkar', 'calendar']) {
        expect(MoreRegistry.byId(id)!.isTopLevel, isTrue, reason: id);
      }
      // الإنتاجية وحدات على رئيسية المزيد.
      expect(MoreRegistry.modules.map((t) => t.id),
          containsAll(['student_hub', 'focus', 'habits', 'vault']));
    });

    test('بحث المضيف يجد أركانه المدمجة بكلماتها', () {
      expect(MoreRegistry.byId('voice_studio')!.matches('تفريغ'), isTrue);
      expect(MoreRegistry.byId('voice_studio')!.matches('تدريب'), isTrue);
      expect(MoreRegistry.byId('calendar')!.matches('مناسبات'), isTrue);
      // أركان رفيق المحذوفة لا يجدها البحث ولا السجل.
      for (final id in [
        'hifz',
        'dua_journal',
        'hijri_personal',
        'prayer_journal',
        'travel',
        // ألبومات ذكية وقصصي: حُذفا نهائيًا من المعرض والسجل.
        'smart_albums',
        'photo_stories',
      ]) {
        expect(MoreRegistry.byId(id), isNull, reason: id);
      }
      // أبواب رفيق الستة في تصنيف الإيمان بالسجل.
      final faith = MoreRegistry.all
          .where((t) => t.category == MoreCategory.faith)
          .map((t) => t.id)
          .toSet();
      expect(
          faith, {'adhkar', 'tasbih', 'qibla', 'quran', 'calendar', 'ramadan'});
    });
  });

  group('توحيد الخزنة: مدخل واحد والقديمة تُحوَّل', () {
    test('لا مسار للخزنة القديمة، وبلاطة واحدة في السجل', () {
      // حُذف AppRoute.vaultLegacy (ومسارات التبويبات/الإعدادات الميتة)
      // بعد إثبات أن لا مرجع إنتاجيًا لها ولا روابط عميقة في التطبيق.
      expect(
          AppRoute.values.map((r) => r.name), isNot(contains('vaultLegacy')));
      expect(
          AppRoute.values.map((r) => r.name),
          isNot(containsAll(
              ['moreHub', 'appSettings', 'musicStudio', 'gallery'])));
      expect(AppRoutes.build(AppRoute.vault2), isA<Vault2Screen>());
      final vaults =
          MoreRegistry.all.where((t) => t.id.contains('vault')).toList();
      expect(vaults.map((t) => t.id), ['vault']);
    });

    testWidgets('القديمة افتراضيًا تُحوَّل للموحّدة فعليًا', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: SecureNotesVaultScreen(),
        ),
      );
      await tester.pump();
      expect(find.byType(Vault2Screen), findsOneWidget);
    });

    test('القديمة افتراضيًا تحويل، والوصول الاحتياطي صريح فقط', () {
      expect(const SecureNotesVaultScreen().legacyBackupAccess, isFalse);
      expect(
          const SecureNotesVaultScreen(legacyBackupAccess: true)
              .legacyBackupAccess,
          isTrue);
    });
  });
}
