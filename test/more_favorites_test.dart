// مفضلة «المزيد» والأدوات الأخيرة: قواعد نقية، قرار النسخة
// الاحتياطية، وودجات الأقسام/البطاقات (عربي/إنجليزي).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/core/thalab_hub_service.dart';
import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/core/tool_organization.dart';
import 'package:thalab_app/features/more/more_hub_widgets.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

MoreTool _tool(String id, String title) => MoreTool(
      id: id,
      title: title,
      subtitle: 'وصف $title',
      icon: Icons.handyman_rounded,
      color: const Color(0xFF0D9488),
      category: MoreCategory.tools,
      open: (_) async {},
    );

Widget _app(Widget child, {Locale locale = const Locale('ar', 'EG')}) {
  return MaterialApp(
    theme: ThalabTheme.lightTheme,
    locale: locale,
    supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );
}

void main() {
  setUpAll(loadFonts);
  group('ToolOrganization — قواعد نقية', () {
    test('التنظيف: ترحيل vault2 وبلا تكرار ولا فارغ، والمجهول يُحفظ', () {
      expect(
        ToolOrganization.normalizeFavorites([
          'vault2',
          'age',
          'vault',
          ' age ',
          '',
          'tool_from_future',
        ]),
        ['vault', 'age', 'tool_from_future'],
      );
    });

    test('التثبيت يضيف آخر القائمة والإلغاء يزيل، والفارغ بلا أثر', () {
      var favs = ToolOrganization.toggleFavorite(['age'], 'zakat');
      expect(favs, ['age', 'zakat']);
      favs = ToolOrganization.toggleFavorite(favs, 'age');
      expect(favs, ['zakat']);
      expect(ToolOrganization.toggleFavorite(favs, '  '), ['zakat']);
      expect(ToolOrganization.isFavorite(favs, 'zakat'), isTrue);
      expect(ToolOrganization.isFavorite(['vault'], 'vault2'), isTrue);
    });

    test('الأخيرة: الأحدث أولًا بلا تكرار وبسقف 6', () {
      var recents = <String>[];
      for (final id in ['a', 'b', 'c', 'd', 'e', 'f', 'g']) {
        recents = ToolOrganization.registerRecent(recents, id);
      }
      expect(recents, ['g', 'f', 'e', 'd', 'c', 'b']);
      recents = ToolOrganization.registerRecent(recents, 'd');
      expect(recents, ['d', 'g', 'f', 'e', 'c', 'b']);
      expect(ToolOrganization.registerRecent(recents, ''), recents);
      expect(
        ToolOrganization.normalizeRecents([
          'a',
          'b',
          'c',
          'd',
          'e',
          'f',
          'g',
          'h',
        ]).length,
        ToolOrganization.recentsCap,
      );
    });
  });

  group('قرار النسخة الاحتياطية', () {
    test('المفضلة تدخل والأخيرة مستثناة تصديرًا واستيرادًا', () async {
      expect(isBackupSecretKey(ToolOrganization.favoritesKey), isFalse);
      expect(isBackupSecretKey(ToolOrganization.recentsKey), isTrue);

      SharedPreferences.setMockInitialValues(<String, Object>{
        ToolOrganization.favoritesKey: <String>['age', 'vault'],
        ToolOrganization.recentsKey: <String>['password', 'age'],
      });
      final prefs = await SharedPreferences.getInstance();
      final snap = backupSnapshotPrefs(prefs);
      expect(snap[ToolOrganization.favoritesKey], ['age', 'vault']);
      expect(snap.containsKey(ToolOrganization.recentsKey), isFalse);

      // نسخة قديمة تحمل أخيرة جهاز آخر: لا تكتب فوق الحالية.
      await restoreBackupPrefs(prefs, <String, dynamic>{
        ToolOrganization.favoritesKey: <String>['zakat'],
        ToolOrganization.recentsKey: <String>['vault'],
      });
      expect(prefs.getStringList(ToolOrganization.favoritesKey), ['zakat']);
      expect(prefs.getStringList(ToolOrganization.recentsKey), [
        'password',
        'age',
      ]);
    });
  });

  group('ودجات الأقسام', () {
    testWidgets('المفضلة الفارغة صادقة بالعربية وتشرح التثبيت', (t) async {
      await t.pumpWidget(
        _app(
          MoreFavoritesSection(
            tools: const [],
            onOpen: (_) {},
            onToggleFavorite: (_) {},
          ),
        ),
      );
      await t.pump();
      expect(find.text('المفضلة'), findsOneWidget);
      expect(find.text('لا أدوات مفضلة بعد'), findsOneWidget);
      expect(find.textContaining('اضغط نجمة'), findsOneWidget);
      // فك الشجرة وتصفية رد نداء خطوط النظام (نمط هيكل الشاشات).
      await unmountScreen(t);
    });

    testWidgets('المفضلة الفارغة بالإنجليزية', (t) async {
      await t.pumpWidget(
        _app(
          MoreFavoritesSection(
            tools: const [],
            onOpen: (_) {},
            onToggleFavorite: (_) {},
          ),
          locale: const Locale('en'),
        ),
      );
      await t.pump();
      expect(find.text('Favorites'), findsOneWidget);
      expect(find.text('No favorite tools yet'), findsOneWidget);
    });

    testWidgets('رقاقة المفضلة: نقر يفتح وضغط مطوّل يلغي التثبيت', (t) async {
      final opened = <String>[];
      final toggled = <String>[];
      await t.pumpWidget(
        _app(
          MoreFavoritesSection(
            tools: [_tool('age', 'حاسبة العمر')],
            onOpen: (tool) => opened.add(tool.id),
            onToggleFavorite: (tool) => toggled.add(tool.id),
          ),
        ),
      );
      await t.pump();
      await t.tap(find.text('حاسبة العمر'));
      await t.pump();
      expect(opened, ['age']);
      await t.longPress(find.text('حاسبة العمر'));
      await t.pump();
      expect(toggled, ['age']);
    });

    testWidgets('الأخيرة: تظهر وزر المسح يعمل، والفارغة لا تظهر', (t) async {
      var cleared = 0;
      await t.pumpWidget(
        _app(
          MoreRecentsSection(
            tools: [_tool('age', 'حاسبة العمر')],
            favoriteIds: const {'age'},
            onOpen: (_) {},
            onToggleFavorite: (_) {},
            onClear: () => cleared++,
          ),
        ),
      );
      await t.pump();
      expect(find.text('استخدمتها مؤخرًا'), findsOneWidget);
      await t.tap(find.text('مسح'));
      await t.pump();
      expect(cleared, 1);

      await t.pumpWidget(
        _app(
          MoreRecentsSection(
            tools: const [],
            favoriteIds: const {},
            onOpen: (_) {},
            onToggleFavorite: (_) {},
            onClear: () {},
          ),
        ),
      );
      await t.pump();
      expect(find.text('استخدمتها مؤخرًا'), findsNothing);
    });

    testWidgets('بطاقة أداة: النجمة تثبّت فقط ولا تفتح، والنقر يفتح', (
      t,
    ) async {
      var opened = 0;
      var toggled = 0;
      final semantics = t.ensureSemantics();
      await t.pumpWidget(
        _app(
          SizedBox(
            width: 130,
            height: 130,
            child: MoreToolTile(
              tool: _tool('age', 'حاسبة العمر'),
              isFavorite: false,
              onTap: () => opened++,
              onToggleFavorite: () => toggled++,
            ),
          ),
        ),
      );
      await t.pump();
      // تسمية قارئ الشاشة للنجمة تسمي الأداة والفعل.
      expect(
        find.bySemanticsLabel(RegExp('إضافة «حاسبة العمر» إلى المفضلة')),
        findsOneWidget,
      );
      await t.tap(find.byIcon(Icons.star_border_rounded));
      await t.pump();
      expect(toggled, 1);
      expect(opened, 0, reason: 'نقر النجمة لا يفتح الأداة');
      await t.tap(find.text('حاسبة العمر'));
      await t.pump();
      expect(opened, 1);
      await t.longPress(find.text('حاسبة العمر'));
      await t.pump();
      expect(toggled, 2);
      semantics.dispose();
    });

    testWidgets('بطاقة وحدة كبيرة قابلة للتثبيت بالنجمة', (t) async {
      var opened = 0;
      var toggled = 0;
      await t.pumpWidget(
        _app(
          SizedBox(
            width: 200,
            height: 160,
            child: MoreModuleCard(
              tool: _tool('vault', 'الخزنة'),
              badge: '',
              isFavorite: true,
              onTap: () => opened++,
              onToggleFavorite: () => toggled++,
            ),
          ),
        ),
      );
      await t.pump();
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
      await t.tap(find.byIcon(Icons.star_rounded));
      await t.pump();
      expect(toggled, 1);
      expect(opened, 0);
    });

    testWidgets('تقليل الحركة: الأقسام تظهر فورًا بلا استثناء', (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: ThalabTheme.lightTheme,
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: MoreFavoritesSection(
              tools: [_tool('age', 'حاسبة العمر')],
              onOpen: (_) {},
              onToggleFavorite: (_) {},
            ),
          ),
        ),
      );
      await t.pump();
      expect(find.text('حاسبة العمر'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  test('الخدمة: تثبيت واستعمال ومسح تُحفظ في SharedPreferences', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ToolOrganization.favoritesKey: <String>['vault2', 'age', 'age'],
      ToolOrganization.recentsKey: <String>['age'],
    });
    final hub = ThalabHubService.instance;
    await hub.init(force: true);
    // الترحيل وإزالة التكرار عند القراءة.
    expect(hub.favoriteTools, ['vault', 'age']);

    await hub.toggleFavoriteTool('zakat');
    await hub.registerToolUse('zakat');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(ToolOrganization.favoritesKey), [
      'vault',
      'age',
      'zakat',
    ]);
    expect(prefs.getStringList(ToolOrganization.recentsKey), ['zakat', 'age']);

    await hub.clearRecentTools();
    expect(hub.recentTools, isEmpty);
    expect(prefs.getStringList(ToolOrganization.recentsKey), isEmpty);
  });
}
