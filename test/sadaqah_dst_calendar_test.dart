import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:thalab_app/features/rafiq/sadaqah_screen.dart';

/// R-16 (P3): حساب أيام «صدقة جارية» كان فرق Duration بين
/// منتصفي ليل محليين، فينكسر عند التوقيت الصيفي: يوم القفزة
/// للأمام ٢٣ ساعة فيقرأ `inDays` يومًا تقويميًا كاملًا صفرًا،
/// فتنقطع الاستمرارية ظلمًا (أو تبقى بعد يوم فائت) وتتأخر
/// فكرة اليوم يومًا. الحساب تقويمي بـ UTC: كل يوم ٢٤ ساعة.
void main() {
  group('أيام الصدقة عبر قفزة التوقيت الصيفي', () {
    // 2026-03-08 قفزة للأمام في مناطق DST الشمالية (يوم ٢٣ ساعة)،
    // و2026-11-01 عودة للخلف (يوم ٢٥ ساعة). التوقعات تقويمية
    // صحيحة في أي منطقة زمنية.
    test('إتمام اليوم التالي للقفزة يزيد الاستمرارية لا يصفّرها', () {
      expect(
        sadaqahNextStreak(
          storedStreak: 5,
          lastDoneDate: '2026-03-08',
          now: DateTime(2026, 3, 9, 10),
        ),
        6,
      );
    });

    test('يوم فائت كامل بعد القفزة يقطع الاستمرارية', () {
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-03-08',
          now: DateTime(2026, 3, 10, 10),
        ),
        0,
      );
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-03-08',
          now: DateTime(2026, 3, 9, 10),
        ),
        5,
      );
    });

    test('فكرة اليوم تتقدم بعد القفزة لا تتكرر', () {
      // إزاحة يوم السنة: ٨ مارس = ٦٦، و٩ مارس = ٦٧.
      expect(
        sadaqahIdeaIndexOfDay(DateTime(2026, 3, 8, 10)),
        66 % sadaqahIdeaCount,
      );
      expect(
        sadaqahIdeaIndexOfDay(DateTime(2026, 3, 9, 10)),
        67 % sadaqahIdeaCount,
      );
    });

    test('العودة للخلف لا تكسر الحساب أيضًا', () {
      expect(
        sadaqahNextStreak(
          storedStreak: 5,
          lastDoneDate: '2026-10-31',
          now: DateTime(2026, 11, 1, 10),
        ),
        6,
      );
      expect(
        sadaqahEffectiveStreak(
          storedStreak: 5,
          lastDoneDate: '2026-10-31',
          now: DateTime(2026, 11, 2, 10),
        ),
        0,
      );
    });
  });

  test('عقد: فروق الأيام تقويمية UTC لا منتصف ليل محلي', () {
    final source = File('lib/features/rafiq/sadaqah_screen.dart')
        .readAsStringSync();
    expect(
      source.contains('DateTime.utc('),
      isTrue,
      reason: 'حساب الأيام يجب أن يكون تقويميًا بـ UTC',
    );
    expect(
      RegExp(r'\.difference\(DateTime\.utc\(').allMatches(source).length,
      greaterThanOrEqualTo(1),
    );
    // لا فرق أيام بين تاريخين محليين: كل difference.inDays
    // في الملف يمر بتاريخ UTC.
    for (final line in source.split('\n')) {
      if (line.contains('.difference(') && line.contains('.inDays')) {
        expect(
          line.contains('utc') || line.contains('Utc') || line.contains('UTC'),
          isTrue,
          reason: 'فرق أيام محلي ينكسر عند DST: $line',
        );
      }
    }
  });
}
