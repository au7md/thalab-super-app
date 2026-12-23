import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// عقود إعادة بناء الخزنة بنظام «رفّ واحد» (2026-12-20):
/// لغة بصرية واحدة عبر الإعداد والقفل والرئيسية والأدراج
/// والقوائم والحوارات، بلا بقايا لغة «أركان المزيد» القديمة،
/// وبلا أي مساس بالتشفير أو التخزين أو التوافق.
void main() {
  String read(String path) => File(path).readAsStringSync();
  const dir = 'lib/features/more/vault2';
  final parts = [
    'vault2_screen.dart',
    'vault2_design_part.dart',
    'vault2_setup_part.dart',
    'vault2_lock_view_part.dart',
    'vault2_home_part.dart',
    'vault2_browse_part.dart',
    'vault2_lists_part.dart',
    'vault2_actions_part.dart',
    'vault2_lock_part.dart',
  ];
  final all = parts.map((p) => read('$dir/$p')).join('\n');

  group('نظام واحد بلا بقايا قديمة', () {
    test('لا لغة أركان المزيد ولا أوراق/حوارات خام متناثرة', () {
      for (final dead in [
        'MoreCornerCard',
        'MoreCornerIcon',
        'MoreCornerColors',
        'moreCornerGap',
        'moreCornerCardDecoration',
        'moreCornerReadable',
        'MoreSunny',
        'Vault2SheetBody',
        'ChoiceChip',
        'ElevatedButton',
        "import '../more_corner_design.dart'",
      ]) {
        expect(all, isNot(contains(dead)), reason: dead);
      }
    });

    test('الهيكل والرفّ والورقة والحوار من مصدر واحد', () {
      final design = read('$dir/vault2_design_part.dart');
      for (final symbol in [
        '_vaultShell',
        '_drawerRail',
        '_vaultSheet',
        '_vaultConfirmDialog',
        '_vaultPrimaryButton',
        '_vaultGhostButton',
        '_vaultFieldDecoration',
        '_vaultChip',
        '_vaultEmptyState',
        '_vaultLoading',
        '_vaultNotice',
      ]) {
        expect(design, contains(symbol), reason: symbol);
      }
      // كل الشاشات تمر بالهيكل نفسه.
      for (final part in [
        'vault2_setup_part.dart',
        'vault2_lock_view_part.dart',
        'vault2_home_part.dart',
        'vault2_browse_part.dart',
      ]) {
        expect(read('$dir/$part'), contains('_vaultShell'), reason: part);
      }
      // الرفّ داخل الدرج للتبديل فقط؛ الرئيسية بطاقاتها هي
      // التنقّل، فلا رفّ وبطاقات يكرران الأدراج والأعداد معًا.
      expect(
        read('$dir/vault2_home_part.dart'),
        isNot(contains('_drawerRail')),
      );
      expect(
        read('$dir/vault2_browse_part.dart'),
        contains('_drawerRail(context, selected: tab)'),
      );
    });
  });

  group('عملية وسريعة', () {
    test('بحث حقيقي في الرئيسية والدرج، بلا تسريب أسرار', () {
      expect(read('$dir/vault2_home_part.dart'), contains('_vaultSearchField'));
      expect(
        read('$dir/vault2_browse_part.dart'),
        contains('_vaultSearchField'),
      );
      final browse = read('$dir/vault2_browse_part.dart');
      expect(browse, contains('_searchItems'));
      // بحث موحّد بالتطبيع العربي؛ كلمة السر ونص الكبسولة
      // المقفولة خارج البحث داخل المحرك نفسه.
      expect(browse, contains('searchVaultItems(pool, rawQuery'));
      expect(browse, isNot(contains('secretPass')));
    });

    test('فلاتر وفرز وأعداد وأقرب كبسولة وإضافة سياقية', () {
      final browse = read('$dir/vault2_browse_part.dart');
      for (final symbol in [
        '_filterOptions',
        '_passesFilter',
        '_sortNewest',
        '_addForDrawer',
        '_showVaultSettings',
      ]) {
        expect(browse, contains(symbol), reason: symbol);
      }
      final home = read('$dir/vault2_home_part.dart');
      expect(home, contains('_nextCapsuleCard'));
      expect(home, contains('vaultRecentItems'));
      expect(home, contains('_drawerCount'));
    });

    test('كل الإجراءات الحالية باقية في الإعدادات والأوراق', () {
      for (final symbol in [
        '_changePinFlow',
        '_toggleBio',
        'VaultVisibility.setHidden',
        '_exportFlow',
        '_importFlow',
        '_wipeFlow',
        '_lockNow',
        '_accountEditor',
        '_noteEditor',
        '_addCapsuleSheet',
        '_pickAndImport',
        '_confirmDelete',
        '_itemActions',
      ]) {
        expect(all, contains(symbol), reason: symbol);
      }
    });
  });

  group('توافق بلا مساس', () {
    test('القفل برقم ٦ والإعداد بطرقه الخمس كما هما', () {
      final lockView = read('$dir/vault2_lock_view_part.dart');
      expect(
        lockView,
        contains('_pinPad(context, Vault2CredentialMethod.pin6)'),
      );
      expect(lockView, contains('_buildOrphanLock'));
      final screen = read('$dir/vault2_screen.dart');
      expect(screen, contains('if (_orphanIndex && !_hasPin)'));
      expect(screen, contains('ScreenSecure.apply(true)'));
      expect(screen, contains('Duration(minutes: _autoLockMinutes)'));
    });

    test('لا مفاتيح تخزين جديدة في الواجهة', () {
      for (final key in ['kPinHash', 'kKekBundle', 'kIndex =', 'kBioWrapped']) {
        expect(all, isNot(contains(key)), reason: key);
      }
      expect(all, isNot(contains('SharedPreferences')));
    });
  });

  group('موافقة البصمة وبلا تكرار', () {
    test('البصمة تبدأ مطفأة ولا موجّه بلا تفعيل صريح', () {
      final screen = read('$dir/vault2_screen.dart');
      expect(screen, contains('bool _bioWanted = false;'));
      final lock = read('$dir/vault2_lock_part.dart');
      expect(lock, contains('if (has && bio && until == null)'));
      expect(lock, isNot(contains('bio || wrapped')));
      expect(lock, contains('if (!_bioEnabled || _authBusy) return;'));
    });

    test('قفل واحد وإعدادات مجمّعة وقفل تلقائي قابل للاختيار', () {
      final home = read('$dir/vault2_home_part.dart');
      final browse = read('$dir/vault2_browse_part.dart');
      // لا زر قفل سفلي مكرر مع العلوي في الرئيسية والدرج.
      expect(home, isNot(contains('_vaultGhostButton')));
      expect(browse, isNot(contains('title: l10n.vaultLockTooltip')));
      expect(browse, contains('vaultSettingsSecurity'));
      expect(browse, contains('vaultSettingsBackup'));
      expect(browse, contains('setAutoLockMinutes'));
      expect(browse, contains('vaultBioSettingsSub'));
    });
  });
}
