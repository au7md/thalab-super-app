import 'package:shared_preferences/shared_preferences.dart';

/// منطق خطوات الترحيب وحفظ إتمامه، منفصل عن الواجهة حتى يُختبر وحده.
///
/// مفاتيح التخزين هي نفسها التاريخية حرفيًا (`first_launch_v1.7` و
/// `perm_flow_done_v2` و`user_name`): تغيير أيٍّ منها كان
/// سيعيد الترحيب لمستخدمين حاليين أو يكسر النسخ الاحتياطي، فلا تُغيَّر.
abstract final class OnboardingState {
  static const String firstLaunchKey = 'first_launch_v1.7';
  static const String permFlowKey = 'perm_flow_done_v2';
  static const String userNameKey = 'user_name';

  /// عدد خطوات «مفاتيح بيت الثعلب»: افتتاحية، أبواب، اسم ولغة ومظهر، أذونات، ملخص.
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
    // لا تأخير إقلاع مصطنع: حد أدنى قصير فقط حتى يُقرأ المشهد،
    // والتهيئة تعمل بالتوازي وتختفي الشاشة فور جاهزيتها بعده.
    if (reducedMotion) {
      return const Duration(milliseconds: 350);
    }
    // أول تشغيل يأخذ وقته (تقديم الترحيب)، وما بعده لمحة قصيرة
    // تساوي مدة تشكّل المشهد نفسها.
    return Duration(milliseconds: isFirstLaunch ? 1450 : 450);
  }

  /// حفظ إتمام الترحيب (إنهاءً أو تخطيًا).
  ///
  /// الاسم يُحفظ فقط عند [saveProfile]: الإنهاء يحفظه دائمًا،
  /// والتخطي يحفظه فقط إن لمسه المستخدم فعلًا — حتى لا يمسح تخطٍّ
  /// مبكر اسمًا موجودًا، ولا يضيع اختيارٌ تم قبل التخطي. صيغة
  /// الخطاب المحفوظة تاريخيًا لا تُمس هنا إطلاقًا.
  ///
  /// علَما الإتمام يُكتبان دائمًا: من تخطى لا يُعاد عليه الترحيب، ولا
  /// يُطلب منه إذن الإشعارات تلقائيًا عند دخول رفيق (يُطلب في سياقه).
  static Future<void> markComplete(
    SharedPreferences prefs, {
    required bool saveProfile,
    required String name,
  }) async {
    if (saveProfile) {
      await prefs.setString(userNameKey, name.trim());
    }
    await prefs.setBool(firstLaunchKey, false);
    await prefs.setBool(permFlowKey, true);
  }
}

/// أوقات شاشة الفتح الستة: سماء وجملة وذكر لكل وقت.
enum SplashPeriod { fajr, morning, dhuhr, asr, maghrib, night }

/// منطق شاشة الفتح النقي: الوقت من مواقيت الصلاة الفعلية، وصيغة
/// التحية تتبدل مع كل فتح بلا تكرار متتالٍ.
abstract final class SplashLogic {
  static const String openCountKey = 'splash_open_count';

  /// الوقت الحالي من مواقيت اليوم الفعلية (لا من الساعة وحدها).
  static SplashPeriod periodFor({
    required DateTime now,
    required DateTime fajr,
    required DateTime sunrise,
    required DateTime dhuhr,
    required DateTime asr,
    required DateTime maghrib,
    required DateTime isha,
  }) {
    if (now.isBefore(fajr)) return SplashPeriod.night;
    if (now.isBefore(sunrise)) return SplashPeriod.fajr;
    if (now.isBefore(dhuhr)) return SplashPeriod.morning;
    if (now.isBefore(asr)) return SplashPeriod.dhuhr;
    if (now.isBefore(maghrib)) return SplashPeriod.asr;
    if (now.isBefore(isha)) return SplashPeriod.maghrib;
    return SplashPeriod.night;
  }

  /// صيغة التحية (0..2): عدّاد فتحات محفوظ يزيد كل مرة، فلا
  /// تتكرر الصيغة نفسها في فتحتين متتاليتين أبدًا.
  static Future<int> nextGreetingVariant(SharedPreferences prefs) async {
    final count = (prefs.getInt(openCountKey) ?? 0) + 1;
    await prefs.setInt(openCountKey, count);
    return count % 3;
  }
}
