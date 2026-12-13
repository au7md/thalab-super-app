// ignore: deprecated_member_use
// حاسبة الزكاة: حساب النصاب/النسبة، حدود المساواة، خيارا الديون
// وأساس النصاب، الأرقام العربية، والسجل المحلي المستبعد من النسخة.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';
import 'package:thalab_app/features/more/utilities/geo_math.dart';
import 'package:thalab_app/features/more/utilities/quick_utilities.dart';
import 'package:thalab_app/features/more/utilities/zakat_math.dart';
import 'package:thalab_app/l10n/app_localizations.dart';

void main() {
  group('حساب الزكاة', () {
    test('دون النصاب: الزكاة صفر مع بيان النقص', () {
      // نصاب الذهب بسعر 1000 = 85000، والمال 80000.
      final r = computeZakat(
        const ZakatInputs(cash: 80000, goldPricePerGram24: 1000),
      );
      expect(r.nisab, 85000);
      expect(r.reachesNisab, isFalse);
      expect(r.shortfall, 5000);
      expect(r.zakat, 0);
    });

    test('مساواة النصاب تمامًا بلوغ: 2.5% من الصافي', () {
      final r = computeZakat(
        const ZakatInputs(cash: 85000, goldPricePerGram24: 1000),
      );
      expect(r.reachesNisab, isTrue);
      expect(r.shortfall, 0);
      expect(r.zakat, 2125);
    });

    test('فوق النصاب: نقد + ذهب بالعيار + فضة + تجارة + أخرى', () {
      final r = computeZakat(
        const ZakatInputs(
          cash: 100000,
          goldGrams: 100,
          goldKarat: 21,
          goldPricePerGram24: 1000,
          silverGrams: 1000,
          silverPricePerGram: 10,
          tradeGoods: 50000,
          otherAssets: 5000,
        ),
      );
      expect(r.goldValue, 87500); // 100 × 21/24 × 1000
      expect(r.silverValue, 10000);
      expect(r.gross, 252500);
      expect(r.net, 252500);
      expect(r.zakat, closeTo(6312.5, 1e-9));
    });

    test('غياب سعر أساس النصاب: النتيجة مجهولة لا صفر', () {
      final gold = computeZakat(const ZakatInputs(cash: 999999));
      expect(gold.nisab, isNull);
      expect(gold.reachesNisab, isNull);
      expect(gold.zakat, isNull);
      final silver = computeZakat(
        const ZakatInputs(
          cash: 999999,
          goldPricePerGram24: 1000,
          basis: NisabBasis.silver,
        ),
      );
      expect(silver.zakat, isNull);
    });

    test('أساس الفضة: النصاب 595 جرامًا بسعرها', () {
      final r = computeZakat(
        const ZakatInputs(
          cash: 5950,
          silverPricePerGram: 10,
          basis: NisabBasis.silver,
        ),
      );
      expect(r.nisab, 5950);
      expect(r.reachesNisab, isTrue);
      expect(r.zakat, closeTo(148.75, 1e-9));
    });

    test('خصم الديون خيار: مفعّل ينقص الصافي وموقوف لا يمسّه', () {
      const base = ZakatInputs(
        cash: 100000,
        debts: 20000,
        goldPricePerGram24: 1000,
      );
      final deducted = computeZakat(base);
      expect(deducted.debtDeducted, 20000);
      expect(deducted.net, 80000);
      expect(deducted.zakat, 0); // نزل دون النصاب بالخصم
      final kept = computeZakat(
        const ZakatInputs(
          cash: 100000,
          debts: 20000,
          deductDebts: false,
          goldPricePerGram24: 1000,
        ),
      );
      expect(kept.debtDeducted, 0);
      expect(kept.net, 100000);
      expect(kept.zakat, 2500);
    });

    test('ديون أكبر من المال: الصافي صفر لا سالب', () {
      final r = computeZakat(
        const ZakatInputs(
          cash: 1000,
          debts: 5000,
          goldPricePerGram24: 1000,
        ),
      );
      expect(r.net, 0);
      expect(r.zakat, 0);
    });

    test('قيم فاسدة (سالب/NaN) تُعامل صفرًا', () {
      final r = computeZakat(
        const ZakatInputs(
          cash: -5,
          tradeGoods: double.nan,
          goldPricePerGram24: 1000,
        ),
      );
      expect(r.gross, 0);
      expect(r.zakat, 0);
    });
  });

  group('أرقام عربية', () {
    test('هندية وفارسية وفاصلة عربية وفاصل آلاف', () {
      expect(parseNum('٨٥٠٠٠'), 85000);
      expect(parseNum('۸۵۰۰۰'), 85000);
      expect(parseNum('١٬٠٠٠٫٥'), 1000.5);
      expect(parseNum('1 000'), 1000);
      expect(parseNum(''), isNull);
    });
  });

  group('سجل الحسابات', () {
    ZakatHistoryEntry entry(int at) => ZakatHistoryEntry(
          atMs: at,
          net: 85000,
          nisab: 85000,
          zakat: 2125,
          basis: NisabBasis.gold,
          deductDebts: true,
        );

    test('ترميز وفكّ مع تخطي التالف', () {
      final raw = encodeZakatHistory([entry(1), entry(2)]);
      final back = decodeZakatHistory(raw);
      expect(back.length, 2);
      expect(back.first.zakat, 2125);
      expect(decodeZakatHistory('مش JSON'), isEmpty);
      expect(decodeZakatHistory('[{"at":1},{"x":2}]'), isEmpty);
      expect(decodeZakatHistory(null), isEmpty);
    });

    test('الأحدث أولًا ويُقصّ عند الحد', () {
      var list = <ZakatHistoryEntry>[];
      for (var i = 0; i < ZakatMath.historyCap + 5; i++) {
        list = prependZakatHistory(list, entry(i));
      }
      expect(list.length, ZakatMath.historyCap);
      expect(list.first.atMs, ZakatMath.historyCap + 4);
    });

    test('السجل مستبعد من النسخة الاحتياطية وسعر الذهب ليس كذلك', () {
      expect(isBackupSecretKey(ZakatMath.historyKey), isTrue);
      expect(isBackupSecretKey('zakat_gold_price_24'), isFalse);
      expect(isBackupSecretKey('zakat_silver_price'), isFalse);
    });
  });

  testWidgets('الواجهة بالعربية: مصادر وتنبيه ليست فتوى وحفظ في السجل',
      (t) async {
    SharedPreferences.setMockInitialValues({
      'zakat_gold_price_24': '1000',
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ar', 'EG'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () =>
                    QuickUtilitiesSheet.showZakatCalculator(context),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('افتح'));
    await t.pumpAndSettle();
    expect(find.text('حاسبة الزكاة'), findsWidgets);
    // نقد بأرقام عربية يبلغ النصاب تمامًا (85 × 1000).
    final cashField = find.widgetWithText(TextField, 'المدخرات النقدية');
    await t.enterText(cashField, '٨٥٠٠٠');
    await t.pumpAndSettle();
    expect(find.text('2125'), findsWidgets);
    expect(find.textContaining('ليست فتوى'), findsOneWidget);
    expect(find.textContaining('البخاري 1454'), findsOneWidget);
    expect(find.textContaining('خصم الديون محل اختلاف'), findsOneWidget);
    final save = find.text('حفظ في السجل');
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final history = decodeZakatHistory(prefs.getString(ZakatMath.historyKey));
    expect(history.length, 1);
    expect(history.single.zakat, 2125);
    expect(t.takeException(), isNull);
  });
}
