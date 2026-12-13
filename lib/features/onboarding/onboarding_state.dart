import 'package:shared_preferences/shared_preferences.dart';

import '../../core/user_gender.dart';

/// منطق خطوات الترحيب وحفظ إتمامه، منفصل عن الواجهة حتى يُختبر وحده.
///
/// مفاتيح التخزين هي نفسها التاريخية حرفيًا (`first_launch_v1.7` و
/// `perm_flow_done_v2` و`user_name` و`user_gender`): تغيير أيٍّ منها كان
/// سيعيد الترحيب لمستخدمين حاليين أو يكسر النسخ الاحتياطي، فلا تُغيَّر.
abstract final class OnboardingState {
  static const String firstLaunchKey = 'first_launch_v1.7';
  static const String permFlowKey = 'perm_flow_done_v2';
  static const String userNameKey = 'user_name';
  static const String userGenderKey = 'user_gender';

  /// عدد خطوات الترحيب: مرحبًا، الأقسام، عنك، الأذونات، جاهز.
  static const int pageCount = 5;

  /// هل هذه أول مرة؟ غياب المفتاح يعني أول مرة (مستخدم جديد أو بيانات
  /// مُعادة من نسخة لا تحمل المفتاح)، وقيمته `false` وحدها تعني الإتمام.
  static bool isFirstLaunch(SharedPreferences prefs) =>
      prefs.getBool(firstLaunchKey) ?? true;

  /// الخطوة داخل النطاق دائمًا مهما جاءت من سحب أو زر رجوع.
  static int clampPage(int page) => page.clamp(0, pageCount - 1);

  static bool isLastPage(int page) => clampPage(page) == pageCount - 1;

  /// التخطي متاح في كل خطوة إلا الأخيرة (فيها زر الإنهاء نفسه).
  static bool canSkip(int page) => !isLastPage(page);

  static int nextPage(int page) => clampPage(page + 1);

  static int previousPage(int page) => clampPage(page - 1);

  /// مدة عرض الافتتاحية الأدنى قبل الانتقال.
  ///
  /// أول مرة أطول قليلًا (تقديم)، وبعدها لمحة. مع تقليل الحركة لا نُبقي
  /// المستخدم منتظرًا حركةً طلب إيقافها، فتقصر المدة ولا تختفي تمامًا
  /// حتى لا تومض الشاشة، وانتظار تهيئة الخدمات له حدّه المستقل في
  /// شاشة الافتتاح.
  static Duration splashMinShow({
    required bool isFirstLaunch,
    required bool reducedMotion,
  }) {
    if (reducedMotion) {
      return Duration(milliseconds: isFirstLaunch ? 600 : 400);
    }
    return Duration(milliseconds: isFirstLaunch ? 1700 : 1000);
  }

  /// حفظ إتمام الترحيب (إنهاءً أو تخطيًا).
  ///
  /// الاسم وصيغة الخطاب يُحفظان فقط عند [saveProfile]: الإنهاء يحفظهما
  /// دائمًا (الحقل مُعبَّأ مسبقًا عند إعادة الجولة، فإفراغه قرار صريح)،
  /// والتخطي يحفظهما فقط إن لمسهما المستخدم فعلًا — حتى لا يمسح تخطٍّ
  /// مبكر اسمًا موجودًا، ولا يضيع اختيارٌ تم قبل التخطي.
  ///
  /// علَما الإتمام يُكتبان دائمًا: من تخطى لا يُعاد عليه الترحيب، ولا
  /// يُطلب منه إذن الإشعارات تلقائيًا عند دخول رفيق (يُطلب في سياقه).
  static Future<void> markComplete(
    SharedPreferences prefs, {
    required bool saveProfile,
    required String name,
    required UserGender gender,
  }) async {
    if (saveProfile) {
      await prefs.setString(userNameKey, name.trim());
      await prefs.setString(userGenderKey, gender.storageValue);
    }
    await prefs.setBool(firstLaunchKey, false);
    await prefs.setBool(permFlowKey, true);
  }
}
