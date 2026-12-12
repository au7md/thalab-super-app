import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/core/arabic_text.dart';
import 'package:thalab_app/features/more/more_registry.dart';
import 'package:thalab_app/features/rafiq/adhkar_hub_screen.dart';

void main() {
  group('normalizeArabic', () {
    test('يتجاهل التشكيل والهمزات والتاء المربوطة', () {
      expect(normalizeArabic('سُورَةُ الْكَهْف'), 'سوره الكهف');
      expect(arabicContains('أذكار الصباح', 'اذكار'), isTrue);
      expect(arabicContains('مختارات من حصن المسلم', 'حصن'), isTrue);
      expect(arabicContains('الزكاة', 'صلاة'), isFalse);
    });
  });

  test('مصادر البحث الشامل موجودة: أدوات وأقسام أذكار', () {
    expect(MoreRegistry.all.length, greaterThan(15));
    expect(
      MoreRegistry.all.any((t) => arabicContains(t.title, 'زكاة')),
      isTrue,
    );
    expect(
      adhkarCategories().any((c) => arabicContains(c.title, 'حصن')),
      isTrue,
    );
  });
}
