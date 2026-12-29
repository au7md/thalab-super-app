import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// GEN-20 (P3): بوابة حجم CI. ملف الأحجام كان يُكتب ولا يفشل
/// شيء مهما كبر الـAPK. العقد: سقف بايتات صريح لكل نسخة في
/// release workflow يفشل الوظيفة (فيقف الـdraft الذي يحتاجها)،
/// ونفس سقف arm64 في ci.yml ليفشل الـPR بدري، والسقوف مربوطة
/// بالحجم الحالي المقاس لا أرقامًا حرة.
void main() {
  final release = File('.github/workflows/release-signed-apk.yml')
      .readAsStringSync();
  final ci = File('.github/workflows/ci.yml').readAsStringSync();

  // الحجم الحالي المقاس: arm64 المنشور 1.2.0 ‏(2026-12-25)
  // 54,763,164 بايت، وآخر تجريبي 2026-12-28 ‏54,207,778.
  const publishedArm64 = 54763164;

  int ceiling(String workflow, String name) {
    final match = RegExp('$name=(\\d+)').firstMatch(workflow);
    expect(match, isNotNull, reason: '$name غير موجود في الـworkflow');
    return int.parse(match!.group(1)!);
  }

  test('سقوف النسخ الأربع صريحة ومعقولة فوق الحجم الحالي', () {
    final arm64 = ceiling(release, 'MAX_ARM64_BYTES');
    final v7a = ceiling(release, 'MAX_ARMEABI_V7A_BYTES');
    final x86 = ceiling(release, 'MAX_X86_64_BYTES');
    final universal = ceiling(release, 'MAX_UNIVERSAL_BYTES');

    // 58/56/60/120 MiB بالضبط: تغييرها قرار واعٍ يمر هنا.
    expect(arm64, 58 * 1024 * 1024);
    expect(v7a, 56 * 1024 * 1024);
    expect(x86, 60 * 1024 * 1024);
    expect(universal, 120 * 1024 * 1024);

    // هامش نمو حقيقي فوق المنشور، لا سقف يخنق ولا مفتوح:
    // بين ‎+5%‎ و‎+20%‎ لحجم arm64 المقاس.
    expect(arm64, greaterThan((publishedArm64 * 1.05).floor()));
    expect(arm64, lessThan((publishedArm64 * 1.20).ceil()));
    // ترتيب المعماريات كما في الواقع: v7a أصغر، x86 أكبر
    // قليلًا، والشاملة أكبر بكثير لأنها تحمل الثلاث.
    expect(v7a, lessThan(arm64));
    expect(x86, greaterThan(arm64));
    expect(universal, greaterThan(arm64 * 2));
  });

  test('بوابة release تفشل الوظيفة والـdraft يقف خلفها', () {
    final summaryAt = release.indexOf('- name: Size summary');
    final gateAt = release.indexOf('- name: APK size gate');
    final uploadAt = release.indexOf('- name: Upload arm64-v8a');
    expect(summaryAt, greaterThanOrEqualTo(0));
    // بعد ملخص الأحجام وقبل الرفع: التقرير يُكتب دائمًا،
    // والبوابة تقرر مصير الوظيفة.
    expect(gateAt, greaterThan(summaryAt));
    expect(uploadAt, greaterThan(gateAt));
    final gate = release.substring(gateAt, uploadAt);
    // بلا if: always() — فشلها يفشل وظيفة البناء، والرفع
    // وحده always() للفحص، والـdraft needs: build فيقف.
    expect(gate, isNot(contains('if: always()')));
    expect(gate, contains('::error::'));
    expect(gate, contains('exit \$FAIL'));
    for (final abi in ['arm64-v8a', 'armeabi-v7a', 'x86_64', 'universal']) {
      expect(gate, contains(abi), reason: 'البوابة لا تفحص $abi');
    }
    // ملف مفقود فشل صريح لا تخطٍّ صامت.
    expect(gate, contains('مفقود'));
    expect(release, contains('needs: build'));
  });

  test('ci.yml يفحص arm64 release بنفس السقف فيفشل الـPR بدري', () {
    final buildAt = ci.indexOf('Build release APK arm64');
    final gateAt = ci.indexOf('- name: APK size gate');
    expect(buildAt, greaterThanOrEqualTo(0));
    expect(gateAt, greaterThan(buildAt));
    expect(
      ceiling(ci, 'MAX_ARM64_BYTES'),
      ceiling(release, 'MAX_ARM64_BYTES'),
      reason: 'سقف CI وسقف الإصدار لازم يبقوا رقمًا واحدًا',
    );
    final gate = ci.substring(gateAt);
    expect(gate, contains('app-release.apk'));
    expect(gate, contains('::error::'));
    expect(gate, contains('exit 1'));
  });
}
