// اختصارات أعلى شاشة القرآن بأمر أحمد (2026-12-30): البحث
// مكان التلاوة والتلاوة مكان البحث، والختمة أيقونة كتاب
// مفتوح بدل الدائرية، وكلها نفس الحجم.

// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:thalab_app/core/theme.dart';
import 'package:thalab_app/features/rafiq/quran_screen.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

import 'support/screen_harness.dart';

void main() {
  setUpAll(loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('الترتيب: بحث، ختمة كتاب مفتوح، مفضلة، تلاوة — نفس الحجم', (
    t,
  ) async {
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
        home: const QuranScreen(),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));

    // الختمة كتاب مفتوح، والدائرية القديمة غائبة.
    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.byIcon(Icons.donut_large_rounded), findsNothing);
    expect(find.byTooltip('الختمة'), findsOneWidget);

    // في RTL أول اختصار هو الأيمن بين المجموعة: البحث ثم
    // الختمة ثم المفضلة ثم التلاوة في الطرف الآخر.
    final search = t.getCenter(find.byIcon(Icons.search_rounded).first);
    final khatma = t.getCenter(find.byIcon(Icons.menu_book_rounded));
    final favorites = t.getCenter(
      find.byIcon(Icons.bookmark_border_rounded).first,
    );
    final recitations = t.getCenter(
      find.byIcon(Icons.headphones_rounded).first,
    );
    expect(search.dx, greaterThan(khatma.dx));
    expect(khatma.dx, greaterThan(favorites.dx));
    expect(favorites.dx, greaterThan(recitations.dx));
    // كلها على خط واحد.
    expect(search.dy, closeTo(khatma.dy, 0.01));
    expect(khatma.dy, closeTo(recitations.dy, 0.01));

    // نفس حجم الأيقونة للأربعة.
    for (final icon in [
      Icons.search_rounded,
      Icons.menu_book_rounded,
      Icons.bookmark_border_rounded,
      Icons.headphones_rounded,
    ]) {
      expect(t.getSize(find.byIcon(icon).first), const Size(18, 18));
    }
    expect(t.takeException(), isNull);
    await unmountScreen(t);
  });
}
