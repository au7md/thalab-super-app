// أبواب «أذكار متنوعة» الستة: أعداد فعلية، وكل ذكر موثّق المصدر،
// وتدخل في التقدم الموحّد والمفضلة كالأقسام الأصلية.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/adhkar_data.dart';
import 'package:thalab_app/core/adhkar_progress.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';

void main() {
  test('ستة أبواب بأعدادها الفعلية وكلها موثقة المصدر', () {
    final doors = {
      'safar': AdhkarRepository.travelAdhkar,
      'manzil': AdhkarRepository.homeAdhkar,
      'taam': AdhkarRepository.foodAdhkar,
      'hamm': AdhkarRepository.distressAdhkar,
      'istighfar': AdhkarRepository.istighfarAdhkar,
      'qurani': AdhkarRepository.quranicDuas,
    };
    expect(doors.values.map((e) => e.length), [7, 6, 8, 7, 8, 10]);
    expect(AdhkarRepository.diverseAdhkar.length, 46);
    for (final e in doors.entries) {
      expect(AdhkarProgress.categoryKeys, contains(e.key));
      for (final d in e.value) {
        expect(d.hasVerifiedSource, isTrue, reason: d.text);
        expect(d.source, matches(RegExp(r'\d')), reason: d.source);
        expect(d.count, greaterThan(0), reason: d.text);
      }
    }
    final cats = adhkarCategories();
    for (final e in doors.entries) {
      expect(
        cats.firstWhere((c) => c.key == e.key).items.length,
        e.value.length,
      );
    }
  });

  test('تقدم باب متنوع يحتسب في المفتاح الموحّد', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final total = await AdhkarProgress.recordCategoryDone(
      prefs,
      categoryKey: 'safar',
      doneCount: 3,
      now: DateTime(2026, 12, 17),
    );
    expect(total, 3);
    expect(prefs.getInt('adhkar_v2_safar_2026-12-17'), 3);
  });

  test('مفضلة ذكر متنوع تظهر في المفضلة', () {
    final item = AdhkarRepository.travelAdhkar.first;
    final favs = favoriteAdhkarItems({item.text.hashCode.toString()});
    expect(favs.map((d) => d.text), contains(item.text));
  });
}
