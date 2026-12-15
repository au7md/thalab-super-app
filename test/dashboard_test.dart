// «لوحتي» (Mo5) + أساسيات مركز المزيد/الإعدادات (phase4-batch4):
// قواعد ترتيب نقية، قرار النسخة الاحتياطية، سجل/بحث/مفضلة،
// بلاطات فارغة صادقة عربي/إنجليزي، وحرّاس تباين/لمس بالمصدر.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/dashboard_tiles.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/core/tool_organization.dart';
import 'package:thalab_app/features/more/dashboard_screen.dart';
import 'package:thalab_app/features/more/more_registry.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);

  group('DashboardTiles — قواعد نقية', () {
    test('الافتراضي كامل، والمخزّن يقدّم ترتيبه ويُكمل الناقص', () {
      expect(DashboardTiles.resolve(const []), DashboardTiles.defaultOrder);
      final resolved = DashboardTiles.resolve(['focus', 'habits', 'focus']);
      expect(resolved.take(2), [DashboardTileId.focus, DashboardTileId.habits]);
      // معرّفات بلاطات محذوفة (صلاة/ورد/حفظ) تُتجاهل عرضًا.
      expect(DashboardTiles.resolve(['prayer', 'wird', 'hifz']),
          DashboardTiles.defaultOrder);
      expect(resolved.length, DashboardTileId.values.length);
      expect(resolved.toSet().length, resolved.length);
    });

    test('المجهول يُتجاهل عرضًا ويُحفظ عند الكتابة بعد سحب', () {
      final resolved = DashboardTiles.resolve(['tile_from_future', 'focus']);
      expect(resolved.first, DashboardTileId.focus);
      final stored = DashboardTiles.stored(resolved, [
        'tile_from_future',
        'focus',
        '',
      ]);
      expect(stored.last, 'tile_from_future');
      expect(stored.where((e) => e == 'focus').length, 1);
    });

    test('إعادة الترتيب بمعنى onReorderItem وحدود آمنة', () {
      final order = DashboardTiles.defaultOrder;
      final moved = DashboardTiles.reorder(order, 0, 2);
      expect(moved[2], DashboardTileId.habits);
      expect(moved.length, order.length);
      expect(DashboardTiles.reorder(order, -1, 0), order);
      expect(DashboardTiles.reorder(order, 0, 99).last, DashboardTileId.habits);
    });
  });

  group('النسخة الاحتياطية والسجل', () {
    test('ترتيب البلاطات يدخل النسخة عمدًا (تنظيم مستخدم بلا محتوى)', () {
      expect(isBackupSecretKey(DashboardTiles.orderKey), isFalse);
    });

    test('لوحتي في السجل: بحث ثنائي اللغة ومفضلة/أخيرة كأي أداة', () {
      final tool = MoreRegistry.byId('dashboard');
      expect(tool, isNotNull);
      expect(tool!.matches('لوحتي'), isTrue);
      expect(tool.matches('dashboard'), isTrue);
      expect(tool.matches('بلاطات'), isTrue);
      final favs = ToolOrganization.toggleFavorite(const [], 'dashboard');
      expect(ToolOrganization.isFavorite(favs, 'dashboard'), isTrue);
      expect(ToolOrganization.registerRecent(const [], 'dashboard'), [
        'dashboard',
      ]);
    });
  });

  group('شاشة لوحتي — بلاطات فارغة صادقة', () {
    testWidgets('بلا بيانات: كل بلاطة تقول ذلك ولا رقم مختلق', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await ThalabHubService.instance.init(force: true);
      await renderScreen(tester, const DashboardScreen());
      expect(find.text('لوحتي'), findsWidgets);
      expect(find.text('الصلاة القادمة'), findsNothing);
      // العادات الافتراضية موجودة أصلًا في المركز: 0 من 3 بصدق.
      expect(find.textContaining('0 من 3'), findsOneWidget);
      expect(find.textContaining('لا أدوية مجدولة'), findsOneWidget);
      expect(find.textContaining('لا ألبومات ذكية بعد'), findsOneWidget);
      await unmountScreen(tester);
    });

    testWidgets('ترتيب محفوظ يُحترم عند الفتح', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        DashboardTiles.orderKey: ['listening', 'habits'],
      });
      await ThalabHubService.instance.init(force: true);
      await renderScreen(tester, const DashboardScreen());
      final listeningY = tester.getTopLeft(find.text('استماعي')).dy;
      final habitsY = tester.getTopLeft(find.text('عاداتي اليوم')).dy;
      expect(listeningY, lessThan(habitsY));
      await unmountScreen(tester);
    });
  });

  group('أساسيات المزيد/الإعدادات — حرّاس مصدر', () {
    test('بطاقة المركز: onAccent فوق gradientEnd لا أبيض فوق ثانوي', () {
      final hub = File(
        'lib/features/more/more_hub_screen.dart',
      ).readAsStringSync();
      expect(hub.contains('preset.gradientEnd'), isTrue);
      expect(hub.contains('preset.onAccent'), isTrue);
      expect(hub.contains('colors: [primary, secondary]'), isFalse);
      expect(hub.contains('ThalabTheme.onAccent'), isTrue); // رقائق التصنيف
      expect(hub.contains('primaryOnSurface'), isTrue); // عنوان اليوم
    });

    test('أهداف لمس 48: نجمة ورقائق ومسح الأخيرة وأزرار الإزاحة', () {
      final widgets = File(
        'lib/features/more/more_hub_widgets.dart',
      ).readAsStringSync();
      expect(widgets.contains('minWidth: ThalabTouch.min'), isTrue);
      expect(widgets.contains('minHeight: ThalabTouch.min'), isTrue);
      expect(widgets.contains('minWidth: 40'), isFalse);
      final settings = File(
        'lib/features/more/system/app_settings_screen.dart',
      ).readAsStringSync();
      expect(settings.contains('ThalabTouch.min'), isTrue);
      expect(settings.contains('primaryOnSurface'), isTrue);
      expect(settings.contains('selected: selected'), isTrue);
      expect(settings.contains('selected: active'), isTrue);
    });

    test('vault2 مقسّمة أجزاء part بلا ملف عملاق', () {
      final main = File(
        'lib/features/more/vault2/vault2_screen.dart',
      ).readAsStringSync();
      for (final part in [
        'vault2_lock_part.dart',
        'vault2_actions_part.dart',
        'vault2_lock_view_part.dart',
        'vault2_browse_part.dart',
        'vault2_lists_part.dart',
      ]) {
        expect(main.contains("part '$part';"), isTrue, reason: part);
        expect(File('lib/features/more/vault2/$part').existsSync(), isTrue);
      }
      expect(main.split('\n').length, lessThan(220));
    });
  });
}
