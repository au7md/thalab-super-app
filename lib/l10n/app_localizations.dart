import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// اسم التطبيق
  ///
  /// In ar, this message translates to:
  /// **'الثعلب'**
  String get appTitle;

  /// No description provided for @commonCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get commonDelete;

  /// No description provided for @commonClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get commonClose;

  /// No description provided for @commonBack.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get commonBack;

  /// No description provided for @commonSearch.
  ///
  /// In ar, this message translates to:
  /// **'بحث'**
  String get commonSearch;

  /// No description provided for @commonSettings.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get commonSettings;

  /// تسمية عرض فقط؛ القيمة المخزنة هي UserGender.male
  ///
  /// In ar, this message translates to:
  /// **'ذكر'**
  String get genderMale;

  /// تسمية عرض فقط؛ القيمة المخزنة هي UserGender.female
  ///
  /// In ar, this message translates to:
  /// **'أنثى'**
  String get genderFemale;

  /// No description provided for @commonNext.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get commonNext;

  /// No description provided for @commonSkip.
  ///
  /// In ar, this message translates to:
  /// **'تخطي'**
  String get commonSkip;

  /// No description provided for @commonEnable.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get commonEnable;

  /// No description provided for @themeLight.
  ///
  /// In ar, this message translates to:
  /// **'☀️ فاتح'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ar, this message translates to:
  /// **'🌙 ليلي'**
  String get themeDark;

  /// No description provided for @onboardingStartNow.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ الآن 🚀'**
  String get onboardingStartNow;

  /// No description provided for @onboardingWelcomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بك في الثعلب 🦊'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مساحتك اليومية الهادئة: صلاتك وأذكارك، صورك وصوتياتك، وأدواتك الذكية في مكان واحد.'**
  String get onboardingWelcomeSubtitle;

  /// No description provided for @onboardingWelcomeFox.
  ///
  /// In ar, this message translates to:
  /// **'هيا نجهّز التطبيق في دقيقة واحدة'**
  String get onboardingWelcomeFox;

  /// No description provided for @onboardingFeaturesTitle.
  ///
  /// In ar, this message translates to:
  /// **'أربعة أقسام، رفيق واحد'**
  String get onboardingFeaturesTitle;

  /// No description provided for @onboardingFeatureRafiqTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفيق'**
  String get onboardingFeatureRafiqTitle;

  /// No description provided for @onboardingFeatureRafiqDesc.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت وأذان، مصحف، أذكار، سبحة، قبلة، وتقويم هجري.'**
  String get onboardingFeatureRafiqDesc;

  /// No description provided for @onboardingFeatureGalleryTitle.
  ///
  /// In ar, this message translates to:
  /// **'المعرض'**
  String get onboardingFeatureGalleryTitle;

  /// No description provided for @onboardingFeatureGalleryDesc.
  ///
  /// In ar, this message translates to:
  /// **'صورك وفيديوهاتك مع قص وتحرير ومشاركة.'**
  String get onboardingFeatureGalleryDesc;

  /// No description provided for @onboardingFeatureAudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'الصوتيات'**
  String get onboardingFeatureAudioTitle;

  /// No description provided for @onboardingFeatureAudioDesc.
  ///
  /// In ar, this message translates to:
  /// **'مشغل بالخلفية، مسجّل صوت، واستوديو قص.'**
  String get onboardingFeatureAudioDesc;

  /// No description provided for @onboardingFeatureMoreTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get onboardingFeatureMoreTitle;

  /// No description provided for @onboardingFeatureMoreDesc.
  ///
  /// In ar, this message translates to:
  /// **'خزنة سرية، بومودورو، عادات، وركن الطلاب.'**
  String get onboardingFeatureMoreDesc;

  /// No description provided for @onboardingAboutTitle.
  ///
  /// In ar, this message translates to:
  /// **'دعنا نتعرف عليك'**
  String get onboardingAboutTitle;

  /// No description provided for @onboardingNameQuestion.
  ///
  /// In ar, this message translates to:
  /// **'بماذا تحب أن نناديك؟ (اختياري)'**
  String get onboardingNameQuestion;

  /// No description provided for @onboardingNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: أحمد'**
  String get onboardingNameHint;

  /// No description provided for @onboardingGenderQuestion.
  ///
  /// In ar, this message translates to:
  /// **'لضبط صيغة الخطاب'**
  String get onboardingGenderQuestion;

  /// No description provided for @onboardingAppearance.
  ///
  /// In ar, this message translates to:
  /// **'مظهر التطبيق'**
  String get onboardingAppearance;

  /// No description provided for @onboardingPermissionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'لنضمن وصول الأذان في وقته'**
  String get onboardingPermissionsTitle;

  /// No description provided for @onboardingPermissionsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'كل إذن له سبب واضح، ويمكنك تغييره لاحقاً من «تشخيص الأذان».'**
  String get onboardingPermissionsSubtitle;

  /// No description provided for @onboardingPermNotificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get onboardingPermNotificationsTitle;

  /// No description provided for @onboardingPermNotificationsWhy.
  ///
  /// In ar, this message translates to:
  /// **'ليصلك الأذان والأذكار والتذكيرات.'**
  String get onboardingPermNotificationsWhy;

  /// No description provided for @onboardingPermBatteryTitle.
  ///
  /// In ar, this message translates to:
  /// **'استثناء البطارية'**
  String get onboardingPermBatteryTitle;

  /// No description provided for @onboardingPermBatteryWhy.
  ///
  /// In ar, this message translates to:
  /// **'حتى لا يوقف النظام التطبيق ويفوتك الأذان.'**
  String get onboardingPermBatteryWhy;

  /// No description provided for @onboardingPermBatteryButton.
  ///
  /// In ar, this message translates to:
  /// **'استثناء'**
  String get onboardingPermBatteryButton;

  /// No description provided for @onboardingPermAutoStartTitle.
  ///
  /// In ar, this message translates to:
  /// **'التشغيل التلقائي'**
  String get onboardingPermAutoStartTitle;

  /// No description provided for @onboardingPermAutoStartWhy.
  ///
  /// In ar, this message translates to:
  /// **'مهم في أوبو وشاومي وسامسونج: فعّل النشاط في الخلفية ثم ارجع.'**
  String get onboardingPermAutoStartWhy;

  /// No description provided for @onboardingPermAutoStartButton.
  ///
  /// In ar, this message translates to:
  /// **'فتح'**
  String get onboardingPermAutoStartButton;

  /// No description provided for @onboardingPermLocationTitle.
  ///
  /// In ar, this message translates to:
  /// **'الموقع (اختياري)'**
  String get onboardingPermLocationTitle;

  /// No description provided for @onboardingPermLocationWhy.
  ///
  /// In ar, this message translates to:
  /// **'لدقة المواقيت والقبلة، ويمكنك اختيار مدينتك يدوياً.'**
  String get onboardingPermLocationWhy;

  /// No description provided for @onboardingMicNote.
  ///
  /// In ar, this message translates to:
  /// **'المايكروفون يُطلب فقط عند أول تسجيل صوت.'**
  String get onboardingMicNote;

  /// No description provided for @onboardingLocationDeniedForever.
  ///
  /// In ar, this message translates to:
  /// **'الموقع مرفوض نهائياً — يمكنك اختيار مدينتك يدوياً داخل التطبيق'**
  String get onboardingLocationDeniedForever;

  /// No description provided for @onboardingAutoStartFallback.
  ///
  /// In ar, this message translates to:
  /// **'افتح: الإعدادات ← التطبيقات ← الثعلب ← استخدام البطارية ← السماح بالنشاط في الخلفية'**
  String get onboardingAutoStartFallback;

  /// No description provided for @onboardingReadyDefaultName.
  ///
  /// In ar, this message translates to:
  /// **'صديقي'**
  String get onboardingReadyDefaultName;

  /// No description provided for @onboardingReadyDone.
  ///
  /// In ar, this message translates to:
  /// **'ضبطنا الأساسيات، وسيصلك الأذان في وقته بإذن الله.'**
  String get onboardingReadyDone;

  /// No description provided for @onboardingReadyPending.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك إكمال الأذونات لاحقاً من «تشخيص الأذان والإشعارات» في قسم رفيق.'**
  String get onboardingReadyPending;

  /// دعاء — محتوى ديني يبقى عربيًا في كل اللغات
  ///
  /// In ar, this message translates to:
  /// **'تقبّل الله طاعتكم 🌙'**
  String get onboardingReadyDua;

  /// No description provided for @settingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات والتخصيص'**
  String get settingsTitle;

  /// No description provided for @settingsAppearanceGroup.
  ///
  /// In ar, this message translates to:
  /// **'المظهر والهوية اللونية'**
  String get settingsAppearanceGroup;

  /// No description provided for @settingsAccentLabel.
  ///
  /// In ar, this message translates to:
  /// **'لون الثيم المفضل للتطبيق:'**
  String get settingsAccentLabel;

  /// No description provided for @settingsLanguageGroup.
  ///
  /// In ar, this message translates to:
  /// **'اللغة / Language'**
  String get settingsLanguageGroup;

  /// No description provided for @settingsLanguagePilotNote.
  ///
  /// In ar, this message translates to:
  /// **'تجريبي: الترجمة الإنجليزية تتوسع شاشةً شاشة؛ الشاشات غير المترجمة بعد تبقى بالعربية.'**
  String get settingsLanguagePilotNote;

  /// No description provided for @settingsLanguageArabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get settingsLanguageArabic;

  /// No description provided for @settingsLanguageEnglish.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get settingsLanguageEnglish;

  /// No description provided for @settingsNotificationsGroup.
  ///
  /// In ar, this message translates to:
  /// **'الأذان والتنبيهات'**
  String get settingsNotificationsGroup;

  /// No description provided for @settingsAllNotifications.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل كل التنبيهات'**
  String get settingsAllNotifications;

  /// No description provided for @settingsAllNotificationsSub.
  ///
  /// In ar, this message translates to:
  /// **'الأذان والأذكار والورد والمناسبات'**
  String get settingsAllNotificationsSub;

  /// No description provided for @settingsFollowRinger.
  ///
  /// In ar, this message translates to:
  /// **'الأذان يحترم وضع الصامت'**
  String get settingsFollowRinger;

  /// No description provided for @settingsFollowRingerSub.
  ///
  /// In ar, this message translates to:
  /// **'عند الصامت أو الاهتزاز: إشعار بدون صوت أذان'**
  String get settingsFollowRingerSub;

  /// No description provided for @settingsNotificationsCenter.
  ///
  /// In ar, this message translates to:
  /// **'مركز الإشعارات'**
  String get settingsNotificationsCenter;

  /// No description provided for @settingsNotificationsCenterSub.
  ///
  /// In ar, this message translates to:
  /// **'الأذان، المؤذن، الصوت، الأذكار والمناسبات'**
  String get settingsNotificationsCenterSub;

  /// No description provided for @settingsPrayerTimesGroup.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت الصلاة'**
  String get settingsPrayerTimesGroup;

  /// No description provided for @settingsCalculationMethod.
  ///
  /// In ar, this message translates to:
  /// **'طريقة حساب المواقيت'**
  String get settingsCalculationMethod;

  /// No description provided for @settingsManualOffset.
  ///
  /// In ar, this message translates to:
  /// **'تعديل يدوي ±30 دقيقة'**
  String get settingsManualOffset;

  /// No description provided for @settingsResetDefaults.
  ///
  /// In ar, this message translates to:
  /// **'رجّع الإعدادات الافتراضية'**
  String get settingsResetDefaults;

  /// No description provided for @settingsOffsetNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون تعديل'**
  String get settingsOffsetNone;

  /// No description provided for @settingsOffsetLess.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة أقل'**
  String get settingsOffsetLess;

  /// No description provided for @settingsOffsetMore.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة أكثر'**
  String get settingsOffsetMore;

  /// No description provided for @settingsBackupTitle.
  ///
  /// In ar, this message translates to:
  /// **'النسخ الاحتياطي والاستعادة'**
  String get settingsBackupTitle;

  /// No description provided for @settingsBackupSub.
  ///
  /// In ar, this message translates to:
  /// **'تصدير بياناتك أو استرجاعها من شاشة النسخ الاحتياطي'**
  String get settingsBackupSub;

  /// No description provided for @settingsExperienceGroup.
  ///
  /// In ar, this message translates to:
  /// **'التجربة'**
  String get settingsExperienceGroup;

  /// No description provided for @settingsHaptics.
  ///
  /// In ar, this message translates to:
  /// **'الاهتزاز التفاعلي'**
  String get settingsHaptics;

  /// No description provided for @settingsHapticsSub.
  ///
  /// In ar, this message translates to:
  /// **'اهتزاز خفيف عند التسبيح والضغط والتنقل'**
  String get settingsHapticsSub;

  /// No description provided for @settingsUpdateCheck.
  ///
  /// In ar, this message translates to:
  /// **'فحص التحديثات تلقائيًا'**
  String get settingsUpdateCheck;

  /// No description provided for @settingsUpdateCheckSub.
  ///
  /// In ar, this message translates to:
  /// **'فحص هادئ لأحدث إصدار مرة كل 24 ساعة كحد أقصى عند فتح «المزيد»'**
  String get settingsUpdateCheckSub;

  /// No description provided for @settingsVaultSecure.
  ///
  /// In ar, this message translates to:
  /// **'حماية شاشة الخزنة'**
  String get settingsVaultSecure;

  /// No description provided for @settingsVaultSecureSub.
  ///
  /// In ar, this message translates to:
  /// **'منع لقطات الشاشة وإخفاء الخزنة في قائمة التطبيقات الأخيرة'**
  String get settingsVaultSecureSub;

  /// No description provided for @settingsSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في كل الإعدادات… (مثال: المؤذن، النسخ الاحتياطي، dark)'**
  String get settingsSearchHint;

  /// No description provided for @settingsSearchClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get settingsSearchClear;

  /// No description provided for @settingsNoResultsTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا إعداد بهذا الاسم'**
  String get settingsNoResultsTitle;

  /// No description provided for @settingsNoResultsSub.
  ///
  /// In ar, this message translates to:
  /// **'جرّب كلمة أخرى أو جزءًا من الاسم، بالعربية أو الإنجليزية.'**
  String get settingsNoResultsSub;

  /// No description provided for @settingsProfileGroup.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي'**
  String get settingsProfileGroup;

  /// No description provided for @settingsProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي والهوية'**
  String get settingsProfileTitle;

  /// No description provided for @settingsProfileSub.
  ///
  /// In ar, this message translates to:
  /// **'الاسم، شخصية الثعلب، الجنس، الشعار وهدف التركيز اليومي'**
  String get settingsProfileSub;

  /// No description provided for @settingsThemeModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع المظهر'**
  String get settingsThemeModeTitle;

  /// No description provided for @settingsThemeModeSub.
  ///
  /// In ar, this message translates to:
  /// **'فاتح أو ليلي أو حسب نظام الجهاز'**
  String get settingsThemeModeSub;

  /// No description provided for @settingsAccentTitle.
  ///
  /// In ar, this message translates to:
  /// **'لون الثيم'**
  String get settingsAccentTitle;

  /// No description provided for @settingsAccentSub.
  ///
  /// In ar, this message translates to:
  /// **'لون التمييز المستخدم في التطبيق كله'**
  String get settingsAccentSub;

  /// No description provided for @settingsLanguageTitle.
  ///
  /// In ar, this message translates to:
  /// **'لغة التطبيق'**
  String get settingsLanguageTitle;

  /// No description provided for @settingsLanguageSub.
  ///
  /// In ar, this message translates to:
  /// **'العربية أو الإنجليزية (تجريبي)'**
  String get settingsLanguageSub;

  /// No description provided for @settingsMuezzinTitle.
  ///
  /// In ar, this message translates to:
  /// **'المؤذن وصوت الأذان'**
  String get settingsMuezzinTitle;

  /// No description provided for @settingsMuezzinSub.
  ///
  /// In ar, this message translates to:
  /// **'اختيار المؤذن ومستوى الصوت واستيراد صوتك — في مركز الإشعارات'**
  String get settingsMuezzinSub;

  /// No description provided for @settingsReminderTimesTitle.
  ///
  /// In ar, this message translates to:
  /// **'أوقات تذكير الأذكار والورد'**
  String get settingsReminderTimesTitle;

  /// No description provided for @settingsReminderTimesSub.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصباح والمساء والنوم والورد اليومي — في مركز الإشعارات'**
  String get settingsReminderTimesSub;

  /// No description provided for @settingsHijriOffsetTitle.
  ///
  /// In ar, this message translates to:
  /// **'فرق الهلال (التقويم الهجري)'**
  String get settingsHijriOffsetTitle;

  /// No description provided for @settingsHijriOffsetSub.
  ///
  /// In ar, this message translates to:
  /// **'تقديم أو تأخير التاريخ الهجري حتى يومين — في شاشة المناسبات'**
  String get settingsHijriOffsetSub;

  /// No description provided for @settingsDataPrivacyGroup.
  ///
  /// In ar, this message translates to:
  /// **'البيانات والخصوصية'**
  String get settingsDataPrivacyGroup;

  /// No description provided for @settingsAboutGroup.
  ///
  /// In ar, this message translates to:
  /// **'حول التطبيق والمساعدة'**
  String get settingsAboutGroup;

  /// No description provided for @settingsLicensesTitle.
  ///
  /// In ar, this message translates to:
  /// **'التراخيص والإسناد'**
  String get settingsLicensesTitle;

  /// No description provided for @settingsLicensesSub.
  ///
  /// In ar, this message translates to:
  /// **'تراخيص الحزم وإسناد المحتوى ومصادره'**
  String get settingsLicensesSub;

  /// No description provided for @settingsErrorLogTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل الأخطاء'**
  String get settingsErrorLogTitle;

  /// No description provided for @settingsErrorLogSub.
  ///
  /// In ar, this message translates to:
  /// **'آخر الأخطاء على الجهاز ومشاركتها أو مسحها'**
  String get settingsErrorLogSub;

  /// No description provided for @settingsReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'بلّغ عن مشكلة'**
  String get settingsReportTitle;

  /// No description provided for @settingsReportSub.
  ///
  /// In ar, this message translates to:
  /// **'اكتب ما حدث وأرسل السجل معه'**
  String get settingsReportSub;

  /// No description provided for @settingsAboutDeveloperTitle.
  ///
  /// In ar, this message translates to:
  /// **'عن المطوّر'**
  String get settingsAboutDeveloperTitle;

  /// No description provided for @settingsAboutDeveloperSub.
  ///
  /// In ar, this message translates to:
  /// **'التواصل مع المطوّر ورقم إصدار التطبيق'**
  String get settingsAboutDeveloperSub;

  /// No description provided for @settingsVersionTitle.
  ///
  /// In ar, this message translates to:
  /// **'إصدار التطبيق'**
  String get settingsVersionTitle;

  /// No description provided for @settingsHereBadge.
  ///
  /// In ar, this message translates to:
  /// **'في هذه الشاشة'**
  String get settingsHereBadge;

  /// No description provided for @prayerFajr.
  ///
  /// In ar, this message translates to:
  /// **'الفجر'**
  String get prayerFajr;

  /// No description provided for @prayerSunrise.
  ///
  /// In ar, this message translates to:
  /// **'الشروق'**
  String get prayerSunrise;

  /// No description provided for @prayerDhuhr.
  ///
  /// In ar, this message translates to:
  /// **'الظهر'**
  String get prayerDhuhr;

  /// No description provided for @prayerAsr.
  ///
  /// In ar, this message translates to:
  /// **'العصر'**
  String get prayerAsr;

  /// No description provided for @prayerMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'المغرب'**
  String get prayerMaghrib;

  /// No description provided for @prayerIsha.
  ///
  /// In ar, this message translates to:
  /// **'العشاء'**
  String get prayerIsha;

  /// No description provided for @methodAuto.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي حسب الموقع'**
  String get methodAuto;

  /// No description provided for @methodEgyptian.
  ///
  /// In ar, this message translates to:
  /// **'الهيئة المصرية العامة للمساحة'**
  String get methodEgyptian;

  /// No description provided for @methodUmmAlQura.
  ///
  /// In ar, this message translates to:
  /// **'أم القرى — مكة المكرمة'**
  String get methodUmmAlQura;

  /// No description provided for @methodMuslimWorldLeague.
  ///
  /// In ar, this message translates to:
  /// **'رابطة العالم الإسلامي'**
  String get methodMuslimWorldLeague;

  /// No description provided for @methodKarachi.
  ///
  /// In ar, this message translates to:
  /// **'جامعة العلوم الإسلامية — كراتشي'**
  String get methodKarachi;

  /// No description provided for @methodDubai.
  ///
  /// In ar, this message translates to:
  /// **'دبي'**
  String get methodDubai;

  /// No description provided for @methodKuwait.
  ///
  /// In ar, this message translates to:
  /// **'الكويت'**
  String get methodKuwait;

  /// No description provided for @methodQatar.
  ///
  /// In ar, this message translates to:
  /// **'قطر'**
  String get methodQatar;

  /// No description provided for @methodTurkey.
  ///
  /// In ar, this message translates to:
  /// **'تركيا'**
  String get methodTurkey;

  /// No description provided for @methodNorthAmerica.
  ///
  /// In ar, this message translates to:
  /// **'ISNA — أمريكا الشمالية'**
  String get methodNorthAmerica;

  /// No description provided for @accentFoxOrange.
  ///
  /// In ar, this message translates to:
  /// **'برتقالي الثعلب'**
  String get accentFoxOrange;

  /// No description provided for @accentRoyalBlue.
  ///
  /// In ar, this message translates to:
  /// **'الأزرق الملكي'**
  String get accentRoyalBlue;

  /// No description provided for @accentEmerald.
  ///
  /// In ar, this message translates to:
  /// **'الأخضر الزمردي'**
  String get accentEmerald;

  /// No description provided for @accentAmethyst.
  ///
  /// In ar, this message translates to:
  /// **'البنفسجي الفاخر'**
  String get accentAmethyst;

  /// No description provided for @accentCrimson.
  ///
  /// In ar, this message translates to:
  /// **'الياقوتي الدافئ'**
  String get accentCrimson;

  /// No description provided for @onboardingReadyTitle.
  ///
  /// In ar, this message translates to:
  /// **'جاهز يا {name}!'**
  String onboardingReadyTitle(String name);

  /// No description provided for @settingsOffsetMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{value} د'**
  String settingsOffsetMinutes(String value);

  /// No description provided for @themeSystem.
  ///
  /// In ar, this message translates to:
  /// **'📱 حسب النظام'**
  String get themeSystem;

  /// No description provided for @gallerySearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو المجلد أو الشهر أو النوع…'**
  String get gallerySearchHint;

  /// No description provided for @gallerySearchEnd.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء البحث'**
  String get gallerySearchEnd;

  /// No description provided for @gallerySearchClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get gallerySearchClear;

  /// No description provided for @gallerySortTooltip.
  ///
  /// In ar, this message translates to:
  /// **'ترتيب الوسائط'**
  String get gallerySortTooltip;

  /// No description provided for @gallerySortNewest.
  ///
  /// In ar, this message translates to:
  /// **'الأحدث أولاً'**
  String get gallerySortNewest;

  /// No description provided for @gallerySortOldest.
  ///
  /// In ar, this message translates to:
  /// **'الأقدم أولاً'**
  String get gallerySortOldest;

  /// No description provided for @gallerySortNameAsc.
  ///
  /// In ar, this message translates to:
  /// **'الاسم أبجدياً (أ - ي)'**
  String get gallerySortNameAsc;

  /// No description provided for @gallerySortNameDesc.
  ///
  /// In ar, this message translates to:
  /// **'الاسم أبجدياً (ي - أ)'**
  String get gallerySortNameDesc;

  /// No description provided for @gallerySortLargest.
  ///
  /// In ar, this message translates to:
  /// **'الأكبر أبعادًا أولاً'**
  String get gallerySortLargest;

  /// No description provided for @gallerySortLongest.
  ///
  /// In ar, this message translates to:
  /// **'الأطول فيديو أولاً'**
  String get gallerySortLongest;

  /// No description provided for @galleryFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get galleryFilterAll;

  /// No description provided for @galleryFilterImages.
  ///
  /// In ar, this message translates to:
  /// **'صور'**
  String get galleryFilterImages;

  /// No description provided for @galleryFilterVideos.
  ///
  /// In ar, this message translates to:
  /// **'فيديو'**
  String get galleryFilterVideos;

  /// No description provided for @galleryFilterToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get galleryFilterToday;

  /// No description provided for @galleryFilterLastWeek.
  ///
  /// In ar, this message translates to:
  /// **'آخر 7 أيام'**
  String get galleryFilterLastWeek;

  /// No description provided for @galleryFilterThisMonth.
  ///
  /// In ar, this message translates to:
  /// **'هذا الشهر'**
  String get galleryFilterThisMonth;

  /// No description provided for @galleryFilterThisYear.
  ///
  /// In ar, this message translates to:
  /// **'هذه السنة'**
  String get galleryFilterThisYear;

  /// No description provided for @galleryFilterPortrait.
  ///
  /// In ar, this message translates to:
  /// **'طولية'**
  String get galleryFilterPortrait;

  /// No description provided for @galleryFilterLandscape.
  ///
  /// In ar, this message translates to:
  /// **'عرضية'**
  String get galleryFilterLandscape;

  /// No description provided for @galleryFilterSquare.
  ///
  /// In ar, this message translates to:
  /// **'مربعة'**
  String get galleryFilterSquare;

  /// No description provided for @galleryFilterFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة فقط'**
  String get galleryFilterFavorites;

  /// No description provided for @galleryFilterClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح الفلاتر'**
  String get galleryFilterClear;

  /// No description provided for @gallerySearchResults.
  ///
  /// In ar, this message translates to:
  /// **'{count} نتيجة'**
  String gallerySearchResults(int count);

  /// No description provided for @gallerySearchNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا نتائج مطابقة — جرّب كلمة أخرى أو امسح الفلاتر'**
  String get gallerySearchNoResults;

  /// No description provided for @tasbihTitle.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get tasbihTitle;

  /// No description provided for @tasbihVibrationOff.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الاهتزاز'**
  String get tasbihVibrationOff;

  /// No description provided for @tasbihVibrationOn.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الاهتزاز'**
  String get tasbihVibrationOn;

  /// No description provided for @tasbihAddCustom.
  ///
  /// In ar, this message translates to:
  /// **'ذكر جديد'**
  String get tasbihAddCustom;

  /// No description provided for @tasbihEditCustom.
  ///
  /// In ar, this message translates to:
  /// **'تحرير الذكر المخصص'**
  String get tasbihEditCustom;

  /// No description provided for @tasbihCustomSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة ذكر'**
  String get tasbihCustomSheetTitle;

  /// No description provided for @tasbihCustomEditTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحرير الذكر المخصص'**
  String get tasbihCustomEditTitle;

  /// No description provided for @tasbihCustomHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الذكر هنا (مثال: رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ)...'**
  String get tasbihCustomHint;

  /// No description provided for @tasbihGoalForRound.
  ///
  /// In ar, this message translates to:
  /// **'الهدف المطلوب للحلقة:'**
  String get tasbihGoalForRound;

  /// No description provided for @tasbihSaveAndStart.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الذكر'**
  String get tasbihSaveAndStart;

  /// No description provided for @tasbihSaveChanges.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التعديل'**
  String get tasbihSaveChanges;

  /// No description provided for @tasbihDeleteCustom.
  ///
  /// In ar, this message translates to:
  /// **'حذف الذكر المخصص'**
  String get tasbihDeleteCustom;

  /// No description provided for @tasbihTargetSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'هدف الجولة'**
  String get tasbihTargetSheetTitle;

  /// No description provided for @tasbihCurrentTarget.
  ///
  /// In ar, this message translates to:
  /// **'الحالي: {target}'**
  String tasbihCurrentTarget(String target);

  /// No description provided for @tasbihTargetCount.
  ///
  /// In ar, this message translates to:
  /// **'{target} تسبيحة'**
  String tasbihTargetCount(String target);

  /// No description provided for @tasbihCustomTargetHint.
  ///
  /// In ar, this message translates to:
  /// **'أو اكتب هدفاً مخصصاً (مثل 70)...'**
  String get tasbihCustomTargetHint;

  /// No description provided for @tasbihApply.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق'**
  String get tasbihApply;

  /// No description provided for @tasbihCompletedNext.
  ///
  /// In ar, this message translates to:
  /// **'تم إتمام الذكر، ننتقل إلى: {phrase}'**
  String tasbihCompletedNext(String phrase);

  /// No description provided for @tasbihRounds.
  ///
  /// In ar, this message translates to:
  /// **'الدورات'**
  String get tasbihRounds;

  /// No description provided for @tasbihGoalTap.
  ///
  /// In ar, this message translates to:
  /// **'الهدف (اضغط)'**
  String get tasbihGoalTap;

  /// No description provided for @tasbihToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get tasbihToday;

  /// No description provided for @tasbihLifetime.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي العام'**
  String get tasbihLifetime;

  /// No description provided for @tasbihStyleBeads.
  ///
  /// In ar, this message translates to:
  /// **'سبحة الخرز التفاعلية'**
  String get tasbihStyleBeads;

  /// No description provided for @tasbihStyleRing.
  ///
  /// In ar, this message translates to:
  /// **'خاتم التسبيح الرقمي'**
  String get tasbihStyleRing;

  /// No description provided for @tasbihReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة'**
  String get tasbihReset;

  /// No description provided for @tasbihGoalButton.
  ///
  /// In ar, this message translates to:
  /// **'الهدف: {target}'**
  String tasbihGoalButton(String target);

  /// No description provided for @tasbihTapToCount.
  ///
  /// In ar, this message translates to:
  /// **'المس الدائرة للتسبيح'**
  String get tasbihTapToCount;

  /// No description provided for @tasbihProgressLine.
  ///
  /// In ar, this message translates to:
  /// **'أنجزت {percent}٪ — متبقٍّ {remaining}'**
  String tasbihProgressLine(String percent, String remaining);

  /// No description provided for @tasbihLast7Days.
  ///
  /// In ar, this message translates to:
  /// **'آخر ٧ أيام'**
  String get tasbihLast7Days;

  /// No description provided for @tasbihWeekTotal.
  ///
  /// In ar, this message translates to:
  /// **'مجموع الأسبوع: {total}'**
  String tasbihWeekTotal(String total);

  /// No description provided for @tasbihCounterSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{phrase}، العدّاد {count} من {target}، اضغط للتسبيح'**
  String tasbihCounterSemantics(String phrase, String count, String target);

  /// No description provided for @tasbihGoalSemantics.
  ///
  /// In ar, this message translates to:
  /// **'الهدف {count} من {target}، اضغط لتغيير الهدف'**
  String tasbihGoalSemantics(String count, String target);

  /// No description provided for @tasbihHistorySemantics.
  ///
  /// In ar, this message translates to:
  /// **'تسبيح آخر سبعة أيام، مجموع الأسبوع {total}، وأعلى يوم {best}'**
  String tasbihHistorySemantics(String total, String best);

  /// No description provided for @musicArtist.
  ///
  /// In ar, this message translates to:
  /// **'المؤدي'**
  String get musicArtist;

  /// No description provided for @musicAlbum.
  ///
  /// In ar, this message translates to:
  /// **'الألبوم'**
  String get musicAlbum;

  /// No description provided for @musicSortByArtist.
  ///
  /// In ar, this message translates to:
  /// **'حسب المؤدي'**
  String get musicSortByArtist;

  /// No description provided for @musicSortByAlbum.
  ///
  /// In ar, this message translates to:
  /// **'حسب الألبوم'**
  String get musicSortByAlbum;

  /// No description provided for @qrTitle.
  ///
  /// In ar, this message translates to:
  /// **'منشئ رمز QR'**
  String get qrTitle;

  /// No description provided for @qrKindText.
  ///
  /// In ar, this message translates to:
  /// **'نص'**
  String get qrKindText;

  /// No description provided for @qrKindUrl.
  ///
  /// In ar, this message translates to:
  /// **'رابط'**
  String get qrKindUrl;

  /// No description provided for @qrKindWifi.
  ///
  /// In ar, this message translates to:
  /// **'واي فاي'**
  String get qrKindWifi;

  /// No description provided for @qrKindContact.
  ///
  /// In ar, this message translates to:
  /// **'جهة اتصال'**
  String get qrKindContact;

  /// No description provided for @qrTextLabel.
  ///
  /// In ar, this message translates to:
  /// **'النص'**
  String get qrTextLabel;

  /// No description provided for @qrTextHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب أي نص…'**
  String get qrTextHint;

  /// No description provided for @qrUrlLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرابط'**
  String get qrUrlLabel;

  /// No description provided for @qrUrlHint.
  ///
  /// In ar, this message translates to:
  /// **'example.com'**
  String get qrUrlHint;

  /// No description provided for @qrWifiSsid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الشبكة (SSID)'**
  String get qrWifiSsid;

  /// No description provided for @qrWifiPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة سر الشبكة'**
  String get qrWifiPassword;

  /// No description provided for @qrWifiSecurity.
  ///
  /// In ar, this message translates to:
  /// **'نوع الحماية'**
  String get qrWifiSecurity;

  /// No description provided for @qrWifiWpa.
  ///
  /// In ar, this message translates to:
  /// **'WPA/WPA2'**
  String get qrWifiWpa;

  /// No description provided for @qrWifiWep.
  ///
  /// In ar, this message translates to:
  /// **'WEP'**
  String get qrWifiWep;

  /// No description provided for @qrWifiNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون كلمة سر'**
  String get qrWifiNone;

  /// No description provided for @qrWifiHidden.
  ///
  /// In ar, this message translates to:
  /// **'شبكة مخفية'**
  String get qrWifiHidden;

  /// No description provided for @qrWifiHiddenSub.
  ///
  /// In ar, this message translates to:
  /// **'فعّلها لو اسم الشبكة لا يظهر في البحث'**
  String get qrWifiHiddenSub;

  /// No description provided for @qrContactName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get qrContactName;

  /// No description provided for @qrContactPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم الهاتف'**
  String get qrContactPhone;

  /// No description provided for @qrContactEmail.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get qrContactEmail;

  /// No description provided for @qrContactOrg.
  ///
  /// In ar, this message translates to:
  /// **'الجهة / الشركة'**
  String get qrContactOrg;

  /// No description provided for @qrContactUrl.
  ///
  /// In ar, this message translates to:
  /// **'موقع إلكتروني'**
  String get qrContactUrl;

  /// No description provided for @qrPreviewEmpty.
  ///
  /// In ar, this message translates to:
  /// **'اكتب المحتوى وسيظهر الرمز هنا فورًا'**
  String get qrPreviewEmpty;

  /// No description provided for @qrPreviewSemantics.
  ///
  /// In ar, this message translates to:
  /// **'رمز QR جاهز للمسح: {title}'**
  String qrPreviewSemantics(String title);

  /// No description provided for @qrErrorEmpty.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى فارغ — اكتب شيئًا أولًا'**
  String get qrErrorEmpty;

  /// No description provided for @qrErrorInvalidUrl.
  ///
  /// In ar, this message translates to:
  /// **'الرابط غير صالح — تأكد من صيغته'**
  String get qrErrorInvalidUrl;

  /// No description provided for @qrErrorMissingSsid.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم شبكة الواي فاي'**
  String get qrErrorMissingSsid;

  /// No description provided for @qrErrorMissingWifiPassword.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة سر الشبكة أو اختر «بدون كلمة سر»'**
  String get qrErrorMissingWifiPassword;

  /// No description provided for @qrErrorMissingContactName.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم جهة الاتصال'**
  String get qrErrorMissingContactName;

  /// No description provided for @qrErrorInvalidEmail.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني غير صالح'**
  String get qrErrorInvalidEmail;

  /// No description provided for @qrErrorTooLong.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى أطول مما يستوعبه رمز واحد — قصّره أو اختر تصحيح خطأ أقل'**
  String get qrErrorTooLong;

  /// No description provided for @qrStyleTitle.
  ///
  /// In ar, this message translates to:
  /// **'الشكل والجودة'**
  String get qrStyleTitle;

  /// No description provided for @qrModuleSquare.
  ///
  /// In ar, this message translates to:
  /// **'مربعات'**
  String get qrModuleSquare;

  /// No description provided for @qrModuleRounded.
  ///
  /// In ar, this message translates to:
  /// **'زوايا ناعمة'**
  String get qrModuleRounded;

  /// No description provided for @qrColorLabel.
  ///
  /// In ar, this message translates to:
  /// **'لون الرمز'**
  String get qrColorLabel;

  /// No description provided for @qrColorBlack.
  ///
  /// In ar, this message translates to:
  /// **'أسود'**
  String get qrColorBlack;

  /// No description provided for @qrColorNavy.
  ///
  /// In ar, this message translates to:
  /// **'كحلي'**
  String get qrColorNavy;

  /// No description provided for @qrColorGreen.
  ///
  /// In ar, this message translates to:
  /// **'أخضر غامق'**
  String get qrColorGreen;

  /// No description provided for @qrColorBrown.
  ///
  /// In ar, this message translates to:
  /// **'بني'**
  String get qrColorBrown;

  /// No description provided for @qrColorPurple.
  ///
  /// In ar, this message translates to:
  /// **'بنفسجي غامق'**
  String get qrColorPurple;

  /// No description provided for @qrStyleHint.
  ///
  /// In ar, this message translates to:
  /// **'الخلفية بيضاء دائمًا والألوان غامقة، حتى يقرأ أي ماسح الرمز بثقة.'**
  String get qrStyleHint;

  /// No description provided for @qrErrorLevelLabel.
  ///
  /// In ar, this message translates to:
  /// **'تصحيح الخطأ'**
  String get qrErrorLevelLabel;

  /// No description provided for @qrLevelLow.
  ///
  /// In ar, this message translates to:
  /// **'منخفض'**
  String get qrLevelLow;

  /// No description provided for @qrLevelMedium.
  ///
  /// In ar, this message translates to:
  /// **'متوسط'**
  String get qrLevelMedium;

  /// No description provided for @qrLevelQuartile.
  ///
  /// In ar, this message translates to:
  /// **'عالٍ'**
  String get qrLevelQuartile;

  /// No description provided for @qrLevelHigh.
  ///
  /// In ar, this message translates to:
  /// **'الأعلى'**
  String get qrLevelHigh;

  /// No description provided for @qrLevelHint.
  ///
  /// In ar, this message translates to:
  /// **'الأعلى يتحمّل الخدش والحجب أكثر، لكنه يكثّف الرمز.'**
  String get qrLevelHint;

  /// No description provided for @qrExportSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم الصورة'**
  String get qrExportSize;

  /// No description provided for @qrShareImage.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الصورة'**
  String get qrShareImage;

  /// No description provided for @qrSaveImage.
  ///
  /// In ar, this message translates to:
  /// **'حفظ في المعرض'**
  String get qrSaveImage;

  /// No description provided for @qrCopyPayload.
  ///
  /// In ar, this message translates to:
  /// **'نسخ المحتوى'**
  String get qrCopyPayload;

  /// No description provided for @qrSaveToHistory.
  ///
  /// In ar, this message translates to:
  /// **'حفظ في السجل'**
  String get qrSaveToHistory;

  /// No description provided for @qrFavorite.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للمفضلة'**
  String get qrFavorite;

  /// No description provided for @qrUnfavorite.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المفضلة'**
  String get qrUnfavorite;

  /// No description provided for @qrSavedToHistory.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ في السجل ✓'**
  String get qrSavedToHistory;

  /// No description provided for @qrSavedToGallery.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت الصورة في ألبوم Thalab ✓'**
  String get qrSavedToGallery;

  /// No description provided for @qrSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الصورة — تأكد من إذن الصور وجرّب مرة أخرى'**
  String get qrSaveFailed;

  /// No description provided for @qrShareFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت مشاركة الصورة، جرّب مرة أخرى'**
  String get qrShareFailed;

  /// No description provided for @qrCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ المحتوى ✓'**
  String get qrCopied;

  /// No description provided for @qrHistoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'السجل'**
  String get qrHistoryTitle;

  /// No description provided for @qrFavoritesTitle.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get qrFavoritesTitle;

  /// No description provided for @qrHistoryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا رموز محفوظة بعد — أنشئ رمزًا واحفظه ليظهر هنا.'**
  String get qrHistoryEmpty;

  /// No description provided for @qrHistoryPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'السجل يبقى على جهازك فقط، ولا يدخل النسخة الاحتياطية (قد يحمل كلمات سر واي فاي).'**
  String get qrHistoryPrivacy;

  /// No description provided for @qrClearHistory.
  ///
  /// In ar, this message translates to:
  /// **'مسح السجل'**
  String get qrClearHistory;

  /// No description provided for @qrClearHistoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح كل السجل؟'**
  String get qrClearHistoryTitle;

  /// No description provided for @qrClearHistoryBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف كل الرموز المحفوظة والمفضلة من هذا الجهاز.'**
  String get qrClearHistoryBody;

  /// No description provided for @qrDeleteEntry.
  ///
  /// In ar, this message translates to:
  /// **'حذف من السجل'**
  String get qrDeleteEntry;

  /// No description provided for @qrCharsCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} حرف'**
  String qrCharsCount(String count);

  /// No description provided for @qrLocalNote.
  ///
  /// In ar, this message translates to:
  /// **'يُنشأ الرمز على جهازك بالكامل، بلا إنترنت وبلا إرسال أي بيانات.'**
  String get qrLocalNote;

  /// No description provided for @qiblaTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه القبلة'**
  String get qiblaTitle;

  /// No description provided for @qiblaPickCityOffline.
  ///
  /// In ar, this message translates to:
  /// **'اختيار المدينة أوفلاين'**
  String get qiblaPickCityOffline;

  /// No description provided for @qiblaPickCityOfflineTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختيار المدينة أوفلاين للقبلة'**
  String get qiblaPickCityOfflineTitle;

  /// No description provided for @qiblaRefreshGps.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الموقع (GPS)'**
  String get qiblaRefreshGps;

  /// No description provided for @qiblaEnableGps.
  ///
  /// In ar, this message translates to:
  /// **'يرجى تفعيل الموقع (GPS) أو اختيار مدينتك من القائمة'**
  String get qiblaEnableGps;

  /// No description provided for @qiblaSavedLocation.
  ///
  /// In ar, this message translates to:
  /// **'موقعك المحفوظ'**
  String get qiblaSavedLocation;

  /// No description provided for @qiblaCurrentLocation.
  ///
  /// In ar, this message translates to:
  /// **'موقعك الحالي ({coords})'**
  String qiblaCurrentLocation(String coords);

  /// No description provided for @qiblaAngleFromNorth.
  ///
  /// In ar, this message translates to:
  /// **'زاوية القبلة: {angle}° من الشمال ({direction})'**
  String qiblaAngleFromNorth(String angle, String direction);

  /// No description provided for @qiblaAligned.
  ///
  /// In ar, this message translates to:
  /// **'أنت الآن باتجاه الكعبة المشرفة تماماً ✓'**
  String get qiblaAligned;

  /// No description provided for @qiblaTurnRight.
  ///
  /// In ar, this message translates to:
  /// **'أدِر الهاتف لليمين بمقدار {degrees}°'**
  String qiblaTurnRight(String degrees);

  /// No description provided for @qiblaTurnLeft.
  ///
  /// In ar, this message translates to:
  /// **'أدِر الهاتف لليسار بمقدار {degrees}°'**
  String qiblaTurnLeft(String degrees);

  /// No description provided for @qiblaAngleLabel.
  ///
  /// In ar, this message translates to:
  /// **'زاوية القبلة'**
  String get qiblaAngleLabel;

  /// No description provided for @qiblaDistanceLabel.
  ///
  /// In ar, this message translates to:
  /// **'المسافة للكعبة'**
  String get qiblaDistanceLabel;

  /// No description provided for @qiblaDistanceKm.
  ///
  /// In ar, this message translates to:
  /// **'{km} كم'**
  String qiblaDistanceKm(String km);

  /// No description provided for @qiblaLowAccuracy.
  ///
  /// In ar, this message translates to:
  /// **'دقة الحساس المغناطيسي منخفضة؛ حرّك الهاتف في الهواء على شكل رقم 8 لمعايرة البوصلة.'**
  String get qiblaLowAccuracy;

  /// No description provided for @qiblaAccuracyLabel.
  ///
  /// In ar, this message translates to:
  /// **'دقة البوصلة ±{degrees}°'**
  String qiblaAccuracyLabel(String degrees);

  /// No description provided for @qiblaHint.
  ///
  /// In ar, this message translates to:
  /// **'امسك الهاتف مستويًا بعيدًا عن الحديد والمغناطيس.'**
  String get qiblaHint;

  /// No description provided for @qiblaNoCompassTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بوصلة متاحة'**
  String get qiblaNoCompassTitle;

  /// No description provided for @qiblaNoCompassBody.
  ///
  /// In ar, this message translates to:
  /// **'جهازك لا يرسل قراءة بوصلة، فلا يمكن تتبّع دوران الهاتف. اتجاه القبلة من موقعك هو {angle}° من الشمال، أي نحو {direction}. حدّد الشمال ببوصلة خارجية أو بمعلم معروف، ثم أدِر بمقدار الزاوية باتجاه عقارب الساعة.'**
  String qiblaNoCompassBody(String angle, String direction);

  /// No description provided for @qiblaCalibrateTitle.
  ///
  /// In ar, this message translates to:
  /// **'معايرة البوصلة'**
  String get qiblaCalibrateTitle;

  /// No description provided for @qiblaCalibrateBody.
  ///
  /// In ar, this message translates to:
  /// **'إذا بدا الاتجاه غير مستقر: ابتعد عن المعادن والمغناطيس والأجهزة الكهربائية، وحرّك الهاتف في الهواء على شكل رقم 8 عدة مرات، ثم ضعه أفقياً وانتظر ثبات القراءة.'**
  String get qiblaCalibrateBody;

  /// No description provided for @qiblaDirN.
  ///
  /// In ar, this message translates to:
  /// **'الشمال'**
  String get qiblaDirN;

  /// No description provided for @qiblaDirNE.
  ///
  /// In ar, this message translates to:
  /// **'الشمال الشرقي'**
  String get qiblaDirNE;

  /// No description provided for @qiblaDirE.
  ///
  /// In ar, this message translates to:
  /// **'الشرق'**
  String get qiblaDirE;

  /// No description provided for @qiblaDirSE.
  ///
  /// In ar, this message translates to:
  /// **'الجنوب الشرقي'**
  String get qiblaDirSE;

  /// No description provided for @qiblaDirS.
  ///
  /// In ar, this message translates to:
  /// **'الجنوب'**
  String get qiblaDirS;

  /// No description provided for @qiblaDirSW.
  ///
  /// In ar, this message translates to:
  /// **'الجنوب الغربي'**
  String get qiblaDirSW;

  /// No description provided for @qiblaDirW.
  ///
  /// In ar, this message translates to:
  /// **'الغرب'**
  String get qiblaDirW;

  /// No description provided for @qiblaDirNW.
  ///
  /// In ar, this message translates to:
  /// **'الشمال الغربي'**
  String get qiblaDirNW;

  /// No description provided for @qiblaDialSemantics.
  ///
  /// In ar, this message translates to:
  /// **'بوصلة القبلة: زاوية القبلة {angle} درجة نحو {direction}'**
  String qiblaDialSemantics(String angle, String direction);

  /// No description provided for @recorderChapterAt.
  ///
  /// In ar, this message translates to:
  /// **'فصل عند {time} — اضغط للانتقال إليه'**
  String recorderChapterAt(String time);

  /// No description provided for @recorderAddChapterHere.
  ///
  /// In ar, this message translates to:
  /// **'أضف فصلًا هنا'**
  String get recorderAddChapterHere;

  /// No description provided for @recorderChapterAdded.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف فصل عند {time}'**
  String recorderChapterAdded(String time);

  /// No description provided for @recorderChapterExists.
  ///
  /// In ar, this message translates to:
  /// **'يوجد فصل عند هذا الموضع أصلًا'**
  String get recorderChapterExists;

  /// No description provided for @recorderDeleteChapterTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الفصل؟'**
  String get recorderDeleteChapterTitle;

  /// No description provided for @recorderDeleteChapterBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف فصل {time} من هذا التسجيل. التسجيل نفسه لن يتأثر.'**
  String recorderDeleteChapterBody(String time);

  /// No description provided for @recorderChaptersHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط فصلًا للانتقال إليه، واضغطه مطولًا لحذفه'**
  String get recorderChaptersHint;

  /// No description provided for @settingsAsrMadhab.
  ///
  /// In ar, this message translates to:
  /// **'مذهب حساب العصر'**
  String get settingsAsrMadhab;

  /// No description provided for @asrMadhabShafi.
  ///
  /// In ar, this message translates to:
  /// **'الجمهور — مثل الظل (شافعي، مالكي، حنبلي)'**
  String get asrMadhabShafi;

  /// No description provided for @asrMadhabHanafi.
  ///
  /// In ar, this message translates to:
  /// **'الحنفي — مثلا الظل'**
  String get asrMadhabHanafi;

  /// إفصاح أسفل موقع شاشة المواقيت: الطريقة الفعلية ومذهب العصر الفعلي
  ///
  /// In ar, this message translates to:
  /// **'طريقة الحساب: {method} • العصر: {madhab}'**
  String prayerCalcDisclosure(String method, String madhab);

  /// No description provided for @prayerLocationFallback.
  ///
  /// In ar, this message translates to:
  /// **'موقع افتراضي (القاهرة) — حدّد موقعك أو اختر مدينتك لدقة المواقيت'**
  String get prayerLocationFallback;

  /// No description provided for @prayerLocationSourceGps.
  ///
  /// In ar, this message translates to:
  /// **'مصدر الموقع: GPS مباشر'**
  String get prayerLocationSourceGps;

  /// No description provided for @prayerLocationSourceManual.
  ///
  /// In ar, this message translates to:
  /// **'مصدر الموقع: مدينة مختارة يدويًا'**
  String get prayerLocationSourceManual;

  /// No description provided for @prayerPickLocationSemantics.
  ///
  /// In ar, this message translates to:
  /// **'اختيار مدينة المواقيت، الحالية: {label}'**
  String prayerPickLocationSemantics(String label);

  /// No description provided for @prayerUseGpsSemantics.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الموقع بـ GPS'**
  String get prayerUseGpsSemantics;

  /// No description provided for @prayerNextSemantics.
  ///
  /// In ar, this message translates to:
  /// **'الصلاة القادمة {name}، موعد الأذان {time}'**
  String prayerNextSemantics(String name, String time);

  /// No description provided for @hijriTabEvents.
  ///
  /// In ar, this message translates to:
  /// **'المناسبات'**
  String get hijriTabEvents;

  /// No description provided for @hijriTabCalendar.
  ///
  /// In ar, this message translates to:
  /// **'التقويم الشهري'**
  String get hijriTabCalendar;

  /// No description provided for @hijriTabConverter.
  ///
  /// In ar, this message translates to:
  /// **'المحوّل'**
  String get hijriTabConverter;

  /// No description provided for @hijriConverterGregorianToHijri.
  ///
  /// In ar, this message translates to:
  /// **'ميلادي ← هجري'**
  String get hijriConverterGregorianToHijri;

  /// No description provided for @hijriConverterHijriToGregorian.
  ///
  /// In ar, this message translates to:
  /// **'هجري ← ميلادي'**
  String get hijriConverterHijriToGregorian;

  /// No description provided for @hijriConverterPickGregorian.
  ///
  /// In ar, this message translates to:
  /// **'اختر التاريخ الميلادي'**
  String get hijriConverterPickGregorian;

  /// No description provided for @hijriConverterYear.
  ///
  /// In ar, this message translates to:
  /// **'السنة الهجرية'**
  String get hijriConverterYear;

  /// No description provided for @hijriConverterMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر الهجري'**
  String get hijriConverterMonth;

  /// No description provided for @hijriConverterDay.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get hijriConverterDay;

  /// No description provided for @hijriConverterResult.
  ///
  /// In ar, this message translates to:
  /// **'{date}'**
  String hijriConverterResult(String date);

  /// No description provided for @hijriConverterOffsetNote.
  ///
  /// In ar, this message translates to:
  /// **'المحوّل يعرض تحويل جدول أم القرى كما هو، دون تطبيق تعديل فرق الهلال اليدوي المستخدم في باقي الشاشة.'**
  String get hijriConverterOffsetNote;

  /// ملحوظة مصدر صادقة: جدول أم القرى لا رصد محلي
  ///
  /// In ar, this message translates to:
  /// **'مصدر التواريخ: جدول تقويم أم القرى الرسمي (عبر حزمة hijri)، وليس رصدًا محليًا للهلال؛ قد يختلف الإعلان في بلدك يومًا، ويمكنك ضبط «فرق الهلال» أعلاه. النطاق المدعوم: 1356–1500هـ.'**
  String get hijriSourceNote;

  /// No description provided for @hijriOffsetDecrease.
  ///
  /// In ar, this message translates to:
  /// **'إنقاص فرق الهلال يومًا'**
  String get hijriOffsetDecrease;

  /// No description provided for @hijriOffsetIncrease.
  ///
  /// In ar, this message translates to:
  /// **'زيادة فرق الهلال يومًا'**
  String get hijriOffsetIncrease;

  /// No description provided for @hijriPrevMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر السابق'**
  String get hijriPrevMonth;

  /// No description provided for @hijriNextMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر التالي'**
  String get hijriNextMonth;

  /// No description provided for @hijriBackToToday.
  ///
  /// In ar, this message translates to:
  /// **'العودة لليوم'**
  String get hijriBackToToday;

  /// No description provided for @ramadanTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع رمضان'**
  String get ramadanTitle;

  /// No description provided for @ramadanDayOf.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day} من رمضان'**
  String ramadanDayOf(int day);

  /// No description provided for @ramadanDaysLeft.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {days} يوم على رمضان'**
  String ramadanDaysLeft(int days);

  /// No description provided for @ramadanKareem.
  ///
  /// In ar, this message translates to:
  /// **'رمضان كريم'**
  String get ramadanKareem;

  /// No description provided for @ramadanHeaderIn.
  ///
  /// In ar, this message translates to:
  /// **'تقبّل الله صيامك وقيامك'**
  String get ramadanHeaderIn;

  /// No description provided for @ramadanHeaderBefore.
  ///
  /// In ar, this message translates to:
  /// **'استعد لرمضان بنيّة صادقة وورد ثابت'**
  String get ramadanHeaderBefore;

  /// No description provided for @ramadanImsakia.
  ///
  /// In ar, this message translates to:
  /// **'الإمساكية'**
  String get ramadanImsakia;

  /// No description provided for @ramadanImsakFajr.
  ///
  /// In ar, this message translates to:
  /// **'الإمساك (الفجر)'**
  String get ramadanImsakFajr;

  /// No description provided for @ramadanIftarMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'الإفطار (المغرب)'**
  String get ramadanIftarMaghrib;

  /// No description provided for @ramadanUntilImsak.
  ///
  /// In ar, this message translates to:
  /// **'متبقي على الإمساك'**
  String get ramadanUntilImsak;

  /// No description provided for @ramadanUntilIftar.
  ///
  /// In ar, this message translates to:
  /// **'متبقي على الإفطار'**
  String get ramadanUntilIftar;

  /// No description provided for @ramadanCountdownSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{label}: {hours} ساعة و{minutes} دقيقة'**
  String ramadanCountdownSemantics(String label, int hours, int minutes);

  /// No description provided for @ramadanTimetableShow.
  ///
  /// In ar, this message translates to:
  /// **'عرض إمساكية الشهر كاملة ({days} يومًا تقديريًا)'**
  String ramadanTimetableShow(int days);

  /// No description provided for @ramadanTimetableHide.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء إمساكية الشهر'**
  String get ramadanTimetableHide;

  /// No description provided for @ramadanTimetableDay.
  ///
  /// In ar, this message translates to:
  /// **'{day} رمضان • {date}'**
  String ramadanTimetableDay(int day, String date);

  /// No description provided for @ramadanToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get ramadanToday;

  /// No description provided for @ramadanRowSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{day} رمضان، {date}، الإمساك {imsak}، الإفطار {iftar}'**
  String ramadanRowSemantics(int day, String date, String imsak, String iftar);

  /// No description provided for @ramadanTrackerTitle.
  ///
  /// In ar, this message translates to:
  /// **'عبادات اليوم'**
  String get ramadanTrackerTitle;

  /// No description provided for @ramadanFast.
  ///
  /// In ar, this message translates to:
  /// **'الصيام'**
  String get ramadanFast;

  /// No description provided for @ramadanQiyam.
  ///
  /// In ar, this message translates to:
  /// **'القيام'**
  String get ramadanQiyam;

  /// No description provided for @ramadanSadaqa.
  ///
  /// In ar, this message translates to:
  /// **'الصدقة'**
  String get ramadanSadaqa;

  /// No description provided for @ramadanOfDays.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String ramadanOfDays(int done, int total);

  /// No description provided for @ramadanGoalsTitle.
  ///
  /// In ar, this message translates to:
  /// **'أهدافي في رمضان'**
  String get ramadanGoalsTitle;

  /// No description provided for @ramadanGoalDays.
  ///
  /// In ar, this message translates to:
  /// **'{days} يوم'**
  String ramadanGoalDays(int days);

  /// No description provided for @ramadanGoalDecrease.
  ///
  /// In ar, this message translates to:
  /// **'إنقاص هدف {label}'**
  String ramadanGoalDecrease(String label);

  /// No description provided for @ramadanGoalIncrease.
  ///
  /// In ar, this message translates to:
  /// **'زيادة هدف {label}'**
  String ramadanGoalIncrease(String label);

  /// No description provided for @ramadanBeforeNote.
  ///
  /// In ar, this message translates to:
  /// **'الورد اليومي ومتتبع الصيام والقيام والصدقة بيفتحوا تلقائياً أول يوم في رمضان. تقدر تجهّز أهدافك وتشوف الإمساكية من دلوقتي.'**
  String get ramadanBeforeNote;

  /// No description provided for @ramadanSourceTitle.
  ///
  /// In ar, this message translates to:
  /// **'مصدر المواعيد ودقّتها'**
  String get ramadanSourceTitle;

  /// No description provided for @ramadanSourceBody.
  ///
  /// In ar, this message translates to:
  /// **'بداية رمضان وطوله ({days} يومًا) تقدير من تقويم أم القرى الحسابي مع تعديلك الهجري ({offset} يوم)، وقد يختلف عن الرؤية المحلية للهلال. الإمساك هو وقت الفجر والإفطار هو وقت المغرب، محسوبان بطريقة «{method}» لموقعك المحفوظ، ويسري عليهما تعديلك اليدوي لدقائق الصلاة إن وُجد.'**
  String ramadanSourceBody(int days, String offset, String method);

  /// No description provided for @ramadanSourceDefaultLocation.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه: لم يُحفظ موقع بعد، فالمواعيد محسوبة افتراضيًا على القاهرة. حدّد موقعك من شاشة مواقيت الصلاة لدقّة أعلى.'**
  String get ramadanSourceDefaultLocation;

  /// No description provided for @ramadanCardValueDay.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day}'**
  String ramadanCardValueDay(int day);

  /// No description provided for @ramadanCardDaysValue.
  ///
  /// In ar, this message translates to:
  /// **'{days} يوم'**
  String ramadanCardDaysValue(int days);

  /// No description provided for @ramadanCardUntilStart.
  ///
  /// In ar, this message translates to:
  /// **'على بداية رمضان'**
  String get ramadanCardUntilStart;

  /// No description provided for @galleryGroupByDay.
  ///
  /// In ar, this message translates to:
  /// **'تجميع حسب اليوم'**
  String get galleryGroupByDay;

  /// No description provided for @galleryGroupByMonth.
  ///
  /// In ar, this message translates to:
  /// **'تجميع حسب الشهر'**
  String get galleryGroupByMonth;

  /// No description provided for @galleryGroupNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون تجميع'**
  String get galleryGroupNone;

  /// No description provided for @galleryAlbumSortCount.
  ///
  /// In ar, this message translates to:
  /// **'الألبومات: الأكثر عناصر'**
  String get galleryAlbumSortCount;

  /// No description provided for @galleryAlbumSortName.
  ///
  /// In ar, this message translates to:
  /// **'الألبومات: الاسم أبجدياً'**
  String get galleryAlbumSortName;

  /// No description provided for @galleryAlbumSortRecent.
  ///
  /// In ar, this message translates to:
  /// **'الألبومات: الأحدث نشاطاً'**
  String get galleryAlbumSortRecent;

  /// No description provided for @galleryDateToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get galleryDateToday;

  /// No description provided for @galleryDateYesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get galleryDateYesterday;

  /// No description provided for @galleryDateDayBeforeYesterday.
  ///
  /// In ar, this message translates to:
  /// **'أول أمس'**
  String get galleryDateDayBeforeYesterday;

  /// No description provided for @galleryDateThisMonth.
  ///
  /// In ar, this message translates to:
  /// **'هذا الشهر'**
  String get galleryDateThisMonth;

  /// No description provided for @galleryDateLastMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر الماضي'**
  String get galleryDateLastMonth;

  /// No description provided for @galleryAlbumLatest.
  ///
  /// In ar, this message translates to:
  /// **'آخر عنصر: {date}'**
  String galleryAlbumLatest(String date);

  /// No description provided for @galleryAlbumCardSemantic.
  ///
  /// In ar, this message translates to:
  /// **'ألبوم {name}، {count}'**
  String galleryAlbumCardSemantic(String name, String count);

  /// No description provided for @galleryGroupHeaderSemantic.
  ///
  /// In ar, this message translates to:
  /// **'{label}، {count}'**
  String galleryGroupHeaderSemantic(String label, String count);

  /// No description provided for @moreFavoritesTitle.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get moreFavoritesTitle;

  /// No description provided for @moreFavoritesEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا أدوات مفضلة بعد'**
  String get moreFavoritesEmptyTitle;

  /// No description provided for @moreFavoritesEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط نجمة أي أداة أو اضغطها مطولًا لتثبيتها هنا في الأعلى.'**
  String get moreFavoritesEmptyHint;

  /// No description provided for @moreRecentsTitle.
  ///
  /// In ar, this message translates to:
  /// **'استخدمتها مؤخرًا'**
  String get moreRecentsTitle;

  /// No description provided for @moreRecentsClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get moreRecentsClear;

  /// No description provided for @moreRecentsCleared.
  ///
  /// In ar, this message translates to:
  /// **'مُسحت الأدوات الأخيرة'**
  String get moreRecentsCleared;

  /// No description provided for @moreFavoriteState.
  ///
  /// In ar, this message translates to:
  /// **'مفضلة'**
  String get moreFavoriteState;

  /// No description provided for @morePinHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط النجمة أو اضغط مطولًا على أي أداة لتثبيتها في المفضلة'**
  String get morePinHint;

  /// No description provided for @moreFavoriteAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة «{tool}» إلى المفضلة'**
  String moreFavoriteAdd(String tool);

  /// No description provided for @moreFavoriteRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة «{tool}» من المفضلة'**
  String moreFavoriteRemove(String tool);

  /// No description provided for @moreFavoriteAdded.
  ///
  /// In ar, this message translates to:
  /// **'أُضيفت «{tool}» إلى المفضلة'**
  String moreFavoriteAdded(String tool);

  /// No description provided for @moreFavoriteRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيلت «{tool}» من المفضلة'**
  String moreFavoriteRemoved(String tool);

  /// No description provided for @rafiqHomeGreeting.
  ///
  /// In ar, this message translates to:
  /// **'السلام عليكم ورحمة الله وبركاته'**
  String get rafiqHomeGreeting;

  /// No description provided for @rafiqHomeGreetingNamed.
  ///
  /// In ar, this message translates to:
  /// **'السلام عليكم يا {name}'**
  String rafiqHomeGreetingNamed(String name);

  /// No description provided for @rafiqHomePhaseFajr.
  ///
  /// In ar, this message translates to:
  /// **'بارك الله في فجرك 🌅'**
  String get rafiqHomePhaseFajr;

  /// No description provided for @rafiqHomePhaseMorning.
  ///
  /// In ar, this message translates to:
  /// **'صباحك نور وبركة ☀️'**
  String get rafiqHomePhaseMorning;

  /// No description provided for @rafiqHomePhaseMidday.
  ///
  /// In ar, this message translates to:
  /// **'ظهيرة هادئة وذكر دائم 🌤️'**
  String get rafiqHomePhaseMidday;

  /// No description provided for @rafiqHomePhaseAfternoon.
  ///
  /// In ar, this message translates to:
  /// **'عصرك طيّب ومبارك 🍂'**
  String get rafiqHomePhaseAfternoon;

  /// No description provided for @rafiqHomePhaseEvening.
  ///
  /// In ar, this message translates to:
  /// **'مساؤك طمأنينة 🌇'**
  String get rafiqHomePhaseEvening;

  /// No description provided for @rafiqHomePhaseNight.
  ///
  /// In ar, this message translates to:
  /// **'ليلتك سكينة 🌙'**
  String get rafiqHomePhaseNight;

  /// No description provided for @rafiqHomeEnableNotificationsSnack.
  ///
  /// In ar, this message translates to:
  /// **'فعّل الإشعارات من إعدادات الهاتف حتى يصلك الأذان في وقته'**
  String get rafiqHomeEnableNotificationsSnack;

  /// No description provided for @rafiqHomeNextPrayer.
  ///
  /// In ar, this message translates to:
  /// **'الصلاة القادمة: {name}'**
  String rafiqHomeNextPrayer(String name);

  /// No description provided for @rafiqHomeAdhanAt.
  ///
  /// In ar, this message translates to:
  /// **'موعد الأذان: {time} • {period}'**
  String rafiqHomeAdhanAt(String time, String period);

  /// No description provided for @rafiqHomeRemainingToAdhan.
  ///
  /// In ar, this message translates to:
  /// **'متبقي على الأذان'**
  String get rafiqHomeRemainingToAdhan;

  /// No description provided for @rafiqHomePeriodFajr.
  ///
  /// In ar, this message translates to:
  /// **'نسائم الفجر'**
  String get rafiqHomePeriodFajr;

  /// No description provided for @rafiqHomePeriodMidday.
  ///
  /// In ar, this message translates to:
  /// **'ضياء الظهيرة'**
  String get rafiqHomePeriodMidday;

  /// No description provided for @rafiqHomePeriodAsr.
  ///
  /// In ar, this message translates to:
  /// **'أصيل العصر'**
  String get rafiqHomePeriodAsr;

  /// No description provided for @rafiqHomePeriodMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'شفق المغرب'**
  String get rafiqHomePeriodMaghrib;

  /// No description provided for @rafiqHomePeriodIsha.
  ///
  /// In ar, this message translates to:
  /// **'سكون العشاء'**
  String get rafiqHomePeriodIsha;

  /// No description provided for @rafiqHomeAm.
  ///
  /// In ar, this message translates to:
  /// **'ص'**
  String get rafiqHomeAm;

  /// No description provided for @rafiqHomePm.
  ///
  /// In ar, this message translates to:
  /// **'م'**
  String get rafiqHomePm;

  /// No description provided for @rafiqHomeQuickAccess.
  ///
  /// In ar, this message translates to:
  /// **'وصول سريع'**
  String get rafiqHomeQuickAccess;

  /// No description provided for @rafiqHomeTileMushaf.
  ///
  /// In ar, this message translates to:
  /// **'المصحف'**
  String get rafiqHomeTileMushaf;

  /// No description provided for @rafiqHomeOfPages.
  ///
  /// In ar, this message translates to:
  /// **'من {total} صفحة'**
  String rafiqHomeOfPages(int total);

  /// No description provided for @rafiqHomeTileAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get rafiqHomeTileAdhkar;

  /// No description provided for @rafiqHomeAdhkarDone.
  ///
  /// In ar, this message translates to:
  /// **'تمّت'**
  String get rafiqHomeAdhkarDone;

  /// No description provided for @rafiqHomeAdhkarNotStarted.
  ///
  /// In ar, this message translates to:
  /// **'لم تبدأ'**
  String get rafiqHomeAdhkarNotStarted;

  /// No description provided for @rafiqHomeTileTasbeeh.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get rafiqHomeTileTasbeeh;

  /// No description provided for @rafiqHomeTasbeehStartFirst.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ أول دورة'**
  String get rafiqHomeTasbeehStartFirst;

  /// No description provided for @rafiqHomeTasbeehRoundsDone.
  ///
  /// In ar, this message translates to:
  /// **'دورة مكتملة'**
  String get rafiqHomeTasbeehRoundsDone;

  /// No description provided for @rafiqHomeTileQibla.
  ///
  /// In ar, this message translates to:
  /// **'القبلة'**
  String get rafiqHomeTileQibla;

  /// No description provided for @rafiqHomeDirN.
  ///
  /// In ar, this message translates to:
  /// **'شمال'**
  String get rafiqHomeDirN;

  /// No description provided for @rafiqHomeDirNE.
  ///
  /// In ar, this message translates to:
  /// **'شمال شرق'**
  String get rafiqHomeDirNE;

  /// No description provided for @rafiqHomeDirE.
  ///
  /// In ar, this message translates to:
  /// **'شرق'**
  String get rafiqHomeDirE;

  /// No description provided for @rafiqHomeDirSE.
  ///
  /// In ar, this message translates to:
  /// **'جنوب شرق'**
  String get rafiqHomeDirSE;

  /// No description provided for @rafiqHomeDirS.
  ///
  /// In ar, this message translates to:
  /// **'جنوب'**
  String get rafiqHomeDirS;

  /// No description provided for @rafiqHomeDirSW.
  ///
  /// In ar, this message translates to:
  /// **'جنوب غرب'**
  String get rafiqHomeDirSW;

  /// No description provided for @rafiqHomeDirW.
  ///
  /// In ar, this message translates to:
  /// **'غرب'**
  String get rafiqHomeDirW;

  /// No description provided for @rafiqHomeDirNW.
  ///
  /// In ar, this message translates to:
  /// **'شمال غرب'**
  String get rafiqHomeDirNW;

  /// No description provided for @rafiqHomeTileCalendar.
  ///
  /// In ar, this message translates to:
  /// **'التقويم'**
  String get rafiqHomeTileCalendar;

  /// No description provided for @rafiqHomeHijriDate.
  ///
  /// In ar, this message translates to:
  /// **'{day} {month} {year} هـ'**
  String rafiqHomeHijriDate(int day, String month, int year);

  /// No description provided for @galleryViewerShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get galleryViewerShare;

  /// No description provided for @galleryViewerShareOriginal.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الأصل'**
  String get galleryViewerShareOriginal;

  /// No description provided for @galleryViewerShareOriginalSub.
  ///
  /// In ar, this message translates to:
  /// **'الملف كما هو، وقد يحتوي بيانات الموقع والجهاز وتاريخ الالتقاط'**
  String get galleryViewerShareOriginalSub;

  /// No description provided for @galleryViewerShareSafe.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة آمنة بدون بيانات الموقع'**
  String get galleryViewerShareSafe;

  /// No description provided for @galleryViewerShareSafeSub.
  ///
  /// In ar, this message translates to:
  /// **'نسخة جديدة بلا موقع ولا بيانات وصفية، بجودة عالية قريبة من الأصل'**
  String get galleryViewerShareSafeSub;

  /// No description provided for @galleryViewerShareSafeUnavailableVideo.
  ///
  /// In ar, this message translates to:
  /// **'غير متاحة للفيديو: لا يمكن نزع بياناته داخل التطبيق، فانتبه قبل مشاركة الأصل'**
  String get galleryViewerShareSafeUnavailableVideo;

  /// No description provided for @galleryViewerShareSafeUnavailableGif.
  ///
  /// In ar, this message translates to:
  /// **'غير متاحة للصور المتحركة حتى لا تفقد حركتها'**
  String get galleryViewerShareSafeUnavailableGif;

  /// No description provided for @galleryViewerSharePreparing.
  ///
  /// In ar, this message translates to:
  /// **'جاري تجهيز النسخة الآمنة…'**
  String get galleryViewerSharePreparing;

  /// No description provided for @galleryViewerShareFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجهيز الملف للمشاركة'**
  String get galleryViewerShareFailed;

  /// No description provided for @galleryViewerShareSafeFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجهيز النسخة الآمنة، ولم يُشارك الأصل'**
  String get galleryViewerShareSafeFailed;

  /// No description provided for @galleryViewerInfoTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الملف'**
  String get galleryViewerInfoTitle;

  /// No description provided for @galleryViewerInfoName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get galleryViewerInfoName;

  /// No description provided for @galleryViewerInfoType.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get galleryViewerInfoType;

  /// No description provided for @galleryViewerInfoTypeImage.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get galleryViewerInfoTypeImage;

  /// No description provided for @galleryViewerInfoTypeVideo.
  ///
  /// In ar, this message translates to:
  /// **'فيديو'**
  String get galleryViewerInfoTypeVideo;

  /// No description provided for @galleryViewerInfoDimensions.
  ///
  /// In ar, this message translates to:
  /// **'الأبعاد'**
  String get galleryViewerInfoDimensions;

  /// No description provided for @galleryViewerInfoSize.
  ///
  /// In ar, this message translates to:
  /// **'الحجم'**
  String get galleryViewerInfoSize;

  /// No description provided for @galleryViewerInfoDuration.
  ///
  /// In ar, this message translates to:
  /// **'المدة'**
  String get galleryViewerInfoDuration;

  /// No description provided for @galleryViewerInfoCreated.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإنشاء'**
  String get galleryViewerInfoCreated;

  /// No description provided for @galleryViewerInfoModified.
  ///
  /// In ar, this message translates to:
  /// **'آخر تعديل'**
  String get galleryViewerInfoModified;

  /// No description provided for @galleryViewerInfoAlbum.
  ///
  /// In ar, this message translates to:
  /// **'الألبوم / المجلد'**
  String get galleryViewerInfoAlbum;

  /// No description provided for @galleryViewerInfoPath.
  ///
  /// In ar, this message translates to:
  /// **'المسار'**
  String get galleryViewerInfoPath;

  /// No description provided for @galleryViewerInfoLocationWarning.
  ///
  /// In ar, this message translates to:
  /// **'هذا الملف يحتوي بيانات موقع في بياناته الوصفية — استخدم «المشاركة الآمنة» قبل إرساله'**
  String get galleryViewerInfoLocationWarning;

  /// No description provided for @galleryViewerInfoCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get galleryViewerInfoCopy;

  /// No description provided for @galleryViewerInfoCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ'**
  String get galleryViewerInfoCopied;

  /// No description provided for @galleryViewerUnitByte.
  ///
  /// In ar, this message translates to:
  /// **'بايت'**
  String get galleryViewerUnitByte;

  /// No description provided for @galleryViewerUnitKilobyte.
  ///
  /// In ar, this message translates to:
  /// **'كيلوبايت'**
  String get galleryViewerUnitKilobyte;

  /// No description provided for @galleryViewerUnitMegabyte.
  ///
  /// In ar, this message translates to:
  /// **'ميجابايت'**
  String get galleryViewerUnitMegabyte;

  /// No description provided for @galleryViewerUnitGigabyte.
  ///
  /// In ar, this message translates to:
  /// **'جيجابايت'**
  String get galleryViewerUnitGigabyte;

  /// No description provided for @galleryViewerMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get galleryViewerMore;

  /// No description provided for @galleryViewerFavoriteAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للمفضلة'**
  String get galleryViewerFavoriteAdd;

  /// No description provided for @galleryViewerFavoriteRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المفضلة'**
  String get galleryViewerFavoriteRemove;

  /// No description provided for @galleryViewerEditPhoto.
  ///
  /// In ar, this message translates to:
  /// **'قص وتحرير الصورة'**
  String get galleryViewerEditPhoto;

  /// No description provided for @galleryViewerEditVideo.
  ///
  /// In ar, this message translates to:
  /// **'قص وتحرير الفيديو'**
  String get galleryViewerEditVideo;

  /// No description provided for @galleryViewerUnlock.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لفتح القفل'**
  String get galleryViewerUnlock;

  /// No description provided for @galleryViewerPlay.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل'**
  String get galleryViewerPlay;

  /// No description provided for @galleryViewerPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get galleryViewerPause;

  /// No description provided for @galleryViewerSeek.
  ///
  /// In ar, this message translates to:
  /// **'موضع التشغيل'**
  String get galleryViewerSeek;

  /// No description provided for @galleryViewerPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get galleryViewerPhoto;

  /// No description provided for @galleryViewerCounter.
  ///
  /// In ar, this message translates to:
  /// **'{current} من {total}'**
  String galleryViewerCounter(int current, int total);

  /// No description provided for @musicTabAll.
  ///
  /// In ar, this message translates to:
  /// **'كل الصوتيات'**
  String get musicTabAll;

  /// No description provided for @musicTabFolders.
  ///
  /// In ar, this message translates to:
  /// **'المجلدات'**
  String get musicTabFolders;

  /// No description provided for @musicTabFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get musicTabFavorites;

  /// No description provided for @musicTabPlaylists.
  ///
  /// In ar, this message translates to:
  /// **'قوائم التشغيل'**
  String get musicTabPlaylists;

  /// No description provided for @musicTabRecordings.
  ///
  /// In ar, this message translates to:
  /// **'التسجيلات والمستخرج'**
  String get musicTabRecordings;

  /// No description provided for @musicSmartRecent.
  ///
  /// In ar, this message translates to:
  /// **'آخر ما استمعت إليه'**
  String get musicSmartRecent;

  /// No description provided for @musicSmartTop.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر استماعاً'**
  String get musicSmartTop;

  /// No description provided for @musicSmartAdded.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف مؤخراً'**
  String get musicSmartAdded;

  /// No description provided for @musicPlaylistCreate.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء قائمة تشغيل جديدة'**
  String get musicPlaylistCreate;

  /// No description provided for @musicPlaylistNew.
  ///
  /// In ar, this message translates to:
  /// **'قائمة تشغيل جديدة'**
  String get musicPlaylistNew;

  /// No description provided for @musicPlaylistRename.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تسمية القائمة'**
  String get musicPlaylistRename;

  /// No description provided for @musicPlaylistDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف القائمة'**
  String get musicPlaylistDelete;

  /// No description provided for @musicPlaylistDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف قائمة التشغيل؟'**
  String get musicPlaylistDeleteTitle;

  /// No description provided for @musicPlaylistDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف \"{name}\" نهائياً، والمقاطع نفسها ستبقى في مكتبتك.'**
  String musicPlaylistDeleteBody(String name);

  /// No description provided for @musicPlaylistNameTaken.
  ///
  /// In ar, this message translates to:
  /// **'الاسم مستخدم بالفعل'**
  String get musicPlaylistNameTaken;

  /// No description provided for @musicPlaylistNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: تلاوات خاشعة، تركيز، سفر…'**
  String get musicPlaylistNameHint;

  /// No description provided for @musicPlaylistEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد قوائم تشغيل بعد 🎵'**
  String get musicPlaylistEmptyTitle;

  /// No description provided for @musicPlaylistEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ قائمة لمقاطعك المفضلة، وسأحفظها لك هنا.'**
  String get musicPlaylistEmptyBody;

  /// No description provided for @musicPlaylistNoAvailable.
  ///
  /// In ar, this message translates to:
  /// **'هذه القائمة لا تحتوي على مقاطع متاحة الآن'**
  String get musicPlaylistNoAvailable;

  /// No description provided for @musicPlaylistPlay.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل'**
  String get musicPlaylistPlay;

  /// No description provided for @musicPlaylistUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'{count} مقطع غير متاح الآن (حُذف من الجهاز؟)'**
  String musicPlaylistUnavailable(int count);

  /// No description provided for @musicPlaylistPrune.
  ///
  /// In ar, this message translates to:
  /// **'تنظيف المقاطع غير المتاحة'**
  String get musicPlaylistPrune;

  /// No description provided for @musicPlaylistPruned.
  ///
  /// In ar, this message translates to:
  /// **'نُظّفت القائمة من {count} مقطع غير متاح'**
  String musicPlaylistPruned(int count);

  /// No description provided for @musicAddToPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'إضافة إلى قائمة تشغيل'**
  String get musicAddToPlaylist;

  /// No description provided for @musicAddManyToPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'إضافة {count} مقاطع لقائمة'**
  String musicAddManyToPlaylist(int count);

  /// No description provided for @musicPlaylistNewShort.
  ///
  /// In ar, this message translates to:
  /// **'جديدة'**
  String get musicPlaylistNewShort;

  /// No description provided for @musicNoPlaylistsYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد قوائم بعد — أنشئ قائمة جديدة الآن'**
  String get musicNoPlaylistsYet;

  /// No description provided for @musicAddedToPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'أُضيفت إلى \"{name}\" ✓'**
  String musicAddedToPlaylist(String name);

  /// No description provided for @musicRemovedFromPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'أُزيلت من \"{name}\"'**
  String musicRemovedFromPlaylist(String name);

  /// No description provided for @musicRemoveFromNamedPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من \"{name}\"'**
  String musicRemoveFromNamedPlaylist(String name);

  /// No description provided for @musicMoveUpInPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'نقل لأعلى في القائمة'**
  String get musicMoveUpInPlaylist;

  /// No description provided for @musicMoveDownInPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'نقل لأسفل في القائمة'**
  String get musicMoveDownInPlaylist;

  /// No description provided for @musicPlaylistCardSemantics.
  ///
  /// In ar, this message translates to:
  /// **'قائمة تشغيل {name}'**
  String musicPlaylistCardSemantics(String name);

  /// No description provided for @locSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديد موقع المواقيت'**
  String get locSheetTitle;

  /// إفصاح الموقع الحالي داخل ورقة اختيار الموقع
  ///
  /// In ar, this message translates to:
  /// **'الموقع الحالي: {label}'**
  String locCurrentLabel(String label);

  /// No description provided for @locSourceGps.
  ///
  /// In ar, this message translates to:
  /// **'المصدر: GPS مباشر'**
  String get locSourceGps;

  /// No description provided for @locSourceManual.
  ///
  /// In ar, this message translates to:
  /// **'المصدر: مدينة مختارة يدويًا (أوفلاين)'**
  String get locSourceManual;

  /// No description provided for @locSourceFallback.
  ///
  /// In ar, this message translates to:
  /// **'لا موقع محفوظ بعد — المواقيت الآن على القاهرة الافتراضية'**
  String get locSourceFallback;

  /// No description provided for @locUseGps.
  ///
  /// In ar, this message translates to:
  /// **'تحديد موقعي تلقائيًا عبر GPS'**
  String get locUseGps;

  /// No description provided for @locGpsWorking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحديد موقعك…'**
  String get locGpsWorking;

  /// No description provided for @locGpsServiceOff.
  ///
  /// In ar, this message translates to:
  /// **'خدمة الموقع غير مفعّلة على الجهاز — فعّلها أو اختر مدينتك من القائمة'**
  String get locGpsServiceOff;

  /// No description provided for @locGpsDenied.
  ///
  /// In ar, this message translates to:
  /// **'تم رفض إذن الموقع — اختر مدينتك يدويًا أو اسمح بالإذن وحاول مجددًا'**
  String get locGpsDenied;

  /// No description provided for @locGpsDeniedForever.
  ///
  /// In ar, this message translates to:
  /// **'إذن الموقع مرفوض نهائيًا — اسمح به من إعدادات التطبيق أو اختر مدينتك يدويًا'**
  String get locGpsDeniedForever;

  /// No description provided for @locGpsFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحديد التلقائي حاليًا — أبقينا موقعك كما هو، جرّب مجددًا أو اختر مدينتك'**
  String get locGpsFailed;

  /// No description provided for @locOpenLocationSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح إعدادات الموقع'**
  String get locOpenLocationSettings;

  /// No description provided for @locOpenAppSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح إعدادات التطبيق'**
  String get locOpenAppSettings;

  /// No description provided for @locSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن محافظتك أو مدينتك (بدون إنترنت)…'**
  String get locSearchHint;

  /// No description provided for @locSearchClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get locSearchClear;

  /// No description provided for @locSavedPlaces.
  ///
  /// In ar, this message translates to:
  /// **'أماكني المحفوظة'**
  String get locSavedPlaces;

  /// No description provided for @locSaveCurrent.
  ///
  /// In ar, this message translates to:
  /// **'حفظ موقعي الحالي في أماكني'**
  String get locSaveCurrent;

  /// No description provided for @locPlacesFull.
  ///
  /// In ar, this message translates to:
  /// **'وصلت للحد الأقصى للأماكن المحفوظة — احذف مكانًا أولًا'**
  String get locPlacesFull;

  /// No description provided for @locStarAdd.
  ///
  /// In ar, this message translates to:
  /// **'حفظ {name} في أماكني'**
  String locStarAdd(String name);

  /// No description provided for @locStarRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة {name} من أماكني'**
  String locStarRemove(String name);

  /// No description provided for @locSavedFromGps.
  ///
  /// In ar, this message translates to:
  /// **'نقطة GPS محفوظة'**
  String get locSavedFromGps;

  /// No description provided for @locSavedFromCity.
  ///
  /// In ar, this message translates to:
  /// **'مدينة محفوظة'**
  String get locSavedFromCity;

  /// No description provided for @locOfflineCoords.
  ///
  /// In ar, this message translates to:
  /// **'إحداثيات محفوظة أوفلاين ({lat}, {lng})'**
  String locOfflineCoords(String lat, String lng);

  /// No description provided for @locEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا نتائج عن «{query}»'**
  String locEmptyTitle(String query);

  /// No description provided for @locEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'القائمة الأوفلاين محدودة بمحافظات مصر ومدن عربية مختارة — جرّب GPS أو كتابة أقصر'**
  String get locEmptySubtitle;

  /// No description provided for @galleryTrashTitle.
  ///
  /// In ar, this message translates to:
  /// **'سلة المحذوفات'**
  String get galleryTrashTitle;

  /// No description provided for @galleryTrashEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'السلة فارغة'**
  String get galleryTrashEmptyTitle;

  /// No description provided for @galleryTrashEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'العناصر التي تنقلها إلى السلة من المعرض تظهر هنا لتستعيدها أو تحذفها نهائيًا. يحذف نظام أندرويد عناصر السلة نهائيًا بعد نحو 30 يومًا.'**
  String get galleryTrashEmptySubtitle;

  /// No description provided for @galleryTrashNote.
  ///
  /// In ar, this message translates to:
  /// **'هذه سلة نظام أندرويد لما نقله الثعلب فقط. الاستعادة والحذف النهائي يطلبان موافقة النظام، ويحذف النظام العناصر نهائيًا بعد نحو 30 يومًا من نقلها.'**
  String get galleryTrashNote;

  /// No description provided for @galleryTrashRestore.
  ///
  /// In ar, this message translates to:
  /// **'استعادة'**
  String get galleryTrashRestore;

  /// No description provided for @galleryTrashRestoreAll.
  ///
  /// In ar, this message translates to:
  /// **'استعادة الكل'**
  String get galleryTrashRestoreAll;

  /// No description provided for @galleryTrashDeleteForever.
  ///
  /// In ar, this message translates to:
  /// **'حذف نهائي'**
  String get galleryTrashDeleteForever;

  /// No description provided for @galleryTrashForget.
  ///
  /// In ar, this message translates to:
  /// **'نسيان السجل'**
  String get galleryTrashForget;

  /// No description provided for @galleryTrashForgetHint.
  ///
  /// In ar, this message translates to:
  /// **'يزيل السجل من هذه القائمة فقط ولا يمس أي ملف. مفيد إذا حذف النظام العنصر نهائيًا بالفعل.'**
  String get galleryTrashForgetHint;

  /// No description provided for @galleryTrashDaysLeft.
  ///
  /// In ar, this message translates to:
  /// **'متبقٍ نحو {days} يوم قبل حذف النظام النهائي'**
  String galleryTrashDaysLeft(int days);

  /// No description provided for @galleryDeleteOptionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف {count} عنصر؟'**
  String galleryDeleteOptionsTitle(int count);

  /// No description provided for @galleryMoveToTrash.
  ///
  /// In ar, this message translates to:
  /// **'نقل إلى السلة'**
  String get galleryMoveToTrash;

  /// No description provided for @galleryMoveToTrashHint.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك الاستعادة من سلة المحذوفات؛ يحذفها النظام نهائيًا بعد نحو 30 يومًا.'**
  String get galleryMoveToTrashHint;

  /// No description provided for @galleryDeleteForeverHint.
  ///
  /// In ar, this message translates to:
  /// **'حذف فوري من الجهاز لا يمكن التراجع عنه.'**
  String get galleryDeleteForeverHint;

  /// No description provided for @galleryTrashedDone.
  ///
  /// In ar, this message translates to:
  /// **'نُقل {done} إلى السلة'**
  String galleryTrashedDone(int done);

  /// No description provided for @galleryTrashedPartial.
  ///
  /// In ar, this message translates to:
  /// **'نُقل {done} إلى السلة، وبقي {remaining} لم يُنقل'**
  String galleryTrashedPartial(int done, int remaining);

  /// No description provided for @galleryTrashedNone.
  ///
  /// In ar, this message translates to:
  /// **'لم يُنقل أي عنصر إلى السلة — ربما أُلغيت موافقة النظام'**
  String get galleryTrashedNone;

  /// No description provided for @galleryDeletedDone.
  ///
  /// In ar, this message translates to:
  /// **'حُذف {done} نهائيًا من الجهاز'**
  String galleryDeletedDone(int done);

  /// No description provided for @galleryDeletedPartial.
  ///
  /// In ar, this message translates to:
  /// **'حُذف {done} نهائيًا، وبقي {remaining} لم يُحذف'**
  String galleryDeletedPartial(int done, int remaining);

  /// No description provided for @galleryDeletedNone.
  ///
  /// In ar, this message translates to:
  /// **'لم يُحذف أي عنصر — ربما أُلغيت موافقة النظام'**
  String get galleryDeletedNone;

  /// No description provided for @galleryRestoredDone.
  ///
  /// In ar, this message translates to:
  /// **'استُعيد {done} إلى المعرض'**
  String galleryRestoredDone(int done);

  /// No description provided for @galleryRestoredPartial.
  ///
  /// In ar, this message translates to:
  /// **'استُعيد {done}، وبقي {remaining} في السلة'**
  String galleryRestoredPartial(int done, int remaining);

  /// No description provided for @galleryRestoredNone.
  ///
  /// In ar, this message translates to:
  /// **'لم يُستعد أي عنصر — ربما أُلغيت موافقة النظام أو حذف النظام العنصر نهائيًا'**
  String get galleryRestoredNone;

  /// No description provided for @galleryTrashDeleteConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف نهائي من السلة؟'**
  String get galleryTrashDeleteConfirmTitle;

  /// No description provided for @galleryTrashDeleteConfirmContent.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف {count} عنصر نهائيًا من جهازك ولا يمكن استعادته بعدها.'**
  String galleryTrashDeleteConfirmContent(int count);

  /// No description provided for @galleryTrashUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'سلة النظام غير متاحة على هذا الجهاز أو إصدار أندرويد؛ لم يُحذف شيء. يمكنك اختيار الحذف النهائي أو الإلغاء.'**
  String get galleryTrashUnsupported;

  /// No description provided for @gallerySharePartial.
  ///
  /// In ar, this message translates to:
  /// **'جُهّز {done} من {total} للمشاركة؛ تعذّر تجهيز الباقي'**
  String gallerySharePartial(int done, int total);

  /// No description provided for @galleryShareFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجهيز الملفات للمشاركة'**
  String get galleryShareFailed;

  /// No description provided for @galleryTrashItemVideo.
  ///
  /// In ar, this message translates to:
  /// **'فيديو في السلة'**
  String get galleryTrashItemVideo;

  /// No description provided for @galleryTrashItemImage.
  ///
  /// In ar, this message translates to:
  /// **'صورة في السلة'**
  String get galleryTrashItemImage;

  /// No description provided for @focusTitle.
  ///
  /// In ar, this message translates to:
  /// **'واحة التركيز (بومودورو)'**
  String get focusTitle;

  /// No description provided for @focusTodayGoal.
  ///
  /// In ar, this message translates to:
  /// **'اليوم: {today} د من {goal} د'**
  String focusTodayGoal(String today, String goal);

  /// No description provided for @focusGoalReached.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لهدف التركيز اليومي'**
  String get focusGoalReached;

  /// No description provided for @focusGeneral.
  ///
  /// In ar, this message translates to:
  /// **'تركيز عام (بدون مادة)'**
  String get focusGeneral;

  /// No description provided for @focusStudySubject.
  ///
  /// In ar, this message translates to:
  /// **'📚 مذاكرة: {name}'**
  String focusStudySubject(String name);

  /// No description provided for @focusAmbientTitle.
  ///
  /// In ar, this message translates to:
  /// **'أصوات التركيز الخلفية'**
  String get focusAmbientTitle;

  /// No description provided for @focusSoundNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون صوت'**
  String get focusSoundNone;

  /// No description provided for @focusSoundRain.
  ///
  /// In ar, this message translates to:
  /// **'مطر هادئ'**
  String get focusSoundRain;

  /// No description provided for @focusSoundForest.
  ///
  /// In ar, this message translates to:
  /// **'غابة'**
  String get focusSoundForest;

  /// No description provided for @focusSoundFire.
  ///
  /// In ar, this message translates to:
  /// **'موقد دافئ'**
  String get focusSoundFire;

  /// No description provided for @focusSoundError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل الصوت المحيطي (تأكد من الإنترنت)'**
  String get focusSoundError;

  /// No description provided for @focusWorkSession.
  ///
  /// In ar, this message translates to:
  /// **'جلسة العمل (دقيقة)'**
  String get focusWorkSession;

  /// No description provided for @focusBreak.
  ///
  /// In ar, this message translates to:
  /// **'الاستراحة (دقيقة)'**
  String get focusBreak;

  /// No description provided for @focusMinutesShort.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} د'**
  String focusMinutesShort(String minutes);

  /// No description provided for @focusPhaseWork.
  ///
  /// In ar, this message translates to:
  /// **'تركيز'**
  String get focusPhaseWork;

  /// No description provided for @focusPhaseBreak.
  ///
  /// In ar, this message translates to:
  /// **'استراحة'**
  String get focusPhaseBreak;

  /// No description provided for @focusPhaseLongBreak.
  ///
  /// In ar, this message translates to:
  /// **'استراحة طويلة'**
  String get focusPhaseLongBreak;

  /// No description provided for @focusSessionsThisRun.
  ///
  /// In ar, this message translates to:
  /// **'جلسات هذه الجولة: {count}'**
  String focusSessionsThisRun(String count);

  /// No description provided for @focusCycle.
  ///
  /// In ar, this message translates to:
  /// **'الدورة: {done} من 4 جلسات'**
  String focusCycle(String done);

  /// No description provided for @focusStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ'**
  String get focusStart;

  /// No description provided for @focusPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get focusPause;

  /// No description provided for @focusResume.
  ///
  /// In ar, this message translates to:
  /// **'استئناف'**
  String get focusResume;

  /// No description provided for @focusReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة'**
  String get focusReset;

  /// No description provided for @focusFinishEarly.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء الجلسة الآن'**
  String get focusFinishEarly;

  /// No description provided for @focusSkipBreak.
  ///
  /// In ar, this message translates to:
  /// **'تخطي الاستراحة'**
  String get focusSkipBreak;

  /// No description provided for @focusTimerNote.
  ///
  /// In ar, this message translates to:
  /// **'المؤقت يعمل بموعد نهائي ثابت: يبقى صحيحًا في الخلفية، ولو أُغلق التطبيق تُحسب الجلسة المنتهية عند عودتك مرة واحدة.'**
  String get focusTimerNote;

  /// No description provided for @focusTimerSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{phase}، المتبقي {time}'**
  String focusTimerSemantics(String phase, String time);

  /// No description provided for @focusStatsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إحصاء التركيز'**
  String get focusStatsTitle;

  /// No description provided for @focusStatTodaySessions.
  ///
  /// In ar, this message translates to:
  /// **'جلسات اليوم'**
  String get focusStatTodaySessions;

  /// No description provided for @focusStatWeek.
  ///
  /// In ar, this message translates to:
  /// **'دقائق آخر 7 أيام'**
  String get focusStatWeek;

  /// No description provided for @focusStatStreak.
  ///
  /// In ar, this message translates to:
  /// **'سلسلة التركيز (يوم)'**
  String get focusStatStreak;

  /// No description provided for @focusStatTotal.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي (جلسة / دقيقة)'**
  String get focusStatTotal;

  /// No description provided for @focusStatBestDay.
  ///
  /// In ar, this message translates to:
  /// **'أفضل يوم (دقيقة)'**
  String get focusStatBestDay;

  /// No description provided for @focusStatLongestStreak.
  ///
  /// In ar, this message translates to:
  /// **'أطول سلسلة (يوم)'**
  String get focusStatLongestStreak;

  /// No description provided for @focusLast7Days.
  ///
  /// In ar, this message translates to:
  /// **'آخر 7 أيام'**
  String get focusLast7Days;

  /// No description provided for @focusDayBarSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{day}: {minutes} دقيقة'**
  String focusDayBarSemantics(String day, String minutes);

  /// No description provided for @focusNoHistory.
  ///
  /// In ar, this message translates to:
  /// **'لا جلسات مسجلة في السجل اليومي بعد — أكمل أول جلسة وستظهر هنا إحصاءاتك وسلسلتك.'**
  String get focusNoHistory;

  /// No description provided for @focusHistoryNote.
  ///
  /// In ar, this message translates to:
  /// **'السجل اليومي يبدأ من أول جلسة بعد هذا التحديث؛ الإجمالي العام يشمل جلساتك الأقدم.'**
  String get focusHistoryNote;

  /// No description provided for @focusHabitTitle.
  ///
  /// In ar, this message translates to:
  /// **'عادة التركيز اليومية'**
  String get focusHabitTitle;

  /// No description provided for @focusHabitDone.
  ///
  /// In ar, this message translates to:
  /// **'مكتملة اليوم — أحسنت'**
  String get focusHabitDone;

  /// No description provided for @focusHabitPending.
  ///
  /// In ar, this message translates to:
  /// **'إكمال جلسة تركيز اليوم سيعلّم هذه العادة تلقائيًا.'**
  String get focusHabitPending;

  /// No description provided for @focusHabitMissing.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عادة تركيز في عاداتك اليومية بعد.'**
  String get focusHabitMissing;

  /// No description provided for @focusHabitAdd.
  ///
  /// In ar, this message translates to:
  /// **'أضف عادة تركيز'**
  String get focusHabitAdd;

  /// No description provided for @focusHabitDefaultTitle.
  ///
  /// In ar, this message translates to:
  /// **'جلسة تركيز بومودورو'**
  String get focusHabitDefaultTitle;

  /// No description provided for @focusWeekdayMon.
  ///
  /// In ar, this message translates to:
  /// **'الاثنين'**
  String get focusWeekdayMon;

  /// No description provided for @focusWeekdayTue.
  ///
  /// In ar, this message translates to:
  /// **'الثلاثاء'**
  String get focusWeekdayTue;

  /// No description provided for @focusWeekdayWed.
  ///
  /// In ar, this message translates to:
  /// **'الأربعاء'**
  String get focusWeekdayWed;

  /// No description provided for @focusWeekdayThu.
  ///
  /// In ar, this message translates to:
  /// **'الخميس'**
  String get focusWeekdayThu;

  /// No description provided for @focusWeekdayFri.
  ///
  /// In ar, this message translates to:
  /// **'الجمعة'**
  String get focusWeekdayFri;

  /// No description provided for @focusWeekdaySat.
  ///
  /// In ar, this message translates to:
  /// **'السبت'**
  String get focusWeekdaySat;

  /// No description provided for @focusWeekdaySun.
  ///
  /// In ar, this message translates to:
  /// **'الأحد'**
  String get focusWeekdaySun;

  /// No description provided for @notifHubTitle.
  ///
  /// In ar, this message translates to:
  /// **'مركز الإشعارات'**
  String get notifHubTitle;

  /// No description provided for @notifAllOff.
  ///
  /// In ar, this message translates to:
  /// **'كل التنبيهات موقوفة الآن'**
  String get notifAllOff;

  /// No description provided for @notifActiveCount.
  ///
  /// In ar, this message translates to:
  /// **'أذان مفعّل لـ {active} من 5 صلوات'**
  String notifActiveCount(String active);

  /// No description provided for @notifNextAdhan.
  ///
  /// In ar, this message translates to:
  /// **'الأذان الجاي: {prayer} {time} • {relative}'**
  String notifNextAdhan(String prayer, String time, String relative);

  /// No description provided for @notifNextAdhanTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'الأذان الجاي: {prayer} غداً {time}'**
  String notifNextAdhanTomorrow(String prayer, String time);

  /// No description provided for @notifAllAdhanOff.
  ///
  /// In ar, this message translates to:
  /// **'كل الأذانات متوقفة'**
  String get notifAllAdhanOff;

  /// No description provided for @notifInHoursMinutes.
  ///
  /// In ar, this message translates to:
  /// **'بعد {hours} س {minutes} د'**
  String notifInHoursMinutes(String hours, String minutes);

  /// No description provided for @notifInMinutes.
  ///
  /// In ar, this message translates to:
  /// **'بعد {minutes} د'**
  String notifInMinutes(String minutes);

  /// No description provided for @notifFollowRingerOn.
  ///
  /// In ar, this message translates to:
  /// **'احترام الصامت مفعّل: لو الموبايل صامت أو اهتزاز، الأذان يظهر إشعاراً بدون صوت، ويبدأ الصوت لو حوّلته لعادي خلال 10 دقائق.'**
  String get notifFollowRingerOn;

  /// No description provided for @notifFollowRingerOff.
  ///
  /// In ar, this message translates to:
  /// **'الأذان يتشغّل بالصوت حتى لو الموبايل صامت.'**
  String get notifFollowRingerOff;

  /// No description provided for @notifStatusTitle.
  ///
  /// In ar, this message translates to:
  /// **'حالة الأذان والأذونات'**
  String get notifStatusTitle;

  /// No description provided for @notifStatusChecking.
  ///
  /// In ar, this message translates to:
  /// **'بنفحص حالة النظام…'**
  String get notifStatusChecking;

  /// No description provided for @notifStatusUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'حالة النظام غير متاحة على هذا الجهاز.'**
  String get notifStatusUnavailable;

  /// No description provided for @notifPermNotifications.
  ///
  /// In ar, this message translates to:
  /// **'إذن الإشعارات'**
  String get notifPermNotifications;

  /// No description provided for @notifPermGranted.
  ///
  /// In ar, this message translates to:
  /// **'مفعّل'**
  String get notifPermGranted;

  /// No description provided for @notifPermDenied.
  ///
  /// In ar, this message translates to:
  /// **'مقفول — الأذان والتذكيرات مش هيوصلوا'**
  String get notifPermDenied;

  /// No description provided for @notifPermEnable.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get notifPermEnable;

  /// No description provided for @notifExactTitle.
  ///
  /// In ar, this message translates to:
  /// **'دقة التذكيرات'**
  String get notifExactTitle;

  /// No description provided for @notifExactOn.
  ///
  /// In ar, this message translates to:
  /// **'تصل في وقتها بالضبط'**
  String get notifExactOn;

  /// No description provided for @notifExactOff.
  ///
  /// In ar, this message translates to:
  /// **'قد تتأخر دقائق. الأذان نفسه دقيق دائمًا لأنه منبّه نظام يتجاوز وضع السكون، لكن تنبيهات قبل/بعد والأذكار تحتاج إذن المنبهات الدقيقة.'**
  String get notifExactOff;

  /// No description provided for @notifExactButton.
  ///
  /// In ar, this message translates to:
  /// **'السماح بالمنبهات الدقيقة'**
  String get notifExactButton;

  /// No description provided for @notifBatteryTitle.
  ///
  /// In ar, this message translates to:
  /// **'استثناء البطارية'**
  String get notifBatteryTitle;

  /// No description provided for @notifBatteryOn.
  ///
  /// In ar, this message translates to:
  /// **'مستثنى — النظام مش هيوقف الأذان لتوفير البطارية'**
  String get notifBatteryOn;

  /// No description provided for @notifBatteryOff.
  ///
  /// In ar, this message translates to:
  /// **'غير مستثنى — بعض الهواتف توقف التطبيق في الخلفية وتفوّت الأذان'**
  String get notifBatteryOff;

  /// No description provided for @notifBatteryButton.
  ///
  /// In ar, this message translates to:
  /// **'الاستثناء من توفير البطارية'**
  String get notifBatteryButton;

  /// No description provided for @notifDndOn.
  ///
  /// In ar, this message translates to:
  /// **'وضع عدم الإزعاج مفعّل الآن — قد يكتم صوت الأذان حسب إعدادات النظام.'**
  String get notifDndOn;

  /// No description provided for @notifRingerSilent.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل صامت الآن.'**
  String get notifRingerSilent;

  /// No description provided for @notifRingerVibrate.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل على الاهتزاز الآن.'**
  String get notifRingerVibrate;

  /// No description provided for @notifScheduledCount.
  ///
  /// In ar, this message translates to:
  /// **'أذانات مجدولة: {count}'**
  String notifScheduledCount(String count);

  /// No description provided for @notifNextAlarm.
  ///
  /// In ar, this message translates to:
  /// **'الأذان المجدول الجاي: {when}'**
  String notifNextAlarm(String when);

  /// No description provided for @notifPendingReminders.
  ///
  /// In ar, this message translates to:
  /// **'تذكيرات مجدولة: {count}'**
  String notifPendingReminders(String count);

  /// No description provided for @notifLastError.
  ///
  /// In ar, this message translates to:
  /// **'آخر خطأ جدولة: {error}'**
  String notifLastError(String error);

  /// No description provided for @notifLocationBasis.
  ///
  /// In ar, this message translates to:
  /// **'المواقيت والجدولة على موقع: {place}'**
  String notifLocationBasis(String place);

  /// No description provided for @notifLocationDefault.
  ///
  /// In ar, this message translates to:
  /// **'القاهرة (افتراضي — لم يُحفظ موقع بعد)'**
  String get notifLocationDefault;

  /// No description provided for @notifLocationUpdateNote.
  ///
  /// In ar, this message translates to:
  /// **'حدّث موقعك من بطاقة عدّاد الصلاة في رفيق حتى تتعدّل المواقيت والأذان على مكانك الجديد.'**
  String get notifLocationUpdateNote;

  /// No description provided for @notifStatusRefresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الحالة'**
  String get notifStatusRefresh;

  /// No description provided for @notifVolumeSection.
  ///
  /// In ar, this message translates to:
  /// **'صوت الأذان'**
  String get notifVolumeSection;

  /// No description provided for @notifVolumeLabel.
  ///
  /// In ar, this message translates to:
  /// **'مستوى صوت المؤذن'**
  String get notifVolumeLabel;

  /// No description provided for @notifVolumeNote.
  ///
  /// In ar, this message translates to:
  /// **'يُطبَّق على الأذان الفعلي والمعاينة فورًا.'**
  String get notifVolumeNote;

  /// No description provided for @notifVolumeZero.
  ///
  /// In ar, this message translates to:
  /// **'الصوت صفر: الأذان هيظهر إشعارًا من غير صوت.'**
  String get notifVolumeZero;

  /// No description provided for @notifSoundsSection.
  ///
  /// In ar, this message translates to:
  /// **'أصوات الأذان'**
  String get notifSoundsSection;

  /// No description provided for @notifSoundsIntro.
  ///
  /// In ar, this message translates to:
  /// **'18 مؤذنًا مدمجًا بأسمائهم يعملون أوفلاين: 13 لأي صلاة و5 أذان فجر للفجر فقط، وتقدر تستورد صوتك الخاص.'**
  String get notifSoundsIntro;

  /// No description provided for @notifSoundDeleteTooltip.
  ///
  /// In ar, this message translates to:
  /// **'حذف {name} من الجهاز'**
  String notifSoundDeleteTooltip(String name);

  /// No description provided for @notifSoundDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف {name} من الجهاز'**
  String notifSoundDeleted(String name);

  /// No description provided for @notifUserSoundsTitle.
  ///
  /// In ar, this message translates to:
  /// **'أصواتي المستوردة'**
  String get notifUserSoundsTitle;

  /// No description provided for @notifUserSoundsIntro.
  ///
  /// In ar, this message translates to:
  /// **'استورد صوت أذان من جهازك وسيُحفظ داخل التطبيق ويظهر في قائمة المؤذن لكل صلاة. الأصوات المستوردة لا تدخل النسخة الاحتياطية، وحقوق استخدامها مسؤوليتك.'**
  String get notifUserSoundsIntro;

  /// No description provided for @notifUserSoundImport.
  ///
  /// In ar, this message translates to:
  /// **'استيراد صوت أذان من جهازي'**
  String get notifUserSoundImport;

  /// No description provided for @notifUserSoundDefaultName.
  ///
  /// In ar, this message translates to:
  /// **'صوت أذان مستورد'**
  String get notifUserSoundDefaultName;

  /// No description provided for @notifUserSoundNote.
  ///
  /// In ar, this message translates to:
  /// **'صوتك المستورد • {size}'**
  String notifUserSoundNote(String size);

  /// No description provided for @notifUserSoundOptionNote.
  ///
  /// In ar, this message translates to:
  /// **'صوتك المستورد • {size}'**
  String notifUserSoundOptionNote(String size);

  /// No description provided for @notifSoundsStorageTotal.
  ///
  /// In ar, this message translates to:
  /// **'مساحة أصوات الأذان على الجهاز: {size}'**
  String notifSoundsStorageTotal(String size);

  /// No description provided for @notifSizeMb.
  ///
  /// In ar, this message translates to:
  /// **'{size} م.ب'**
  String notifSizeMb(String size);

  /// No description provided for @notifSizeKb.
  ///
  /// In ar, this message translates to:
  /// **'{size} ك.ب'**
  String notifSizeKb(String size);

  /// No description provided for @notifSizeBytes.
  ///
  /// In ar, this message translates to:
  /// **'{size} بايت'**
  String notifSizeBytes(String size);

  /// No description provided for @notifUserSoundImported.
  ///
  /// In ar, this message translates to:
  /// **'تم استيراد {name} — اختره من قائمة المؤذن لأي صلاة'**
  String notifUserSoundImported(String name);

  /// No description provided for @notifUserSoundRenamed.
  ///
  /// In ar, this message translates to:
  /// **'تمت إعادة التسمية إلى {name}'**
  String notifUserSoundRenamed(String name);

  /// No description provided for @notifUserSoundRenameTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تسمية {name}'**
  String notifUserSoundRenameTooltip(String name);

  /// No description provided for @notifUserSoundRenameTitle.
  ///
  /// In ar, this message translates to:
  /// **'اسم الصوت'**
  String get notifUserSoundRenameTitle;

  /// No description provided for @notifUserSoundPreviewTooltip.
  ///
  /// In ar, this message translates to:
  /// **'معاينة {name}'**
  String notifUserSoundPreviewTooltip(String name);

  /// No description provided for @notifUserSoundDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف {name}؟'**
  String notifUserSoundDeleteTitle(String name);

  /// No description provided for @notifUserSoundDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف الملف من داخل التطبيق، وأي صلاة تستخدمه ترجع لتنبيه النظام الافتراضي.'**
  String get notifUserSoundDeleteBody;

  /// No description provided for @notifUserSoundErrUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'الصيغة غير مدعومة — اختر ملفًا صوتيًا بصيغة MP3 أو M4A أو AAC أو OGG أو WAV أو FLAC'**
  String get notifUserSoundErrUnsupported;

  /// No description provided for @notifUserSoundErrTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'الملف أكبر من الحد المسموح ({max} م.ب)'**
  String notifUserSoundErrTooLarge(String max);

  /// No description provided for @notifUserSoundErrTooSmall.
  ///
  /// In ar, this message translates to:
  /// **'الملف صغير جدًا أو تالف — اختر تسجيل أذان حقيقيًا'**
  String get notifUserSoundErrTooSmall;

  /// No description provided for @notifUserSoundErrTooMany.
  ///
  /// In ar, this message translates to:
  /// **'وصلت للحد الأقصى ({max} صوتًا مستوردًا) — احذف صوتًا أولًا'**
  String notifUserSoundErrTooMany(String max);

  /// No description provided for @notifUserSoundErrEmptyName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم لا يمكن أن يكون فارغًا'**
  String get notifUserSoundErrEmptyName;

  /// No description provided for @notifUserSoundErrFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر استيراد الصوت — جرّب ملفًا آخر'**
  String get notifUserSoundErrFailed;

  /// No description provided for @notifPrayersSection.
  ///
  /// In ar, this message translates to:
  /// **'الصلوات الخمس'**
  String get notifPrayersSection;

  /// No description provided for @notifNextBadge.
  ///
  /// In ar, this message translates to:
  /// **'الجاي'**
  String get notifNextBadge;

  /// No description provided for @notifAdhanOnHint.
  ///
  /// In ar, this message translates to:
  /// **'الأذان مفعّل • اضغط للتخصيص'**
  String get notifAdhanOnHint;

  /// No description provided for @notifAdhanOffRemindersOn.
  ///
  /// In ar, this message translates to:
  /// **'الأذان متوقف — تنبيهات قبل/بعد لسه شغالة'**
  String get notifAdhanOffRemindersOn;

  /// No description provided for @notifAdhanOff.
  ///
  /// In ar, this message translates to:
  /// **'الأذان متوقف'**
  String get notifAdhanOff;

  /// No description provided for @notifChipBefore.
  ///
  /// In ar, this message translates to:
  /// **'قبل {minutes} دقائق'**
  String notifChipBefore(String minutes);

  /// No description provided for @notifChipBeforeOff.
  ///
  /// In ar, this message translates to:
  /// **'عند الأذان'**
  String get notifChipBeforeOff;

  /// No description provided for @notifChipAfter.
  ///
  /// In ar, this message translates to:
  /// **'بعد {minutes} دقيقة'**
  String notifChipAfter(String minutes);

  /// No description provided for @notifChipAfterOff.
  ///
  /// In ar, this message translates to:
  /// **'بدون تنبيه بعد'**
  String get notifChipAfterOff;

  /// No description provided for @notifCustomizeButton.
  ///
  /// In ar, this message translates to:
  /// **'تخصيص المؤذن والتنبيهات'**
  String get notifCustomizeButton;

  /// No description provided for @notifPrayerAdhanSemantics.
  ///
  /// In ar, this message translates to:
  /// **'أذان {prayer}'**
  String notifPrayerAdhanSemantics(String prayer);

  /// No description provided for @notifSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'تخصيص أذان {prayer}'**
  String notifSheetTitle(String prayer);

  /// No description provided for @notifMuezzinLabel.
  ///
  /// In ar, this message translates to:
  /// **'صوت المؤذن'**
  String get notifMuezzinLabel;

  /// No description provided for @notifBeforeLabel.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه قبل الأذان'**
  String get notifBeforeLabel;

  /// No description provided for @notifAfterLabel.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه بعد الأذان'**
  String get notifAfterLabel;

  /// No description provided for @notifNone.
  ///
  /// In ar, this message translates to:
  /// **'بدون'**
  String get notifNone;

  /// No description provided for @notifMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String notifMinutes(String minutes);

  /// No description provided for @notifSoundReady.
  ///
  /// In ar, this message translates to:
  /// **'الصوت متاح على الجهاز'**
  String get notifSoundReady;

  /// No description provided for @notifSoundNotDownloaded.
  ///
  /// In ar, this message translates to:
  /// **'الصوت مش متاح على الجهاز — هيشتغل تنبيه النظام الافتراضي لحد ما تستورده من جديد'**
  String get notifSoundNotDownloaded;

  /// No description provided for @notifPreviewListen.
  ///
  /// In ar, this message translates to:
  /// **'استماع إلى هذا المؤذن'**
  String get notifPreviewListen;

  /// No description provided for @notifPreviewStop.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف المعاينة'**
  String get notifPreviewStop;

  /// No description provided for @notifPreviewFallback.
  ///
  /// In ar, this message translates to:
  /// **'المعاينة دلوقتي بتنبيه النظام الافتراضي لأن الصوت المختار مش متاح على الجهاز'**
  String get notifPreviewFallback;

  /// No description provided for @notifRemindersIndependentNote.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات قبل/بعد مرتبطة بمفتاح الصلاة: إيقاف الصلاة يوقف أذانها وتنبيهاتها.'**
  String get notifRemindersIndependentNote;

  /// No description provided for @notifRemindersSection.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار والمناسبات'**
  String get notifRemindersSection;

  /// No description provided for @notifMorning.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصباح'**
  String get notifMorning;

  /// No description provided for @notifEvening.
  ///
  /// In ar, this message translates to:
  /// **'أذكار المساء'**
  String get notifEvening;

  /// No description provided for @notifSleep.
  ///
  /// In ar, this message translates to:
  /// **'أذكار النوم'**
  String get notifSleep;

  /// No description provided for @notifWird.
  ///
  /// In ar, this message translates to:
  /// **'الورد القرآني اليومي'**
  String get notifWird;

  /// No description provided for @notifDailyAt.
  ///
  /// In ar, this message translates to:
  /// **'يومياً {time}'**
  String notifDailyAt(String time);

  /// No description provided for @notifWirdDaily.
  ///
  /// In ar, this message translates to:
  /// **'يومياً {time} لمتابعة الختمة'**
  String notifWirdDaily(String time);

  /// No description provided for @notifHijriTitle.
  ///
  /// In ar, this message translates to:
  /// **'المناسبات الهجرية والأيام البيض'**
  String get notifHijriTitle;

  /// No description provided for @notifHijriSub.
  ///
  /// In ar, this message translates to:
  /// **'عاشوراء، رمضان، عرفة، العيدين، والأيام البيض كل شهر'**
  String get notifHijriSub;

  /// No description provided for @notifChangeTimeTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تغيير موعد {title}'**
  String notifChangeTimeTooltip(String title);

  /// No description provided for @notifReminderSemantics.
  ///
  /// In ar, this message translates to:
  /// **'تذكير {title}'**
  String notifReminderSemantics(String title);

  /// No description provided for @notifPickTimeHelp.
  ///
  /// In ar, this message translates to:
  /// **'اختر موعد التذكير'**
  String get notifPickTimeHelp;

  /// No description provided for @notifAm.
  ///
  /// In ar, this message translates to:
  /// **'صباحاً'**
  String get notifAm;

  /// No description provided for @notifPm.
  ///
  /// In ar, this message translates to:
  /// **'مساءً'**
  String get notifPm;

  /// No description provided for @notifTestSection.
  ///
  /// In ar, this message translates to:
  /// **'اختبار وتشخيص'**
  String get notifTestSection;

  /// No description provided for @notifTestAdhanButton.
  ///
  /// In ar, this message translates to:
  /// **'أذان تجريبي بعد 5 ثوانٍ'**
  String get notifTestAdhanButton;

  /// No description provided for @notifTestAdhanHint.
  ///
  /// In ar, this message translates to:
  /// **'أغلق الشاشة، والأذان التجريبي بعد 5 ثوانٍ'**
  String get notifTestAdhanHint;

  /// No description provided for @notifResyncButton.
  ///
  /// In ar, this message translates to:
  /// **'إعادة جدولة كل التنبيهات'**
  String get notifResyncButton;

  /// No description provided for @notifResyncDone.
  ///
  /// In ar, this message translates to:
  /// **'تمت إعادة جدولة كل التنبيهات'**
  String get notifResyncDone;

  /// No description provided for @musicStatsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إحصاء الاستماع'**
  String get musicStatsTitle;

  /// No description provided for @musicStatsEntrySub.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر استماعًا ووقت استماعك'**
  String get musicStatsEntrySub;

  /// No description provided for @musicStatsTotalPlays.
  ///
  /// In ar, this message translates to:
  /// **'مرات الاستماع'**
  String get musicStatsTotalPlays;

  /// No description provided for @musicStatsTotalTime.
  ///
  /// In ar, this message translates to:
  /// **'وقت الاستماع'**
  String get musicStatsTotalTime;

  /// No description provided for @musicStatsTracksListened.
  ///
  /// In ar, this message translates to:
  /// **'مقاطع سمعتها'**
  String get musicStatsTracksListened;

  /// No description provided for @musicStatsOfLibrary.
  ///
  /// In ar, this message translates to:
  /// **'من {count} في مكتبتك'**
  String musicStatsOfLibrary(int count);

  /// No description provided for @musicStatsLastPlayed.
  ///
  /// In ar, this message translates to:
  /// **'آخر استماعة'**
  String get musicStatsLastPlayed;

  /// No description provided for @musicStatsMostPlayed.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر استماعًا'**
  String get musicStatsMostPlayed;

  /// No description provided for @musicStatsRecent.
  ///
  /// In ar, this message translates to:
  /// **'آخر ما استمعت إليه'**
  String get musicStatsRecent;

  /// No description provided for @musicStatsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا إحصاءات بعد'**
  String get musicStatsEmptyTitle;

  /// No description provided for @musicStatsEmptySub.
  ///
  /// In ar, this message translates to:
  /// **'استمع لمقطع ٣٠ ثانية على الأقل وستظهر إحصاءاتك هنا، على جهازك فقط.'**
  String get musicStatsEmptySub;

  /// No description provided for @musicStatsHowCounted.
  ///
  /// In ar, this message translates to:
  /// **'تُحسب الاستماعة بعد ٣٠ ثانية من الاستماع الفعلي، أو نصف المقطع إن كان أقصر من دقيقة. التخطي السريع لا يُحسب، ووقت الاستماع يتراكم بما سمعته فعلًا. كل الإحصاءات على جهازك فقط.'**
  String get musicStatsHowCounted;

  /// No description provided for @musicStatsClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح الإحصاءات'**
  String get musicStatsClear;

  /// No description provided for @musicStatsClearConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح إحصاءات الاستماع؟'**
  String get musicStatsClearConfirmTitle;

  /// No description provided for @musicStatsClearConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُمسح مرات الاستماع ووقته وآخر ما استمعت إليه نهائيًا. مقاطعك وقوائمك ومفضلتك لن تتأثر.'**
  String get musicStatsClearConfirmBody;

  /// No description provided for @musicStatsCleared.
  ///
  /// In ar, this message translates to:
  /// **'تم مسح إحصاءات الاستماع'**
  String get musicStatsCleared;

  /// No description provided for @musicStatsCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get musicStatsCancel;

  /// No description provided for @musicStatsPlayCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لم يُسمع بعد} =1{مرة واحدة} =2{مرتان} few{{count} مرات} many{{count} مرة} other{{count} مرة}}'**
  String musicStatsPlayCount(int count);

  /// No description provided for @musicStatsListenedTime.
  ///
  /// In ar, this message translates to:
  /// **'وقت الاستماع'**
  String get musicStatsListenedTime;

  /// No description provided for @musicStatsDurationHM.
  ///
  /// In ar, this message translates to:
  /// **'{hours} س {minutes} د'**
  String musicStatsDurationHM(int hours, int minutes);

  /// No description provided for @musicStatsDurationM.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} د'**
  String musicStatsDurationM(int minutes);

  /// No description provided for @musicStatsDurationS.
  ///
  /// In ar, this message translates to:
  /// **'{seconds} ث'**
  String musicStatsDurationS(int seconds);

  /// No description provided for @musicStatsToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get musicStatsToday;

  /// No description provided for @musicStatsYesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get musicStatsYesterday;

  /// No description provided for @musicStatsNever.
  ///
  /// In ar, this message translates to:
  /// **'—'**
  String get musicStatsNever;

  /// No description provided for @musicStatsTrackSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{title}، {plays}، وقت الاستماع {time}، آخر استماعة {last}'**
  String musicStatsTrackSemantics(
      String title, String plays, String time, String last);

  /// No description provided for @musicStatsPlayTrack.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل {title}'**
  String musicStatsPlayTrack(String title);

  /// No description provided for @editorTitle.
  ///
  /// In ar, this message translates to:
  /// **'استوديو تحرير الصورة'**
  String get editorTitle;

  /// No description provided for @editorSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get editorSave;

  /// No description provided for @editorSaving.
  ///
  /// In ar, this message translates to:
  /// **'جاري الحفظ...'**
  String get editorSaving;

  /// No description provided for @editorUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get editorUndo;

  /// No description provided for @editorRedo.
  ///
  /// In ar, this message translates to:
  /// **'إعادة'**
  String get editorRedo;

  /// No description provided for @editorReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط'**
  String get editorReset;

  /// No description provided for @editorCompare.
  ///
  /// In ar, this message translates to:
  /// **'مقارنة الأصل (اضغط للتبديل أو مطولًا)'**
  String get editorCompare;

  /// No description provided for @editorLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الصورة للتحرير'**
  String get editorLoadFailed;

  /// No description provided for @editorRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get editorRetry;

  /// No description provided for @editorDiscardTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التعديلات؟'**
  String get editorDiscardTitle;

  /// No description provided for @editorDiscardBody.
  ///
  /// In ar, this message translates to:
  /// **'لديك تعديلات غير محفوظة وستضيع لو خرجت الآن.'**
  String get editorDiscardBody;

  /// No description provided for @editorKeepEditing.
  ///
  /// In ar, this message translates to:
  /// **'متابعة التعديل'**
  String get editorKeepEditing;

  /// No description provided for @editorDiscard.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل'**
  String get editorDiscard;

  /// No description provided for @editorSaveNote.
  ///
  /// In ar, this message translates to:
  /// **'الحفظ ينشئ نسخة جديدة في ألبوم Thalab ولا يمسّ الأصل، ولا ينقل بيانات الموقع والبيانات الوصفية (EXIF/GPS) إلى النسخة.'**
  String get editorSaveNote;

  /// No description provided for @editorNoChangeTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا تعديلات بعد'**
  String get editorNoChangeTitle;

  /// No description provided for @editorNoChangeBody.
  ///
  /// In ar, this message translates to:
  /// **'حفظ نسخة كما هي يعيد ترميز الصورة وينزع بيانات الموقع والبيانات الوصفية (EXIF/GPS) منها، وقد يقلّل جودتها قليلًا. الأصل لن يُمسّ.'**
  String get editorNoChangeBody;

  /// No description provided for @editorNoChangeDownscaled.
  ///
  /// In ar, this message translates to:
  /// **'الصورة أكبر من حد التحرير، فستُحفظ النسخة بأبعاد أصغر من الأصل.'**
  String get editorNoChangeDownscaled;

  /// No description provided for @editorSaveCopyAnyway.
  ///
  /// In ar, this message translates to:
  /// **'حفظ نسخة على أي حال'**
  String get editorSaveCopyAnyway;

  /// No description provided for @editorSavedNewCopy.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الصورة المعدّلة كنسخة جديدة في ألبوم Thalab ✓ الأصل كما هو، وبيانات الموقع لم تُنقل إلى النسخة.'**
  String get editorSavedNewCopy;

  /// No description provided for @editorSavedDownscaled.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت النسخة بأبعاد أصغر من الأصل لأن الصورة أكبر من حد التحرير.'**
  String get editorSavedDownscaled;

  /// No description provided for @editorSavedFormatChanged.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت النسخة بصيغة JPEG لأن صيغة الأصل لا تُحفظ هنا.'**
  String get editorSavedFormatChanged;

  /// No description provided for @editorSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الصورة. حاول مرة أخرى.'**
  String get editorSaveFailed;

  /// No description provided for @editorSavingWait.
  ///
  /// In ar, this message translates to:
  /// **'جاري الحفظ... انتظر لحظة'**
  String get editorSavingWait;

  /// No description provided for @editorTabCrop.
  ///
  /// In ar, this message translates to:
  /// **'قص وتدوير'**
  String get editorTabCrop;

  /// No description provided for @editorTabAdjust.
  ///
  /// In ar, this message translates to:
  /// **'الإضاءة'**
  String get editorTabAdjust;

  /// No description provided for @editorTabFilters.
  ///
  /// In ar, this message translates to:
  /// **'فلاتر'**
  String get editorTabFilters;

  /// No description provided for @editorRotateLeft.
  ///
  /// In ar, this message translates to:
  /// **'تدوير لليسار'**
  String get editorRotateLeft;

  /// No description provided for @editorRotateRight.
  ///
  /// In ar, this message translates to:
  /// **'تدوير لليمين'**
  String get editorRotateRight;

  /// No description provided for @editorFlip.
  ///
  /// In ar, this message translates to:
  /// **'قلب أفقي'**
  String get editorFlip;

  /// No description provided for @editorAngleReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة زاوية التدوير الدقيق إلى صفر'**
  String get editorAngleReset;

  /// No description provided for @editorAngleLabel.
  ///
  /// In ar, this message translates to:
  /// **'زاوية التدوير الدقيق'**
  String get editorAngleLabel;

  /// No description provided for @editorBrightness.
  ///
  /// In ar, this message translates to:
  /// **'السطوع'**
  String get editorBrightness;

  /// No description provided for @editorContrast.
  ///
  /// In ar, this message translates to:
  /// **'التباين'**
  String get editorContrast;

  /// No description provided for @editorSaturation.
  ///
  /// In ar, this message translates to:
  /// **'التشبع'**
  String get editorSaturation;

  /// No description provided for @editorWarmth.
  ///
  /// In ar, this message translates to:
  /// **'الدفء'**
  String get editorWarmth;

  /// No description provided for @editorResetValue.
  ///
  /// In ar, this message translates to:
  /// **'إعادة {label} إلى القيمة الأصلية'**
  String editorResetValue(String label);

  /// No description provided for @editorAspectFree.
  ///
  /// In ar, this message translates to:
  /// **'حر'**
  String get editorAspectFree;

  /// No description provided for @editorAspectOriginal.
  ///
  /// In ar, this message translates to:
  /// **'أصلي'**
  String get editorAspectOriginal;

  /// No description provided for @editorFilterOriginal.
  ///
  /// In ar, this message translates to:
  /// **'أصلي'**
  String get editorFilterOriginal;

  /// No description provided for @editorFilterWarm.
  ///
  /// In ar, this message translates to:
  /// **'دافئ'**
  String get editorFilterWarm;

  /// No description provided for @editorFilterCool.
  ///
  /// In ar, this message translates to:
  /// **'بارد'**
  String get editorFilterCool;

  /// No description provided for @editorFilterCinematic.
  ///
  /// In ar, this message translates to:
  /// **'سينمائي'**
  String get editorFilterCinematic;

  /// No description provided for @editorFilterMono.
  ///
  /// In ar, this message translates to:
  /// **'أبيض وأسود'**
  String get editorFilterMono;

  /// No description provided for @editorFilterVivid.
  ///
  /// In ar, this message translates to:
  /// **'حيوي'**
  String get editorFilterVivid;

  /// No description provided for @editorFilterVintage.
  ///
  /// In ar, this message translates to:
  /// **'قديم'**
  String get editorFilterVintage;

  /// No description provided for @editorFilterFaded.
  ///
  /// In ar, this message translates to:
  /// **'باهت'**
  String get editorFilterFaded;

  /// No description provided for @editorFilterLabel.
  ///
  /// In ar, this message translates to:
  /// **'فلتر {name}'**
  String editorFilterLabel(String name);

  /// No description provided for @editorCropHandle.
  ///
  /// In ar, this message translates to:
  /// **'مقبض قص: اسحب لتغيير حجم إطار القص'**
  String get editorCropHandle;

  /// No description provided for @editorCropMove.
  ///
  /// In ar, this message translates to:
  /// **'إطار القص: اسحب لتحريكه'**
  String get editorCropMove;

  /// No description provided for @editorTabDraw.
  ///
  /// In ar, this message translates to:
  /// **'رسم ونص'**
  String get editorTabDraw;

  /// No description provided for @editorToolBrush.
  ///
  /// In ar, this message translates to:
  /// **'فرشاة'**
  String get editorToolBrush;

  /// No description provided for @editorToolCover.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء'**
  String get editorToolCover;

  /// No description provided for @editorToolText.
  ///
  /// In ar, this message translates to:
  /// **'نص'**
  String get editorToolText;

  /// No description provided for @editorToolBlur.
  ///
  /// In ar, this message translates to:
  /// **'تمويه'**
  String get editorToolBlur;

  /// No description provided for @editorBrushSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم الفرشاة'**
  String get editorBrushSize;

  /// No description provided for @editorTextSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم النص'**
  String get editorTextSize;

  /// No description provided for @editorColorLabel.
  ///
  /// In ar, this message translates to:
  /// **'لون {name}'**
  String editorColorLabel(String name);

  /// No description provided for @editorColorWhite.
  ///
  /// In ar, this message translates to:
  /// **'أبيض'**
  String get editorColorWhite;

  /// No description provided for @editorColorBlack.
  ///
  /// In ar, this message translates to:
  /// **'أسود'**
  String get editorColorBlack;

  /// No description provided for @editorColorOrange.
  ///
  /// In ar, this message translates to:
  /// **'برتقالي'**
  String get editorColorOrange;

  /// No description provided for @editorColorRed.
  ///
  /// In ar, this message translates to:
  /// **'أحمر'**
  String get editorColorRed;

  /// No description provided for @editorColorYellow.
  ///
  /// In ar, this message translates to:
  /// **'أصفر'**
  String get editorColorYellow;

  /// No description provided for @editorColorGreen.
  ///
  /// In ar, this message translates to:
  /// **'أخضر'**
  String get editorColorGreen;

  /// No description provided for @editorColorBlue.
  ///
  /// In ar, this message translates to:
  /// **'أزرق'**
  String get editorColorBlue;

  /// No description provided for @editorColorPurple.
  ///
  /// In ar, this message translates to:
  /// **'بنفسجي'**
  String get editorColorPurple;

  /// No description provided for @editorAddText.
  ///
  /// In ar, this message translates to:
  /// **'إضافة نص'**
  String get editorAddText;

  /// No description provided for @editorEditText.
  ///
  /// In ar, this message translates to:
  /// **'تعديل النص'**
  String get editorEditText;

  /// No description provided for @editorDeleteText.
  ///
  /// In ar, this message translates to:
  /// **'حذف النص'**
  String get editorDeleteText;

  /// No description provided for @editorTextDialogTitle.
  ///
  /// In ar, this message translates to:
  /// **'نص على الصورة'**
  String get editorTextDialogTitle;

  /// No description provided for @editorTextHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب النص هنا'**
  String get editorTextHint;

  /// No description provided for @editorClearAnnotations.
  ///
  /// In ar, this message translates to:
  /// **'مسح الرسم والنص والتمويه'**
  String get editorClearAnnotations;

  /// No description provided for @editorDrawHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب على الصورة للرسم. كل خطوة تدخل التراجع والإعادة.'**
  String get editorDrawHint;

  /// No description provided for @editorCoverHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب فوق ما تريد إخفاءه: خط معتم يغطي المحتوى كليًا عند الحفظ.'**
  String get editorCoverHint;

  /// No description provided for @editorBlurHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب مستطيلًا فوق ما تريد تمويهه. التمويه يُدمج في النسخة المحفوظة.'**
  String get editorBlurHint;

  /// No description provided for @editorTextToolHint.
  ///
  /// In ar, this message translates to:
  /// **'انقر على الصورة لإضافة نص، واسحب نصًا موجودًا لتحريكه.'**
  String get editorTextToolHint;

  /// No description provided for @editorDrawCanvas.
  ///
  /// In ar, this message translates to:
  /// **'لوحة الرسم فوق الصورة: اسحب للرسم أو التمويه حسب الأداة المختارة'**
  String get editorDrawCanvas;

  /// No description provided for @commonAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get commonAdd;

  /// No description provided for @studentsTitle.
  ///
  /// In ar, this message translates to:
  /// **'ركن الطلاب المتكامل'**
  String get studentsTitle;

  /// No description provided for @studentsPomodoroTooltip.
  ///
  /// In ar, this message translates to:
  /// **'مؤقت المذاكرة (بومودورو)'**
  String get studentsPomodoroTooltip;

  /// No description provided for @studentsTabGoals.
  ///
  /// In ar, this message translates to:
  /// **'الأهداف'**
  String get studentsTabGoals;

  /// No description provided for @studentsTabSchedule.
  ///
  /// In ar, this message translates to:
  /// **'الجدول'**
  String get studentsTabSchedule;

  /// No description provided for @studentsTabGpa.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة GPA'**
  String get studentsTabGpa;

  /// No description provided for @studentsTabCards.
  ///
  /// In ar, this message translates to:
  /// **'بطاقات المراجعة'**
  String get studentsTabCards;

  /// No description provided for @studentsAddSubject.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مادة'**
  String get studentsAddSubject;

  /// No description provided for @studentsSubjectNameHint.
  ///
  /// In ar, this message translates to:
  /// **'اسم المادة (مثال: GIS، مساحة مستوية)'**
  String get studentsSubjectNameHint;

  /// No description provided for @studentsTargetHours.
  ///
  /// In ar, this message translates to:
  /// **'الساعات المستهدفة'**
  String get studentsTargetHours;

  /// No description provided for @studentsAddExam.
  ///
  /// In ar, this message translates to:
  /// **'إضافة امتحان'**
  String get studentsAddExam;

  /// No description provided for @studentsExamNameHint.
  ///
  /// In ar, this message translates to:
  /// **'اسم المادة / الامتحان'**
  String get studentsExamNameHint;

  /// No description provided for @studentsPickDate.
  ///
  /// In ar, this message translates to:
  /// **'اختر التاريخ'**
  String get studentsPickDate;

  /// No description provided for @studentsUpcomingExams.
  ///
  /// In ar, this message translates to:
  /// **'الامتحانات القادمة'**
  String get studentsUpcomingExams;

  /// No description provided for @studentsPastExams.
  ///
  /// In ar, this message translates to:
  /// **'امتحانات سابقة'**
  String get studentsPastExams;

  /// No description provided for @studentsNoExams.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد امتحانات مسجلة'**
  String get studentsNoExams;

  /// No description provided for @studentsDeleteExam.
  ///
  /// In ar, this message translates to:
  /// **'حذف الامتحان'**
  String get studentsDeleteExam;

  /// No description provided for @studentsExamToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get studentsExamToday;

  /// No description provided for @studentsExamTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'غدًا'**
  String get studentsExamTomorrow;

  /// No description provided for @studentsDaysUnit.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get studentsDaysUnit;

  /// No description provided for @studentsExamInDays.
  ///
  /// In ar, this message translates to:
  /// **'بعد {days} يوم'**
  String studentsExamInDays(String days);

  /// No description provided for @studentsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ رحلتك الدراسية 📚'**
  String get studentsEmptyTitle;

  /// No description provided for @studentsEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أضف موادك وحدّد ساعات المذاكرة المستهدفة، واربطها بمؤقت بومودورو مباشرة.'**
  String get studentsEmptySubtitle;

  /// No description provided for @studentsDeleteSubject.
  ///
  /// In ar, this message translates to:
  /// **'حذف المادة'**
  String get studentsDeleteSubject;

  /// No description provided for @studentsDeleteSubjectTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف المادة؟'**
  String get studentsDeleteSubjectTitle;

  /// No description provided for @studentsDeleteSubjectBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف تقدم «{name}» نهائياً.'**
  String studentsDeleteSubjectBody(String name);

  /// No description provided for @studentsDoneOfTarget.
  ///
  /// In ar, this message translates to:
  /// **'تم {done} من {target} ساعة'**
  String studentsDoneOfTarget(String done, String target);

  /// No description provided for @studentsMinus30.
  ///
  /// In ar, this message translates to:
  /// **'إنقاص 30 دقيقة'**
  String get studentsMinus30;

  /// No description provided for @studentsPlus30.
  ///
  /// In ar, this message translates to:
  /// **'إضافة 30 دقيقة'**
  String get studentsPlus30;

  /// No description provided for @studentsStartFocus.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ جلسة تركيز لهذه المادة'**
  String get studentsStartFocus;

  /// No description provided for @studentsMinutesShort.
  ///
  /// In ar, this message translates to:
  /// **'{value} د'**
  String studentsMinutesShort(String value);

  /// No description provided for @studentsHoursShort.
  ///
  /// In ar, this message translates to:
  /// **'{value} س'**
  String studentsHoursShort(String value);

  /// No description provided for @studentsHoursMinutesShort.
  ///
  /// In ar, this message translates to:
  /// **'{hours} س {minutes} د'**
  String studentsHoursMinutesShort(String hours, String minutes);

  /// No description provided for @studentsDaySat.
  ///
  /// In ar, this message translates to:
  /// **'السبت'**
  String get studentsDaySat;

  /// No description provided for @studentsDaySun.
  ///
  /// In ar, this message translates to:
  /// **'الأحد'**
  String get studentsDaySun;

  /// No description provided for @studentsDayMon.
  ///
  /// In ar, this message translates to:
  /// **'الإثنين'**
  String get studentsDayMon;

  /// No description provided for @studentsDayTue.
  ///
  /// In ar, this message translates to:
  /// **'الثلاثاء'**
  String get studentsDayTue;

  /// No description provided for @studentsDayWed.
  ///
  /// In ar, this message translates to:
  /// **'الأربعاء'**
  String get studentsDayWed;

  /// No description provided for @studentsDayThu.
  ///
  /// In ar, this message translates to:
  /// **'الخميس'**
  String get studentsDayThu;

  /// No description provided for @studentsDayFri.
  ///
  /// In ar, this message translates to:
  /// **'الجمعة'**
  String get studentsDayFri;

  /// No description provided for @studentsScheduleHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف حصة أو مهمة ليوم {day}... (اكتب الوقت أولًا مثل 09:00 للترتيب)'**
  String studentsScheduleHint(String day);

  /// No description provided for @studentsAddTask.
  ///
  /// In ar, this message translates to:
  /// **'إضافة المهمة'**
  String get studentsAddTask;

  /// No description provided for @studentsNoTasksDay.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مهام ليوم {day}'**
  String studentsNoTasksDay(String day);

  /// No description provided for @studentsNoTasksSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أضف حصصك ومهامك واتابعها يوماً بيوم.'**
  String get studentsNoTasksSubtitle;

  /// No description provided for @studentsDeleteTask.
  ///
  /// In ar, this message translates to:
  /// **'حذف المهمة'**
  String get studentsDeleteTask;

  /// No description provided for @studentsGpaSemester.
  ///
  /// In ar, this message translates to:
  /// **'معدل هذا الفصل (GPA)'**
  String get studentsGpaSemester;

  /// No description provided for @studentsGpaCumulative.
  ///
  /// In ar, this message translates to:
  /// **'المعدل التراكمي المتوقع'**
  String get studentsGpaCumulative;

  /// No description provided for @studentsGpaSemesterCredits.
  ///
  /// In ar, this message translates to:
  /// **'{credits} ساعة في هذا الفصل'**
  String studentsGpaSemesterCredits(String credits);

  /// No description provided for @studentsGpaSemesterPart.
  ///
  /// In ar, this message translates to:
  /// **'فصل: {gpa}'**
  String studentsGpaSemesterPart(String gpa);

  /// No description provided for @studentsGpaPrevTitle.
  ///
  /// In ar, this message translates to:
  /// **'المعدل السابق (اختياري، لحساب التراكمي)'**
  String get studentsGpaPrevTitle;

  /// No description provided for @studentsGpaPrevCredits.
  ///
  /// In ar, this message translates to:
  /// **'الساعات المكتسبة سابقاً'**
  String get studentsGpaPrevCredits;

  /// No description provided for @studentsGpaPrevValue.
  ///
  /// In ar, this message translates to:
  /// **'معدلك السابق'**
  String get studentsGpaPrevValue;

  /// No description provided for @studentsGpaPrevInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخل ساعات أكبر من صفر ومعدلًا بين 0 و4 ليُحسب التراكمي.'**
  String get studentsGpaPrevInvalid;

  /// No description provided for @studentsGpaCourseName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المادة'**
  String get studentsGpaCourseName;

  /// No description provided for @studentsGpaCourseFallback.
  ///
  /// In ar, this message translates to:
  /// **'مادة {number}'**
  String studentsGpaCourseFallback(String number);

  /// No description provided for @studentsGpaCreditsUnit.
  ///
  /// In ar, this message translates to:
  /// **'{credits} س'**
  String studentsGpaCreditsUnit(String credits);

  /// No description provided for @studentsGpaCreditsLabel.
  ///
  /// In ar, this message translates to:
  /// **'الساعات المعتمدة'**
  String get studentsGpaCreditsLabel;

  /// No description provided for @studentsGpaGradeLabel.
  ///
  /// In ar, this message translates to:
  /// **'التقدير'**
  String get studentsGpaGradeLabel;

  /// No description provided for @studentsGpaAddCourse.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مادة'**
  String get studentsGpaAddCourse;

  /// No description provided for @studentsGpaNote.
  ///
  /// In ar, this message translates to:
  /// **'المعدل يُحفظ تلقائياً على جهازك. التراكمي = (المعدل السابق × ساعاته + معدل الفصل × ساعاته) ÷ إجمالي الساعات. سلّم التقدير من 4.0.'**
  String get studentsGpaNote;

  /// No description provided for @studentsCardsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا بطاقات بعد'**
  String get studentsCardsEmptyTitle;

  /// No description provided for @studentsCardsEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أضف بطاقة بسؤال وجوابه، وراجعها بقلبها حتى تحفظها.'**
  String get studentsCardsEmptySubtitle;

  /// No description provided for @studentsCardsAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة بطاقة'**
  String get studentsCardsAdd;

  /// No description provided for @studentsCardsFront.
  ///
  /// In ar, this message translates to:
  /// **'الوجه (السؤال)'**
  String get studentsCardsFront;

  /// No description provided for @studentsCardsBack.
  ///
  /// In ar, this message translates to:
  /// **'الظهر (الجواب)'**
  String get studentsCardsBack;

  /// No description provided for @studentsCardsKnownCount.
  ///
  /// In ar, this message translates to:
  /// **'تعرف {known} من {total} بطاقة'**
  String studentsCardsKnownCount(String known, String total);

  /// No description provided for @studentsCardsStudy.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ المراجعة'**
  String get studentsCardsStudy;

  /// No description provided for @studentsCardsShuffle.
  ///
  /// In ar, this message translates to:
  /// **'خلط البطاقات'**
  String get studentsCardsShuffle;

  /// No description provided for @studentsCardsFlipHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لقلب البطاقة'**
  String get studentsCardsFlipHint;

  /// No description provided for @studentsCardsShowAnswer.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الجواب'**
  String get studentsCardsShowAnswer;

  /// No description provided for @studentsCardsShowQuestion.
  ///
  /// In ar, this message translates to:
  /// **'إظهار السؤال'**
  String get studentsCardsShowQuestion;

  /// No description provided for @studentsCardsKnow.
  ///
  /// In ar, this message translates to:
  /// **'أعرفها ✓'**
  String get studentsCardsKnow;

  /// No description provided for @studentsCardsDontKnow.
  ///
  /// In ar, this message translates to:
  /// **'لا أعرفها بعد'**
  String get studentsCardsDontKnow;

  /// No description provided for @studentsCardsNext.
  ///
  /// In ar, this message translates to:
  /// **'البطاقة التالية'**
  String get studentsCardsNext;

  /// No description provided for @studentsCardsPrev.
  ///
  /// In ar, this message translates to:
  /// **'البطاقة السابقة'**
  String get studentsCardsPrev;

  /// No description provided for @studentsCardsPosition.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة {current} من {total}'**
  String studentsCardsPosition(String current, String total);

  /// No description provided for @studentsCardsDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف البطاقة'**
  String get studentsCardsDelete;

  /// No description provided for @studentsCardsKnownBadge.
  ///
  /// In ar, this message translates to:
  /// **'محفوظة'**
  String get studentsCardsKnownBadge;

  /// No description provided for @studentsCardsResetKnown.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تعيين «أعرفها»'**
  String get studentsCardsResetKnown;

  /// No description provided for @habitsTitle.
  ///
  /// In ar, this message translates to:
  /// **'متتبع العادات والمهام'**
  String get habitsTitle;

  /// No description provided for @habitsTodayProgress.
  ///
  /// In ar, this message translates to:
  /// **'إنجاز اليوم'**
  String get habitsTodayProgress;

  /// No description provided for @habitsDoneOfTotal.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String habitsDoneOfTotal(String done, String total);

  /// No description provided for @habitsAddHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف عادة جديدة...'**
  String get habitsAddHint;

  /// No description provided for @habitsAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة العادة'**
  String get habitsAdd;

  /// No description provided for @habitsDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف العادة'**
  String get habitsDelete;

  /// No description provided for @habitsGo.
  ///
  /// In ar, this message translates to:
  /// **'انتقل'**
  String get habitsGo;

  /// No description provided for @habitsGoAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'انتقل إلى الأذكار'**
  String get habitsGoAdhkar;

  /// No description provided for @habitsGoQuran.
  ///
  /// In ar, this message translates to:
  /// **'انتقل إلى المصحف'**
  String get habitsGoQuran;

  /// No description provided for @habitsGoPomodoro.
  ///
  /// In ar, this message translates to:
  /// **'انتقل إلى مؤقت التركيز'**
  String get habitsGoPomodoro;

  /// No description provided for @habitsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا عادات بعد'**
  String get habitsEmptyTitle;

  /// No description provided for @habitsEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أضف عادة صغيرة وكررها كل يوم؛ تُصفَّر القائمة مع بداية يوم جديد ويبقى سجلّك.'**
  String get habitsEmptySubtitle;

  /// No description provided for @habitsStreak.
  ///
  /// In ar, this message translates to:
  /// **'سلسلة {days} يوم'**
  String habitsStreak(String days);

  /// No description provided for @habitsStreakNone.
  ///
  /// In ar, this message translates to:
  /// **'لا سلسلة بعد — أنجز عادة اليوم لتبدأ'**
  String get habitsStreakNone;

  /// No description provided for @habitsLast7.
  ///
  /// In ar, this message translates to:
  /// **'آخر 7 أيام'**
  String get habitsLast7;

  /// No description provided for @habitsAutoNote.
  ///
  /// In ar, this message translates to:
  /// **'عادات القرآن والأذكار والتركيز تكتمل تلقائيًا عند فعلها فعلًا من أقسامها. لا تذكيرات مجدولة للعادات حاليًا.'**
  String get habitsAutoNote;

  /// No description provided for @gisUtmTitle.
  ///
  /// In ar, this message translates to:
  /// **'UTM ⇄ إحداثيات جغرافية'**
  String get gisUtmTitle;

  /// No description provided for @gisBearingTitle.
  ///
  /// In ar, this message translates to:
  /// **'المسافة والاتجاه (Azimuth)'**
  String get gisBearingTitle;

  /// No description provided for @gisPolygonTitle.
  ///
  /// In ar, this message translates to:
  /// **'مساحة ومحيط قطعة أرض'**
  String get gisPolygonTitle;

  /// No description provided for @gisScaleTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة مقياس الرسم'**
  String get gisScaleTitle;

  /// No description provided for @gisLevelingTitle.
  ///
  /// In ar, this message translates to:
  /// **'جدول الميزانية (Leveling)'**
  String get gisLevelingTitle;

  /// No description provided for @gisLat.
  ///
  /// In ar, this message translates to:
  /// **'خط العرض (Lat)'**
  String get gisLat;

  /// No description provided for @gisLon.
  ///
  /// In ar, this message translates to:
  /// **'خط الطول (Lon)'**
  String get gisLon;

  /// No description provided for @gisExampleBeniSuef.
  ///
  /// In ar, this message translates to:
  /// **'مثال: بني سويف'**
  String get gisExampleBeniSuef;

  /// No description provided for @gisZone.
  ///
  /// In ar, this message translates to:
  /// **'النطاق'**
  String get gisZone;

  /// No description provided for @gisEasting.
  ///
  /// In ar, this message translates to:
  /// **'Easting (م)'**
  String get gisEasting;

  /// No description provided for @gisNorthing.
  ///
  /// In ar, this message translates to:
  /// **'Northing (م)'**
  String get gisNorthing;

  /// No description provided for @gisNorthHemisphere.
  ///
  /// In ar, this message translates to:
  /// **'نصف الكرة الشمالي N'**
  String get gisNorthHemisphere;

  /// No description provided for @gisSouthHemisphere.
  ///
  /// In ar, this message translates to:
  /// **'الجنوبي S'**
  String get gisSouthHemisphere;

  /// No description provided for @gisUtmRangeWarning.
  ///
  /// In ar, this message translates to:
  /// **'UTM يغطي من 80°S إلى 84°N وخط الطول بين -180 و 180'**
  String get gisUtmRangeWarning;

  /// No description provided for @gisZoneRangeWarning.
  ///
  /// In ar, this message translates to:
  /// **'رقم النطاق يجب أن يكون عددًا صحيحًا بين 1 و 60'**
  String get gisZoneRangeWarning;

  /// No description provided for @gisEastingWarning.
  ///
  /// In ar, this message translates to:
  /// **'قيمة Easting غير منطقية (المعتاد بين 100000 و 900000)'**
  String get gisEastingWarning;

  /// No description provided for @gisNorthingWarning.
  ///
  /// In ar, this message translates to:
  /// **'قيمة Northing غير منطقية (بين 0 و 10000000)'**
  String get gisNorthingWarning;

  /// No description provided for @gisUtmResult.
  ///
  /// In ar, this message translates to:
  /// **'إحداثيات UTM (WGS84)'**
  String get gisUtmResult;

  /// No description provided for @gisGeoResult.
  ///
  /// In ar, this message translates to:
  /// **'الإحداثيات الجغرافية (WGS84)'**
  String get gisGeoResult;

  /// No description provided for @gisZoneCentralMeridian.
  ///
  /// In ar, this message translates to:
  /// **'النطاق {zone}  •  خط الطول المركزي {meridian}°'**
  String gisZoneCentralMeridian(String zone, String meridian);

  /// No description provided for @gisUtmHint.
  ///
  /// In ar, this message translates to:
  /// **'مصر في النطاقين 35 و36 شمالًا غالبًا. التحويل نفسه بدقة مليمترية لنفس المرجع WGS84، لكن دقة النتيجة الفعلية محدودة بدقة الإحداثيات المدخلة ومرجعها الأصلي.'**
  String get gisUtmHint;

  /// No description provided for @gisModeGeographic.
  ///
  /// In ar, this message translates to:
  /// **'جغرافي'**
  String get gisModeGeographic;

  /// No description provided for @gisModePlanar.
  ///
  /// In ar, this message translates to:
  /// **'مستوي E,N'**
  String get gisModePlanar;

  /// No description provided for @gisModeForward.
  ///
  /// In ar, this message translates to:
  /// **'نقطة من سمت'**
  String get gisModeForward;

  /// No description provided for @gisP1Lat.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 1: Lat'**
  String get gisP1Lat;

  /// No description provided for @gisP1Lon.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 1: Lon'**
  String get gisP1Lon;

  /// No description provided for @gisP2Lat.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 2: Lat'**
  String get gisP2Lat;

  /// No description provided for @gisP2Lon.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 2: Lon'**
  String get gisP2Lon;

  /// No description provided for @gisP1E.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 1: E'**
  String get gisP1E;

  /// No description provided for @gisP1N.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 1: N'**
  String get gisP1N;

  /// No description provided for @gisP2E.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 2: E'**
  String get gisP2E;

  /// No description provided for @gisP2N.
  ///
  /// In ar, this message translates to:
  /// **'النقطة 2: N'**
  String get gisP2N;

  /// No description provided for @gisStartE.
  ///
  /// In ar, this message translates to:
  /// **'نقطة البداية: E'**
  String get gisStartE;

  /// No description provided for @gisStartN.
  ///
  /// In ar, this message translates to:
  /// **'نقطة البداية: N'**
  String get gisStartN;

  /// No description provided for @gisAzimuthDecimal.
  ///
  /// In ar, this message translates to:
  /// **'السمت (درجات عشرية)'**
  String get gisAzimuthDecimal;

  /// No description provided for @gisDistanceM.
  ///
  /// In ar, this message translates to:
  /// **'المسافة (م)'**
  String get gisDistanceM;

  /// No description provided for @gisGeodesicDistance.
  ///
  /// In ar, this message translates to:
  /// **'المسافة الجيوديسية (WGS84)'**
  String get gisGeodesicDistance;

  /// No description provided for @gisSphericalDistance.
  ///
  /// In ar, this message translates to:
  /// **'المسافة تقريبية (كروية)'**
  String get gisSphericalDistance;

  /// No description provided for @gisHorizontalDistance.
  ///
  /// In ar, this message translates to:
  /// **'المسافة الأفقية'**
  String get gisHorizontalDistance;

  /// No description provided for @gisNewPoint.
  ///
  /// In ar, this message translates to:
  /// **'إحداثيات النقطة الجديدة'**
  String get gisNewPoint;

  /// No description provided for @gisAzimuthLine.
  ///
  /// In ar, this message translates to:
  /// **'السمت: {dms}  ({deg}°)'**
  String gisAzimuthLine(String dms, String deg);

  /// No description provided for @gisBackAzimuthLine.
  ///
  /// In ar, this message translates to:
  /// **'السمت العكسي: {dms}'**
  String gisBackAzimuthLine(String dms);

  /// No description provided for @gisKm.
  ///
  /// In ar, this message translates to:
  /// **'{value} كم'**
  String gisKm(String value);

  /// No description provided for @gisM.
  ///
  /// In ar, this message translates to:
  /// **'{value} م'**
  String gisM(String value);

  /// No description provided for @gisLatRangeWarning.
  ///
  /// In ar, this message translates to:
  /// **'خط العرض يجب أن يكون بين -90 و 90'**
  String get gisLatRangeWarning;

  /// No description provided for @gisLonRangeWarning.
  ///
  /// In ar, this message translates to:
  /// **'خط الطول يجب أن يكون بين -180 و 180'**
  String get gisLonRangeWarning;

  /// No description provided for @gisSamePointWarning.
  ///
  /// In ar, this message translates to:
  /// **'النقطتان متطابقتان: المسافة صفر ولا سمت معرف'**
  String get gisSamePointWarning;

  /// No description provided for @gisNegativeDistanceWarning.
  ///
  /// In ar, this message translates to:
  /// **'المسافة لا تكون سالبة'**
  String get gisNegativeDistanceWarning;

  /// No description provided for @gisBearingHint.
  ///
  /// In ar, this message translates to:
  /// **'السمت من الشمال مع عقارب الساعة (0–360°). الجغرافي بصيغة Vincenty على إهليجي WGS84؛ قرب النقطتين المتقابلتين يتحول لتقريب كروي ويُسمّى كذلك.'**
  String get gisBearingHint;

  /// No description provided for @gisModePlanarEN.
  ///
  /// In ar, this message translates to:
  /// **'مستوي (E N بالمتر)'**
  String get gisModePlanarEN;

  /// No description provided for @gisModeGeoLatLon.
  ///
  /// In ar, this message translates to:
  /// **'جغرافي (Lat Lon)'**
  String get gisModeGeoLatLon;

  /// No description provided for @gisBoundaryPoints.
  ///
  /// In ar, this message translates to:
  /// **'نقاط الحدود بالترتيب (نقطة في كل سطر)'**
  String get gisBoundaryPoints;

  /// No description provided for @gisLineInvalid.
  ///
  /// In ar, this message translates to:
  /// **'السطر {line} غير صالح: اكتب رقمين في كل سطر'**
  String gisLineInvalid(String line);

  /// No description provided for @gisGeoPointsWarning.
  ///
  /// In ar, this message translates to:
  /// **'في الوضع الجغرافي اكتب: Lat Lon لكل سطر (Lat بين -80 و84 لـUTM)'**
  String get gisGeoPointsWarning;

  /// No description provided for @gisNeedPoints.
  ///
  /// In ar, this message translates to:
  /// **'أدخل {remaining} نقاط على الأقل لحساب المساحة (الآن: {current}).'**
  String gisNeedPoints(String remaining, String current);

  /// No description provided for @gisArea.
  ///
  /// In ar, this message translates to:
  /// **'المساحة'**
  String get gisArea;

  /// No description provided for @gisAreaValue.
  ///
  /// In ar, this message translates to:
  /// **'{value} م²'**
  String gisAreaValue(String value);

  /// No description provided for @gisFeddanParts.
  ///
  /// In ar, this message translates to:
  /// **'{feddan} فدان  {qirat} قيراط  {sahm} سهم'**
  String gisFeddanParts(String feddan, String qirat, String sahm);

  /// No description provided for @gisAreaSub.
  ///
  /// In ar, this message translates to:
  /// **'هكتار: {hectare}  •  المحيط: {perimeter} م  •  {points} نقطة'**
  String gisAreaSub(String hectare, String perimeter, String points);

  /// No description provided for @gisPolygonHintGeo.
  ///
  /// In ar, this message translates to:
  /// **'تُحسب المساحة بعد الإسقاط إلى UTM (نطاق أول نقطة): مساحة إسقاطية بتشوه مقياس حتى ~0.04٪ عند حواف النطاق، ودقتها من دقة نقاطك.'**
  String get gisPolygonHintGeo;

  /// No description provided for @gisPolygonHintPlanar.
  ///
  /// In ar, this message translates to:
  /// **'لا تكرّر النقطة الأولى في النهاية؛ المضلع يُغلق تلقائيًا. رتّب النقاط حول الحدود لا عبرها.'**
  String get gisPolygonHintPlanar;

  /// No description provided for @gisSelfIntersectWarning.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه: حد المضلع يتقاطع مع نفسه — الرقم المعروض مساحة صافية مضللة. راجع ترتيب النقاط حول الحدود.'**
  String get gisSelfIntersectWarning;

  /// No description provided for @gisProjectName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المشروع (لحفظ النقاط)'**
  String get gisProjectName;

  /// No description provided for @gisSaveProject.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كمشروع'**
  String get gisSaveProject;

  /// No description provided for @gisSavedProjects.
  ///
  /// In ar, this message translates to:
  /// **'مشاريع محفوظة'**
  String get gisSavedProjects;

  /// No description provided for @gisNoProjects.
  ///
  /// In ar, this message translates to:
  /// **'لا مشاريع محفوظة بعد'**
  String get gisNoProjects;

  /// No description provided for @gisLoadProject.
  ///
  /// In ar, this message translates to:
  /// **'تحميل {name}'**
  String gisLoadProject(String name);

  /// No description provided for @gisDeleteProject.
  ///
  /// In ar, this message translates to:
  /// **'حذف {name}'**
  String gisDeleteProject(String name);

  /// No description provided for @gisProjectSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ المشروع ✓'**
  String get gisProjectSaved;

  /// No description provided for @gisProjectDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف المشروع'**
  String get gisProjectDeleted;

  /// No description provided for @gisProjectNeedsNamePoints.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسمًا وأدخل 3 نقاط صحيحة على الأقل للحفظ'**
  String get gisProjectNeedsNamePoints;

  /// No description provided for @gisExportCsv.
  ///
  /// In ar, this message translates to:
  /// **'تصدير CSV'**
  String get gisExportCsv;

  /// No description provided for @gisExportGpx.
  ///
  /// In ar, this message translates to:
  /// **'تصدير GPX'**
  String get gisExportGpx;

  /// No description provided for @gisGpxGeoOnly.
  ///
  /// In ar, this message translates to:
  /// **'GPX للإحداثيات الجغرافية فقط؛ المستوي يُصدَّر CSV'**
  String get gisGpxGeoOnly;

  /// No description provided for @gisExportFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التصدير'**
  String get gisExportFailed;

  /// No description provided for @gisGpsAddPoint.
  ///
  /// In ar, this message translates to:
  /// **'إضافة نقطتي GPS'**
  String get gisGpsAddPoint;

  /// No description provided for @gisGpsBusy.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحديد الموقع…'**
  String get gisGpsBusy;

  /// No description provided for @gisGpsAccuracy.
  ///
  /// In ar, this message translates to:
  /// **'أُضيفت نقطة GPS بدقة معلنة ±{accuracy} م — دقة هاتف لا جهاز مساحة'**
  String gisGpsAccuracy(String accuracy);

  /// No description provided for @gisGpsLowAccuracy.
  ///
  /// In ar, this message translates to:
  /// **'أُضيفت النقطة لكن الدقة المعلنة ضعيفة (±{accuracy} م): لا تعتمد عليها لحدود أرض'**
  String gisGpsLowAccuracy(String accuracy);

  /// No description provided for @gisGpsServiceOff.
  ///
  /// In ar, this message translates to:
  /// **'خدمة الموقع مغلقة في الجهاز'**
  String get gisGpsServiceOff;

  /// No description provided for @gisGpsDenied.
  ///
  /// In ar, this message translates to:
  /// **'إذن الموقع مرفوض'**
  String get gisGpsDenied;

  /// No description provided for @gisGpsDeniedForever.
  ///
  /// In ar, this message translates to:
  /// **'إذن الموقع مرفوض نهائيًا — فعّله من إعدادات التطبيق'**
  String get gisGpsDeniedForever;

  /// No description provided for @gisOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح الإعدادات'**
  String get gisOpenSettings;

  /// No description provided for @gisGpsFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الحصول على الموقع'**
  String get gisGpsFailed;

  /// No description provided for @gisProjectsBackupHint.
  ///
  /// In ar, this message translates to:
  /// **'المشاريع المحفوظة لا تدخل النسخة الاحتياطية غير المشفرة (إحداثيات حدود حساسة)؛ صدّر CSV/GPX لحفظها أو نقلها.'**
  String get gisProjectsBackupHint;

  /// No description provided for @gisScaleDenominator.
  ///
  /// In ar, this message translates to:
  /// **'مقام المقياس (1 : ؟)'**
  String get gisScaleDenominator;

  /// No description provided for @gisMapLength.
  ///
  /// In ar, this message translates to:
  /// **'الطول على الخريطة'**
  String get gisMapLength;

  /// No description provided for @gisGroundLength.
  ///
  /// In ar, this message translates to:
  /// **'الطول على الطبيعة'**
  String get gisGroundLength;

  /// No description provided for @gisMapArea.
  ///
  /// In ar, this message translates to:
  /// **'مساحة على الخريطة'**
  String get gisMapArea;

  /// No description provided for @gisGroundArea.
  ///
  /// In ar, this message translates to:
  /// **'المساحة على الطبيعة'**
  String get gisGroundArea;

  /// No description provided for @gisCm.
  ///
  /// In ar, this message translates to:
  /// **'سم'**
  String get gisCm;

  /// No description provided for @gisCm2.
  ///
  /// In ar, this message translates to:
  /// **'سم²'**
  String get gisCm2;

  /// No description provided for @gisMetreSuffix.
  ///
  /// In ar, this message translates to:
  /// **'م'**
  String get gisMetreSuffix;

  /// No description provided for @gisScaleHint.
  ///
  /// In ar, this message translates to:
  /// **'الطول: سم الخريطة × المقام ÷ 100 = متر. المساحة تتضاعف بمربع المقام.'**
  String get gisScaleHint;

  /// No description provided for @gisNegativeWarning.
  ///
  /// In ar, this message translates to:
  /// **'القيم السالبة لا معنى لها هنا'**
  String get gisNegativeWarning;

  /// No description provided for @gisBmRl.
  ///
  /// In ar, this message translates to:
  /// **'منسوب النقطة المعلومة BM (RL)'**
  String get gisBmRl;

  /// No description provided for @gisClosingRl.
  ///
  /// In ar, this message translates to:
  /// **'منسوب الإغلاق المعلوم (اختياري)'**
  String get gisClosingRl;

  /// No description provided for @gisPointName.
  ///
  /// In ar, this message translates to:
  /// **'النقطة'**
  String get gisPointName;

  /// No description provided for @gisRemoveRow.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الصف'**
  String get gisRemoveRow;

  /// No description provided for @gisAddPoint.
  ///
  /// In ar, this message translates to:
  /// **'إضافة نقطة'**
  String get gisAddPoint;

  /// No description provided for @gisLastLevel.
  ///
  /// In ar, this message translates to:
  /// **'منسوب آخر نقطة'**
  String get gisLastLevel;

  /// No description provided for @gisLevelValue.
  ///
  /// In ar, this message translates to:
  /// **'{value} م'**
  String gisLevelValue(String value);

  /// No description provided for @gisArithmeticCheckOk.
  ///
  /// In ar, this message translates to:
  /// **'تحقق حسابي ✓ ΣBS − ΣFS = آخر منسوب − أول منسوب (ليس إغلاقًا ميدانيًا)'**
  String get gisArithmeticCheckOk;

  /// No description provided for @gisArithmeticCheckBad.
  ///
  /// In ar, this message translates to:
  /// **'فرق حسابي {diff}: راجع الأرصاد والصفوف الناقصة'**
  String gisArithmeticCheckBad(String diff);

  /// No description provided for @gisMisclosure.
  ///
  /// In ar, this message translates to:
  /// **'خطأ الإغلاق: {value} م (المحسوب − المعلوم)'**
  String gisMisclosure(String value);

  /// No description provided for @gisIncompleteRows.
  ///
  /// In ar, this message translates to:
  /// **'صفوف ناقصة كسرت السلسلة (FS أو BS تحويل مفقودة) — النتائج بعدها غير موثوقة'**
  String get gisIncompleteRows;

  /// No description provided for @gisLevelingStartHint.
  ///
  /// In ar, this message translates to:
  /// **'أدخل منسوب BM وقراءة BS ثم قراءات FS للنقاط'**
  String get gisLevelingStartHint;

  /// No description provided for @gisLevelingHint.
  ///
  /// In ar, this message translates to:
  /// **'BS قراءة خلفية وFS أمامية؛ اكتب BS في صف نقطة التحويل لتغيير موضع الجهاز. إدخال منسوب إغلاق معلوم يعطي خطأ الإغلاق الحقيقي.'**
  String get gisLevelingHint;

  /// No description provided for @gisProjectsFull.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لحد المشاريع المحفوظة؛ احذف مشروعًا أو صدّره أولًا'**
  String get gisProjectsFull;

  /// No description provided for @gisExportNeedsPoints.
  ///
  /// In ar, this message translates to:
  /// **'أدخل 3 نقاط صحيحة على الأقل للتصدير'**
  String get gisExportNeedsPoints;

  /// No description provided for @vaultSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في الخزنة: ملاحظة، ملف، صورة، كبسولة…'**
  String get vaultSearchHint;

  /// No description provided for @vaultSearchClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get vaultSearchClear;

  /// No description provided for @vaultSearchResultsCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} نتيجة في الخزنة'**
  String vaultSearchResultsCount(int count);

  /// No description provided for @vaultSearchNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا نتائج'**
  String get vaultSearchNoResults;

  /// No description provided for @vaultSearchNoResultsHint.
  ///
  /// In ar, this message translates to:
  /// **'جرّب كلمة أخرى، أو امسح البحث لعرض كل الخزنة'**
  String get vaultSearchNoResultsHint;

  /// No description provided for @vaultKindPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get vaultKindPhoto;

  /// No description provided for @vaultKindFile.
  ///
  /// In ar, this message translates to:
  /// **'ملف'**
  String get vaultKindFile;

  /// No description provided for @vaultKindNote.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة'**
  String get vaultKindNote;

  /// No description provided for @vaultKindCapsule.
  ///
  /// In ar, this message translates to:
  /// **'كبسولة زمن'**
  String get vaultKindCapsule;

  /// No description provided for @vaultCapsuleLockedUntil.
  ///
  /// In ar, this message translates to:
  /// **'مقفولة حتى {date}'**
  String vaultCapsuleLockedUntil(String date);

  /// No description provided for @vaultCapsuleOpensTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'تُفتح غداً'**
  String get vaultCapsuleOpensTomorrow;

  /// No description provided for @vaultCapsuleOpensInDays.
  ///
  /// In ar, this message translates to:
  /// **'تُفتح بعد {days} يوم'**
  String vaultCapsuleOpensInDays(int days);

  /// No description provided for @backupEncryptTitle.
  ///
  /// In ar, this message translates to:
  /// **'تشفير النسخة بكلمة مرور'**
  String get backupEncryptTitle;

  /// No description provided for @backupEncryptSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'حماية إضافية لو هتحفظ النسخة أو تبعتها بره جهازك'**
  String get backupEncryptSubtitle;

  /// No description provided for @backupPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة مرور النسخة'**
  String get backupPasswordLabel;

  /// No description provided for @backupPasswordConfirmLabel.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد كلمة المرور'**
  String get backupPasswordConfirmLabel;

  /// No description provided for @backupPasswordHint.
  ///
  /// In ar, this message translates to:
  /// **'8 أحرف على الأقل — اختر كلمة قوية تتذكرها'**
  String get backupPasswordHint;

  /// No description provided for @backupPasswordTooShort.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور قصيرة: 8 أحرف على الأقل'**
  String get backupPasswordTooShort;

  /// No description provided for @backupPasswordMismatch.
  ///
  /// In ar, this message translates to:
  /// **'كلمتا المرور غير متطابقتين'**
  String get backupPasswordMismatch;

  /// No description provided for @backupPasswordWarning.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه مهم: كلمة المرور لا تُحفظ في التطبيق ولا عندنا. لو نسيتها فلن يمكن استعادة هذه النسخة أبدًا، ولا توجد طريقة لاسترجاعها.'**
  String get backupPasswordWarning;

  /// No description provided for @backupShowPassword.
  ///
  /// In ar, this message translates to:
  /// **'إظهار كلمة المرور'**
  String get backupShowPassword;

  /// No description provided for @backupHidePassword.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء كلمة المرور'**
  String get backupHidePassword;

  /// No description provided for @backupEncryptedDetected.
  ///
  /// In ar, this message translates to:
  /// **'هذه نسخة مشفّرة بكلمة مرور'**
  String get backupEncryptedDetected;

  /// No description provided for @backupRestorePasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'كلمة مرور النسخة المشفّرة'**
  String get backupRestorePasswordTitle;

  /// No description provided for @backupRestorePasswordBody.
  ///
  /// In ar, this message translates to:
  /// **'أدخل كلمة المرور التي اخترتها عند إنشاء هذه النسخة. لن تُحفظ.'**
  String get backupRestorePasswordBody;

  /// No description provided for @backupWrongPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور خاطئة أو الملف مُعدَّل — لم تُستعد أي بيانات'**
  String get backupWrongPassword;

  /// No description provided for @backupUnsupportedEncrypted.
  ///
  /// In ar, this message translates to:
  /// **'هذه النسخة المشفّرة من إصدار أحدث — حدّث التطبيق ثم حاول مجددًا'**
  String get backupUnsupportedEncrypted;

  /// No description provided for @backupEncryptedNote.
  ///
  /// In ar, this message translates to:
  /// **'النسخة المشفّرة تحمل نفس محتوى العادية (من غير الخزنة والأسرار)، لكن لا تُقرأ إلا بكلمة مرورك.'**
  String get backupEncryptedNote;

  /// No description provided for @zakatTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة الزكاة'**
  String get zakatTitle;

  /// No description provided for @zakatGoldPrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر جرام الذهب عيار 24 اليوم'**
  String get zakatGoldPrice;

  /// No description provided for @zakatSilverPrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر جرام الفضة اليوم'**
  String get zakatSilverPrice;

  /// No description provided for @zakatCurrency.
  ///
  /// In ar, this message translates to:
  /// **'جنيه'**
  String get zakatCurrency;

  /// No description provided for @zakatCash.
  ///
  /// In ar, this message translates to:
  /// **'المدخرات النقدية'**
  String get zakatCash;

  /// No description provided for @zakatGoldGrams.
  ///
  /// In ar, this message translates to:
  /// **'ذهب بالجرام'**
  String get zakatGoldGrams;

  /// No description provided for @zakatKarat.
  ///
  /// In ar, this message translates to:
  /// **'العيار'**
  String get zakatKarat;

  /// No description provided for @zakatKaratValue.
  ///
  /// In ar, this message translates to:
  /// **'عيار {karat}'**
  String zakatKaratValue(String karat);

  /// No description provided for @zakatSilverGrams.
  ///
  /// In ar, this message translates to:
  /// **'فضة بالجرام'**
  String get zakatSilverGrams;

  /// No description provided for @zakatTradeGoods.
  ///
  /// In ar, this message translates to:
  /// **'عروض التجارة (قيمتها الحالية)'**
  String get zakatTradeGoods;

  /// No description provided for @zakatOtherAssets.
  ///
  /// In ar, this message translates to:
  /// **'أموال أخرى تضيفها بنفسك (اختياري)'**
  String get zakatOtherAssets;

  /// No description provided for @zakatDebts.
  ///
  /// In ar, this message translates to:
  /// **'ديون عليك'**
  String get zakatDebts;

  /// No description provided for @zakatDeductDebts.
  ///
  /// In ar, this message translates to:
  /// **'خصم الديون من المال'**
  String get zakatDeductDebts;

  /// No description provided for @zakatDeductDebtsSub.
  ///
  /// In ar, this message translates to:
  /// **'خصم الديون محل اختلاف بين أهل العلم؛ اختر ما تطمئن إليه أو اسأل عالمًا مؤهلًا'**
  String get zakatDeductDebtsSub;

  /// No description provided for @zakatNisabBasis.
  ///
  /// In ar, this message translates to:
  /// **'تقدير النصاب بـ'**
  String get zakatNisabBasis;

  /// No description provided for @zakatBasisGold.
  ///
  /// In ar, this message translates to:
  /// **'الذهب (85 جم)'**
  String get zakatBasisGold;

  /// No description provided for @zakatBasisSilver.
  ///
  /// In ar, this message translates to:
  /// **'الفضة (595 جم)'**
  String get zakatBasisSilver;

  /// No description provided for @zakatBasisNote.
  ///
  /// In ar, this message translates to:
  /// **'تقدير نصاب النقود بالذهب أو الفضة محل اختلاف معاصر؛ الافتراضي هنا الذهب كما كان'**
  String get zakatBasisNote;

  /// No description provided for @zakatDueTitle.
  ///
  /// In ar, this message translates to:
  /// **'الزكاة المستحقة (2.5%)'**
  String get zakatDueTitle;

  /// No description provided for @zakatNeedGoldPrice.
  ///
  /// In ar, this message translates to:
  /// **'أدخل سعر جرام الذهب عيار 24 لتحديد النصاب'**
  String get zakatNeedGoldPrice;

  /// No description provided for @zakatNeedSilverPrice.
  ///
  /// In ar, this message translates to:
  /// **'أدخل سعر جرام الفضة لتحديد النصاب'**
  String get zakatNeedSilverPrice;

  /// No description provided for @zakatReached.
  ///
  /// In ar, this message translates to:
  /// **'بلغ المال النصاب: تجب الزكاة إذا مرّ عليه حول هجري كامل وهو بالغ النصاب'**
  String get zakatReached;

  /// No description provided for @zakatBelow.
  ///
  /// In ar, this message translates to:
  /// **'لم يبلغ المال النصاب (ينقصه {amount})'**
  String zakatBelow(String amount);

  /// No description provided for @zakatBreakdown.
  ///
  /// In ar, this message translates to:
  /// **'تفصيل الحساب'**
  String get zakatBreakdown;

  /// No description provided for @zakatRowCash.
  ///
  /// In ar, this message translates to:
  /// **'النقود'**
  String get zakatRowCash;

  /// No description provided for @zakatRowGold.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الذهب'**
  String get zakatRowGold;

  /// No description provided for @zakatRowSilver.
  ///
  /// In ar, this message translates to:
  /// **'قيمة الفضة'**
  String get zakatRowSilver;

  /// No description provided for @zakatRowTrade.
  ///
  /// In ar, this message translates to:
  /// **'عروض التجارة'**
  String get zakatRowTrade;

  /// No description provided for @zakatRowOther.
  ///
  /// In ar, this message translates to:
  /// **'أموال أخرى أضفتها'**
  String get zakatRowOther;

  /// No description provided for @zakatRowGross.
  ///
  /// In ar, this message translates to:
  /// **'المجموع قبل الديون'**
  String get zakatRowGross;

  /// No description provided for @zakatRowDebt.
  ///
  /// In ar, this message translates to:
  /// **'الديون المخصومة'**
  String get zakatRowDebt;

  /// No description provided for @zakatRowNet.
  ///
  /// In ar, this message translates to:
  /// **'صافي المال'**
  String get zakatRowNet;

  /// No description provided for @zakatRowNisab.
  ///
  /// In ar, this message translates to:
  /// **'النصاب'**
  String get zakatRowNisab;

  /// No description provided for @zakatHawlNote.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه الحول: الزكاة على المال الذي مرّ عليه عام هجري كامل (حول) وهو بالغ النصاب؛ الحاسبة لا تعرف تاريخ بلوغ مالك النصاب، فتذكّر موعد حولك بنفسك.'**
  String get zakatHawlNote;

  /// No description provided for @zakatSources.
  ///
  /// In ar, this message translates to:
  /// **'المصادر: نصاب الذهب 85 جرامًا (20 دينارًا) والفضة 595 جرامًا (200 درهم) تقدير معاصر شائع لأوزان النصاب الشرعية، وحديث «ليس فيما دون خمس أواق صدقة» متفق عليه (البخاري 1405، مسلم 979)، والنسبة ربع العشر 2.5% كما في كتاب أبي بكر (البخاري 1454)، ومصارف الزكاة في سورة التوبة، الآية 60.'**
  String get zakatSources;

  /// No description provided for @zakatDisclaimer.
  ///
  /// In ar, this message translates to:
  /// **'هذه حاسبة مساعدة وليست فتوى. مسائل كزكاة الحلي والرواتب والأسهم وخصم الديون مختلف فيها بين أهل العلم ولا تحسمها الحاسبة؛ أدخل ما تراه داخلًا في مالك، وراجع عالمًا مؤهلًا لحالتك الخاصة.'**
  String get zakatDisclaimer;

  /// No description provided for @zakatSaveHistory.
  ///
  /// In ar, this message translates to:
  /// **'حفظ في السجل'**
  String get zakatSaveHistory;

  /// No description provided for @zakatSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ الحساب في السجل على هذا الجهاز'**
  String get zakatSaved;

  /// No description provided for @zakatHistory.
  ///
  /// In ar, this message translates to:
  /// **'سجل الحسابات'**
  String get zakatHistory;

  /// No description provided for @zakatHistoryNote.
  ///
  /// In ar, this message translates to:
  /// **'محفوظ على هذا الجهاز فقط، ولا يدخل النسخة الاحتياطية'**
  String get zakatHistoryNote;

  /// No description provided for @zakatHistoryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا حسابات محفوظة بعد'**
  String get zakatHistoryEmpty;

  /// No description provided for @zakatClearHistory.
  ///
  /// In ar, this message translates to:
  /// **'مسح السجل'**
  String get zakatClearHistory;

  /// No description provided for @zakatCopyResult.
  ///
  /// In ar, this message translates to:
  /// **'نسخ النتيجة'**
  String get zakatCopyResult;

  /// No description provided for @zakatCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ النتيجة ✓'**
  String get zakatCopied;

  /// No description provided for @commonCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ النتيجة'**
  String get commonCopy;

  /// No description provided for @commonShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get commonShare;

  /// No description provided for @commonCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ ✓'**
  String get commonCopied;

  /// No description provided for @quickUnitTitle.
  ///
  /// In ar, this message translates to:
  /// **'محول الوحدات والمساحة'**
  String get quickUnitTitle;

  /// No description provided for @quickCoordTitle.
  ///
  /// In ar, this message translates to:
  /// **'محول الإحداثيات (DD ⇄ DMS)'**
  String get quickCoordTitle;

  /// No description provided for @quickAgeTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة العمر الدقيق'**
  String get quickAgeTitle;

  /// No description provided for @quickPasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'مولد كلمات المرور'**
  String get quickPasswordTitle;

  /// No description provided for @quickTextTitle.
  ///
  /// In ar, this message translates to:
  /// **'محلل النصوص'**
  String get quickTextTitle;

  /// No description provided for @quickPercentTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة النسبة المئوية'**
  String get quickPercentTitle;

  /// No description provided for @quickDateDiffTitle.
  ///
  /// In ar, this message translates to:
  /// **'فرق التواريخ وإضافة أيام'**
  String get quickDateDiffTitle;

  /// No description provided for @percentModeOf.
  ///
  /// In ar, this message translates to:
  /// **'٪ من قيمة'**
  String get percentModeOf;

  /// No description provided for @percentModeRatio.
  ///
  /// In ar, this message translates to:
  /// **'نسبة جزء من كل'**
  String get percentModeRatio;

  /// No description provided for @percentModeChange.
  ///
  /// In ar, this message translates to:
  /// **'نسبة التغيّر'**
  String get percentModeChange;

  /// No description provided for @percentLabel.
  ///
  /// In ar, this message translates to:
  /// **'النسبة ٪'**
  String get percentLabel;

  /// No description provided for @percentValueLabel.
  ///
  /// In ar, this message translates to:
  /// **'القيمة'**
  String get percentValueLabel;

  /// No description provided for @percentPartLabel.
  ///
  /// In ar, this message translates to:
  /// **'الجزء'**
  String get percentPartLabel;

  /// No description provided for @percentWholeLabel.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get percentWholeLabel;

  /// No description provided for @percentFromLabel.
  ///
  /// In ar, this message translates to:
  /// **'من (القيمة الأولى)'**
  String get percentFromLabel;

  /// No description provided for @percentToLabel.
  ///
  /// In ar, this message translates to:
  /// **'إلى (القيمة الثانية)'**
  String get percentToLabel;

  /// No description provided for @percentResult.
  ///
  /// In ar, this message translates to:
  /// **'النتيجة'**
  String get percentResult;

  /// No description provided for @percentDivZero.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن القسمة على صفر'**
  String get percentDivZero;

  /// No description provided for @percentHint.
  ///
  /// In ar, this message translates to:
  /// **'كل الحساب على جهازك، بدون أي اتصال.'**
  String get percentHint;

  /// No description provided for @dateStartLabel.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ الأول'**
  String get dateStartLabel;

  /// No description provided for @dateEndLabel.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ الثاني'**
  String get dateEndLabel;

  /// No description provided for @dateDiffResult.
  ///
  /// In ar, this message translates to:
  /// **'الفرق بين التاريخين'**
  String get dateDiffResult;

  /// No description provided for @dateDays.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get dateDays;

  /// No description provided for @dateWeeks.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع'**
  String get dateWeeks;

  /// No description provided for @dateAddLabel.
  ///
  /// In ar, this message translates to:
  /// **'أضف أيامًا للتاريخ الأول (سالب للطرح)'**
  String get dateAddLabel;

  /// No description provided for @dateAddResult.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ الناتج'**
  String get dateAddResult;

  /// No description provided for @dateDiffHint.
  ///
  /// In ar, this message translates to:
  /// **'الفرق أيام تقويمية كاملة، ويشمل أثر السنوات الكبيسة.'**
  String get dateDiffHint;

  /// No description provided for @passwordNotStored.
  ///
  /// In ar, this message translates to:
  /// **'تُولَّد على جهازك فقط ولا تُحفظ ولا تُسجَّل ولا تدخل النسخة الاحتياطية.'**
  String get passwordNotStored;

  /// No description provided for @videoStudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'استوديو تحرير الفيديو'**
  String get videoStudioTitle;

  /// No description provided for @videoStudioOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح هذا الفيديو للتحرير'**
  String get videoStudioOpenFailed;

  /// No description provided for @videoStudioNoEdits.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تعديلات لحفظها'**
  String get videoStudioNoEdits;

  /// No description provided for @videoStudioTooShort.
  ///
  /// In ar, this message translates to:
  /// **'المدة المحددة قصيرة جدًا'**
  String get videoStudioTooShort;

  /// No description provided for @videoStudioProcessing.
  ///
  /// In ar, this message translates to:
  /// **'جاري معالجة الفيديو...'**
  String get videoStudioProcessing;

  /// No description provided for @videoStudioExtractingAudio.
  ///
  /// In ar, this message translates to:
  /// **'جاري استخراج الصوت...'**
  String get videoStudioExtractingAudio;

  /// No description provided for @videoStudioSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الفيديو المعدّل كنسخة جديدة في ألبوم Thalab ✓'**
  String get videoStudioSaved;

  /// No description provided for @videoStudioSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الفيديو'**
  String get videoStudioSaveFailed;

  /// No description provided for @videoStudioAudioSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم استخراج الصوت وحفظه في قسم الموسيقى ✓'**
  String get videoStudioAudioSaved;

  /// No description provided for @videoStudioAudioFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر استخراج الصوت'**
  String get videoStudioAudioFailed;

  /// No description provided for @videoStudioExportFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إتمام العملية'**
  String get videoStudioExportFailed;

  /// No description provided for @videoStudioExportCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء التصدير'**
  String get videoStudioExportCancelled;

  /// No description provided for @videoStudioDiscardTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التعديلات؟'**
  String get videoStudioDiscardTitle;

  /// No description provided for @videoStudioDiscardBody.
  ///
  /// In ar, this message translates to:
  /// **'لديك تعديلات غير محفوظة وستضيع لو خرجت الآن.'**
  String get videoStudioDiscardBody;

  /// No description provided for @videoStudioKeepEditing.
  ///
  /// In ar, this message translates to:
  /// **'متابعة التعديل'**
  String get videoStudioKeepEditing;

  /// No description provided for @videoStudioDiscard.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل'**
  String get videoStudioDiscard;

  /// No description provided for @videoStudioPreparing.
  ///
  /// In ar, this message translates to:
  /// **'يتم التحضير...'**
  String get videoStudioPreparing;

  /// No description provided for @videoStudioPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get videoStudioPause;

  /// No description provided for @videoStudioPlay.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل'**
  String get videoStudioPlay;

  /// No description provided for @videoStudioRestartSelection.
  ///
  /// In ar, this message translates to:
  /// **'إعادة من بداية التحديد'**
  String get videoStudioRestartSelection;

  /// No description provided for @videoStudioTrimTab.
  ///
  /// In ar, this message translates to:
  /// **'قص المدة'**
  String get videoStudioTrimTab;

  /// No description provided for @videoStudioCropTab.
  ///
  /// In ar, this message translates to:
  /// **'قص الأطراف'**
  String get videoStudioCropTab;

  /// No description provided for @videoStudioStart.
  ///
  /// In ar, this message translates to:
  /// **'البداية'**
  String get videoStudioStart;

  /// No description provided for @videoStudioEnd.
  ///
  /// In ar, this message translates to:
  /// **'النهاية'**
  String get videoStudioEnd;

  /// No description provided for @videoStudioDuration.
  ///
  /// In ar, this message translates to:
  /// **'المدة: {time}'**
  String videoStudioDuration(String time);

  /// No description provided for @videoStudioExtractAudio.
  ///
  /// In ar, this message translates to:
  /// **'استخراج الصوت (من الجزء المحدد)'**
  String get videoStudioExtractAudio;

  /// No description provided for @videoStudioResetFrame.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الإطار'**
  String get videoStudioResetFrame;

  /// No description provided for @videoStudioRotateLeft.
  ///
  /// In ar, this message translates to:
  /// **'تدوير لليسار'**
  String get videoStudioRotateLeft;

  /// No description provided for @videoStudioRotateRight.
  ///
  /// In ar, this message translates to:
  /// **'تدوير لليمين'**
  String get videoStudioRotateRight;

  /// No description provided for @videoStudioFlipHorizontal.
  ///
  /// In ar, this message translates to:
  /// **'قلب أفقي'**
  String get videoStudioFlipHorizontal;

  /// No description provided for @videoStudioAspectFree.
  ///
  /// In ar, this message translates to:
  /// **'حر'**
  String get videoStudioAspectFree;

  /// No description provided for @videoStudioAspectOriginal.
  ///
  /// In ar, this message translates to:
  /// **'أصلي'**
  String get videoStudioAspectOriginal;

  /// No description provided for @videoStudioTrimStartHandle.
  ///
  /// In ar, this message translates to:
  /// **'مقبض بداية القص'**
  String get videoStudioTrimStartHandle;

  /// No description provided for @videoStudioTrimEndHandle.
  ///
  /// In ar, this message translates to:
  /// **'مقبض نهاية القص'**
  String get videoStudioTrimEndHandle;

  /// No description provided for @videoStudioExportProgress.
  ///
  /// In ar, this message translates to:
  /// **'تقدم التصدير'**
  String get videoStudioExportProgress;

  /// No description provided for @trimmerTitle.
  ///
  /// In ar, this message translates to:
  /// **'قص وتحرير'**
  String get trimmerTitle;

  /// No description provided for @trimmerLoadError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر فتح هذا الملف الصوتي أو معرفة مدته'**
  String get trimmerLoadError;

  /// No description provided for @trimmerRetry.
  ///
  /// In ar, this message translates to:
  /// **'حاول مرة أخرى'**
  String get trimmerRetry;

  /// No description provided for @trimmerUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get trimmerUndo;

  /// No description provided for @trimmerEditsCount.
  ///
  /// In ar, this message translates to:
  /// **'تعديلات: {count}'**
  String trimmerEditsCount(String count);

  /// No description provided for @trimmerStart.
  ///
  /// In ar, this message translates to:
  /// **'البداية'**
  String get trimmerStart;

  /// No description provided for @trimmerEnd.
  ///
  /// In ar, this message translates to:
  /// **'النهاية'**
  String get trimmerEnd;

  /// No description provided for @trimmerSelected.
  ///
  /// In ar, this message translates to:
  /// **'المحدد'**
  String get trimmerSelected;

  /// No description provided for @trimmerTotalDuration.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المدة: {time}'**
  String trimmerTotalDuration(String time);

  /// No description provided for @trimmerKeep.
  ///
  /// In ar, this message translates to:
  /// **'قص الأطراف'**
  String get trimmerKeep;

  /// No description provided for @trimmerKeepHint.
  ///
  /// In ar, this message translates to:
  /// **'احتفظ بالمحدد فقط'**
  String get trimmerKeepHint;

  /// No description provided for @trimmerCut.
  ///
  /// In ar, this message translates to:
  /// **'حذف المحدد'**
  String get trimmerCut;

  /// No description provided for @trimmerCutHint.
  ///
  /// In ar, this message translates to:
  /// **'ألصق الباقي ببعضه'**
  String get trimmerCutHint;

  /// No description provided for @trimmerFineTune.
  ///
  /// In ar, this message translates to:
  /// **'ضبط دقيق'**
  String get trimmerFineTune;

  /// No description provided for @trimmerSelectAll.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الكل'**
  String get trimmerSelectAll;

  /// No description provided for @trimmerAtPlayhead.
  ///
  /// In ar, this message translates to:
  /// **'عند المؤشر'**
  String get trimmerAtPlayhead;

  /// No description provided for @trimmerBookmarks.
  ///
  /// In ar, this message translates to:
  /// **'علامات التسجيل'**
  String get trimmerBookmarks;

  /// No description provided for @trimmerBookmarksHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على علامة للانتقال إليها، واضغط مطولاً لتجعلها بداية التحديد.'**
  String get trimmerBookmarksHint;

  /// No description provided for @trimmerBookmarkLabel.
  ///
  /// In ar, this message translates to:
  /// **'علامة عند {time}'**
  String trimmerBookmarkLabel(String time);

  /// No description provided for @trimmerPlay.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل المحدد'**
  String get trimmerPlay;

  /// No description provided for @trimmerPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get trimmerPause;

  /// No description provided for @trimmerBack3.
  ///
  /// In ar, this message translates to:
  /// **'رجوع 3 ثوانٍ'**
  String get trimmerBack3;

  /// No description provided for @trimmerForward3.
  ///
  /// In ar, this message translates to:
  /// **'تقدّم 3 ثوانٍ'**
  String get trimmerForward3;

  /// No description provided for @trimmerLoopOn.
  ///
  /// In ar, this message translates to:
  /// **'التكرار داخل التحديد: مفعّل'**
  String get trimmerLoopOn;

  /// No description provided for @trimmerLoopOff.
  ///
  /// In ar, this message translates to:
  /// **'التكرار داخل التحديد: متوقف'**
  String get trimmerLoopOff;

  /// No description provided for @trimmerSpeed.
  ///
  /// In ar, this message translates to:
  /// **'سرعة التشغيل {speed}، اضغط للتغيير'**
  String trimmerSpeed(String speed);

  /// No description provided for @trimmerWaveformLabel.
  ///
  /// In ar, this message translates to:
  /// **'الموجة الصوتية، التحديد من {start} إلى {end}، مدته {selected}'**
  String trimmerWaveformLabel(String start, String end, String selected);

  /// No description provided for @trimmerWaveformHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب المقبضين لتغيير التحديد، أو استخدم منزلقي البداية والنهاية في الضبط الدقيق'**
  String get trimmerWaveformHint;

  /// No description provided for @trimmerStartSlider.
  ///
  /// In ar, this message translates to:
  /// **'بداية التحديد'**
  String get trimmerStartSlider;

  /// No description provided for @trimmerEndSlider.
  ///
  /// In ar, this message translates to:
  /// **'نهاية التحديد'**
  String get trimmerEndSlider;

  /// No description provided for @trimmerBusyKeep.
  ///
  /// In ar, this message translates to:
  /// **'جاري قص الأطراف…'**
  String get trimmerBusyKeep;

  /// No description provided for @trimmerBusyCut.
  ///
  /// In ar, this message translates to:
  /// **'جاري حذف الجزء المحدد…'**
  String get trimmerBusyCut;

  /// No description provided for @trimmerBusyUndo.
  ///
  /// In ar, this message translates to:
  /// **'جاري التراجع…'**
  String get trimmerBusyUndo;

  /// No description provided for @trimmerBusySave.
  ///
  /// In ar, this message translates to:
  /// **'جاري الحفظ…'**
  String get trimmerBusySave;

  /// No description provided for @trimmerKeepDone.
  ///
  /// In ar, this message translates to:
  /// **'تم قص الأطراف — اضغط حفظ عند الانتهاء'**
  String get trimmerKeepDone;

  /// No description provided for @trimmerCutDone.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الجزء المحدد — اضغط حفظ عند الانتهاء'**
  String get trimmerCutDone;

  /// No description provided for @trimmerEditFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تنفيذ التعديل على هذا الملف'**
  String get trimmerEditFailed;

  /// No description provided for @trimmerEditFailedDetail.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تنفيذ التعديل: {detail}'**
  String trimmerEditFailedDetail(String detail);

  /// No description provided for @trimmerCutUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'حذف جزء من ملف غير AAC غير مدعوم بعد — قصّ الأطراف يعمل'**
  String get trimmerCutUnsupported;

  /// No description provided for @trimmerKeepWhole.
  ///
  /// In ar, this message translates to:
  /// **'التحديد يغطي الملف كله — حرّك المقبضين أولاً'**
  String get trimmerKeepWhole;

  /// No description provided for @trimmerCutWhole.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن حذف الملف بالكامل أو ترك أقل من 0.3 ثانية'**
  String get trimmerCutWhole;

  /// No description provided for @trimmerSelectionTooShort.
  ///
  /// In ar, this message translates to:
  /// **'التحديد أقصر من 0.2 ثانية — وسّعه أولاً'**
  String get trimmerSelectionTooShort;

  /// No description provided for @trimmerInvalidRange.
  ///
  /// In ar, this message translates to:
  /// **'نطاق التحديد غير صالح لهذا الملف'**
  String get trimmerInvalidRange;

  /// No description provided for @trimmerSaveSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'عندك جزء محدد لم يُقص بعد'**
  String get trimmerSaveSheetTitle;

  /// No description provided for @trimmerSaveSheetBody.
  ///
  /// In ar, this message translates to:
  /// **'المحدد: {selected} من {total}'**
  String trimmerSaveSheetBody(String selected, String total);

  /// No description provided for @trimmerSaveSelectedOnly.
  ///
  /// In ar, this message translates to:
  /// **'احفظ الجزء المحدد فقط'**
  String get trimmerSaveSelectedOnly;

  /// No description provided for @trimmerSaveSelectedOnlySub.
  ///
  /// In ar, this message translates to:
  /// **'قص الأطراف ثم الحفظ'**
  String get trimmerSaveSelectedOnlySub;

  /// No description provided for @trimmerSaveAsIs.
  ///
  /// In ar, this message translates to:
  /// **'احفظ الملف كما هو'**
  String get trimmerSaveAsIs;

  /// No description provided for @trimmerSaveAsIsSub.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التحديد الحالي'**
  String get trimmerSaveAsIsSub;

  /// No description provided for @trimmerSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ في Music/Thalab Recordings ✓'**
  String get trimmerSaved;

  /// No description provided for @trimmerSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ الملف، حاول مرة أخرى'**
  String get trimmerSaveFailed;

  /// No description provided for @trimmerDiscardTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل التعديلات؟'**
  String get trimmerDiscardTitle;

  /// No description provided for @trimmerDiscardBody.
  ///
  /// In ar, this message translates to:
  /// **'عندك تعديلات أو تحديد لم يُحفظ بعد، وسيضيع لو خرجت الآن.'**
  String get trimmerDiscardBody;

  /// No description provided for @trimmerKeepEditing.
  ///
  /// In ar, this message translates to:
  /// **'أكمل التحرير'**
  String get trimmerKeepEditing;

  /// No description provided for @trimmerDiscardExit.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل وخروج'**
  String get trimmerDiscardExit;

  /// No description provided for @trimmerTrimmedSuffix.
  ///
  /// In ar, this message translates to:
  /// **'مقصوص'**
  String get trimmerTrimmedSuffix;

  /// No description provided for @trimmerCopySuffix.
  ///
  /// In ar, this message translates to:
  /// **'نسخة'**
  String get trimmerCopySuffix;

  /// No description provided for @qrReaderTitle.
  ///
  /// In ar, this message translates to:
  /// **'قارئ رمز QR'**
  String get qrReaderTitle;

  /// No description provided for @qrReaderIntro.
  ///
  /// In ar, this message translates to:
  /// **'الصق محتوى أي رمز QR (من كاميرا هاتفك أو أي تطبيق ماسح) وسنصنّفه ونعرضه بأمان قبل أن تفتح أو تشارك أي شيء. لا يوجد ماسح كاميرا داخل التطبيق بعد.'**
  String get qrReaderIntro;

  /// No description provided for @qrReaderInputLabel.
  ///
  /// In ar, this message translates to:
  /// **'محتوى الرمز'**
  String get qrReaderInputLabel;

  /// No description provided for @qrReaderInputHint.
  ///
  /// In ar, this message translates to:
  /// **'الصق المحتوى هنا…'**
  String get qrReaderInputHint;

  /// No description provided for @qrReaderPaste.
  ///
  /// In ar, this message translates to:
  /// **'لصق من الحافظة'**
  String get qrReaderPaste;

  /// No description provided for @qrReaderAnalyze.
  ///
  /// In ar, this message translates to:
  /// **'تحليل المحتوى'**
  String get qrReaderAnalyze;

  /// No description provided for @qrReaderClearInput.
  ///
  /// In ar, this message translates to:
  /// **'مسح الإدخال'**
  String get qrReaderClearInput;

  /// No description provided for @qrReaderEmptyClipboard.
  ///
  /// In ar, this message translates to:
  /// **'الحافظة فارغة — انسخ محتوى الرمز أولًا'**
  String get qrReaderEmptyClipboard;

  /// No description provided for @qrReaderTooLong.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى أطول من أن يكون رمز QR — قصّره وحاول مجددًا'**
  String get qrReaderTooLong;

  /// No description provided for @qrReaderKindUrl.
  ///
  /// In ar, this message translates to:
  /// **'رابط'**
  String get qrReaderKindUrl;

  /// No description provided for @qrReaderKindWifi.
  ///
  /// In ar, this message translates to:
  /// **'شبكة واي فاي'**
  String get qrReaderKindWifi;

  /// No description provided for @qrReaderKindContact.
  ///
  /// In ar, this message translates to:
  /// **'جهة اتصال'**
  String get qrReaderKindContact;

  /// No description provided for @qrReaderKindEmail.
  ///
  /// In ar, this message translates to:
  /// **'بريد إلكتروني'**
  String get qrReaderKindEmail;

  /// No description provided for @qrReaderKindPhone.
  ///
  /// In ar, this message translates to:
  /// **'رقم هاتف'**
  String get qrReaderKindPhone;

  /// No description provided for @qrReaderKindSms.
  ///
  /// In ar, this message translates to:
  /// **'رسالة نصية'**
  String get qrReaderKindSms;

  /// No description provided for @qrReaderKindGeo.
  ///
  /// In ar, this message translates to:
  /// **'موقع جغرافي'**
  String get qrReaderKindGeo;

  /// No description provided for @qrReaderKindText.
  ///
  /// In ar, this message translates to:
  /// **'نص'**
  String get qrReaderKindText;

  /// No description provided for @qrReaderKindBlocked.
  ///
  /// In ar, this message translates to:
  /// **'محتوى محظور الفتح'**
  String get qrReaderKindBlocked;

  /// No description provided for @qrReaderHost.
  ///
  /// In ar, this message translates to:
  /// **'النطاق: {host}'**
  String qrReaderHost(String host);

  /// No description provided for @qrReaderOpen.
  ///
  /// In ar, this message translates to:
  /// **'فتح…'**
  String get qrReaderOpen;

  /// No description provided for @qrReaderOpenConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'فتح هذا المحتوى؟'**
  String get qrReaderOpenConfirmTitle;

  /// No description provided for @qrReaderOpenConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُفتح العنوان التالي خارج التطبيق. تأكد أنه كما تتوقع تمامًا:'**
  String get qrReaderOpenConfirmBody;

  /// No description provided for @qrReaderOpenConfirmAction.
  ///
  /// In ar, this message translates to:
  /// **'فتح'**
  String get qrReaderOpenConfirmAction;

  /// No description provided for @qrReaderCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get qrReaderCopy;

  /// No description provided for @qrReaderCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ ✓'**
  String get qrReaderCopied;

  /// No description provided for @qrReaderShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get qrReaderShare;

  /// No description provided for @qrReaderRawLabel.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى الخام'**
  String get qrReaderRawLabel;

  /// No description provided for @qrReaderShowRaw.
  ///
  /// In ar, this message translates to:
  /// **'إظهار المحتوى الخام'**
  String get qrReaderShowRaw;

  /// No description provided for @qrReaderHideRaw.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء المحتوى الخام'**
  String get qrReaderHideRaw;

  /// No description provided for @qrReaderBlockedNote.
  ///
  /// In ar, this message translates to:
  /// **'هذا المحتوى يستخدم مخطط «{scheme}:» الذي لا نفتحه ولا نشاركه من هنا حفاظًا على أمانك. يمكنك الاطّلاع عليه كنص فقط.'**
  String qrReaderBlockedNote(String scheme);

  /// No description provided for @qrReaderWarnInsecureHttp.
  ///
  /// In ar, this message translates to:
  /// **'رابط غير مشفّر (http) — لا تُدخل فيه كلمات سر أو بيانات دفع.'**
  String get qrReaderWarnInsecureHttp;

  /// No description provided for @qrReaderWarnIpHost.
  ///
  /// In ar, this message translates to:
  /// **'المضيف عنوان IP مباشر بدل اسم نطاق معروف — تحقق من مصدره.'**
  String get qrReaderWarnIpHost;

  /// No description provided for @qrReaderWarnPunycode.
  ///
  /// In ar, this message translates to:
  /// **'النطاق بصيغة punycode ‏(xn--) وقد ينتحل اسمًا معروفًا بحروف مشابهة.'**
  String get qrReaderWarnPunycode;

  /// No description provided for @qrReaderWarnCredentials.
  ///
  /// In ar, this message translates to:
  /// **'الرابط يحمل بيانات دخول مضمّنة قبل اسم النطاق — أسلوب شائع للتصيّد.'**
  String get qrReaderWarnCredentials;

  /// No description provided for @qrReaderWarnShortener.
  ///
  /// In ar, this message translates to:
  /// **'مختصر روابط: الوجهة الحقيقية مخفية حتى تفتحه.'**
  String get qrReaderWarnShortener;

  /// No description provided for @qrReaderWarnWifiOpen.
  ///
  /// In ar, this message translates to:
  /// **'شبكة مفتوحة بلا كلمة سر — حركة المرور عليها غير محمية.'**
  String get qrReaderWarnWifiOpen;

  /// No description provided for @qrReaderWarnWifiWep.
  ///
  /// In ar, this message translates to:
  /// **'تشفير WEP قديم ومكسور عمليًا — عامل الشبكة كأنها مفتوحة.'**
  String get qrReaderWarnWifiWep;

  /// No description provided for @qrReaderWarnAssumedHttps.
  ///
  /// In ar, this message translates to:
  /// **'أضفنا https:// لأن المحتوى كان نطاقًا بلا مخطط.'**
  String get qrReaderWarnAssumedHttps;

  /// No description provided for @qrReaderWifiPasswordHidden.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر مخفية'**
  String get qrReaderWifiPasswordHidden;

  /// No description provided for @qrReaderShowPassword.
  ///
  /// In ar, this message translates to:
  /// **'إظهار كلمة السر'**
  String get qrReaderShowPassword;

  /// No description provided for @qrReaderHidePassword.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء كلمة السر'**
  String get qrReaderHidePassword;

  /// No description provided for @qrReaderCopyPassword.
  ///
  /// In ar, this message translates to:
  /// **'نسخ كلمة السر'**
  String get qrReaderCopyPassword;

  /// No description provided for @qrReaderCopySsid.
  ///
  /// In ar, this message translates to:
  /// **'نسخ اسم الشبكة'**
  String get qrReaderCopySsid;

  /// No description provided for @qrReaderWifiShareNote.
  ///
  /// In ar, this message translates to:
  /// **'شبكة واي فاي: {ssid} (كلمة السر لا تُشارك من هنا)'**
  String qrReaderWifiShareNote(String ssid);

  /// No description provided for @qrReaderWifiNoAutoJoin.
  ///
  /// In ar, this message translates to:
  /// **'لن نصل هاتفك بالشبكة تلقائيًا؛ انسخ كلمة السر والصقها في إعدادات الواي فاي بنفسك إن وثقت بالمصدر.'**
  String get qrReaderWifiNoAutoJoin;

  /// No description provided for @qrReaderCall.
  ///
  /// In ar, this message translates to:
  /// **'اتصال…'**
  String get qrReaderCall;

  /// No description provided for @qrReaderMail.
  ///
  /// In ar, this message translates to:
  /// **'كتابة بريد…'**
  String get qrReaderMail;

  /// No description provided for @qrReaderMessage.
  ///
  /// In ar, this message translates to:
  /// **'رسالة…'**
  String get qrReaderMessage;

  /// No description provided for @qrReaderOpenMap.
  ///
  /// In ar, this message translates to:
  /// **'فتح في الخرائط…'**
  String get qrReaderOpenMap;

  /// No description provided for @qrReaderSubject.
  ///
  /// In ar, this message translates to:
  /// **'الموضوع'**
  String get qrReaderSubject;

  /// No description provided for @qrReaderBody.
  ///
  /// In ar, this message translates to:
  /// **'النص'**
  String get qrReaderBody;

  /// No description provided for @qrReaderCoordinates.
  ///
  /// In ar, this message translates to:
  /// **'الإحداثيات'**
  String get qrReaderCoordinates;

  /// No description provided for @qrReaderHistoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل القراءة'**
  String get qrReaderHistoryTitle;

  /// No description provided for @qrReaderHistoryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا قراءات محفوظة بعد — حلّل محتوى وسيظهر هنا.'**
  String get qrReaderHistoryEmpty;

  /// No description provided for @qrReaderHistoryPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'سجل القراءة يبقى على جهازك فقط ولا يدخل النسخة الاحتياطية (قد يحمل كلمات سر واي فاي).'**
  String get qrReaderHistoryPrivacy;

  /// No description provided for @qrReaderClearHistory.
  ///
  /// In ar, this message translates to:
  /// **'مسح سجل القراءة'**
  String get qrReaderClearHistory;

  /// No description provided for @qrReaderClearHistoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح سجل القراءة؟'**
  String get qrReaderClearHistoryTitle;

  /// No description provided for @qrReaderClearHistoryBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف كل القراءات المحفوظة من هذا الجهاز.'**
  String get qrReaderClearHistoryBody;

  /// No description provided for @qrReaderDeleteEntry.
  ///
  /// In ar, this message translates to:
  /// **'حذف من السجل'**
  String get qrReaderDeleteEntry;

  /// No description provided for @qrReaderResultSemantics.
  ///
  /// In ar, this message translates to:
  /// **'نتيجة التحليل: {kind} — {title}'**
  String qrReaderResultSemantics(String kind, String title);

  /// No description provided for @errorLogTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل الأخطاء'**
  String get errorLogTitle;

  /// No description provided for @errorLogShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة السجل'**
  String get errorLogShare;

  /// No description provided for @errorLogCopyAll.
  ///
  /// In ar, this message translates to:
  /// **'نسخ السجل كله'**
  String get errorLogCopyAll;

  /// No description provided for @errorLogCopyEntry.
  ///
  /// In ar, this message translates to:
  /// **'نسخ هذا الخطأ'**
  String get errorLogCopyEntry;

  /// No description provided for @errorLogCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ'**
  String get errorLogCopied;

  /// No description provided for @errorLogClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح السجل'**
  String get errorLogClear;

  /// No description provided for @errorLogClearTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح السجل؟'**
  String get errorLogClearTitle;

  /// No description provided for @errorLogClearBody.
  ///
  /// In ar, this message translates to:
  /// **'هيتشال كل الأخطاء المسجلة على الجهاز. مفيش رجوع.'**
  String get errorLogClearBody;

  /// No description provided for @errorLogClearConfirm.
  ///
  /// In ar, this message translates to:
  /// **'امسح'**
  String get errorLogClearConfirm;

  /// No description provided for @errorLogCleared.
  ///
  /// In ar, this message translates to:
  /// **'اتمسح السجل'**
  String get errorLogCleared;

  /// No description provided for @errorLogLoading.
  ///
  /// In ar, this message translates to:
  /// **'بنجيب السجل…'**
  String get errorLogLoading;

  /// No description provided for @errorLogEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أخطاء مسجلة'**
  String get errorLogEmptyTitle;

  /// No description provided for @errorLogEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'لو حصل خطأ في التطبيق هيظهر هنا تلقائيًا، ويفضل على جهازك بس.'**
  String get errorLogEmptyBody;

  /// No description provided for @errorLogTotalCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} خطأ مسجل'**
  String errorLogTotalCount(int count);

  /// No description provided for @errorLogDistinctCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} نوع مختلف'**
  String errorLogDistinctCount(int count);

  /// No description provided for @errorLogLatest.
  ///
  /// In ar, this message translates to:
  /// **'آخر خطأ: {time}'**
  String errorLogLatest(String time);

  /// No description provided for @errorLogRepeatCount.
  ///
  /// In ar, this message translates to:
  /// **'تكرر {count} مرة'**
  String errorLogRepeatCount(int count);

  /// No description provided for @errorLogFirstSeen.
  ///
  /// In ar, this message translates to:
  /// **'أول مرة: {time}'**
  String errorLogFirstSeen(String time);

  /// No description provided for @errorLogKindUi.
  ///
  /// In ar, this message translates to:
  /// **'خطأ واجهة'**
  String get errorLogKindUi;

  /// No description provided for @errorLogKindAsync.
  ///
  /// In ar, this message translates to:
  /// **'خطأ غير متزامن'**
  String get errorLogKindAsync;

  /// No description provided for @errorLogKindOther.
  ///
  /// In ar, this message translates to:
  /// **'خطأ'**
  String get errorLogKindOther;

  /// No description provided for @errorLogPrivacyNote.
  ///
  /// In ar, this message translates to:
  /// **'السجل على جهازك بس: مش بيتبعت لأي مكان، ومش داخل في النسخ الاحتياطي. المسارات والإحداثيات والرموز بتتغطى بعلامة ••• قبل النسخ أو المشاركة، ومفيش حاجة بتطلع إلا لما تشاركها بنفسك.'**
  String get errorLogPrivacyNote;

  /// No description provided for @errorLogExportTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل أخطاء الثعلب'**
  String get errorLogExportTitle;

  /// No description provided for @errorLogExportEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أخطاء مسجلة.'**
  String get errorLogExportEmpty;

  /// No description provided for @reportTitle.
  ///
  /// In ar, this message translates to:
  /// **'بلّغ عن مشكلة'**
  String get reportTitle;

  /// No description provided for @reportIntro.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اللي حصل. الرسالة هتتفتح في مشاركة الموبايل وانت تختار تبعتها فين — مفيش حاجة بتتبعت لوحدها.'**
  String get reportIntro;

  /// No description provided for @reportNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'وصف المشكلة'**
  String get reportNoteLabel;

  /// No description provided for @reportNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: لما بفتح المصحف وبضغط على السورة التطبيق بيقفل'**
  String get reportNoteHint;

  /// No description provided for @reportIncludeLog.
  ///
  /// In ar, this message translates to:
  /// **'إرفاق سجل الأخطاء'**
  String get reportIncludeLog;

  /// No description provided for @reportIncludeLogSub.
  ///
  /// In ar, this message translates to:
  /// **'{count} خطأ مسجل، منقّح من المسارات والرموز'**
  String reportIncludeLogSub(int count);

  /// No description provided for @reportIncludeLogEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أخطاء مسجلة للإرفاق'**
  String get reportIncludeLogEmpty;

  /// No description provided for @reportViewLog.
  ///
  /// In ar, this message translates to:
  /// **'عرض السجل قبل الإرسال'**
  String get reportViewLog;

  /// No description provided for @reportPrepare.
  ///
  /// In ar, this message translates to:
  /// **'تجهيز الرسالة للمشاركة'**
  String get reportPrepare;

  /// No description provided for @reportBodyTitle.
  ///
  /// In ar, this message translates to:
  /// **'بلاغ عن مشكلة في تطبيق الثعلب'**
  String get reportBodyTitle;

  /// No description provided for @reportDescriptionLabel.
  ///
  /// In ar, this message translates to:
  /// **'الوصف:'**
  String get reportDescriptionLabel;

  /// No description provided for @reportNoDescription.
  ///
  /// In ar, this message translates to:
  /// **'(بدون وصف)'**
  String get reportNoDescription;

  /// No description provided for @reportDeviceLabel.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الجهاز:'**
  String get reportDeviceLabel;

  /// No description provided for @reportAppVersion.
  ///
  /// In ar, this message translates to:
  /// **'إصدار التطبيق: {value}'**
  String reportAppVersion(String value);

  /// No description provided for @reportPlatform.
  ///
  /// In ar, this message translates to:
  /// **'النظام: {value}'**
  String reportPlatform(String value);

  /// No description provided for @reportLocale.
  ///
  /// In ar, this message translates to:
  /// **'اللغة: {value}'**
  String reportLocale(String value);

  /// No description provided for @reportLogNotIncluded.
  ///
  /// In ar, this message translates to:
  /// **'(سجل الأخطاء غير مرفق باختيار المستخدم)'**
  String get reportLogNotIncluded;

  /// No description provided for @reportSubject.
  ///
  /// In ar, this message translates to:
  /// **'بلاغ عن مشكلة — الثعلب'**
  String get reportSubject;

  /// No description provided for @whatsNewTitle.
  ///
  /// In ar, this message translates to:
  /// **'الجديد في {version}'**
  String whatsNewTitle(String version);

  /// No description provided for @whatsNewOk.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get whatsNewOk;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In ar, this message translates to:
  /// **'نسخة {version} متاحة'**
  String updateAvailableTitle(String version);

  /// No description provided for @updateAvailableSub.
  ///
  /// In ar, this message translates to:
  /// **'التحديث بينزّل من صفحة الإصدارات.'**
  String get updateAvailableSub;

  /// No description provided for @updateCopyLink.
  ///
  /// In ar, this message translates to:
  /// **'انسخ رابط التحميل'**
  String get updateCopyLink;

  /// No description provided for @updateLinkCopied.
  ///
  /// In ar, this message translates to:
  /// **'اتنسخ رابط صفحة الإصدارات'**
  String get updateLinkCopied;

  /// No description provided for @updateDismiss.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء'**
  String get updateDismiss;

  /// No description provided for @updateChecking.
  ///
  /// In ar, this message translates to:
  /// **'بندور على تحديث…'**
  String get updateChecking;

  /// No description provided for @updateUpToDate.
  ///
  /// In ar, this message translates to:
  /// **'إنت على أحدث نسخة ({version}).'**
  String updateUpToDate(String version);

  /// No description provided for @updateError.
  ///
  /// In ar, this message translates to:
  /// **'معرفناش نفحص التحديث دلوقتي. جرّب تاني لما النت يرجع.'**
  String get updateError;

  /// No description provided for @updateRetry.
  ///
  /// In ar, this message translates to:
  /// **'حاول تاني'**
  String get updateRetry;

  /// No description provided for @updateDisabled.
  ///
  /// In ar, this message translates to:
  /// **'فحص التحديثات التلقائي مقفول من الإعدادات.'**
  String get updateDisabled;

  /// No description provided for @updateCheckNow.
  ///
  /// In ar, this message translates to:
  /// **'افحص دلوقتي'**
  String get updateCheckNow;

  /// No description provided for @developerAbout.
  ///
  /// In ar, this message translates to:
  /// **'عن المطور'**
  String get developerAbout;

  /// No description provided for @developerName.
  ///
  /// In ar, this message translates to:
  /// **'أحمد محمد أحمد'**
  String get developerName;

  /// No description provided for @developerNickname.
  ///
  /// In ar, this message translates to:
  /// **'أحمد تعلب  •  {handle}'**
  String developerNickname(String handle);

  /// No description provided for @developerCopyHandle.
  ///
  /// In ar, this message translates to:
  /// **'نسخ معرّف المطور {handle}'**
  String developerCopyHandle(String handle);

  /// No description provided for @developerHandleCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ المعرّف'**
  String get developerHandleCopied;

  /// No description provided for @developerDuaTitle.
  ///
  /// In ar, this message translates to:
  /// **'صدقة جارية ودعوة بظهر الغيب'**
  String get developerDuaTitle;

  /// دعاء — محتوى ديني يبقى عربيًا في كل اللغات
  ///
  /// In ar, this message translates to:
  /// **'اللهم اغفر لي ولوالديّ وللمسلمين أجمعين، واجعل هذا العمل خالصاً لوجهك الكريم ونافعاً لكل من يستخدمه.'**
  String get developerDuaBody;

  /// No description provided for @developerDuaButton.
  ///
  /// In ar, this message translates to:
  /// **'آمين • دعوة صادقة ({count})'**
  String developerDuaButton(int count);

  /// No description provided for @developerContactTitle.
  ///
  /// In ar, this message translates to:
  /// **'التواصل المباشر مع المطور:'**
  String get developerContactTitle;

  /// No description provided for @developerWhatsapp.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get developerWhatsapp;

  /// No description provided for @developerFacebook.
  ///
  /// In ar, this message translates to:
  /// **'فيسبوك'**
  String get developerFacebook;

  /// No description provided for @developerInstagram.
  ///
  /// In ar, this message translates to:
  /// **'انستقرام'**
  String get developerInstagram;

  /// No description provided for @developerTelegram.
  ///
  /// In ar, this message translates to:
  /// **'تليجرام'**
  String get developerTelegram;

  /// No description provided for @developerOpensExternally.
  ///
  /// In ar, this message translates to:
  /// **'{name} — يفتح تطبيقًا خارجيًا'**
  String developerOpensExternally(String name);

  /// No description provided for @developerLicenses.
  ///
  /// In ar, this message translates to:
  /// **'التراخيص والإسناد'**
  String get developerLicenses;

  /// No description provided for @developerAppVersion.
  ///
  /// In ar, this message translates to:
  /// **'إصدار التطبيق {version}'**
  String developerAppVersion(String version);

  /// No description provided for @developerLinkCopied.
  ///
  /// In ar, this message translates to:
  /// **'تعذر فتح الرابط، تم نسخه للحافظة'**
  String get developerLinkCopied;

  /// No description provided for @developerLinkFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر فتح الرابط'**
  String get developerLinkFailed;

  /// No description provided for @splashTagline.
  ///
  /// In ar, this message translates to:
  /// **'رفيقك اليومي المتكامل'**
  String get splashTagline;

  /// No description provided for @splashWelcomeBack.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بعودتك يا {name}'**
  String splashWelcomeBack(String name);

  /// No description provided for @splashLoading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تجهيز الثعلب'**
  String get splashLoading;

  /// No description provided for @onboardingStepProgress.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة {current} من {total}'**
  String onboardingStepProgress(int current, int total);

  /// No description provided for @onboardingLanguageQuestion.
  ///
  /// In ar, this message translates to:
  /// **'لغة التطبيق'**
  String get onboardingLanguageQuestion;

  /// No description provided for @onboardingChoicesNote.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك تغيير اللغة والمظهر في أي وقت من الإعدادات.'**
  String get onboardingChoicesNote;

  /// No description provided for @onboardingPermissionsOptionalNote.
  ///
  /// In ar, this message translates to:
  /// **'كلها اختيارية هنا: يمكنك المتابعة دون أيٍّ منها، ولن يُطلب أي إذن إلا عند ضغط زرّه. يمكنك تفعيلها لاحقًا من «تشخيص الأذان والإشعارات» في رفيق.'**
  String get onboardingPermissionsOptionalNote;

  /// No description provided for @onboardingPermGranted.
  ///
  /// In ar, this message translates to:
  /// **'مفعّل'**
  String get onboardingPermGranted;

  /// No description provided for @onboardingPermActionLabel.
  ///
  /// In ar, this message translates to:
  /// **'{action}: {title}'**
  String onboardingPermActionLabel(String action, String title);

  /// No description provided for @onboardingReplayDone.
  ///
  /// In ar, this message translates to:
  /// **'عودة للإعدادات'**
  String get onboardingReplayDone;

  /// No description provided for @settingsReplayOnboarding.
  ///
  /// In ar, this message translates to:
  /// **'إعادة جولة الترحيب'**
  String get settingsReplayOnboarding;

  /// No description provided for @settingsReplayOnboardingSub.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة اللغة والمظهر والأذونات دون حذف أي بيانات'**
  String get settingsReplayOnboardingSub;

  /// No description provided for @galleryTagsCategory.
  ///
  /// In ar, this message translates to:
  /// **'الوسوم'**
  String get galleryTagsCategory;

  /// No description provided for @galleryMemoriesCategory.
  ///
  /// In ar, this message translates to:
  /// **'ذكريات'**
  String get galleryMemoriesCategory;

  /// No description provided for @galleryDuplicatesCategory.
  ///
  /// In ar, this message translates to:
  /// **'مكررات محتملة'**
  String get galleryDuplicatesCategory;

  /// No description provided for @galleryTagsAction.
  ///
  /// In ar, this message translates to:
  /// **'وسوم المحدد'**
  String get galleryTagsAction;

  /// No description provided for @galleryTagsSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'وسوم {count} عنصر'**
  String galleryTagsSheetTitle(String count);

  /// No description provided for @galleryTagsHint.
  ///
  /// In ar, this message translates to:
  /// **'وسم جديد… افصل بفاصلة لعدة وسوم'**
  String get galleryTagsHint;

  /// No description provided for @galleryTagsAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get galleryTagsAdd;

  /// No description provided for @galleryTagsEmptySheet.
  ///
  /// In ar, this message translates to:
  /// **'لا وسوم بعد — اكتب أول وسم لتنظيم صورك.'**
  String get galleryTagsEmptySheet;

  /// No description provided for @galleryTagsSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت الوسوم'**
  String get galleryTagsSaved;

  /// No description provided for @galleryTagsAll.
  ///
  /// In ar, this message translates to:
  /// **'كل الموسوم'**
  String get galleryTagsAll;

  /// No description provided for @galleryTagsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا عناصر موسومة بعد.\nحدّد صورًا واضغط أيقونة الوسم لإضافة وسومك.'**
  String get galleryTagsEmpty;

  /// No description provided for @galleryTagsEmptyForTag.
  ///
  /// In ar, this message translates to:
  /// **'لا عناصر تحمل وسم «{tag}» ضمن المحمّل.'**
  String galleryTagsEmptyForTag(String tag);

  /// No description provided for @galleryTagChipSemantics.
  ///
  /// In ar, this message translates to:
  /// **'وسم {tag}، {count} عنصر'**
  String galleryTagChipSemantics(String tag, String count);

  /// No description provided for @galleryMemoriesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا ذكريات في مثل هذا اليوم من سنوات سابقة.'**
  String get galleryMemoriesEmpty;

  /// No description provided for @galleryMemoriesHeader.
  ///
  /// In ar, this message translates to:
  /// **'في مثل هذا اليوم — {count} عنصر من سنوات سابقة'**
  String galleryMemoriesHeader(String count);

  /// No description provided for @galleryMemoryYearsAgoOne.
  ///
  /// In ar, this message translates to:
  /// **'قبل سنة'**
  String get galleryMemoryYearsAgoOne;

  /// No description provided for @galleryMemoryYearsAgoTwo.
  ///
  /// In ar, this message translates to:
  /// **'قبل سنتين'**
  String get galleryMemoryYearsAgoTwo;

  /// No description provided for @galleryMemoryYearsAgoMany.
  ///
  /// In ar, this message translates to:
  /// **'قبل {years} سنوات'**
  String galleryMemoryYearsAgoMany(String years);

  /// No description provided for @galleryMemorySectionSemantic.
  ///
  /// In ar, this message translates to:
  /// **'{label}، {count} عنصر'**
  String galleryMemorySectionSemantic(String label, String count);

  /// No description provided for @galleryDuplicatesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا مكررات محتملة ضمن المحمّل — مكتبتك نظيفة على الأرجح.'**
  String get galleryDuplicatesEmpty;

  /// No description provided for @galleryDuplicatesHeader.
  ///
  /// In ar, this message translates to:
  /// **'{groups} مجموعة مكررات محتملة ({count} عنصر)'**
  String galleryDuplicatesHeader(String groups, String count);

  /// No description provided for @galleryDuplicatesNote.
  ///
  /// In ar, this message translates to:
  /// **'الكشف الأولي بالبيانات الوصفية فقط (الاسم والأبعاد والمدة وتاريخ الإنشاء) بلا موقع، فهي محتملة لا مؤكدة. التحقق الاختياري يقرأ حجم المرشحات وبصمة عينة من أولها ووسطها وآخرها فقط. لا حذف تلقائي أبدًا — راجع بنفسك، وأي حذف يمر بسلة النظام القابلة للاستعادة.'**
  String get galleryDuplicatesNote;

  /// No description provided for @galleryDupReasonName.
  ///
  /// In ar, this message translates to:
  /// **'نفس الاسم الأساسي والأبعاد'**
  String get galleryDupReasonName;

  /// No description provided for @galleryDupReasonMoment.
  ///
  /// In ar, this message translates to:
  /// **'نفس لحظة الإنشاء والأبعاد باسم مختلف'**
  String get galleryDupReasonMoment;

  /// No description provided for @galleryDupGroupTitle.
  ///
  /// In ar, this message translates to:
  /// **'مجموعة من {count} عناصر'**
  String galleryDupGroupTitle(String count);

  /// No description provided for @galleryDupKeepOldest.
  ///
  /// In ar, this message translates to:
  /// **'المقترح إبقاؤه (الأقدم): {name}'**
  String galleryDupKeepOldest(String name);

  /// No description provided for @galleryDupKeepFavorite.
  ///
  /// In ar, this message translates to:
  /// **'المقترح إبقاؤه (مفضلة محمية): {name}'**
  String galleryDupKeepFavorite(String name);

  /// No description provided for @galleryDupSelectExtras.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الزائد ({count})'**
  String galleryDupSelectExtras(String count);

  /// No description provided for @galleryDupExtrasSelected.
  ///
  /// In ar, this message translates to:
  /// **'حُدّد {count} عنصر زائد — راجعها ثم اضغط حذف لنقلها إلى السلة، أو ألغِ التحديد'**
  String galleryDupExtrasSelected(String count);

  /// No description provided for @galleryDupVerify.
  ///
  /// In ar, this message translates to:
  /// **'تحقق بالحجم وبصمة عينة'**
  String get galleryDupVerify;

  /// No description provided for @galleryDupVerifying.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق… {done} من {total}'**
  String galleryDupVerifying(String done, String total);

  /// No description provided for @galleryDupVerifyDone.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل التحقق من {count} عنصر مرشح'**
  String galleryDupVerifyDone(String count);

  /// No description provided for @galleryDupVerifyCancelled.
  ///
  /// In ar, this message translates to:
  /// **'أُلغي التحقق — ما قُرئ قبل الإلغاء يبقى معروضًا'**
  String get galleryDupVerifyCancelled;

  /// No description provided for @galleryDupVerdictSame.
  ///
  /// In ar, this message translates to:
  /// **'الحجم وبصمة العينة متطابقان — نسخ متطابقة على الأرجح'**
  String get galleryDupVerdictSame;

  /// No description provided for @galleryDupVerdictDiffSize.
  ///
  /// In ar, this message translates to:
  /// **'الأحجام مختلفة — ليست نسخًا متطابقة'**
  String get galleryDupVerdictDiffSize;

  /// No description provided for @galleryDupVerdictDiffSample.
  ///
  /// In ar, this message translates to:
  /// **'الحجم واحد لكن بصمة العينة مختلفة — محتوى مختلف على الأرجح'**
  String get galleryDupVerdictDiffSample;

  /// No description provided for @galleryDupVerdictUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت قراءة عنصر على الأقل — لا حكم على هذه المجموعة'**
  String get galleryDupVerdictUnreadable;

  /// No description provided for @galleryDupSizeEach.
  ///
  /// In ar, this message translates to:
  /// **'الحجم: {size} لكل نسخة'**
  String galleryDupSizeEach(String size);

  /// No description provided for @galleryDupReclaimable.
  ///
  /// In ar, this message translates to:
  /// **'لو نقلت الزائد المقترح كله إلى السلة يتحرر نحو {size} (تقدير من الأحجام المقروءة)'**
  String galleryDupReclaimable(String size);

  /// No description provided for @galleryDupGroupSemantic.
  ///
  /// In ar, this message translates to:
  /// **'{title}. {reason}. {keep}'**
  String galleryDupGroupSemantic(String title, String reason, String keep);

  /// No description provided for @gallerySmartCategory.
  ///
  /// In ar, this message translates to:
  /// **'ألبومات ذكية'**
  String get gallerySmartCategory;

  /// No description provided for @gallerySmartBadge.
  ///
  /// In ar, this message translates to:
  /// **'ذكي'**
  String get gallerySmartBadge;

  /// No description provided for @gallerySmartCreate.
  ///
  /// In ar, this message translates to:
  /// **'ألبوم ذكي جديد'**
  String get gallerySmartCreate;

  /// No description provided for @gallerySmartEditTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الألبوم الذكي'**
  String get gallerySmartEditTitle;

  /// No description provided for @gallerySmartNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الألبوم'**
  String get gallerySmartNameLabel;

  /// No description provided for @gallerySmartNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: فيديوهات السفر'**
  String get gallerySmartNameHint;

  /// No description provided for @gallerySmartRulesTitle.
  ///
  /// In ar, this message translates to:
  /// **'القواعد — كل قاعدة مفعّلة يجب أن تطابق'**
  String get gallerySmartRulesTitle;

  /// No description provided for @gallerySmartTypeLabel.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get gallerySmartTypeLabel;

  /// No description provided for @gallerySmartTagsLabel.
  ///
  /// In ar, this message translates to:
  /// **'وسوم يجب أن يحملها العنصر'**
  String get gallerySmartTagsLabel;

  /// No description provided for @gallerySmartTagsHint.
  ///
  /// In ar, this message translates to:
  /// **'وسم، وسم آخر…'**
  String get gallerySmartTagsHint;

  /// No description provided for @gallerySmartMatchAllTags.
  ///
  /// In ar, this message translates to:
  /// **'كل الوسوم معًا'**
  String get gallerySmartMatchAllTags;

  /// No description provided for @gallerySmartMatchAnyTag.
  ///
  /// In ar, this message translates to:
  /// **'أي وسم منها'**
  String get gallerySmartMatchAnyTag;

  /// No description provided for @gallerySmartFolderLabel.
  ///
  /// In ar, this message translates to:
  /// **'المجلد يحتوي على'**
  String get gallerySmartFolderLabel;

  /// No description provided for @gallerySmartFolderHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: Camera أو WhatsApp'**
  String get gallerySmartFolderHint;

  /// No description provided for @gallerySmartNameContainsLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الملف يحتوي على'**
  String get gallerySmartNameContainsLabel;

  /// No description provided for @gallerySmartDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإنشاء'**
  String get gallerySmartDateLabel;

  /// No description provided for @gallerySmartDateFrom.
  ///
  /// In ar, this message translates to:
  /// **'من {date}'**
  String gallerySmartDateFrom(String date);

  /// No description provided for @gallerySmartDateTo.
  ///
  /// In ar, this message translates to:
  /// **'إلى {date}'**
  String gallerySmartDateTo(String date);

  /// No description provided for @gallerySmartDatePickFrom.
  ///
  /// In ar, this message translates to:
  /// **'اختر تاريخ البداية'**
  String get gallerySmartDatePickFrom;

  /// No description provided for @gallerySmartDatePickTo.
  ///
  /// In ar, this message translates to:
  /// **'اختر تاريخ النهاية'**
  String get gallerySmartDatePickTo;

  /// No description provided for @gallerySmartDateClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح التواريخ'**
  String get gallerySmartDateClear;

  /// No description provided for @gallerySmartOrientationLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاتجاه'**
  String get gallerySmartOrientationLabel;

  /// No description provided for @gallerySmartMinDurationLabel.
  ///
  /// In ar, this message translates to:
  /// **'مدة الفيديو على الأقل'**
  String get gallerySmartMinDurationLabel;

  /// No description provided for @gallerySmartDurationAny.
  ///
  /// In ar, this message translates to:
  /// **'أي مدة'**
  String get gallerySmartDurationAny;

  /// No description provided for @gallerySmartDurationSeconds.
  ///
  /// In ar, this message translates to:
  /// **'{seconds} ثانية'**
  String gallerySmartDurationSeconds(String seconds);

  /// No description provided for @gallerySmartDurationMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String gallerySmartDurationMinutes(String minutes);

  /// No description provided for @gallerySmartMinSizeLabel.
  ///
  /// In ar, this message translates to:
  /// **'دقة الصورة على الأقل'**
  String get gallerySmartMinSizeLabel;

  /// No description provided for @gallerySmartSizeAny.
  ///
  /// In ar, this message translates to:
  /// **'أي دقة'**
  String get gallerySmartSizeAny;

  /// No description provided for @gallerySmartSizeMp.
  ///
  /// In ar, this message translates to:
  /// **'{mp} ميجابكسل'**
  String gallerySmartSizeMp(String mp);

  /// No description provided for @gallerySmartLocationLabel.
  ///
  /// In ar, this message translates to:
  /// **'الموقع في بيانات العنصر'**
  String get gallerySmartLocationLabel;

  /// No description provided for @gallerySmartLocationAny.
  ///
  /// In ar, this message translates to:
  /// **'لا يهم'**
  String get gallerySmartLocationAny;

  /// No description provided for @gallerySmartLocationWith.
  ///
  /// In ar, this message translates to:
  /// **'فيه موقع'**
  String get gallerySmartLocationWith;

  /// No description provided for @gallerySmartLocationWithout.
  ///
  /// In ar, this message translates to:
  /// **'بدون موقع'**
  String get gallerySmartLocationWithout;

  /// No description provided for @gallerySmartLocationNote.
  ///
  /// In ar, this message translates to:
  /// **'وجود الموقع فقط كما يبلّغه النظام، بلا إحداثيات أبدًا؛ وقد يحجب النظام الموقع فلا يطابق العنصر أيًّا من الخيارين.'**
  String get gallerySmartLocationNote;

  /// No description provided for @gallerySmartSourceLabel.
  ///
  /// In ar, this message translates to:
  /// **'المصدر'**
  String get gallerySmartSourceLabel;

  /// No description provided for @gallerySmartSourceAny.
  ///
  /// In ar, this message translates to:
  /// **'أي مصدر'**
  String get gallerySmartSourceAny;

  /// No description provided for @gallerySmartSourceScreenshot.
  ///
  /// In ar, this message translates to:
  /// **'لقطات الشاشة'**
  String get gallerySmartSourceScreenshot;

  /// No description provided for @gallerySmartSourceThalab.
  ///
  /// In ar, this message translates to:
  /// **'تعديلات الثعلب'**
  String get gallerySmartSourceThalab;

  /// No description provided for @gallerySmartPreview.
  ///
  /// In ar, this message translates to:
  /// **'يطابق {count} من {loaded} عنصر محمّل'**
  String gallerySmartPreview(String count, String loaded);

  /// No description provided for @gallerySmartNameRequired.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسمًا للألبوم'**
  String get gallerySmartNameRequired;

  /// No description provided for @gallerySmartRuleRequired.
  ///
  /// In ar, this message translates to:
  /// **'فعّل قاعدة واحدة على الأقل، وإلا طابق الألبوم كل شيء'**
  String get gallerySmartRuleRequired;

  /// No description provided for @gallerySmartBackupNote.
  ///
  /// In ar, this message translates to:
  /// **'تُحفظ القواعد (ومنها الاسم ونصوصها) في النسخة الاحتياطية لتعود على جهاز جديد؛ لا تدخل الوسائط ولا معرّفاتها ولا أي إحداثيات.'**
  String get gallerySmartBackupNote;

  /// No description provided for @gallerySmartSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ الألبوم الذكي'**
  String get gallerySmartSaved;

  /// No description provided for @gallerySmartDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف الألبوم الذكي «{name}» — الوسائط نفسها لم تُمس'**
  String gallerySmartDeleted(String name);

  /// No description provided for @gallerySmartDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الألبوم الذكي؟'**
  String get gallerySmartDeleteTitle;

  /// No description provided for @gallerySmartDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف تعريف «{name}» وقواعده فقط. الصور والفيديوهات تبقى كما هي.'**
  String gallerySmartDeleteBody(String name);

  /// No description provided for @gallerySmartEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا ألبومات ذكية بعد.\nأنشئ ألبومًا بقواعدك — وسم ونوع وفترة مثلًا — وسيتحدّث وحده كلما أضفت وسائط تطابقه.'**
  String get gallerySmartEmpty;

  /// No description provided for @gallerySmartAlbumEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا عناصر تطابق قواعد «{name}» ضمن المحمّل بعد. القواعد باقية، وسيظهر أي عنصر جديد يطابقها تلقائيًا.'**
  String gallerySmartAlbumEmpty(String name);

  /// No description provided for @gallerySmartCardSemantic.
  ///
  /// In ar, this message translates to:
  /// **'ألبوم ذكي {name}، {count}، {rules}'**
  String gallerySmartCardSemantic(String name, String count, String rules);

  /// No description provided for @gallerySmartRulesCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} قاعدة'**
  String gallerySmartRulesCount(String count);

  /// No description provided for @gallerySmartEditAction.
  ///
  /// In ar, this message translates to:
  /// **'تعديل قواعد {name}'**
  String gallerySmartEditAction(String name);

  /// No description provided for @gallerySmartDeleteAction.
  ///
  /// In ar, this message translates to:
  /// **'حذف {name}'**
  String gallerySmartDeleteAction(String name);

  /// No description provided for @gallerySmartSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبوماتك الذكية'**
  String get gallerySmartSectionTitle;

  /// No description provided for @gallerySmartCountPartial.
  ///
  /// In ar, this message translates to:
  /// **'{count}+ ضمن المحمّل'**
  String gallerySmartCountPartial(String count);

  /// No description provided for @gallerySmartHeaderNote.
  ///
  /// In ar, this message translates to:
  /// **'ألبوم بقواعد صريحة منك، يتحدّث تلقائيًا — لا تصنيف تلقائي للمحتوى.'**
  String get gallerySmartHeaderNote;

  /// No description provided for @navRafiq.
  ///
  /// In ar, this message translates to:
  /// **'رفيق'**
  String get navRafiq;

  /// No description provided for @navGallery.
  ///
  /// In ar, this message translates to:
  /// **'المعرض'**
  String get navGallery;

  /// No description provided for @navMusic.
  ///
  /// In ar, this message translates to:
  /// **'الموسيقى'**
  String get navMusic;

  /// No description provided for @navMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get navMore;

  /// No description provided for @navLongPressHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط مطوّلًا لاختصارات هذا القسم'**
  String get navLongPressHint;

  /// No description provided for @navExitHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط مرة أخرى للخروج 🦊'**
  String get navExitHint;

  /// No description provided for @quickMushaf.
  ///
  /// In ar, this message translates to:
  /// **'المصحف'**
  String get quickMushaf;

  /// No description provided for @quickAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get quickAdhkar;

  /// No description provided for @quickTasbih.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get quickTasbih;

  /// No description provided for @quickQibla.
  ///
  /// In ar, this message translates to:
  /// **'القبلة'**
  String get quickQibla;

  /// No description provided for @quickPhotos.
  ///
  /// In ar, this message translates to:
  /// **'الصور'**
  String get quickPhotos;

  /// No description provided for @quickVideos.
  ///
  /// In ar, this message translates to:
  /// **'الفيديوهات'**
  String get quickVideos;

  /// No description provided for @quickAlbums.
  ///
  /// In ar, this message translates to:
  /// **'الألبومات'**
  String get quickAlbums;

  /// No description provided for @quickFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get quickFavorites;

  /// No description provided for @quickPlaylists.
  ///
  /// In ar, this message translates to:
  /// **'قوائم التشغيل'**
  String get quickPlaylists;

  /// No description provided for @quickFolders.
  ///
  /// In ar, this message translates to:
  /// **'المجلدات'**
  String get quickFolders;

  /// No description provided for @quickRecordings.
  ///
  /// In ar, this message translates to:
  /// **'التسجيلات'**
  String get quickRecordings;

  /// No description provided for @quickStudents.
  ///
  /// In ar, this message translates to:
  /// **'ركن الطلاب'**
  String get quickStudents;

  /// No description provided for @quickFocus.
  ///
  /// In ar, this message translates to:
  /// **'واحة التركيز'**
  String get quickFocus;

  /// No description provided for @quickHabits.
  ///
  /// In ar, this message translates to:
  /// **'العادات'**
  String get quickHabits;

  /// No description provided for @quickVault.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة'**
  String get quickVault;

  /// عنوان ورقة اختصارات الضغط المطوّل على قسم في شريط التنقل
  ///
  /// In ar, this message translates to:
  /// **'اختصارات {section}'**
  String navShortcutsTitle(String section);

  /// No description provided for @galleryThumbLoading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل المصغّرة'**
  String get galleryThumbLoading;

  /// No description provided for @galleryThumbUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'المصغّرة غير متاحة'**
  String get galleryThumbUnavailable;

  /// No description provided for @musicM3uExport.
  ///
  /// In ar, this message translates to:
  /// **'تصدير كملف M3U'**
  String get musicM3uExport;

  /// No description provided for @musicM3uImport.
  ///
  /// In ar, this message translates to:
  /// **'استيراد قائمة M3U'**
  String get musicM3uImport;

  /// No description provided for @musicM3uExportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصدير «{name}»'**
  String musicM3uExportTitle(String name);

  /// No description provided for @musicM3uExportBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُكتب {exported} مقطع في ملف M3U، وسيُتخطى {skipped} مقطع غير متاح الآن في مكتبتك.'**
  String musicM3uExportBody(int exported, int skipped);

  /// No description provided for @musicM3uPathCaveat.
  ///
  /// In ar, this message translates to:
  /// **'الملف يحمل مسارات الملفات كما هي على هذا الجهاز، وقد لا تُفتح على جهاز آخر إن اختلفت أماكن الملفات. عند الاستيراد هنا نطابق بالمسار أو اسم الملف أو العنوان، ونخبرك بما لم يُطابَق.'**
  String get musicM3uPathCaveat;

  /// No description provided for @musicM3uShareFile.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الملف'**
  String get musicM3uShareFile;

  /// No description provided for @musicM3uCopyText.
  ///
  /// In ar, this message translates to:
  /// **'نسخ النص'**
  String get musicM3uCopyText;

  /// No description provided for @musicM3uCopied.
  ///
  /// In ar, this message translates to:
  /// **'نُسخ محتوى M3U إلى الحافظة ✓'**
  String get musicM3uCopied;

  /// No description provided for @musicM3uExportEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا مقاطع متاحة في هذه القائمة لتصديرها الآن.'**
  String get musicM3uExportEmpty;

  /// No description provided for @musicM3uImportTitle.
  ///
  /// In ar, this message translates to:
  /// **'استيراد قائمة M3U'**
  String get musicM3uImportTitle;

  /// No description provided for @musicM3uImportBody.
  ///
  /// In ar, this message translates to:
  /// **'اختر ملف ‎.m3u‎ أو الصق محتواه. سنطابق مداخله بمقاطع مكتبتك الحالية وننشئ قائمة جديدة، ونخبرك بالمطابَق وغير المطابَق — لا شيء يُسقط بصمت.'**
  String get musicM3uImportBody;

  /// No description provided for @musicM3uImportNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم القائمة الجديدة'**
  String get musicM3uImportNameLabel;

  /// No description provided for @musicM3uImportPasteLabel.
  ///
  /// In ar, this message translates to:
  /// **'محتوى M3U'**
  String get musicM3uImportPasteLabel;

  /// No description provided for @musicM3uImportPasteHint.
  ///
  /// In ar, this message translates to:
  /// **'#EXTM3U\n#EXTINF:180,عنوان المقطع\n/storage/emulated/0/Music/song.mp3'**
  String get musicM3uImportPasteHint;

  /// No description provided for @musicM3uPickFile.
  ///
  /// In ar, this message translates to:
  /// **'اختيار ملف'**
  String get musicM3uPickFile;

  /// No description provided for @musicM3uPasteClipboard.
  ///
  /// In ar, this message translates to:
  /// **'لصق من الحافظة'**
  String get musicM3uPasteClipboard;

  /// No description provided for @musicM3uImportAction.
  ///
  /// In ar, this message translates to:
  /// **'استيراد'**
  String get musicM3uImportAction;

  /// No description provided for @musicM3uPreview.
  ///
  /// In ar, this message translates to:
  /// **'وجدنا {count} مدخل في المحتوى الحالي.'**
  String musicM3uPreview(int count);

  /// No description provided for @musicM3uNoEntries.
  ///
  /// In ar, this message translates to:
  /// **'لا مداخل مقاطع في هذا المحتوى — تأكد أنه ملف M3U صالح.'**
  String get musicM3uNoEntries;

  /// No description provided for @musicM3uFileTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'الملف أكبر من 2 ميجابايت، وهو أكبر بكثير من أي قائمة M3U معتادة، فلم نقرأه.'**
  String get musicM3uFileTooLarge;

  /// No description provided for @musicM3uPickFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر اختيار الملف أو قراءته.'**
  String get musicM3uPickFailed;

  /// No description provided for @musicM3uClipboardEmpty.
  ///
  /// In ar, this message translates to:
  /// **'الحافظة فارغة — انسخ محتوى M3U أولًا.'**
  String get musicM3uClipboardEmpty;

  /// No description provided for @musicM3uResultTitle.
  ///
  /// In ar, this message translates to:
  /// **'نتيجة الاستيراد'**
  String get musicM3uResultTitle;

  /// No description provided for @musicM3uResultCreated.
  ///
  /// In ar, this message translates to:
  /// **'أُنشئت قائمة «{name}» وفيها {matched} من {total} مدخل.'**
  String musicM3uResultCreated(String name, int matched, int total);

  /// No description provided for @musicM3uResultNone.
  ///
  /// In ar, this message translates to:
  /// **'لم يُطابَق أي مدخل من {total} بمقاطع مكتبتك، فلم تُنشأ قائمة. تأكد أن الملفات نفسها موجودة على هذا الجهاز.'**
  String musicM3uResultNone(int total);

  /// No description provided for @musicM3uUnmatchedCount.
  ///
  /// In ar, this message translates to:
  /// **'غير مطابَق: {count}'**
  String musicM3uUnmatchedCount(int count);

  /// No description provided for @musicM3uAmbiguousCount.
  ///
  /// In ar, this message translates to:
  /// **'ملتبس بين أكثر من مقطع (لم نختر عنك): {count}'**
  String musicM3uAmbiguousCount(int count);

  /// No description provided for @musicM3uDuplicateCount.
  ///
  /// In ar, this message translates to:
  /// **'مكرر في الملف (أُضيف مرة واحدة): {count}'**
  String musicM3uDuplicateCount(int count);

  /// No description provided for @musicM3uTruncatedCount.
  ///
  /// In ar, this message translates to:
  /// **'مداخل زائدة عن حد الاستيراد تُخطّيت: {count}'**
  String musicM3uTruncatedCount(int count);

  /// No description provided for @musicM3uUnmatchedListTitle.
  ///
  /// In ar, this message translates to:
  /// **'المواقع غير المطابَقة:'**
  String get musicM3uUnmatchedListTitle;

  /// No description provided for @musicM3uAmbiguousListTitle.
  ///
  /// In ar, this message translates to:
  /// **'المواقع الملتبسة:'**
  String get musicM3uAmbiguousListTitle;

  /// No description provided for @musicM3uAndMore.
  ///
  /// In ar, this message translates to:
  /// **'… و{count} أخرى'**
  String musicM3uAndMore(int count);

  /// No description provided for @musicM3uOpenPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'فتح القائمة'**
  String get musicM3uOpenPlaylist;

  /// No description provided for @musicM3uDefaultName.
  ///
  /// In ar, this message translates to:
  /// **'قائمة مستوردة'**
  String get musicM3uDefaultName;

  /// No description provided for @galleryMemoryYearsAgo.
  ///
  /// In ar, this message translates to:
  /// **'قبل {years} سنة'**
  String galleryMemoryYearsAgo(String years);

  /// No description provided for @musicLyrics.
  ///
  /// In ar, this message translates to:
  /// **'الكلمات'**
  String get musicLyrics;

  /// No description provided for @musicLyricsAttach.
  ///
  /// In ar, this message translates to:
  /// **'إرفاق كلمات'**
  String get musicLyricsAttach;

  /// No description provided for @musicLyricsReplace.
  ///
  /// In ar, this message translates to:
  /// **'استبدال الكلمات'**
  String get musicLyricsReplace;

  /// No description provided for @musicLyricsFromFile.
  ///
  /// In ar, this message translates to:
  /// **'من ملف ‎.lrc‎ أو ‎.txt‎'**
  String get musicLyricsFromFile;

  /// No description provided for @musicLyricsPaste.
  ///
  /// In ar, this message translates to:
  /// **'لصق أو كتابة نص'**
  String get musicLyricsPaste;

  /// No description provided for @musicLyricsEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل النص'**
  String get musicLyricsEdit;

  /// No description provided for @musicLyricsRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة الكلمات'**
  String get musicLyricsRemove;

  /// No description provided for @musicLyricsRemoveTitle.
  ///
  /// In ar, this message translates to:
  /// **'إزالة كلمات هذا المقطع؟'**
  String get musicLyricsRemoveTitle;

  /// No description provided for @musicLyricsRemoveBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف الكلمات المرفقة من الثعلب فقط، ولن يمسّ ذلك ملف المقطع ولا ملف الكلمات الأصلي على جهازك.'**
  String get musicLyricsRemoveBody;

  /// No description provided for @musicLyricsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا كلمات مرفقة بعد'**
  String get musicLyricsEmptyTitle;

  /// No description provided for @musicLyricsEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'الثعلب لا يجلب كلمات من الإنترنت ولا يخترعها. أرفق ملف ‎.lrc‎ متزامنًا أو ‎.txt‎ من جهازك، أو الصق النص بنفسك، وسيبقى محفوظًا لهذا المقطع على جهازك.'**
  String get musicLyricsEmptyBody;

  /// No description provided for @musicLyricsSynced.
  ///
  /// In ar, this message translates to:
  /// **'متزامنة مع التشغيل'**
  String get musicLyricsSynced;

  /// No description provided for @musicLyricsPlain.
  ///
  /// In ar, this message translates to:
  /// **'نص غير متزامن'**
  String get musicLyricsPlain;

  /// No description provided for @musicLyricsSourceFile.
  ///
  /// In ar, this message translates to:
  /// **'من ملف: {name}'**
  String musicLyricsSourceFile(String name);

  /// No description provided for @musicLyricsSiblingFound.
  ///
  /// In ar, this message translates to:
  /// **'وجدنا ملف كلمات بجوار هذا المقطع: {name}'**
  String musicLyricsSiblingFound(String name);

  /// No description provided for @musicLyricsSiblingAttach.
  ///
  /// In ar, this message translates to:
  /// **'إرفاقه بهذا المقطع'**
  String get musicLyricsSiblingAttach;

  /// No description provided for @musicLyricsSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت الكلمات لهذا المقطع ✓'**
  String get musicLyricsSaved;

  /// No description provided for @musicLyricsRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيلت الكلمات'**
  String get musicLyricsRemoved;

  /// No description provided for @musicLyricsInvalidFile.
  ///
  /// In ar, this message translates to:
  /// **'اختر ملف ‎.lrc‎ أو ‎.txt‎ فقط'**
  String get musicLyricsInvalidFile;

  /// No description provided for @musicLyricsTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'الملف أو النص أكبر من الحد المسموح للكلمات'**
  String get musicLyricsTooLarge;

  /// No description provided for @musicLyricsUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت قراءة الملف كنص — جرّب ملفًا بترميز UTF-8'**
  String get musicLyricsUnreadable;

  /// No description provided for @musicLyricsEmptyText.
  ///
  /// In ar, this message translates to:
  /// **'النص فارغ — الصق الكلمات أولًا'**
  String get musicLyricsEmptyText;

  /// No description provided for @musicLyricsPasteHint.
  ///
  /// In ar, this message translates to:
  /// **'الصق الكلمات هنا…\nللتزامن استخدم صيغة LRC مثل:\n[00:12.00] السطر الأول\n[00:18.50] السطر الثاني'**
  String get musicLyricsPasteHint;

  /// No description provided for @musicLyricsBackupNote.
  ///
  /// In ar, this message translates to:
  /// **'تُحفظ على جهازك وتدخل نسختك الاحتياطية التي تصدّرها بنفسك (كلمات التسجيلات الداخلية تبقى على الجهاز).'**
  String get musicLyricsBackupNote;

  /// No description provided for @musicLyricsTapSeek.
  ///
  /// In ar, this message translates to:
  /// **'اضغط سطرًا موقّتًا للانتقال إليه'**
  String get musicLyricsTapSeek;

  /// No description provided for @musicLyricsPlayToFollow.
  ///
  /// In ar, this message translates to:
  /// **'شغّل هذا المقطع لتتبّع السطر الحالي'**
  String get musicLyricsPlayToFollow;

  /// No description provided for @musicLyricsLineSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{text}، عند {time}'**
  String musicLyricsLineSemantics(String text, String time);

  /// No description provided for @musicLyricsCurrentLine.
  ///
  /// In ar, this message translates to:
  /// **'السطر الحالي: {text}'**
  String musicLyricsCurrentLine(String text);

  /// No description provided for @musicEq.
  ///
  /// In ar, this message translates to:
  /// **'المعادل الصوتي'**
  String get musicEq;

  /// No description provided for @musicEqEnable.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل المعادل'**
  String get musicEqEnable;

  /// No description provided for @musicEqNote.
  ///
  /// In ar, this message translates to:
  /// **'النطاقات ومدى الكسب من جهازك نفسه، ويُطبَّق على مشغّل الموسيقى فقط. إعداداتك محفوظة على الجهاز وتدخل نسختك الاحتياطية.'**
  String get musicEqNote;

  /// No description provided for @musicEqUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'المعادل غير متاح على هذا الجهاز أو النظام.'**
  String get musicEqUnavailable;

  /// No description provided for @musicEqWaiting.
  ///
  /// In ar, this message translates to:
  /// **'بانتظار نطاقات جهازك… إن لم يكن مقطع محمّلًا، شغّل مقطعًا ثم أعد فتح المعادل.'**
  String get musicEqWaiting;

  /// No description provided for @musicEqRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get musicEqRetry;

  /// No description provided for @musicEqOffHint.
  ///
  /// In ar, this message translates to:
  /// **'فعّل المعادل أو اختر ضبطة جاهزة لتعديل النطاقات.'**
  String get musicEqOffHint;

  /// No description provided for @musicEqPresetFlat.
  ///
  /// In ar, this message translates to:
  /// **'مسطّح'**
  String get musicEqPresetFlat;

  /// No description provided for @musicEqPresetBass.
  ///
  /// In ar, this message translates to:
  /// **'جهير'**
  String get musicEqPresetBass;

  /// No description provided for @musicEqPresetTreble.
  ///
  /// In ar, this message translates to:
  /// **'حاد'**
  String get musicEqPresetTreble;

  /// No description provided for @musicEqPresetVocal.
  ///
  /// In ar, this message translates to:
  /// **'صوت بشري'**
  String get musicEqPresetVocal;

  /// No description provided for @musicEqPresetSoft.
  ///
  /// In ar, this message translates to:
  /// **'هادئ'**
  String get musicEqPresetSoft;

  /// No description provided for @musicEqReset.
  ///
  /// In ar, this message translates to:
  /// **'تصفير النطاقات'**
  String get musicEqReset;

  /// No description provided for @musicEqBandSemantics.
  ///
  /// In ar, this message translates to:
  /// **'نطاق {freq}، الكسب {gain}'**
  String musicEqBandSemantics(String freq, String gain);

  /// No description provided for @adhkarSourceLabel.
  ///
  /// In ar, this message translates to:
  /// **'المصدر'**
  String get adhkarSourceLabel;

  /// No description provided for @adhkarSourceUnverified.
  ///
  /// In ar, this message translates to:
  /// **'لم يُوثق مصدره بعد'**
  String get adhkarSourceUnverified;

  /// No description provided for @commonWeekdayMon.
  ///
  /// In ar, this message translates to:
  /// **'الإثنين'**
  String get commonWeekdayMon;

  /// No description provided for @commonWeekdayTue.
  ///
  /// In ar, this message translates to:
  /// **'الثلاثاء'**
  String get commonWeekdayTue;

  /// No description provided for @commonWeekdayWed.
  ///
  /// In ar, this message translates to:
  /// **'الأربعاء'**
  String get commonWeekdayWed;

  /// No description provided for @commonWeekdayThu.
  ///
  /// In ar, this message translates to:
  /// **'الخميس'**
  String get commonWeekdayThu;

  /// No description provided for @commonWeekdayFri.
  ///
  /// In ar, this message translates to:
  /// **'الجمعة'**
  String get commonWeekdayFri;

  /// No description provided for @commonWeekdaySat.
  ///
  /// In ar, this message translates to:
  /// **'السبت'**
  String get commonWeekdaySat;

  /// No description provided for @commonWeekdaySun.
  ///
  /// In ar, this message translates to:
  /// **'الأحد'**
  String get commonWeekdaySun;

  /// No description provided for @commonMonthJan.
  ///
  /// In ar, this message translates to:
  /// **'يناير'**
  String get commonMonthJan;

  /// No description provided for @commonMonthFeb.
  ///
  /// In ar, this message translates to:
  /// **'فبراير'**
  String get commonMonthFeb;

  /// No description provided for @commonMonthMar.
  ///
  /// In ar, this message translates to:
  /// **'مارس'**
  String get commonMonthMar;

  /// No description provided for @commonMonthApr.
  ///
  /// In ar, this message translates to:
  /// **'أبريل'**
  String get commonMonthApr;

  /// No description provided for @commonMonthMay.
  ///
  /// In ar, this message translates to:
  /// **'مايو'**
  String get commonMonthMay;

  /// No description provided for @commonMonthJun.
  ///
  /// In ar, this message translates to:
  /// **'يونيو'**
  String get commonMonthJun;

  /// No description provided for @commonMonthJul.
  ///
  /// In ar, this message translates to:
  /// **'يوليو'**
  String get commonMonthJul;

  /// No description provided for @commonMonthAug.
  ///
  /// In ar, this message translates to:
  /// **'أغسطس'**
  String get commonMonthAug;

  /// No description provided for @commonMonthSep.
  ///
  /// In ar, this message translates to:
  /// **'سبتمبر'**
  String get commonMonthSep;

  /// No description provided for @commonMonthOct.
  ///
  /// In ar, this message translates to:
  /// **'أكتوبر'**
  String get commonMonthOct;

  /// No description provided for @commonMonthNov.
  ///
  /// In ar, this message translates to:
  /// **'نوفمبر'**
  String get commonMonthNov;

  /// No description provided for @commonMonthDec.
  ///
  /// In ar, this message translates to:
  /// **'ديسمبر'**
  String get commonMonthDec;

  /// No description provided for @commonHijriMonthMuharram.
  ///
  /// In ar, this message translates to:
  /// **'محرم'**
  String get commonHijriMonthMuharram;

  /// No description provided for @commonHijriMonthSafar.
  ///
  /// In ar, this message translates to:
  /// **'صفر'**
  String get commonHijriMonthSafar;

  /// No description provided for @commonHijriMonthRabiAlAwwal.
  ///
  /// In ar, this message translates to:
  /// **'ربيع الأول'**
  String get commonHijriMonthRabiAlAwwal;

  /// No description provided for @commonHijriMonthRabiAlAkhir.
  ///
  /// In ar, this message translates to:
  /// **'ربيع الآخر'**
  String get commonHijriMonthRabiAlAkhir;

  /// No description provided for @commonHijriMonthJumadaAlUla.
  ///
  /// In ar, this message translates to:
  /// **'جمادى الأولى'**
  String get commonHijriMonthJumadaAlUla;

  /// No description provided for @commonHijriMonthJumadaAlAkhirah.
  ///
  /// In ar, this message translates to:
  /// **'جمادى الآخرة'**
  String get commonHijriMonthJumadaAlAkhirah;

  /// No description provided for @commonHijriMonthRajab.
  ///
  /// In ar, this message translates to:
  /// **'رجب'**
  String get commonHijriMonthRajab;

  /// No description provided for @commonHijriMonthShaban.
  ///
  /// In ar, this message translates to:
  /// **'شعبان'**
  String get commonHijriMonthShaban;

  /// No description provided for @commonHijriMonthRamadan.
  ///
  /// In ar, this message translates to:
  /// **'رمضان'**
  String get commonHijriMonthRamadan;

  /// No description provided for @commonHijriMonthShawwal.
  ///
  /// In ar, this message translates to:
  /// **'شوال'**
  String get commonHijriMonthShawwal;

  /// No description provided for @commonHijriMonthDhuAlQadah.
  ///
  /// In ar, this message translates to:
  /// **'ذو القعدة'**
  String get commonHijriMonthDhuAlQadah;

  /// No description provided for @commonHijriMonthDhuAlHijjah.
  ///
  /// In ar, this message translates to:
  /// **'ذو الحجة'**
  String get commonHijriMonthDhuAlHijjah;

  /// No description provided for @commonDayLetterMon.
  ///
  /// In ar, this message translates to:
  /// **'ن'**
  String get commonDayLetterMon;

  /// No description provided for @commonDayLetterTue.
  ///
  /// In ar, this message translates to:
  /// **'ث'**
  String get commonDayLetterTue;

  /// No description provided for @commonDayLetterWed.
  ///
  /// In ar, this message translates to:
  /// **'ر'**
  String get commonDayLetterWed;

  /// No description provided for @commonDayLetterThu.
  ///
  /// In ar, this message translates to:
  /// **'خ'**
  String get commonDayLetterThu;

  /// No description provided for @commonDayLetterFri.
  ///
  /// In ar, this message translates to:
  /// **'ج'**
  String get commonDayLetterFri;

  /// No description provided for @commonDayLetterSat.
  ///
  /// In ar, this message translates to:
  /// **'س'**
  String get commonDayLetterSat;

  /// No description provided for @commonDayLetterSun.
  ///
  /// In ar, this message translates to:
  /// **'ح'**
  String get commonDayLetterSun;

  /// No description provided for @commonGreetingNight.
  ///
  /// In ar, this message translates to:
  /// **'ليلة سعيدة'**
  String get commonGreetingNight;

  /// No description provided for @commonGreetingMorning.
  ///
  /// In ar, this message translates to:
  /// **'صباح الخير'**
  String get commonGreetingMorning;

  /// No description provided for @commonGreetingDay.
  ///
  /// In ar, this message translates to:
  /// **'نهارك سعيد'**
  String get commonGreetingDay;

  /// No description provided for @commonGreetingEvening.
  ///
  /// In ar, this message translates to:
  /// **'مساء الخير'**
  String get commonGreetingEvening;

  /// No description provided for @commonDateLine.
  ///
  /// In ar, this message translates to:
  /// **'{weekday} {day} {month}  •  {hijriDay} {hijriMonth} {hijriYear} هـ'**
  String commonDateLine(String weekday, int day, String month, int hijriDay,
      String hijriMonth, int hijriYear);

  /// No description provided for @commonErrorTitle.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ'**
  String get commonErrorTitle;

  /// No description provided for @commonRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get commonRetry;

  /// No description provided for @commonAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get commonAll;

  /// No description provided for @hubDefaultFaculty.
  ///
  /// In ar, this message translates to:
  /// **'طالب ومجتهد في الثعلب'**
  String get hubDefaultFaculty;

  /// No description provided for @hubDefaultHabitAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصباح والمساء'**
  String get hubDefaultHabitAdhkar;

  /// No description provided for @hubDefaultHabitQuran.
  ///
  /// In ar, this message translates to:
  /// **'قراءة ورد القرآن اليومي'**
  String get hubDefaultHabitQuran;

  /// No description provided for @hubDefaultHabitFocus.
  ///
  /// In ar, this message translates to:
  /// **'جلسة تركيز بومودورو'**
  String get hubDefaultHabitFocus;

  /// No description provided for @hubTagPersonal.
  ///
  /// In ar, this message translates to:
  /// **'شخصي'**
  String get hubTagPersonal;

  /// No description provided for @hubQuickNoteTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة سريعة'**
  String get hubQuickNoteTitle;

  /// No description provided for @hubFutureMessageTitle.
  ///
  /// In ar, this message translates to:
  /// **'رسالة إلى المستقبل'**
  String get hubFutureMessageTitle;

  /// No description provided for @moreCategoryTools.
  ///
  /// In ar, this message translates to:
  /// **'أدوات'**
  String get moreCategoryTools;

  /// No description provided for @moreCategoryFaith.
  ///
  /// In ar, this message translates to:
  /// **'إسلاميات'**
  String get moreCategoryFaith;

  /// No description provided for @moreToolStudentHubTitle.
  ///
  /// In ar, this message translates to:
  /// **'ركن الطلاب'**
  String get moreToolStudentHubTitle;

  /// No description provided for @moreToolStudentHubSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أهداف، جدول، وحاسبة GPA'**
  String get moreToolStudentHubSubtitle;

  /// No description provided for @moreToolFocusTitle.
  ///
  /// In ar, this message translates to:
  /// **'واحة التركيز'**
  String get moreToolFocusTitle;

  /// No description provided for @moreToolFocusSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بومودورو وأصوات محيطية'**
  String get moreToolFocusSubtitle;

  /// No description provided for @moreToolHabitsTitle.
  ///
  /// In ar, this message translates to:
  /// **'متتبع العادات'**
  String get moreToolHabitsTitle;

  /// No description provided for @moreToolHabitsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مربوط بالقرآن والأذكار والتركيز'**
  String get moreToolHabitsSubtitle;

  /// No description provided for @moreToolVaultTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة'**
  String get moreToolVaultTitle;

  /// No description provided for @moreToolVaultSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات وصور وملفات وكبسولات — رقم سري واحد'**
  String get moreToolVaultSubtitle;

  /// No description provided for @moreToolUnitsTitle.
  ///
  /// In ar, this message translates to:
  /// **'المساحة والوحدات'**
  String get moreToolUnitsTitle;

  /// No description provided for @moreToolUnitsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'فدان، قيراط، سهم، هكتار وأكثر'**
  String get moreToolUnitsSubtitle;

  /// No description provided for @moreToolCoordsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إحداثيات GIS'**
  String get moreToolCoordsTitle;

  /// No description provided for @moreToolCoordsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'درجات عشرية ⇄ درجة/دقيقة/ثانية'**
  String get moreToolCoordsSubtitle;

  /// No description provided for @moreToolUtmTitle.
  ///
  /// In ar, this message translates to:
  /// **'UTM ⇄ إحداثيات'**
  String get moreToolUtmTitle;

  /// No description provided for @moreToolUtmSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'Lat/Lon وUTM على مرجع WGS84'**
  String get moreToolUtmSubtitle;

  /// No description provided for @moreToolBearingTitle.
  ///
  /// In ar, this message translates to:
  /// **'المسافة والاتجاه'**
  String get moreToolBearingTitle;

  /// No description provided for @moreToolBearingSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سمت، مسافة، واتجاه ربعي'**
  String get moreToolBearingSubtitle;

  /// No description provided for @moreToolPolygonAreaTitle.
  ///
  /// In ar, this message translates to:
  /// **'مساحة قطعة أرض'**
  String get moreToolPolygonAreaTitle;

  /// No description provided for @moreToolPolygonAreaSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'من الإحداثيات: م² وفدان، مشاريع وتصدير CSV/GPX'**
  String get moreToolPolygonAreaSubtitle;

  /// No description provided for @moreToolLevelingTitle.
  ///
  /// In ar, this message translates to:
  /// **'جدول الميزانية'**
  String get moreToolLevelingTitle;

  /// No description provided for @moreToolLevelingSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مناسيب BS/FS بطريقة HI'**
  String get moreToolLevelingSubtitle;

  /// No description provided for @moreToolScaleTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقياس الرسم'**
  String get moreToolScaleTitle;

  /// No description provided for @moreToolScaleSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'طول ومساحة الخريطة ⇄ الطبيعة'**
  String get moreToolScaleSubtitle;

  /// No description provided for @moreToolReportProblemTitle.
  ///
  /// In ar, this message translates to:
  /// **'بلّغ عن مشكلة'**
  String get moreToolReportProblemTitle;

  /// No description provided for @moreToolReportProblemSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اللي حصل وابعت السجل معاه'**
  String get moreToolReportProblemSubtitle;

  /// No description provided for @moreToolErrorLogTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل الأخطاء'**
  String get moreToolErrorLogTitle;

  /// No description provided for @moreToolErrorLogSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'آخر الأخطاء على الجهاز ومشاركتها'**
  String get moreToolErrorLogSubtitle;

  /// No description provided for @moreToolVoiceStudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'استوديو الصوت'**
  String get moreToolVoiceStudioTitle;

  /// No description provided for @moreToolVoiceStudioSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل وقص وتصدير'**
  String get moreToolVoiceStudioSubtitle;

  /// No description provided for @moreToolAgeTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة العمر'**
  String get moreToolAgeTitle;

  /// No description provided for @moreToolAgeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'عمرك بالسنة والشهر واليوم'**
  String get moreToolAgeSubtitle;

  /// No description provided for @moreToolPasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'كلمات المرور'**
  String get moreToolPasswordTitle;

  /// No description provided for @moreToolPasswordSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مولّد كلمات قوية'**
  String get moreToolPasswordSubtitle;

  /// No description provided for @moreToolTextTitle.
  ///
  /// In ar, this message translates to:
  /// **'محلل النصوص'**
  String get moreToolTextTitle;

  /// No description provided for @moreToolTextSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'كلمات وأحرف وزمن القراءة'**
  String get moreToolTextSubtitle;

  /// No description provided for @moreToolPercentTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة النسبة المئوية'**
  String get moreToolPercentTitle;

  /// No description provided for @moreToolPercentSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'٪ من قيمة، جزء من كل، ونسبة التغيّر'**
  String get moreToolPercentSubtitle;

  /// No description provided for @moreToolDateDiffTitle.
  ///
  /// In ar, this message translates to:
  /// **'فرق التواريخ'**
  String get moreToolDateDiffTitle;

  /// No description provided for @moreToolDateDiffSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الأيام بين تاريخين وإضافة أيام لتاريخ'**
  String get moreToolDateDiffSubtitle;

  /// No description provided for @moreToolQrTitle.
  ///
  /// In ar, this message translates to:
  /// **'منشئ رمز QR'**
  String get moreToolQrTitle;

  /// No description provided for @moreToolQrSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نص ورابط وواي فاي وجهة اتصال — على جهازك'**
  String get moreToolQrSubtitle;

  /// No description provided for @moreToolQrReaderTitle.
  ///
  /// In ar, this message translates to:
  /// **'قارئ رمز QR'**
  String get moreToolQrReaderTitle;

  /// No description provided for @moreToolQrReaderSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الصق محتوى رمز وحلّله بأمان قبل فتحه'**
  String get moreToolQrReaderSubtitle;

  /// No description provided for @moreToolBackupTitle.
  ///
  /// In ar, this message translates to:
  /// **'النسخ الاحتياطي'**
  String get moreToolBackupTitle;

  /// No description provided for @moreToolBackupSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تصدير واستعادة بياناتك (من غير الخزنة)'**
  String get moreToolBackupSubtitle;

  /// No description provided for @moreToolZakatTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاسبة الزكاة'**
  String get moreToolZakatTitle;

  /// No description provided for @moreToolZakatSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'النصاب والمبلغ المستحق'**
  String get moreToolZakatSubtitle;

  /// No description provided for @moreToolAdhkarTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get moreToolAdhkarTitle;

  /// No description provided for @moreToolAdhkarSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الصباح والمساء ومختارات من حصن المسلم والمفضلة'**
  String get moreToolAdhkarSubtitle;

  /// No description provided for @moreToolTasbihTitle.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get moreToolTasbihTitle;

  /// No description provided for @moreToolTasbihSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'عدّاد تسبيح بالاهتزاز'**
  String get moreToolTasbihSubtitle;

  /// No description provided for @moreToolQiblaTitle.
  ///
  /// In ar, this message translates to:
  /// **'القبلة'**
  String get moreToolQiblaTitle;

  /// No description provided for @moreToolQiblaSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بوصلة اتجاه القبلة'**
  String get moreToolQiblaSubtitle;

  /// No description provided for @moreToolQuranTitle.
  ///
  /// In ar, this message translates to:
  /// **'ورد القرآن'**
  String get moreToolQuranTitle;

  /// No description provided for @moreToolQuranSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'المصحف والختمة'**
  String get moreToolQuranSubtitle;

  /// No description provided for @moreToolSmartAlbumsTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبومات ذكية'**
  String get moreToolSmartAlbumsTitle;

  /// No description provided for @moreToolSmartAlbumsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبومات معرض بقواعدك: وسم ونوع وفترة ومفضلة'**
  String get moreToolSmartAlbumsSubtitle;

  /// No description provided for @moreHubSettingsTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات والتخصيص والنسخ الاحتياطي'**
  String get moreHubSettingsTooltip;

  /// No description provided for @moreHubThemeLightTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الفاتح'**
  String get moreHubThemeLightTooltip;

  /// No description provided for @moreHubThemeDarkTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الليلي'**
  String get moreHubThemeDarkTooltip;

  /// No description provided for @moreHubModulesTitle.
  ///
  /// In ar, this message translates to:
  /// **'منظومة الإنتاجية والدراسة'**
  String get moreHubModulesTitle;

  /// No description provided for @moreHubSearchResults.
  ///
  /// In ar, this message translates to:
  /// **'نتائج البحث'**
  String get moreHubSearchResults;

  /// No description provided for @moreHubToolbox.
  ///
  /// In ar, this message translates to:
  /// **'صندوق الأدوات'**
  String get moreHubToolbox;

  /// No description provided for @moreHubNoTool.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أداة بهذا الاسم'**
  String get moreHubNoTool;

  /// No description provided for @moreHubShareApp.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة التطبيق'**
  String get moreHubShareApp;

  /// No description provided for @moreHubShareText.
  ///
  /// In ar, this message translates to:
  /// **'الثعلب — تطبيق عربي متكامل: مواقيت الصلاة والأذان، المصحف كامل، الأذكار والقبلة، الخزنة المشفّرة، المعرض والصوتيات، وأدوات الدراسة والمساحة. معظم ميزاته تعمل بدون إنترنت.\nحمّله من هنا: https://github.com/au7md/thalab/releases/latest'**
  String get moreHubShareText;

  /// No description provided for @moreHubShareSubject.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق الثعلب'**
  String get moreHubShareSubject;

  /// No description provided for @moreHubGreetingWithName.
  ///
  /// In ar, this message translates to:
  /// **'{greeting}، {name}'**
  String moreHubGreetingWithName(String greeting, String name);

  /// No description provided for @moreHubMetricHabits.
  ///
  /// In ar, this message translates to:
  /// **'العادات'**
  String get moreHubMetricHabits;

  /// No description provided for @moreHubMetricFocus.
  ///
  /// In ar, this message translates to:
  /// **'التركيز'**
  String get moreHubMetricFocus;

  /// No description provided for @moreHubMetricStudy.
  ///
  /// In ar, this message translates to:
  /// **'الدراسة'**
  String get moreHubMetricStudy;

  /// No description provided for @moreHubFocusMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{done}/{goal}د'**
  String moreHubFocusMinutes(int done, int goal);

  /// No description provided for @moreHubWeekCommitment.
  ///
  /// In ar, this message translates to:
  /// **'التزامك آخر 7 أيام'**
  String get moreHubWeekCommitment;

  /// No description provided for @moreHubSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن أداة أو قسم...'**
  String get moreHubSearchHint;

  /// No description provided for @moreHubClearSearch.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get moreHubClearSearch;

  /// No description provided for @moreHubModuleSubjects.
  ///
  /// In ar, this message translates to:
  /// **'{count} مواد • {percent}%'**
  String moreHubModuleSubjects(int count, int percent);

  /// No description provided for @moreHubModuleFocusToday.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} د اليوم'**
  String moreHubModuleFocusToday(int minutes);

  /// No description provided for @moreHubModuleHabits.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String moreHubModuleHabits(int done, int total);

  /// No description provided for @moreHubModuleVaultItems.
  ///
  /// In ar, this message translates to:
  /// **'{count} عنصر'**
  String moreHubModuleVaultItems(int count);

  /// No description provided for @moreHubModuleVaultLegacy.
  ///
  /// In ar, this message translates to:
  /// **'{count} عنصر في النسخة القديمة'**
  String moreHubModuleVaultLegacy(int count);

  /// No description provided for @commonSemanticSeparator.
  ///
  /// In ar, this message translates to:
  /// **'، '**
  String get commonSemanticSeparator;

  /// No description provided for @vaultTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة'**
  String get vaultTitle;

  /// No description provided for @vaultBiometricReason.
  ///
  /// In ar, this message translates to:
  /// **'افتح الخزنة'**
  String get vaultBiometricReason;

  /// No description provided for @vaultEnterPinToOpen.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الرقم السري لفتح الخزنة'**
  String get vaultEnterPinToOpen;

  /// No description provided for @vaultPinReenter.
  ///
  /// In ar, this message translates to:
  /// **'أعد إدخال الرقم للتأكيد'**
  String get vaultPinReenter;

  /// No description provided for @vaultPinMismatch.
  ///
  /// In ar, this message translates to:
  /// **'الرقمان غير متطابقين، ابدأ من جديد'**
  String get vaultPinMismatch;

  /// No description provided for @vaultPinWeakExplain.
  ///
  /// In ar, this message translates to:
  /// **'هذا الرقم مكرر كله وسهل التخمين، فلا يُقبل. اختر 6 أرقام مختلفة لا تتكرر كلها.'**
  String get vaultPinWeakExplain;

  /// No description provided for @vaultPinInvalidExplain.
  ///
  /// In ar, this message translates to:
  /// **'الرقم السري يجب أن يكون 6 أرقام بالضبط.'**
  String get vaultPinInvalidExplain;

  /// No description provided for @vaultAlreadyExistsExplain.
  ///
  /// In ar, this message translates to:
  /// **'توجد خزنة مُنشأة أصلًا على هذا الجهاز. افتحها برقمها الحالي، أو امسحها من الإعدادات إن كنت متأكدًا.'**
  String get vaultAlreadyExistsExplain;

  /// No description provided for @vaultCryptoVerifyFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من تشفير الخزنة قبل الحفظ، فلم يُحفظ شيء. حاول مرة أخرى.'**
  String get vaultCryptoVerifyFailed;

  /// No description provided for @vaultIndexSaveFailedExplain.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ فهرس الخزنة على الجهاز، فلم تُنشأ الخزنة. تأكد من مساحة التخزين وحاول مرة أخرى.'**
  String get vaultIndexSaveFailedExplain;

  /// No description provided for @vaultOrphanTitle.
  ///
  /// In ar, this message translates to:
  /// **'وجدنا محتوى خزنة بلا مفتاح'**
  String get vaultOrphanTitle;

  /// No description provided for @vaultOrphanBody.
  ///
  /// In ar, this message translates to:
  /// **'يوجد فهرس محتوى مشفّر على الجهاز لكن مفتاح فتحه غير موجود، فلا يمكن فتحه أو إنشاء خزنة جديدة فوقه دون فقدانه. لم نحذف أو نغيّر شيئًا. يمكنك الرجوع والاحتفاظ به كما هو، أو حذف هذا الفهرس اليتيم نهائيًا ثم إنشاء خزنة جديدة.'**
  String get vaultOrphanBody;

  /// No description provided for @vaultOrphanKeep.
  ///
  /// In ar, this message translates to:
  /// **'الاحتفاظ والرجوع'**
  String get vaultOrphanKeep;

  /// No description provided for @vaultOrphanDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف الفهرس اليتيم'**
  String get vaultOrphanDelete;

  /// No description provided for @vaultOrphanDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف المحتوى اليتيم نهائيًا؟'**
  String get vaultOrphanDeleteTitle;

  /// No description provided for @vaultOrphanDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف فهرس المحتوى المشفّر الذي لا مفتاح له، ولا يمكن التراجع. لن يمس هذا الخزنة القديمة. بعد الحذف يمكنك إنشاء خزنة جديدة.'**
  String get vaultOrphanDeleteBody;

  /// No description provided for @vaultOrphanDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف الفهرس اليتيم. يمكنك الآن إنشاء خزنة جديدة.'**
  String get vaultOrphanDeleted;

  /// No description provided for @verseToolbarCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get verseToolbarCopy;

  /// No description provided for @verseToolbarShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get verseToolbarShare;

  /// No description provided for @verseCopiedToast.
  ///
  /// In ar, this message translates to:
  /// **'نُسخت الآية'**
  String get verseCopiedToast;

  /// No description provided for @vaultSetupFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجهيز الخزنة، حاول مرة أخرى'**
  String get vaultSetupFailed;

  /// No description provided for @vaultCreated.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء الخزنة ✓'**
  String get vaultCreated;

  /// No description provided for @vaultPinChanged.
  ///
  /// In ar, this message translates to:
  /// **'تم تغيير الرقم ✓'**
  String get vaultPinChanged;

  /// No description provided for @vaultTooManyAttempts.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كثيرة، الخزنة مقفولة مؤقتاً'**
  String get vaultTooManyAttempts;

  /// No description provided for @vaultWrongPinAttempts.
  ///
  /// In ar, this message translates to:
  /// **'الرقم غير صحيح ({count} محاولات متبقية)'**
  String vaultWrongPinAttempts(int count);

  /// No description provided for @vaultCurrentPinLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرقم الحالي (6 أرقام)'**
  String get vaultCurrentPinLabel;

  /// No description provided for @vaultCurrentPinWrong.
  ///
  /// In ar, this message translates to:
  /// **'الرقم الحالي غير صحيح'**
  String get vaultCurrentPinWrong;

  /// No description provided for @vaultNewPinLabel.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الرقم الجديد (6 أرقام)'**
  String get vaultNewPinLabel;

  /// No description provided for @vaultCreatePinTitle.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ رقماً سرياً (6 أرقام)'**
  String get vaultCreatePinTitle;

  /// No description provided for @vaultEnterPinTitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الرقم السري'**
  String get vaultEnterPinTitle;

  /// No description provided for @vaultLockedRetryIn.
  ///
  /// In ar, this message translates to:
  /// **'مقفولة مؤقتاً، حاول بعد {seconds} ث'**
  String vaultLockedRetryIn(int seconds);

  /// No description provided for @vaultPinRuleHint.
  ///
  /// In ar, this message translates to:
  /// **'6 أرقام، وتجنّب رقم مكرّر بالكامل'**
  String get vaultPinRuleHint;

  /// No description provided for @vaultFailedAttempts.
  ///
  /// In ar, this message translates to:
  /// **'محاولات خاطئة: {fails} من {max}'**
  String vaultFailedAttempts(int fails, int max);

  /// No description provided for @vaultVerifying.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق...'**
  String get vaultVerifying;

  /// No description provided for @vaultUnlockBiometric.
  ///
  /// In ar, this message translates to:
  /// **'فتح بالبصمة'**
  String get vaultUnlockBiometric;

  /// No description provided for @vaultDeleteDigit.
  ///
  /// In ar, this message translates to:
  /// **'حذف رقم'**
  String get vaultDeleteDigit;

  /// No description provided for @vaultCancelPinChange.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء تغيير الرقم'**
  String get vaultCancelPinChange;

  /// No description provided for @vaultLockTooltip.
  ///
  /// In ar, this message translates to:
  /// **'قفل الخزنة'**
  String get vaultLockTooltip;

  /// No description provided for @vaultDisableBiometric.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الفتح بالبصمة'**
  String get vaultDisableBiometric;

  /// No description provided for @vaultEnableBiometric.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الفتح بالبصمة'**
  String get vaultEnableBiometric;

  /// No description provided for @vaultBiometricEnabled.
  ///
  /// In ar, this message translates to:
  /// **'تم تفعيل الفتح بالبصمة ✓'**
  String get vaultBiometricEnabled;

  /// No description provided for @vaultBiometricDisabled.
  ///
  /// In ar, this message translates to:
  /// **'تم إيقاف الفتح بالبصمة'**
  String get vaultBiometricDisabled;

  /// No description provided for @vaultChangePin.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الرقم السري'**
  String get vaultChangePin;

  /// No description provided for @vaultWipeTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسح الخزنة؟'**
  String get vaultWipeTitle;

  /// No description provided for @vaultWipeBody.
  ///
  /// In ar, this message translates to:
  /// **'هيتحذف كل شيء داخل الخزنة: الصور والملفات والملاحظات والكبسولات.\n\nنسخة الخزنة القديمة على الجهاز مش هتتأثر إطلاقاً.'**
  String get vaultWipeBody;

  /// No description provided for @vaultWipeConfirm.
  ///
  /// In ar, this message translates to:
  /// **'امسح الجديدة فقط'**
  String get vaultWipeConfirm;

  /// No description provided for @vaultWiped.
  ///
  /// In ar, this message translates to:
  /// **'تم مسح الخزنة. النسخة القديمة كما هي'**
  String get vaultWiped;

  /// No description provided for @vaultWipeMenu.
  ///
  /// In ar, this message translates to:
  /// **'مسح الخزنة'**
  String get vaultWipeMenu;

  /// No description provided for @vaultLegacyMigrateTitle.
  ///
  /// In ar, this message translates to:
  /// **'نقل الخزنة القديمة'**
  String get vaultLegacyMigrateTitle;

  /// No description provided for @vaultLegacyOfferBody.
  ///
  /// In ar, this message translates to:
  /// **'في الخزنة القديمة {notes} ملاحظة و{capsules} كبسولة.\n\nأنقلهم للخزنة دي مرة واحدة؟ هطلب رقم الخزنة القديمة (4 أرقام).\n\nالأصل هيفضل زي ما هو على الجهاز كنسخة احتياطية، ولو حصل أي خطأ في النقل مفيش حاجة هتتغيّر.'**
  String vaultLegacyOfferBody(int notes, int capsules);

  /// No description provided for @vaultLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً'**
  String get vaultLater;

  /// No description provided for @vaultMigrateNow.
  ///
  /// In ar, this message translates to:
  /// **'انقل الآن'**
  String get vaultMigrateNow;

  /// No description provided for @vaultNoLegacy.
  ///
  /// In ar, this message translates to:
  /// **'مفيش خزنة قديمة على الجهاز'**
  String get vaultNoLegacy;

  /// No description provided for @vaultLegacyPinLabel.
  ///
  /// In ar, this message translates to:
  /// **'رقم الخزنة القديمة (4 أرقام)'**
  String get vaultLegacyPinLabel;

  /// No description provided for @vaultLegacyPinWrong.
  ///
  /// In ar, this message translates to:
  /// **'الرقم غير صحيح — لم يتغيّر شيء'**
  String get vaultLegacyPinWrong;

  /// No description provided for @vaultLegacyOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الخزنة القديمة، لم يتغيّر شيء'**
  String get vaultLegacyOpenFailed;

  /// No description provided for @vaultMigrationSuccessBody.
  ///
  /// In ar, this message translates to:
  /// **'اتنقل {verified} عنصر واتحقق من كل واحد بعد التشفير.\n\nالملاحظات: {notes} • الكبسولات: {capsules}\n\nالخزنة القديمة وبياناتها زي ما هي على الجهاز كنسخة احتياطية.'**
  String vaultMigrationSuccessBody(int verified, int notes, int capsules);

  /// No description provided for @vaultMigrationFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل النقل'**
  String get vaultMigrationFailed;

  /// No description provided for @vaultMigrationFailureBody.
  ///
  /// In ar, this message translates to:
  /// **'{error}\n\nاتحقق من {verified} عنصر.\n\nمفيش أي حاجة اتغيّرت: الخزنة القديمة زي ما هي، والخزنة دي رجعت لحالتها قبل النقل.'**
  String vaultMigrationFailureBody(String error, int verified);

  /// No description provided for @vaultMigrationFailureBodyWithFailures.
  ///
  /// In ar, this message translates to:
  /// **'{error}\n\nاتحقق من {verified} عنصر، وفشل {failed}.\n\nمفيش أي حاجة اتغيّرت: الخزنة القديمة زي ما هي، والخزنة دي رجعت لحالتها قبل النقل.'**
  String vaultMigrationFailureBodyWithFailures(
      String error, int verified, int failed);

  /// No description provided for @vaultMigrationSuccessTitle.
  ///
  /// In ar, this message translates to:
  /// **'تم النقل والتحقق ✓'**
  String get vaultMigrationSuccessTitle;

  /// No description provided for @vaultMigrationFailureTitle.
  ///
  /// In ar, this message translates to:
  /// **'النقل ما تمّش'**
  String get vaultMigrationFailureTitle;

  /// No description provided for @vaultOk.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get vaultOk;

  /// No description provided for @vaultMigrateAllMenu.
  ///
  /// In ar, this message translates to:
  /// **'نقل كل شيء من الخزنة القديمة'**
  String get vaultMigrateAllMenu;

  /// No description provided for @vaultOpenLegacyMenu.
  ///
  /// In ar, this message translates to:
  /// **'فتح الخزنة القديمة (نسخة احتياطية)'**
  String get vaultOpenLegacyMenu;

  /// No description provided for @vaultDeleteLegacyMenu.
  ///
  /// In ar, this message translates to:
  /// **'حذف نسخة الخزنة القديمة'**
  String get vaultDeleteLegacyMenu;

  /// No description provided for @vaultLegacyBanner.
  ///
  /// In ar, this message translates to:
  /// **'في الخزنة القديمة {notes} ملاحظة و{capsules} كبسولة لسه ما اتنقلوش'**
  String vaultLegacyBanner(int notes, int capsules);

  /// No description provided for @vaultMigrateAction.
  ///
  /// In ar, this message translates to:
  /// **'انقل'**
  String get vaultMigrateAction;

  /// No description provided for @vaultNotYetTitle.
  ///
  /// In ar, this message translates to:
  /// **'مش هينفع دلوقتي'**
  String get vaultNotYetTitle;

  /// No description provided for @vaultDeleteLegacyBlockedBody.
  ///
  /// In ar, this message translates to:
  /// **'لسه فيه محتوى في الخزنة القديمة ما اتنقلش.\n\nانقل كل حاجة الأول، وبعدها تقدر تحذف النسخة القديمة من هنا.'**
  String get vaultDeleteLegacyBlockedBody;

  /// No description provided for @vaultDeleteLegacyTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف نسخة الخزنة القديمة؟'**
  String get vaultDeleteLegacyTitle;

  /// No description provided for @vaultDeleteLegacyBody.
  ///
  /// In ar, this message translates to:
  /// **'هيتحذف من الجهاز: {notes} ملاحظة و{capsules} كبسولة في الخزنة القديمة، مع رقمها السري القديم.\n\nكل حاجة اتنقلت واتحقق منها في الخزنة دي بالفعل.\n\nده مش قابل للتراجع.'**
  String vaultDeleteLegacyBody(int notes, int capsules);

  /// No description provided for @vaultKeepIt.
  ///
  /// In ar, this message translates to:
  /// **'سيبه'**
  String get vaultKeepIt;

  /// No description provided for @vaultDeleteLegacyConfirm.
  ///
  /// In ar, this message translates to:
  /// **'احذف القديمة'**
  String get vaultDeleteLegacyConfirm;

  /// No description provided for @vaultLegacyDeleted.
  ///
  /// In ar, this message translates to:
  /// **'اتحذفت نسخة الخزنة القديمة'**
  String get vaultLegacyDeleted;

  /// No description provided for @vaultLockedError.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة مقفولة'**
  String get vaultLockedError;

  /// No description provided for @vaultMigrationSaveIndexFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الفهرس المشفّر'**
  String get vaultMigrationSaveIndexFailed;

  /// No description provided for @vaultMigrationIndexUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'الفهرس المشفّر لم يُفك بعد الكتابة'**
  String get vaultMigrationIndexUnreadable;

  /// No description provided for @vaultMigrationItemMissing.
  ///
  /// In ar, this message translates to:
  /// **'«{name}»: مش موجود بعد الحفظ'**
  String vaultMigrationItemMissing(String name);

  /// No description provided for @vaultMigrationItemChanged.
  ///
  /// In ar, this message translates to:
  /// **'«{name}»: المحتوى اختلف بعد إعادة القراءة'**
  String vaultMigrationItemChanged(String name);

  /// No description provided for @vaultMigrationVerifyFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل التحقق من {count} عنصر، رجعنا كل حاجة زي ما كانت'**
  String vaultMigrationVerifyFailed(int count);

  /// No description provided for @vaultMigratedNoteTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة منقولة'**
  String get vaultMigratedNoteTitle;

  /// No description provided for @vaultAddPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة من الجهاز'**
  String get vaultAddPhoto;

  /// No description provided for @vaultAddPhotoSub.
  ///
  /// In ar, this message translates to:
  /// **'تتشفّر وتُخزَّن داخل الخزنة'**
  String get vaultAddPhotoSub;

  /// No description provided for @vaultAddFile.
  ///
  /// In ar, this message translates to:
  /// **'ملف من الجهاز'**
  String get vaultAddFile;

  /// No description provided for @vaultAddFileSub.
  ///
  /// In ar, this message translates to:
  /// **'حتى 40 ميجا للملف الواحد'**
  String get vaultAddFileSub;

  /// No description provided for @vaultNewNote.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة جديدة'**
  String get vaultNewNote;

  /// No description provided for @vaultCapsuleSub.
  ///
  /// In ar, this message translates to:
  /// **'رسالة لنفسك تُفتح في تاريخ تحدده'**
  String get vaultCapsuleSub;

  /// No description provided for @vaultNewFolder.
  ///
  /// In ar, this message translates to:
  /// **'مجلد جديد'**
  String get vaultNewFolder;

  /// No description provided for @vaultImportTooBig.
  ///
  /// In ar, this message translates to:
  /// **'{name}: أكبر من 40 ميجا'**
  String vaultImportTooBig(String name);

  /// No description provided for @vaultImportedCount.
  ///
  /// In ar, this message translates to:
  /// **'تم تشفير وحفظ {count} ملف ✓'**
  String vaultImportedCount(int count);

  /// No description provided for @vaultFolderNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المجلد'**
  String get vaultFolderNameLabel;

  /// No description provided for @vaultCreate.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء'**
  String get vaultCreate;

  /// No description provided for @vaultFolderCreateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إنشاء المجلد'**
  String get vaultFolderCreateFailed;

  /// No description provided for @vaultFolderCreated.
  ///
  /// In ar, this message translates to:
  /// **'تم إنشاء المجلد ✓'**
  String get vaultFolderCreated;

  /// No description provided for @vaultPickerUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'اختيار الملفات غير متاح على هذه النسخة من التطبيق'**
  String get vaultPickerUnavailable;

  /// No description provided for @vaultPickerOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح مستكشف الملفات'**
  String get vaultPickerOpenFailed;

  /// No description provided for @vaultTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get vaultTitleLabel;

  /// No description provided for @vaultContentLabel.
  ///
  /// In ar, this message translates to:
  /// **'المحتوى'**
  String get vaultContentLabel;

  /// No description provided for @vaultTagAccounts.
  ///
  /// In ar, this message translates to:
  /// **'حسابات'**
  String get vaultTagAccounts;

  /// No description provided for @vaultTagStudy.
  ///
  /// In ar, this message translates to:
  /// **'دراسة'**
  String get vaultTagStudy;

  /// No description provided for @vaultNoteSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الملاحظة'**
  String get vaultNoteSaveFailed;

  /// No description provided for @vaultNoteSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الملاحظة ✓'**
  String get vaultNoteSaved;

  /// No description provided for @vaultUpdated.
  ///
  /// In ar, this message translates to:
  /// **'تم التحديث ✓'**
  String get vaultUpdated;

  /// No description provided for @vaultUpdateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحديث'**
  String get vaultUpdateFailed;

  /// No description provided for @vaultUpdate.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get vaultUpdate;

  /// No description provided for @vaultConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get vaultConfirm;

  /// No description provided for @vaultPhotoDecryptFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فك تشفير الصورة'**
  String get vaultPhotoDecryptFailed;

  /// No description provided for @vaultFilePrepareFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجهيز الملف'**
  String get vaultFilePrepareFailed;

  /// No description provided for @vaultShareFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر المشاركة'**
  String get vaultShareFailed;

  /// No description provided for @vaultDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف من الخزنة؟'**
  String get vaultDeleteTitle;

  /// No description provided for @vaultDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'«{name}» هيتحذف نهائياً. لا يمكن التراجع.'**
  String vaultDeleteBody(String name);

  /// No description provided for @vaultDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم الحذف'**
  String get vaultDeleted;

  /// No description provided for @vaultDeleteFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر الحذف'**
  String get vaultDeleteFailed;

  /// No description provided for @vaultShareCopy.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة نسخة'**
  String get vaultShareCopy;

  /// No description provided for @vaultShareCopySub.
  ///
  /// In ar, this message translates to:
  /// **'تُفكّ مؤقتاً للمشاركة فقط'**
  String get vaultShareCopySub;

  /// No description provided for @vaultMoveToFolder.
  ///
  /// In ar, this message translates to:
  /// **'نقل إلى مجلد'**
  String get vaultMoveToFolder;

  /// No description provided for @vaultUnpin.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التثبيت'**
  String get vaultUnpin;

  /// No description provided for @vaultPinTop.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت في الأعلى'**
  String get vaultPinTop;

  /// No description provided for @vaultNoFolder.
  ///
  /// In ar, this message translates to:
  /// **'بدون مجلد'**
  String get vaultNoFolder;

  /// No description provided for @vaultMoved.
  ///
  /// In ar, this message translates to:
  /// **'تم النقل ✓'**
  String get vaultMoved;

  /// No description provided for @vaultMoveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر النقل'**
  String get vaultMoveFailed;

  /// No description provided for @vaultTabPhotos.
  ///
  /// In ar, this message translates to:
  /// **'صور'**
  String get vaultTabPhotos;

  /// No description provided for @vaultTabFiles.
  ///
  /// In ar, this message translates to:
  /// **'ملفات'**
  String get vaultTabFiles;

  /// No description provided for @vaultTabNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get vaultTabNotes;

  /// No description provided for @vaultTabCapsules.
  ///
  /// In ar, this message translates to:
  /// **'كبسولات'**
  String get vaultTabCapsules;

  /// No description provided for @vaultTabFolders.
  ///
  /// In ar, this message translates to:
  /// **'مجلدات'**
  String get vaultTabFolders;

  /// No description provided for @vaultEmptyPhotosTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا صور بعد'**
  String get vaultEmptyPhotosTitle;

  /// No description provided for @vaultEmptyPhotosSub.
  ///
  /// In ar, this message translates to:
  /// **'اضغط «إضافة» واختر صورة من الجهاز، وهتتشفّر هنا'**
  String get vaultEmptyPhotosSub;

  /// No description provided for @vaultEmptyFilesTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا ملفات بعد'**
  String get vaultEmptyFilesTitle;

  /// No description provided for @vaultEmptyFilesSub.
  ///
  /// In ar, this message translates to:
  /// **'أي ملف من الجهاز يتشفّر ويتخزّن هنا'**
  String get vaultEmptyFilesSub;

  /// No description provided for @vaultEmptyNotesTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا ملاحظات هنا'**
  String get vaultEmptyNotesTitle;

  /// No description provided for @vaultEmptyNotesSub.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تضيف ملاحظة جديدة، أو تستورد ملاحظات الخزنة القديمة من القائمة'**
  String get vaultEmptyNotesSub;

  /// No description provided for @vaultEmptyCapsulesTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا كبسولات بعد'**
  String get vaultEmptyCapsulesTitle;

  /// No description provided for @vaultEmptyCapsulesSub.
  ///
  /// In ar, this message translates to:
  /// **'اكتب رسالة لنفسك في المستقبل، وتُفتح في التاريخ اللي تحدده'**
  String get vaultEmptyCapsulesSub;

  /// No description provided for @vaultEmptyFoldersTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا مجلدات بعد'**
  String get vaultEmptyFoldersTitle;

  /// No description provided for @vaultEmptyFoldersSub.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ مجلداً من «إضافة» ونظّم صورك وملفاتك'**
  String get vaultEmptyFoldersSub;

  /// No description provided for @vaultFolderItemCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} عنصر'**
  String vaultFolderItemCount(int count);

  /// No description provided for @vaultRename.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تسمية'**
  String get vaultRename;

  /// No description provided for @vaultDeleteFolder.
  ///
  /// In ar, this message translates to:
  /// **'حذف المجلد'**
  String get vaultDeleteFolder;

  /// No description provided for @vaultDeleteFolderTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف مجلد «{name}»'**
  String vaultDeleteFolderTitle(String name);

  /// No description provided for @vaultDeleteFolderEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'المجلد فاضي، حذفه مش هيأثر على أي شيء.'**
  String get vaultDeleteFolderEmptyBody;

  /// No description provided for @vaultDeleteFolderBody.
  ///
  /// In ar, this message translates to:
  /// **'فيه {count} عنصر داخل المجلد. تحب تعمل إيه؟'**
  String vaultDeleteFolderBody(int count);

  /// No description provided for @vaultMoveItemsToNoFolder.
  ///
  /// In ar, this message translates to:
  /// **'انقل العناصر لبدون مجلد'**
  String get vaultMoveItemsToNoFolder;

  /// No description provided for @vaultDeleteEverything.
  ///
  /// In ar, this message translates to:
  /// **'احذف كل حاجة'**
  String get vaultDeleteEverything;

  /// No description provided for @vaultFolderDeleteFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حذف المجلد'**
  String get vaultFolderDeleteFailed;

  /// No description provided for @vaultFolderDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف المجلد'**
  String get vaultFolderDeleted;

  /// No description provided for @vaultDone.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get vaultDone;

  /// No description provided for @vaultCapsuleOpen.
  ///
  /// In ar, this message translates to:
  /// **'مفتوحة'**
  String get vaultCapsuleOpen;

  /// No description provided for @vaultCapsuleOpensOn.
  ///
  /// In ar, this message translates to:
  /// **'تُفتح في {date} • {when}'**
  String vaultCapsuleOpensOn(String date, String when);

  /// No description provided for @vaultCapsuleLockedBody.
  ///
  /// In ar, this message translates to:
  /// **'الكبسولة دي مقفولة لحد {date}.\n\nمش هينفع تُقرأ قبل الميعاد.'**
  String vaultCapsuleLockedBody(String date);

  /// No description provided for @vaultCapsuleEmpty.
  ///
  /// In ar, this message translates to:
  /// **'الكبسولة فاضية'**
  String get vaultCapsuleEmpty;

  /// No description provided for @vaultMessageLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرسالة'**
  String get vaultMessageLabel;

  /// No description provided for @vaultCapsuleOpensAtLabel.
  ///
  /// In ar, this message translates to:
  /// **'تُفتح في'**
  String get vaultCapsuleOpensAtLabel;

  /// No description provided for @vaultChoose.
  ///
  /// In ar, this message translates to:
  /// **'اختار'**
  String get vaultChoose;

  /// No description provided for @vaultCapsuleSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الكبسولة'**
  String get vaultCapsuleSaveFailed;

  /// No description provided for @vaultCapsuleSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظت الكبسولة ✓'**
  String get vaultCapsuleSaved;

  /// No description provided for @vaultSaveCapsule.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الكبسولة'**
  String get vaultSaveCapsule;

  /// No description provided for @vaultFileEmpty.
  ///
  /// In ar, this message translates to:
  /// **'الملف فاضي'**
  String get vaultFileEmpty;

  /// No description provided for @vaultFileTooBig.
  ///
  /// In ar, this message translates to:
  /// **'الملف أكبر من 40 ميجا، جرّب ملفاً أصغر'**
  String get vaultFileTooBig;

  /// No description provided for @vaultFileEncryptVerifyFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من تشفير الملف، لم يُحفظ'**
  String get vaultFileEncryptVerifyFailed;

  /// No description provided for @vaultIndexSaveFailedFileNotAdded.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الفهرس، لم يُضف الملف'**
  String get vaultIndexSaveFailedFileNotAdded;

  /// No description provided for @vaultSizeBytes.
  ///
  /// In ar, this message translates to:
  /// **'{size} بايت'**
  String vaultSizeBytes(String size);

  /// No description provided for @vaultSizeKb.
  ///
  /// In ar, this message translates to:
  /// **'{size} ك.ب'**
  String vaultSizeKb(String size);

  /// No description provided for @vaultSizeMb.
  ///
  /// In ar, this message translates to:
  /// **'{size} م.ب'**
  String vaultSizeMb(String size);

  /// No description provided for @commonAm.
  ///
  /// In ar, this message translates to:
  /// **'ص'**
  String get commonAm;

  /// No description provided for @commonPm.
  ///
  /// In ar, this message translates to:
  /// **'م'**
  String get commonPm;

  /// No description provided for @locCityLabel.
  ///
  /// In ar, this message translates to:
  /// **'{name}، {country}'**
  String locCityLabel(String name, String country);

  /// No description provided for @prayerTimesTitle.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت الصلاة'**
  String get prayerTimesTitle;

  /// No description provided for @prayerNotificationsHubTooltip.
  ///
  /// In ar, this message translates to:
  /// **'مركز الإشعارات وتخصيص الأذان'**
  String get prayerNotificationsHubTooltip;

  /// No description provided for @prayerRemainingToAdhan.
  ///
  /// In ar, this message translates to:
  /// **'باقي {countdown} على أذان {name}'**
  String prayerRemainingToAdhan(String countdown, String name);

  /// No description provided for @prayerNawafilSection.
  ///
  /// In ar, this message translates to:
  /// **'النوافل والأوقات المباركة'**
  String get prayerNawafilSection;

  /// No description provided for @prayerFardTwo.
  ///
  /// In ar, this message translates to:
  /// **'ركعتان فرض'**
  String get prayerFardTwo;

  /// No description provided for @prayerFardThree.
  ///
  /// In ar, this message translates to:
  /// **'3 ركعات فرض'**
  String get prayerFardThree;

  /// No description provided for @prayerFardFour.
  ///
  /// In ar, this message translates to:
  /// **'4 ركعات فرض'**
  String get prayerFardFour;

  /// No description provided for @prayerSunnahShortFajr.
  ///
  /// In ar, this message translates to:
  /// **'2 قبلية'**
  String get prayerSunnahShortFajr;

  /// No description provided for @prayerSunnahShortDhuhr.
  ///
  /// In ar, this message translates to:
  /// **'4 قبلية • 2 بعدية'**
  String get prayerSunnahShortDhuhr;

  /// No description provided for @prayerSunnahShortAsr.
  ///
  /// In ar, this message translates to:
  /// **'4 قبلية'**
  String get prayerSunnahShortAsr;

  /// No description provided for @prayerSunnahShortMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'2 بعدية'**
  String get prayerSunnahShortMaghrib;

  /// No description provided for @prayerSunnahShortIsha.
  ///
  /// In ar, this message translates to:
  /// **'2 بعدية + الوتر'**
  String get prayerSunnahShortIsha;

  /// No description provided for @prayerSunnahDetailFajr.
  ///
  /// In ar, this message translates to:
  /// **'سنة الفجر: ركعتان قبلية (خير من الدنيا وما فيها)'**
  String get prayerSunnahDetailFajr;

  /// No description provided for @prayerSunnahDetailDhuhr.
  ///
  /// In ar, this message translates to:
  /// **'السنن الرواتب: 4 ركعات قبلية + ركعتان بعدية (مجموع 6 سنن)'**
  String get prayerSunnahDetailDhuhr;

  /// No description provided for @prayerSunnahDetailAsr.
  ///
  /// In ar, this message translates to:
  /// **'سنة غير مؤكدة: 4 ركعات قبلية (رحم الله امرأً صلى قبل العصر أربعاً)'**
  String get prayerSunnahDetailAsr;

  /// No description provided for @prayerSunnahDetailMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'السنة الراتبة: ركعتان بعدية بعد الفرض'**
  String get prayerSunnahDetailMaghrib;

  /// No description provided for @prayerSunnahDetailIsha.
  ///
  /// In ar, this message translates to:
  /// **'السنة الراتبة: ركعتان بعدية + صلاة الشفع والوتر'**
  String get prayerSunnahDetailIsha;

  /// No description provided for @prayerAdhanAt.
  ///
  /// In ar, this message translates to:
  /// **'موعد الأذان: {time}'**
  String prayerAdhanAt(String time);

  /// No description provided for @prayerNextBadge.
  ///
  /// In ar, this message translates to:
  /// **'القادمة'**
  String get prayerNextBadge;

  /// No description provided for @prayerWindowUntilSunrise.
  ///
  /// In ar, this message translates to:
  /// **'حتى شروق الشمس'**
  String get prayerWindowUntilSunrise;

  /// No description provided for @prayerWindowUntil.
  ///
  /// In ar, this message translates to:
  /// **'حتى {name}'**
  String prayerWindowUntil(String name);

  /// No description provided for @prayerWindowPill.
  ///
  /// In ar, this message translates to:
  /// **'من {start} {until}{end}'**
  String prayerWindowPill(String start, String until, String end);

  /// No description provided for @prayerSunnahBefore2.
  ///
  /// In ar, this message translates to:
  /// **'سنة قبلية 2'**
  String get prayerSunnahBefore2;

  /// No description provided for @prayerSunnahBefore4.
  ///
  /// In ar, this message translates to:
  /// **'سنة قبلية 4'**
  String get prayerSunnahBefore4;

  /// No description provided for @prayerSunnahAfter2.
  ///
  /// In ar, this message translates to:
  /// **'سنة بعدية 2'**
  String get prayerSunnahAfter2;

  /// No description provided for @prayerSunnahNoneAsr.
  ///
  /// In ar, this message translates to:
  /// **'لا سنة راتبة قبلها أو بعدها'**
  String get prayerSunnahNoneAsr;

  /// No description provided for @prayerDescFajr.
  ///
  /// In ar, this message translates to:
  /// **'أول صلوات اليوم، ركعتان قبل طلوع الشمس، وينتهي وقتها بشروقها.'**
  String get prayerDescFajr;

  /// No description provided for @prayerDescDhuhr.
  ///
  /// In ar, this message translates to:
  /// **'أربع ركعات بعد زوال الشمس عن وسط السماء، وأول صلوات النهار.'**
  String get prayerDescDhuhr;

  /// No description provided for @prayerDescAsr.
  ///
  /// In ar, this message translates to:
  /// **'أربع ركعات في آخر النهار، ووقتها ينتهي بغروب الشمس.'**
  String get prayerDescAsr;

  /// No description provided for @prayerDescMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'ثلاث ركعات بعد غروب الشمس مباشرة، وأقصر أوقات الصلوات في اليوم.'**
  String get prayerDescMaghrib;

  /// No description provided for @prayerDescIsha.
  ///
  /// In ar, this message translates to:
  /// **'آخر صلوات اليوم، أربع ركعات، ووقتها يمتد حتى طلوع الفجر.'**
  String get prayerDescIsha;

  /// No description provided for @prayerNaflDuha.
  ///
  /// In ar, this message translates to:
  /// **'الضحى'**
  String get prayerNaflDuha;

  /// No description provided for @prayerNaflDuhaSub.
  ///
  /// In ar, this message translates to:
  /// **'أقلها ركعتان وأفضلها 8'**
  String get prayerNaflDuhaSub;

  /// No description provided for @prayerNaflQiyam.
  ///
  /// In ar, this message translates to:
  /// **'قيام الليل'**
  String get prayerNaflQiyam;

  /// No description provided for @prayerNaflQiyamSub.
  ///
  /// In ar, this message translates to:
  /// **'وقت النزول الإلهي واستجابة الدعاء'**
  String get prayerNaflQiyamSub;

  /// No description provided for @prayerNaflStartsAt.
  ///
  /// In ar, this message translates to:
  /// **'يبدأ {time}'**
  String prayerNaflStartsAt(String time);

  /// No description provided for @prayerNaflWitr.
  ///
  /// In ar, this message translates to:
  /// **'الوتر'**
  String get prayerNaflWitr;

  /// No description provided for @prayerNaflWitrSub.
  ///
  /// In ar, this message translates to:
  /// **'بعد العشاء حتى الفجر'**
  String get prayerNaflWitrSub;

  /// No description provided for @mushafOfflineTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل المصحف المصور أوفلاين'**
  String get mushafOfflineTitle;

  /// No description provided for @mushafOfflineBody.
  ///
  /// In ar, this message translates to:
  /// **'هل ترغب في تنزيل صفحات المصحف الشريف المصور (604 صفحة) على جهازك الآن لتتمكن من القراءة في أي وقت بدون إنترنت؟'**
  String get mushafOfflineBody;

  /// No description provided for @mushafOfflineLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً (قراءة بالإنترنت)'**
  String get mushafOfflineLater;

  /// No description provided for @mushafDownloadStartedBg.
  ///
  /// In ar, this message translates to:
  /// **'بدأ تنزيل صفحات المصحف في الخلفية بنجاح'**
  String get mushafDownloadStartedBg;

  /// No description provided for @mushafDownloadNow.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل الآن'**
  String get mushafDownloadNow;

  /// No description provided for @mushafPageAppearance.
  ///
  /// In ar, this message translates to:
  /// **'مظهر الصفحة'**
  String get mushafPageAppearance;

  /// No description provided for @mushafAppearanceAuto.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي'**
  String get mushafAppearanceAuto;

  /// No description provided for @mushafAppearanceLight.
  ///
  /// In ar, this message translates to:
  /// **'فاتح'**
  String get mushafAppearanceLight;

  /// No description provided for @mushafAppearanceDark.
  ///
  /// In ar, this message translates to:
  /// **'ليلي'**
  String get mushafAppearanceDark;

  /// No description provided for @mushafAppearanceAutoDesc.
  ///
  /// In ar, this message translates to:
  /// **'التلقائي يتبع مظهر التطبيق (فاتح أو ليلي).'**
  String get mushafAppearanceAutoDesc;

  /// No description provided for @mushafDownloadStartedOffline.
  ///
  /// In ar, this message translates to:
  /// **'بدأ تنزيل صفحات المصحف المصور للعمل أوفلاين'**
  String get mushafDownloadStartedOffline;

  /// No description provided for @mushafDownloadAllPages.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل كل الصفحات (604) للقراءة بدون إنترنت'**
  String get mushafDownloadAllPages;

  /// No description provided for @mushafSurahTitle.
  ///
  /// In ar, this message translates to:
  /// **'سورة {name}'**
  String mushafSurahTitle(String name);

  /// No description provided for @mushafJuzPage.
  ///
  /// In ar, this message translates to:
  /// **'الجزء {juz}  •  صفحة ⁦{page} / 604⁩'**
  String mushafJuzPage(int juz, int page);

  /// No description provided for @mushafBookmarkTooltip.
  ///
  /// In ar, this message translates to:
  /// **'حفظ علامة مرجعية'**
  String get mushafBookmarkTooltip;

  /// No description provided for @mushafSharePageTooltip.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الصفحة'**
  String get mushafSharePageTooltip;

  /// No description provided for @mushafSharePageText.
  ///
  /// In ar, this message translates to:
  /// **'أقرأ الآن سورة {name} - صفحة {page} من تطبيق الثعلب.'**
  String mushafSharePageText(String name, int page);

  /// No description provided for @mushafPageOf.
  ///
  /// In ar, this message translates to:
  /// **'صفحة ⁦{page} / 604⁩'**
  String mushafPageOf(int page);

  /// No description provided for @mushafPageImageError.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تحميل صورة الصفحة لعدم توفر اتصال بالإنترنت.\nأعد المحاولة، أو نزّل صفحات المصحف المصوّر عند توفر الشبكة للقراءة بدون إنترنت.'**
  String get mushafPageImageError;

  /// No description provided for @mushafMakki.
  ///
  /// In ar, this message translates to:
  /// **'مكية'**
  String get mushafMakki;

  /// No description provided for @mushafMadani.
  ///
  /// In ar, this message translates to:
  /// **'مدنية'**
  String get mushafMadani;

  /// No description provided for @mushafSurahVerseCount.
  ///
  /// In ar, this message translates to:
  /// **'آياتها {count}'**
  String mushafSurahVerseCount(int count);

  /// No description provided for @mushafVerseChip.
  ///
  /// In ar, this message translates to:
  /// **'آية {verse}'**
  String mushafVerseChip(String verse);

  /// No description provided for @mushafSurahMeta.
  ///
  /// In ar, this message translates to:
  /// **'{place} • {count} آية'**
  String mushafSurahMeta(String place, int count);

  /// No description provided for @mushafVerseRef.
  ///
  /// In ar, this message translates to:
  /// **'سورة {name} • آية {verse}'**
  String mushafVerseRef(String name, int verse);

  /// No description provided for @mushafPageShort.
  ///
  /// In ar, this message translates to:
  /// **'ص {page}'**
  String mushafPageShort(int page);

  /// No description provided for @mushafSearchResultsCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, other{{count} نتيجة}}'**
  String mushafSearchResultsCount(int count);

  /// No description provided for @mushafSearchResultsCapped.
  ///
  /// In ar, this message translates to:
  /// **'{count} نتيجة • تم عرض أول {cap} آية، ضيّق البحث لنتائج أدق'**
  String mushafSearchResultsCapped(int count, int cap);

  /// No description provided for @mushafVerseCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ الآية'**
  String get mushafVerseCopied;

  /// No description provided for @mushafSearchNoResults.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج لـ «{query}»'**
  String mushafSearchNoResults(String query);

  /// No description provided for @mushafSearchNoResultsHint.
  ///
  /// In ar, this message translates to:
  /// **'جرّب كلمة أقصر أو تأكد من كتابة اسم السورة'**
  String get mushafSearchNoResultsHint;

  /// No description provided for @mushafSearchIdleTitle.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في القرآن الكريم'**
  String get mushafSearchIdleTitle;

  /// No description provided for @mushafSearchRecent.
  ///
  /// In ar, this message translates to:
  /// **'عمليات بحث أخيرة'**
  String get mushafSearchRecent;

  /// No description provided for @mushafSearchClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get mushafSearchClear;

  /// No description provided for @mushafSearchSuggestedSurahs.
  ///
  /// In ar, this message translates to:
  /// **'سور مقترحة'**
  String get mushafSearchSuggestedSurahs;

  /// No description provided for @mushafSearchTip.
  ///
  /// In ar, this message translates to:
  /// **'للبحث عن آية، اكتب كلمة واحدة من نصها، مثل «الصلاة» أو «النور». اضغط مطولاً على أي آية لنسخها.'**
  String get mushafSearchTip;

  /// No description provided for @mushafTitle.
  ///
  /// In ar, this message translates to:
  /// **'المصحف'**
  String get mushafTitle;

  /// No description provided for @mushafDownloadComplete.
  ///
  /// In ar, this message translates to:
  /// **'تم تنزيل المصحف كاملًا (604 صفحة) وسيعمل الآن بدون إنترنت.'**
  String get mushafDownloadComplete;

  /// No description provided for @mushafDownloadPartial.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تنزيل {count} صفحة. تأكد من اتصالك بالإنترنت ثم أعد المحاولة، وما تم تنزيله يبقى محفوظًا.'**
  String mushafDownloadPartial(int count);

  /// No description provided for @mushafBookmarksTitle.
  ///
  /// In ar, this message translates to:
  /// **'العلامات المرجعية المحفوظة'**
  String get mushafBookmarksTitle;

  /// No description provided for @mushafBookmarksEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد علامات مرجعية محفوظة بعد'**
  String get mushafBookmarksEmpty;

  /// No description provided for @mushafBookmarkChip.
  ///
  /// In ar, this message translates to:
  /// **'ص {page} ({name})'**
  String mushafBookmarkChip(int page, String name);

  /// No description provided for @mushafJumpTitle.
  ///
  /// In ar, this message translates to:
  /// **'الانتقال إلى صفحة'**
  String get mushafJumpTitle;

  /// No description provided for @mushafDownloadingOffline.
  ///
  /// In ar, this message translates to:
  /// **'جاري التنزيل للقراءة بدون إنترنت: {count} / 604'**
  String mushafDownloadingOffline(int count);

  /// No description provided for @mushafShortcutBookmarks.
  ///
  /// In ar, this message translates to:
  /// **'العلامات'**
  String get mushafShortcutBookmarks;

  /// No description provided for @mushafDownloadedShortcut.
  ///
  /// In ar, this message translates to:
  /// **'المصحف محمّل'**
  String get mushafDownloadedShortcut;

  /// No description provided for @mushafDownloadedFull.
  ///
  /// In ar, this message translates to:
  /// **'المصحف كامل (604 صفحة) محفوظ على جهازك ويعمل بدون إنترنت ✓'**
  String get mushafDownloadedFull;

  /// No description provided for @mushafOfflineShortcut.
  ///
  /// In ar, this message translates to:
  /// **'بدون نت'**
  String get mushafOfflineShortcut;

  /// No description provided for @mushafContinueMeta.
  ///
  /// In ar, this message translates to:
  /// **'ص {page} • الجزء {juz}'**
  String mushafContinueMeta(int page, int juz);

  /// No description provided for @mushafJuzTab.
  ///
  /// In ar, this message translates to:
  /// **'الأجزاء'**
  String get mushafJuzTab;

  /// No description provided for @mushafFilterFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get mushafFilterFavorites;

  /// No description provided for @mushafFavEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد سور مفضلة بعد'**
  String get mushafFavEmpty;

  /// No description provided for @mushafFavEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط النجمة بجانب أي سورة لإضافتها هنا'**
  String get mushafFavEmptyHint;

  /// No description provided for @mushafJuzTitle.
  ///
  /// In ar, this message translates to:
  /// **'الجزء {juz}'**
  String mushafJuzTitle(int juz);

  /// No description provided for @mushafJuzStartMeta.
  ///
  /// In ar, this message translates to:
  /// **'يبدأ من سورة {name} • آية {verse}'**
  String mushafJuzStartMeta(String name, int verse);

  /// No description provided for @mushafYouAreHere.
  ///
  /// In ar, this message translates to:
  /// **'أنت هنا'**
  String get mushafYouAreHere;

  /// No description provided for @mushafFavRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المفضلة'**
  String get mushafFavRemove;

  /// No description provided for @mushafFavAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للمفضلة'**
  String get mushafFavAdd;

  /// No description provided for @mushafQuranTitle.
  ///
  /// In ar, this message translates to:
  /// **'القرآن'**
  String get mushafQuranTitle;

  /// No description provided for @mushafRecentActivities.
  ///
  /// In ar, this message translates to:
  /// **'الأنشطة الأخيرة'**
  String get mushafRecentActivities;

  /// No description provided for @mushafSurahTab.
  ///
  /// In ar, this message translates to:
  /// **'سورة'**
  String get mushafSurahTab;

  /// No description provided for @mushafJuzStartPage.
  ///
  /// In ar, this message translates to:
  /// **'يبدأ صفحة {page}'**
  String mushafJuzStartPage(int page);

  /// No description provided for @mushafSavedVerses.
  ///
  /// In ar, this message translates to:
  /// **'الآيات المحفوظة'**
  String get mushafSavedVerses;

  /// No description provided for @mushafSavedPages.
  ///
  /// In ar, this message translates to:
  /// **'الصفحات المحفوظة'**
  String get mushafSavedPages;

  /// No description provided for @mushafSavedVerseBadge.
  ///
  /// In ar, this message translates to:
  /// **'علامة محفوظة'**
  String get mushafSavedVerseBadge;

  /// No description provided for @mushafFavoritesEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا شيء في المفضلة بعد'**
  String get mushafFavoritesEmptyTitle;

  /// No description provided for @mushafFavoritesEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'اضغط النجمة في القارئ لحفظ سورة، أو علامة الآية لحفظها هنا.'**
  String get mushafFavoritesEmptyBody;

  /// No description provided for @mushafRemoveBookmark.
  ///
  /// In ar, this message translates to:
  /// **'إزالة العلامة'**
  String get mushafRemoveBookmark;

  /// No description provided for @verseToolbarBookmark.
  ///
  /// In ar, this message translates to:
  /// **'علامة'**
  String get verseToolbarBookmark;

  /// No description provided for @verseBookmarkSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت علامة الآية'**
  String get verseBookmarkSaved;

  /// No description provided for @verseBookmarkRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيلت علامة الآية'**
  String get verseBookmarkRemoved;

  /// No description provided for @mushafKhatmaTitle.
  ///
  /// In ar, this message translates to:
  /// **'الختمة'**
  String get mushafKhatmaTitle;

  /// No description provided for @mushafKhatmaNumber.
  ///
  /// In ar, this message translates to:
  /// **'الختمة {number}'**
  String mushafKhatmaNumber(int number);

  /// No description provided for @mushafKhatmaDayUnit.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{يوم} =2{يومان} few{أيام} other{يومًا}}'**
  String mushafKhatmaDayUnit(int count);

  /// No description provided for @mushafKhatmaPageUnit.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{صفحة} =2{صفحتان} few{صفحات} other{صفحة}}'**
  String mushafKhatmaPageUnit(int count);

  /// No description provided for @mushafKhatmaJuzPerDay.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{جزء في اليوم} =2{جزآن في اليوم} few{{count} أجزاء في اليوم} other{{count} جزءًا في اليوم}}'**
  String mushafKhatmaJuzPerDay(int count);

  /// No description provided for @mushafKhatmaPagesPerDay.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{صفحة في اليوم} =2{صفحتان في اليوم} few{{count} صفحات في اليوم} other{{count} صفحة في اليوم}}'**
  String mushafKhatmaPagesPerDay(int count);

  /// No description provided for @mushafKhatmaDaysToFinish.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{يوم واحد لإنهائها} =2{يومان لإنهائها} few{{count} أيام لإنهائها} other{{count} يومًا لإنهائها}}'**
  String mushafKhatmaDaysToFinish(int count);

  /// No description provided for @mushafKhatmaRemainingDays.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{اكتملت} =1{يوم واحد متبقٍ} =2{يومان متبقيان} few{{count} أيام متبقية} other{{count} يومًا متبقيًا}}'**
  String mushafKhatmaRemainingDays(int count);

  /// No description provided for @mushafKhatmaStartReading.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ القراءة'**
  String get mushafKhatmaStartReading;

  /// No description provided for @mushafKhatmaCompleteWard.
  ///
  /// In ar, this message translates to:
  /// **'أتمم الورد'**
  String get mushafKhatmaCompleteWard;

  /// No description provided for @mushafKhatmaFinishedTitle.
  ///
  /// In ar, this message translates to:
  /// **'ختمة مكتملة'**
  String get mushafKhatmaFinishedTitle;

  /// No description provided for @mushafKhatmaFinishedBody.
  ///
  /// In ar, this message translates to:
  /// **'أتممت قراءة القرآن كاملًا في هذه الختمة.'**
  String get mushafKhatmaFinishedBody;

  /// No description provided for @mushafKhatmaNew.
  ///
  /// In ar, this message translates to:
  /// **'ختمة جديدة'**
  String get mushafKhatmaNew;

  /// No description provided for @mushafKhatmaEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل هذه الختمة'**
  String get mushafKhatmaEdit;

  /// No description provided for @mushafKhatmaDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف هذه الختمة'**
  String get mushafKhatmaDelete;

  /// No description provided for @mushafKhatmaDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الختمة؟'**
  String get mushafKhatmaDeleteTitle;

  /// No description provided for @mushafKhatmaDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف هذه الختمة وتقدّمها فقط، وتبقى المفضلة والعلامات وآخر صفحة كما هي.'**
  String get mushafKhatmaDeleteBody;

  /// No description provided for @mushafKhatmaReminder.
  ///
  /// In ar, this message translates to:
  /// **'تذكير الورد اليومي'**
  String get mushafKhatmaReminder;

  /// No description provided for @mushafKhatmaReminderOn.
  ///
  /// In ar, this message translates to:
  /// **'فُعّل تذكير الورد اليومي'**
  String get mushafKhatmaReminderOn;

  /// No description provided for @mushafKhatmaReminderOff.
  ///
  /// In ar, this message translates to:
  /// **'أُوقف تذكير الورد اليومي'**
  String get mushafKhatmaReminderOff;

  /// No description provided for @mushafJuzOrdinal.
  ///
  /// In ar, this message translates to:
  /// **'{juz, select, 1{الجزء الأول} 2{الجزء الثاني} 3{الجزء الثالث} 4{الجزء الرابع} 5{الجزء الخامس} 6{الجزء السادس} 7{الجزء السابع} 8{الجزء الثامن} 9{الجزء التاسع} 10{الجزء العاشر} 11{الجزء الحادي عشر} 12{الجزء الثاني عشر} 13{الجزء الثالث عشر} 14{الجزء الرابع عشر} 15{الجزء الخامس عشر} 16{الجزء السادس عشر} 17{الجزء السابع عشر} 18{الجزء الثامن عشر} 19{الجزء التاسع عشر} 20{الجزء العشرون} 21{الجزء الحادي والعشرون} 22{الجزء الثاني والعشرون} 23{الجزء الثالث والعشرون} 24{الجزء الرابع والعشرون} 25{الجزء الخامس والعشرون} 26{الجزء السادس والعشرون} 27{الجزء السابع والعشرون} 28{الجزء الثامن والعشرون} 29{الجزء التاسع والعشرون} 30{الجزء الثلاثون} other{الجزء {juz}}}'**
  String mushafJuzOrdinal(String juz);

  /// No description provided for @hijriTitle.
  ///
  /// In ar, this message translates to:
  /// **'التقويم الهجري والمناسبات'**
  String get hijriTitle;

  /// No description provided for @hijriRamadanBannerIn.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day} من رمضان • الإمساكية والورد والعبادات'**
  String hijriRamadanBannerIn(int day);

  /// No description provided for @hijriRamadanBannerBefore.
  ///
  /// In ar, this message translates to:
  /// **'{days, plural, other{متبقي {days} يوم على رمضان • الإمساكية والعبادات}}'**
  String hijriRamadanBannerBefore(int days);

  /// No description provided for @hijriTodayTitle.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ الهجري اليوم'**
  String get hijriTodayTitle;

  /// No description provided for @hijriGregorianDate.
  ///
  /// In ar, this message translates to:
  /// **'{day} {month} {year} م'**
  String hijriGregorianDate(int day, String month, int year);

  /// No description provided for @hijriOffsetLabel.
  ///
  /// In ar, this message translates to:
  /// **'تعديل فرق الهلال:'**
  String get hijriOffsetLabel;

  /// No description provided for @hijriOffsetExact.
  ///
  /// In ar, this message translates to:
  /// **'مضبوط (0)'**
  String get hijriOffsetExact;

  /// No description provided for @hijriOffsetValue.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, other{{value} يوم}}'**
  String hijriOffsetValue(String value, int count);

  /// No description provided for @hijriWhiteDaysToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم من الأيام البيض المباركة ({day} {month})'**
  String hijriWhiteDaysToday(int day, String month);

  /// No description provided for @hijriWhiteDaysUpcoming.
  ///
  /// In ar, this message translates to:
  /// **'الأيام البيض القادمة (13، 14، 15 {month})'**
  String hijriWhiteDaysUpcoming(String month);

  /// No description provided for @hijriFastMonThu.
  ///
  /// In ar, this message translates to:
  /// **'اليوم يُستحب صيامه (سنة الإثنين والخميس)'**
  String get hijriFastMonThu;

  /// No description provided for @hijriFastThreeDays.
  ///
  /// In ar, this message translates to:
  /// **'صيام ثلاثة أيام من كل شهر يعدل صيام الدهر كله'**
  String get hijriFastThreeDays;

  /// No description provided for @hijriNow.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get hijriNow;

  /// No description provided for @hijriUpcomingEvents.
  ///
  /// In ar, this message translates to:
  /// **'المناسبات الإسلامية القادمة'**
  String get hijriUpcomingEvents;

  /// No description provided for @hijriEventDateLine.
  ///
  /// In ar, this message translates to:
  /// **'{day} {month} • يوافق {date}'**
  String hijriEventDateLine(int day, String month, String date);

  /// No description provided for @hijriMonthYear.
  ///
  /// In ar, this message translates to:
  /// **'{month} {year} هـ'**
  String hijriMonthYear(String month, int year);

  /// No description provided for @hijriCorrespondsMonth.
  ///
  /// In ar, this message translates to:
  /// **'يوافق {month} {year} م'**
  String hijriCorrespondsMonth(String month, int year);

  /// No description provided for @hijriCellSemantic.
  ///
  /// In ar, this message translates to:
  /// **'{day} {month} {year} هـ، يوافق {date}'**
  String hijriCellSemantic(int day, String month, int year, String date);

  /// No description provided for @hijriCellTodaySuffix.
  ///
  /// In ar, this message translates to:
  /// **'، اليوم'**
  String get hijriCellTodaySuffix;

  /// No description provided for @hijriCellEventSuffix.
  ///
  /// In ar, this message translates to:
  /// **'، مناسبة دينية'**
  String get hijriCellEventSuffix;

  /// No description provided for @hijriCellWhiteSuffix.
  ///
  /// In ar, this message translates to:
  /// **'، من الأيام البيض'**
  String get hijriCellWhiteSuffix;

  /// No description provided for @hijriLegendWhiteDays.
  ///
  /// In ar, this message translates to:
  /// **'الأيام البيض'**
  String get hijriLegendWhiteDays;

  /// No description provided for @hijriLegendEvent.
  ///
  /// In ar, this message translates to:
  /// **'مناسبة دينية'**
  String get hijriLegendEvent;

  /// No description provided for @hijriSelectedWhiteDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم من الأيام البيض المباركة — يُستحب صيامه.'**
  String get hijriSelectedWhiteDay;

  /// No description provided for @hijriSelectedOrdinaryDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم عادي من الشهر الهجري — اغتنمه بالذكر وتلاوة الورد القرآني.'**
  String get hijriSelectedOrdinaryDay;

  /// No description provided for @hijriAfterDays.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{بعد يوم} =2{بعد يومين} few{بعد {count} أيام} other{بعد {count} يوماً}}'**
  String hijriAfterDays(int count);

  /// No description provided for @hijriEventNewYearTitle.
  ///
  /// In ar, this message translates to:
  /// **'رأس السنة الهجرية'**
  String get hijriEventNewYearTitle;

  /// No description provided for @hijriEventNewYearDescription.
  ///
  /// In ar, this message translates to:
  /// **'بداية العام الهجري الجديد وذكرى الهجرة النبوية الشريفة.'**
  String get hijriEventNewYearDescription;

  /// No description provided for @hijriEventNewYearVirtue.
  ///
  /// In ar, this message translates to:
  /// **'محاسبة النفس وتجديد النية لعام مليء بالطاعات.'**
  String get hijriEventNewYearVirtue;

  /// No description provided for @hijriEventAshuraTitle.
  ///
  /// In ar, this message translates to:
  /// **'يوم عاشوراء'**
  String get hijriEventAshuraTitle;

  /// No description provided for @hijriEventAshuraDescription.
  ///
  /// In ar, this message translates to:
  /// **'اليوم العاشر من شهر الله المحرم، يُستحب صيامه وصيام يوم قبله.'**
  String get hijriEventAshuraDescription;

  /// No description provided for @hijriEventAshuraVirtue.
  ///
  /// In ar, this message translates to:
  /// **'صيامه يكفّر السنة الماضية كما صحّ عن النبي ﷺ.'**
  String get hijriEventAshuraVirtue;

  /// No description provided for @hijriEventMidShabanTitle.
  ///
  /// In ar, this message translates to:
  /// **'ليلة النصف من شعبان'**
  String get hijriEventMidShabanTitle;

  /// No description provided for @hijriEventMidShabanDescription.
  ///
  /// In ar, this message translates to:
  /// **'ليلة مباركة يطّلع الله فيها على خلقه فيغفر للمستغفرين.'**
  String get hijriEventMidShabanDescription;

  /// No description provided for @hijriEventMidShabanVirtue.
  ///
  /// In ar, this message translates to:
  /// **'يُستحب فيها الدعاء والاستغفار وصيام الأيام البيض.'**
  String get hijriEventMidShabanVirtue;

  /// No description provided for @hijriEventRamadanStartTitle.
  ///
  /// In ar, this message translates to:
  /// **'بداية شهر رمضان المبارك'**
  String get hijriEventRamadanStartTitle;

  /// No description provided for @hijriEventRamadanStartDescription.
  ///
  /// In ar, this message translates to:
  /// **'أول أيام شهر الصيام والقيام وتلاوة القرآن الكريم.'**
  String get hijriEventRamadanStartDescription;

  /// No description provided for @hijriEventRamadanStartVirtue.
  ///
  /// In ar, this message translates to:
  /// **'تُفتح فيه أبواب الجنة وتُغلق أبواب النار وتُصفّد الشياطين.'**
  String get hijriEventRamadanStartVirtue;

  /// No description provided for @hijriEventLaylatAlQadrTitle.
  ///
  /// In ar, this message translates to:
  /// **'العشر الأواخر وليلة القدر'**
  String get hijriEventLaylatAlQadrTitle;

  /// No description provided for @hijriEventLaylatAlQadrDescription.
  ///
  /// In ar, this message translates to:
  /// **'تحرّي ليلة القدر في الليالي الوترية من العشر الأواخر.'**
  String get hijriEventLaylatAlQadrDescription;

  /// No description provided for @hijriEventLaylatAlQadrVirtue.
  ///
  /// In ar, this message translates to:
  /// **'ليلة القدر خير من ألف شهر، من قامها إيماناً واحتساباً غُفر له.'**
  String get hijriEventLaylatAlQadrVirtue;

  /// No description provided for @hijriEventEidAlFitrTitle.
  ///
  /// In ar, this message translates to:
  /// **'عيد الفطر المبارك'**
  String get hijriEventEidAlFitrTitle;

  /// No description provided for @hijriEventEidAlFitrDescription.
  ///
  /// In ar, this message translates to:
  /// **'يوم الجائزة والفرح وصلة الأرحام بعد إتمام صيام شهر رمضان.'**
  String get hijriEventEidAlFitrDescription;

  /// No description provided for @hijriEventEidAlFitrVirtue.
  ///
  /// In ar, this message translates to:
  /// **'يُسنّ إخراج زكاة الفطر قبل صلاة العيد والتكبير.'**
  String get hijriEventEidAlFitrVirtue;

  /// No description provided for @hijriEventArafahTitle.
  ///
  /// In ar, this message translates to:
  /// **'يوم عرفة'**
  String get hijriEventArafahTitle;

  /// No description provided for @hijriEventArafahDescription.
  ///
  /// In ar, this message translates to:
  /// **'أعظم أيام العام وموقف الحج الأكبر في التاسع من ذي الحجة.'**
  String get hijriEventArafahDescription;

  /// No description provided for @hijriEventArafahVirtue.
  ///
  /// In ar, this message translates to:
  /// **'صيامه يكفّر السنة الماضية والباقية لغير الحاج.'**
  String get hijriEventArafahVirtue;

  /// No description provided for @hijriEventEidAlAdhaTitle.
  ///
  /// In ar, this message translates to:
  /// **'عيد الأضحى المبارك'**
  String get hijriEventEidAlAdhaTitle;

  /// No description provided for @hijriEventEidAlAdhaDescription.
  ///
  /// In ar, this message translates to:
  /// **'يوم النحر الأكبر وأيام التشريق المباركة (10 - 13 ذو الحجة).'**
  String get hijriEventEidAlAdhaDescription;

  /// No description provided for @hijriEventEidAlAdhaVirtue.
  ///
  /// In ar, this message translates to:
  /// **'أعظم الأيام عند الله يوم النحر ثم يوم القرّ.'**
  String get hijriEventEidAlAdhaVirtue;

  /// No description provided for @adhkarHubStats.
  ///
  /// In ar, this message translates to:
  /// **'{sections} أقسام · {total} ذكرًا'**
  String adhkarHubStats(int sections, int total);

  /// No description provided for @adhkarSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في الأذكار أو الأدعية أو الأبواب...'**
  String get adhkarSearchHint;

  /// No description provided for @adhkarFavoritesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لم تُضف أي أذكار للمفضلة بعد — اضغط على أيقونة القلب في أي ذكر لحفظه'**
  String get adhkarFavoritesEmpty;

  /// No description provided for @adhkarNameReference.
  ///
  /// In ar, this message translates to:
  /// **'الاسم {number}'**
  String adhkarNameReference(int number);

  /// No description provided for @adhkarCatSabahTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصباح'**
  String get adhkarCatSabahTitle;

  /// No description provided for @adhkarCatSabahSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اذكر الله في صباحك'**
  String get adhkarCatSabahSubtitle;

  /// No description provided for @adhkarCatMasaaTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار المساء'**
  String get adhkarCatMasaaTitle;

  /// No description provided for @adhkarCatMasaaSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ادعُ الله في مساءك'**
  String get adhkarCatMasaaSubtitle;

  /// No description provided for @adhkarCatIstiqazTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الاستيقاظ'**
  String get adhkarCatIstiqazTitle;

  /// No description provided for @adhkarCatIstiqazSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ يومك بذكره'**
  String get adhkarCatIstiqazSubtitle;

  /// No description provided for @adhkarCatNawmTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار النوم'**
  String get adhkarCatNawmTitle;

  /// No description provided for @adhkarCatNawmSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نم على ذكره'**
  String get adhkarCatNawmSubtitle;

  /// No description provided for @adhkarCatSalahTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصلاة'**
  String get adhkarCatSalahTitle;

  /// No description provided for @adhkarCatSalahSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أتمم صلاتك بذكره'**
  String get adhkarCatSalahSubtitle;

  /// No description provided for @adhkarCatAsmaTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأسماء الحسنى'**
  String get adhkarCatAsmaTitle;

  /// No description provided for @adhkarCatAsmaSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تعرّف على أسمائه'**
  String get adhkarCatAsmaSubtitle;

  /// No description provided for @adhkarCatRuqyahTitle.
  ///
  /// In ar, this message translates to:
  /// **'الرقية الشرعية'**
  String get adhkarCatRuqyahTitle;

  /// No description provided for @adhkarCatRuqyahSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'استشفِ بكتابه'**
  String get adhkarCatRuqyahSubtitle;

  /// No description provided for @adhkarCatFavoritesTitle.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get adhkarCatFavoritesTitle;

  /// No description provided for @adhkarCatFavoritesSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكارك المحفوظة'**
  String get adhkarCatFavoritesSubtitle;

  /// No description provided for @adhkarOpenSemantic.
  ///
  /// In ar, this message translates to:
  /// **'فتح {title}، أُنجز {done} من {total}'**
  String adhkarOpenSemantic(String title, int done, int total);

  /// No description provided for @adhkarEmptySemantic.
  ///
  /// In ar, this message translates to:
  /// **'{title}: فارغة، اضغط لمعرفة كيفية الإضافة'**
  String adhkarEmptySemantic(String title);

  /// No description provided for @adhkarNowProgress.
  ///
  /// In ar, this message translates to:
  /// **'الآن · {done} من {total}'**
  String adhkarNowProgress(int done, int total);

  /// No description provided for @adhkarOpenCategorySemantic.
  ///
  /// In ar, this message translates to:
  /// **'فتح قسم {title}'**
  String adhkarOpenCategorySemantic(String title);

  /// No description provided for @adhkarOpenChapterSemantic.
  ///
  /// In ar, this message translates to:
  /// **'فتح قسم {title}، باب {chapter}'**
  String adhkarOpenChapterSemantic(String title, String chapter);

  /// No description provided for @adhkarNoSearchResults.
  ///
  /// In ar, this message translates to:
  /// **'ما فيش نتيجة للبحث'**
  String get adhkarNoSearchResults;

  /// No description provided for @adhkarCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ الذكر بنجاح'**
  String get adhkarCopied;

  /// No description provided for @adhkarFontDecrease.
  ///
  /// In ar, this message translates to:
  /// **'تصغير الخط'**
  String get adhkarFontDecrease;

  /// No description provided for @adhkarFontIncrease.
  ///
  /// In ar, this message translates to:
  /// **'تكبير الخط'**
  String get adhkarFontIncrease;

  /// No description provided for @adhkarRestart.
  ///
  /// In ar, this message translates to:
  /// **'إعادة من البداية'**
  String get adhkarRestart;

  /// No description provided for @adhkarShowDone.
  ///
  /// In ar, this message translates to:
  /// **'عرض الأذكار المقروءة، تم قراءة {count}'**
  String adhkarShowDone(int count);

  /// No description provided for @adhkarHideDone.
  ///
  /// In ar, this message translates to:
  /// **'طيّ الأذكار المقروءة، تم قراءة {count}'**
  String adhkarHideDone(int count);

  /// No description provided for @adhkarReadCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{تم قراءة {count} ذكر} other{تم قراءة {count} أذكار}}'**
  String adhkarReadCount(int count);

  /// No description provided for @adhkarProgressDone.
  ///
  /// In ar, this message translates to:
  /// **'تم {done} من {total}'**
  String adhkarProgressDone(int done, int total);

  /// No description provided for @adhkarItemDone.
  ///
  /// In ar, this message translates to:
  /// **'الذكر {index} · تمّ'**
  String adhkarItemDone(int index);

  /// No description provided for @adhkarItemOf.
  ///
  /// In ar, this message translates to:
  /// **'الذكر {index} من {total}'**
  String adhkarItemOf(int index, int total);

  /// No description provided for @adhkarRepeatCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{{count} مرة} other{{count} مرات}}'**
  String adhkarRepeatCount(int count);

  /// No description provided for @adhkarShareTooltip.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الذكر'**
  String get adhkarShareTooltip;

  /// No description provided for @adhkarCopyTooltip.
  ///
  /// In ar, this message translates to:
  /// **'نسخ الذكر'**
  String get adhkarCopyTooltip;

  /// No description provided for @adhkarShareText.
  ///
  /// In ar, this message translates to:
  /// **'{text}\n\n({reference}){source} — تطبيق الثعلب'**
  String adhkarShareText(String text, String reference, String source);

  /// No description provided for @adhkarFinishedTitle.
  ///
  /// In ar, this message translates to:
  /// **'أتممت هذه الأذكار'**
  String get adhkarFinishedTitle;

  /// No description provided for @adhkarTapToCount.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للتسبيح'**
  String get adhkarTapToCount;

  /// No description provided for @adhkarCounterSemantic.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للتسبيح، الذكر {index}، المتبقي {remaining} من {count}'**
  String adhkarCounterSemantic(int index, int remaining, int count);

  /// No description provided for @adhkarCounterLine.
  ///
  /// In ar, this message translates to:
  /// **'الذكر {index} · المتبقي {remaining} من {count}'**
  String adhkarCounterLine(int index, int remaining, int count);

  /// No description provided for @qiblaDialN.
  ///
  /// In ar, this message translates to:
  /// **'ش'**
  String get qiblaDialN;

  /// No description provided for @qiblaDialE.
  ///
  /// In ar, this message translates to:
  /// **'ق'**
  String get qiblaDialE;

  /// No description provided for @qiblaDialS.
  ///
  /// In ar, this message translates to:
  /// **'ج'**
  String get qiblaDialS;

  /// No description provided for @qiblaDialW.
  ///
  /// In ar, this message translates to:
  /// **'غ'**
  String get qiblaDialW;

  /// No description provided for @rafiqHomeTimelyAfterPrayerTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار بعد الصلاة'**
  String get rafiqHomeTimelyAfterPrayerTitle;

  /// No description provided for @rafiqHomeTimelyAfterPrayerSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'دُبُر صلاة {prayer} — استغفر الله ثلاثاً وسبّح'**
  String rafiqHomeTimelyAfterPrayerSubtitle(String prayer);

  /// No description provided for @rafiqHomeTimelyAfterPrayerBadge.
  ///
  /// In ar, this message translates to:
  /// **'وقت الفرض الآن'**
  String get rafiqHomeTimelyAfterPrayerBadge;

  /// No description provided for @rafiqHomeTimelyWakingSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الحمد لله الذي أحيانا بعد ما أماتنا وإليه النشور'**
  String get rafiqHomeTimelyWakingSubtitle;

  /// No description provided for @rafiqHomeTimelyWakingBadge.
  ///
  /// In ar, this message translates to:
  /// **'بداية اليوم'**
  String get rafiqHomeTimelyWakingBadge;

  /// No description provided for @rafiqHomeTimelyMorningSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أصبحنا وأصبح الملك لله — حصّن يومك بالذكر'**
  String get rafiqHomeTimelyMorningSubtitle;

  /// No description provided for @rafiqHomeTimelyMorningBadge.
  ///
  /// In ar, this message translates to:
  /// **'وِرد الصباح'**
  String get rafiqHomeTimelyMorningBadge;

  /// No description provided for @rafiqHomeTimelyEveningSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أمسينا وأمسى الملك لله — طمأنينة وحفظ'**
  String get rafiqHomeTimelyEveningSubtitle;

  /// No description provided for @rafiqHomeTimelyEveningBadge.
  ///
  /// In ar, this message translates to:
  /// **'وِرد المساء'**
  String get rafiqHomeTimelyEveningBadge;

  /// No description provided for @rafiqHomeTimelySleepSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'باسمك ربي وضعت جنبي وبك أرفعه — ختمة اليوم'**
  String get rafiqHomeTimelySleepSubtitle;

  /// No description provided for @rafiqHomeTimelySleepBadge.
  ///
  /// In ar, this message translates to:
  /// **'قبل المنام'**
  String get rafiqHomeTimelySleepBadge;

  /// No description provided for @rafiqHomeTimelyMiddayTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار وتسابيح الظهيرة'**
  String get rafiqHomeTimelyMiddayTitle;

  /// No description provided for @rafiqHomeTimelyMiddaySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'ألا بذكر الله تطمئن القلوب — افتح باقة الأذكار'**
  String get rafiqHomeTimelyMiddaySubtitle;

  /// No description provided for @rafiqHomeTimelyMiddayBadge.
  ///
  /// In ar, this message translates to:
  /// **'ذكر مستمر'**
  String get rafiqHomeTimelyMiddayBadge;

  /// No description provided for @galleryCategoryPhotos.
  ///
  /// In ar, this message translates to:
  /// **'الصور'**
  String get galleryCategoryPhotos;

  /// No description provided for @galleryCategoryVideos.
  ///
  /// In ar, this message translates to:
  /// **'الفيديوهات'**
  String get galleryCategoryVideos;

  /// No description provided for @galleryCategoryAlbums.
  ///
  /// In ar, this message translates to:
  /// **'الألبومات'**
  String get galleryCategoryAlbums;

  /// No description provided for @galleryCategoryFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get galleryCategoryFavorites;

  /// No description provided for @galleryCategoryScreenshots.
  ///
  /// In ar, this message translates to:
  /// **'لقطات الشاشة'**
  String get galleryCategoryScreenshots;

  /// No description provided for @galleryCategoryThalabEdits.
  ///
  /// In ar, this message translates to:
  /// **'تعديلات الثعلب'**
  String get galleryCategoryThalabEdits;

  /// No description provided for @galleryFavRemovedCount.
  ///
  /// In ar, this message translates to:
  /// **'أُزيل {count} من المفضلة'**
  String galleryFavRemovedCount(int count);

  /// No description provided for @galleryFavAddedCount.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف {count} إلى المفضلة'**
  String galleryFavAddedCount(int count);

  /// No description provided for @gallerySharePreparing.
  ///
  /// In ar, this message translates to:
  /// **'جاري تجهيز الملفات للمشاركة...'**
  String get gallerySharePreparing;

  /// No description provided for @galleryPdfMaxImages.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأقصى {count} صورة في ملف PDF واحد، قلّل التحديد وأعد المحاولة'**
  String galleryPdfMaxImages(int count);

  /// No description provided for @galleryPdfSavedTo.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ ملف PDF في: {path}'**
  String galleryPdfSavedTo(String path);

  /// No description provided for @galleryPdfSavedAppFolder.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ ملف PDF في مجلد التطبيق — اضغط \"مشاركة\" لحفظه في مكان تاني'**
  String get galleryPdfSavedAppFolder;

  /// No description provided for @galleryPdfCreateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إنشاء ملف PDF: {error}'**
  String galleryPdfCreateFailed(String error);

  /// No description provided for @gallerySelectionClear.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التحديد'**
  String get gallerySelectionClear;

  /// No description provided for @gallerySelectedCount.
  ///
  /// In ar, this message translates to:
  /// **'محدد ({count})'**
  String gallerySelectedCount(int count);

  /// No description provided for @gallerySelectAll.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الكل'**
  String get gallerySelectAll;

  /// No description provided for @galleryDeselectAll.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء تحديد الكل'**
  String get galleryDeselectAll;

  /// No description provided for @galleryConvertToPdf.
  ///
  /// In ar, this message translates to:
  /// **'تحويل إلى PDF'**
  String get galleryConvertToPdf;

  /// No description provided for @galleryShareSelected.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة المحدد'**
  String get galleryShareSelected;

  /// No description provided for @galleryDeleteSelected.
  ///
  /// In ar, this message translates to:
  /// **'حذف المحدد'**
  String get galleryDeleteSelected;

  /// No description provided for @gallerySmartTitle.
  ///
  /// In ar, this message translates to:
  /// **'المعرض الذكي'**
  String get gallerySmartTitle;

  /// No description provided for @galleryMenuSelect.
  ///
  /// In ar, this message translates to:
  /// **'تحديد'**
  String get galleryMenuSelect;

  /// No description provided for @galleryMenuThumbSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم المصغّرات ({count})'**
  String galleryMenuThumbSize(int count);

  /// No description provided for @galleryMenuRefresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث المعرض'**
  String get galleryMenuRefresh;

  /// No description provided for @galleryLimitedAccess.
  ///
  /// In ar, this message translates to:
  /// **'الوصول للوسائط محدود — بعض صورك غير ظاهرة.'**
  String get galleryLimitedAccess;

  /// No description provided for @galleryManageAccess.
  ///
  /// In ar, this message translates to:
  /// **'إدارة'**
  String get galleryManageAccess;

  /// No description provided for @galleryStatVideo.
  ///
  /// In ar, this message translates to:
  /// **'الفيديو'**
  String get galleryStatVideo;

  /// No description provided for @galleryEmptyScreenshots.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد لقطات شاشة ضمن الوسائط المحمّلة'**
  String get galleryEmptyScreenshots;

  /// No description provided for @galleryEmptyThalabEdits.
  ///
  /// In ar, this message translates to:
  /// **'ستظهر هنا الصور والفيديوهات التي تعدّلها بالثعلب'**
  String get galleryEmptyThalabEdits;

  /// No description provided for @galleryEmptyFavorites.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد صور أو فيديوهات في المفضلة بعد 💛\nاضغط النجمة داخل أي صورة لإضافتها'**
  String get galleryEmptyFavorites;

  /// No description provided for @galleryEmptySection.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد وسائط في هذا القسم'**
  String get galleryEmptySection;

  /// No description provided for @galleryPermissionTitle.
  ///
  /// In ar, this message translates to:
  /// **'السماح بالوصول إلى الصور والفيديوهات'**
  String get galleryPermissionTitle;

  /// No description provided for @galleryPermissionBody.
  ///
  /// In ar, this message translates to:
  /// **'لعرض صورك وفيديوهاتك وتنظيم الألبومات وتحريرها مباشرة داخل تطبيق الثعلب، يرجى منح صلاحية الوصول للوسائط.'**
  String get galleryPermissionBody;

  /// No description provided for @galleryPermissionGrant.
  ///
  /// In ar, this message translates to:
  /// **'منح الصلاحية الآن'**
  String get galleryPermissionGrant;

  /// No description provided for @galleryAllMedia.
  ///
  /// In ar, this message translates to:
  /// **'كل الوسائط'**
  String get galleryAllMedia;

  /// No description provided for @galleryItemCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{فارغ} =1{عنصر واحد} =2{عنصران} few{{count} عناصر} many{{count} عنصراً} other{{count} عنصراً}}'**
  String galleryItemCount(int count);

  /// No description provided for @galleryWeekdayMonday.
  ///
  /// In ar, this message translates to:
  /// **'الاثنين'**
  String get galleryWeekdayMonday;

  /// No description provided for @galleryViewerDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف من الجهاز؟'**
  String get galleryViewerDeleteTitle;

  /// No description provided for @galleryViewerDeleteVideoBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم حذف هذا الفيديو نهائيًا من جهازك.'**
  String get galleryViewerDeleteVideoBody;

  /// No description provided for @galleryViewerDeletePhotoBody.
  ///
  /// In ar, this message translates to:
  /// **'سيتم حذف هذه الصورة نهائيًا من جهازك.'**
  String get galleryViewerDeletePhotoBody;

  /// No description provided for @galleryViewerDeleteFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم حذف الملف'**
  String get galleryViewerDeleteFailed;

  /// No description provided for @galleryViewerSlideshowRunning.
  ///
  /// In ar, this message translates to:
  /// **'عرض الشرائح يعمل — اضغط على الشاشة للإيقاف'**
  String get galleryViewerSlideshowRunning;

  /// No description provided for @galleryViewerUseAsFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الخيار'**
  String get galleryViewerUseAsFailed;

  /// No description provided for @galleryViewerOpenWithFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الملف'**
  String get galleryViewerOpenWithFailed;

  /// No description provided for @galleryViewerPdfCreating.
  ///
  /// In ar, this message translates to:
  /// **'جاري إنشاء ملف PDF...'**
  String get galleryViewerPdfCreating;

  /// No description provided for @galleryViewerPdfReadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر قراءة الصورة'**
  String get galleryViewerPdfReadFailed;

  /// No description provided for @galleryViewerPdfSavedTo.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الـ PDF في: {path}'**
  String galleryViewerPdfSavedTo(String path);

  /// No description provided for @galleryViewerPdfSavedAppFolder.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الـ PDF في مجلد التطبيق — اضغط \"مشاركة\" لحفظه في مكان تاني'**
  String get galleryViewerPdfSavedAppFolder;

  /// No description provided for @galleryViewerPdfCreateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إنشاء الـ PDF: {error}'**
  String galleryViewerPdfCreateFailed(String error);

  /// No description provided for @galleryViewerPickAlbum.
  ///
  /// In ar, this message translates to:
  /// **'اختر الألبوم'**
  String get galleryViewerPickAlbum;

  /// No description provided for @galleryViewerNewAlbum.
  ///
  /// In ar, this message translates to:
  /// **'ألبوم جديد'**
  String get galleryViewerNewAlbum;

  /// No description provided for @galleryViewerNewAlbumName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الألبوم الجديد'**
  String get galleryViewerNewAlbumName;

  /// No description provided for @galleryViewerNewAlbumHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: رحلة الصيف'**
  String get galleryViewerNewAlbumHint;

  /// No description provided for @galleryViewerCreate.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء'**
  String get galleryViewerCreate;

  /// No description provided for @galleryViewerMoving.
  ///
  /// In ar, this message translates to:
  /// **'جاري النقل...'**
  String get galleryViewerMoving;

  /// No description provided for @galleryViewerCopying.
  ///
  /// In ar, this message translates to:
  /// **'جاري النسخ...'**
  String get galleryViewerCopying;

  /// No description provided for @galleryViewerTransferFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إتمام العملية'**
  String get galleryViewerTransferFailed;

  /// No description provided for @galleryViewerMovedTo.
  ///
  /// In ar, this message translates to:
  /// **'تم النقل إلى \"{name}\"'**
  String galleryViewerMovedTo(String name);

  /// No description provided for @galleryViewerCopiedOriginalKept.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ، لكن لم يُحذف الأصل (لم تُمنح الموافقة)'**
  String get galleryViewerCopiedOriginalKept;

  /// No description provided for @galleryViewerCopiedTo.
  ///
  /// In ar, this message translates to:
  /// **'تم النسخ إلى \"{name}\"'**
  String galleryViewerCopiedTo(String name);

  /// No description provided for @galleryViewerFileNameCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ اسم الملف'**
  String get galleryViewerFileNameCopied;

  /// No description provided for @galleryViewerCopyToAlbum.
  ///
  /// In ar, this message translates to:
  /// **'نسخ إلى ألبوم'**
  String get galleryViewerCopyToAlbum;

  /// No description provided for @galleryViewerMoveToAlbum.
  ///
  /// In ar, this message translates to:
  /// **'نقل إلى ألبوم'**
  String get galleryViewerMoveToAlbum;

  /// No description provided for @galleryViewerUseAs.
  ///
  /// In ar, this message translates to:
  /// **'استخدام كخلفية / صورة جهة اتصال'**
  String get galleryViewerUseAs;

  /// No description provided for @galleryViewerSlideshow.
  ///
  /// In ar, this message translates to:
  /// **'عرض الشرائح'**
  String get galleryViewerSlideshow;

  /// No description provided for @galleryViewerOpenWith.
  ///
  /// In ar, this message translates to:
  /// **'فتح بواسطة تطبيق آخر'**
  String get galleryViewerOpenWith;

  /// No description provided for @galleryViewerCopyFileName.
  ///
  /// In ar, this message translates to:
  /// **'نسخ اسم الملف'**
  String get galleryViewerCopyFileName;

  /// No description provided for @galleryViewerSeekSeconds.
  ///
  /// In ar, this message translates to:
  /// **'{seconds} ث'**
  String galleryViewerSeekSeconds(String seconds);

  /// No description provided for @galleryViewerVideoPlayFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تشغيل هذا الفيديو'**
  String get galleryViewerVideoPlayFailed;

  /// No description provided for @galleryViewerPortraitView.
  ///
  /// In ar, this message translates to:
  /// **'عرض عمودي'**
  String get galleryViewerPortraitView;

  /// No description provided for @galleryViewerRotateScreen.
  ///
  /// In ar, this message translates to:
  /// **'تدوير الشاشة'**
  String get galleryViewerRotateScreen;

  /// No description provided for @galleryViewerPlaybackOptions.
  ///
  /// In ar, this message translates to:
  /// **'خيارات التشغيل'**
  String get galleryViewerPlaybackOptions;

  /// No description provided for @galleryViewerPrevious.
  ///
  /// In ar, this message translates to:
  /// **'السابق'**
  String get galleryViewerPrevious;

  /// No description provided for @galleryViewerRewind10.
  ///
  /// In ar, this message translates to:
  /// **'رجوع 10 ثوانٍ'**
  String get galleryViewerRewind10;

  /// No description provided for @galleryViewerForward10.
  ///
  /// In ar, this message translates to:
  /// **'تقدّم 10 ثوانٍ'**
  String get galleryViewerForward10;

  /// No description provided for @galleryViewerPlaybackSpeed.
  ///
  /// In ar, this message translates to:
  /// **'سرعة التشغيل'**
  String get galleryViewerPlaybackSpeed;

  /// No description provided for @galleryViewerLoopVideo.
  ///
  /// In ar, this message translates to:
  /// **'تكرار الفيديو'**
  String get galleryViewerLoopVideo;

  /// No description provided for @galleryViewerFillScreen.
  ///
  /// In ar, this message translates to:
  /// **'ملء الشاشة (قص الأطراف الزائدة)'**
  String get galleryViewerFillScreen;

  /// No description provided for @galleryViewerTouchLock.
  ///
  /// In ar, this message translates to:
  /// **'قفل اللمس'**
  String get galleryViewerTouchLock;

  /// No description provided for @musicRadioTitle.
  ///
  /// In ar, this message translates to:
  /// **'محطة مكتبتي'**
  String get musicRadioTitle;

  /// No description provided for @musicRadioEntrySub.
  ///
  /// In ar, this message translates to:
  /// **'طابور مولّد بقواعد معلنة من مكتبتك'**
  String get musicRadioEntrySub;

  /// No description provided for @musicRadioIntro.
  ///
  /// In ar, this message translates to:
  /// **'قواعد صريحة من مكتبتك وإحصاء استماعك على جهازك فقط — لا توصيات سحابية ولا «ذكاء» مخفي. اختر وضعًا وسترى قاعدته وطابوره قبل التشغيل.'**
  String get musicRadioIntro;

  /// No description provided for @musicRadioModeRediscover.
  ///
  /// In ar, this message translates to:
  /// **'لم أسمعه منذ زمن'**
  String get musicRadioModeRediscover;

  /// No description provided for @musicRadioModeFavorites.
  ///
  /// In ar, this message translates to:
  /// **'مفضلتي'**
  String get musicRadioModeFavorites;

  /// No description provided for @musicRadioModeRecentlyAdded.
  ///
  /// In ar, this message translates to:
  /// **'أحدث ما أُضيف'**
  String get musicRadioModeRecentlyAdded;

  /// No description provided for @musicRadioModeUnplayed.
  ///
  /// In ar, this message translates to:
  /// **'لم أسمعه قط'**
  String get musicRadioModeUnplayed;

  /// No description provided for @musicRadioModeMostPlayed.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر استماعًا'**
  String get musicRadioModeMostPlayed;

  /// No description provided for @musicRadioRuleRediscover.
  ///
  /// In ar, this message translates to:
  /// **'مقاطع حُسبت لها استماعة، وآخرها منذ أكثر من ٣٠ يومًا أو قبل بدء تسجيل الوقت، وليست في «آخر ما استمعت إليه». الأقدم استماعًا أولًا.'**
  String get musicRadioRuleRediscover;

  /// No description provided for @musicRadioRuleFavorites.
  ///
  /// In ar, this message translates to:
  /// **'مفضلتك فقط، الأكثر استماعًا أولًا.'**
  String get musicRadioRuleFavorites;

  /// No description provided for @musicRadioRuleRecentlyAdded.
  ///
  /// In ar, this message translates to:
  /// **'كل مكتبتك، الأحدث إضافة أولًا.'**
  String get musicRadioRuleRecentlyAdded;

  /// No description provided for @musicRadioRuleUnplayed.
  ///
  /// In ar, this message translates to:
  /// **'لا استماعة محسوبة ولا وقت استماع متراكم إطلاقًا، الأقدم إضافة أولًا.'**
  String get musicRadioRuleUnplayed;

  /// No description provided for @musicRadioRuleMostPlayed.
  ///
  /// In ar, this message translates to:
  /// **'مقاطع حُسبت لها استماعة، الأكثر عدًّا ثم الأطول وقت استماع أولًا.'**
  String get musicRadioRuleMostPlayed;

  /// No description provided for @musicRadioQueueCount.
  ///
  /// In ar, this message translates to:
  /// **'{shown} من {eligible} مطابقة للقاعدة'**
  String musicRadioQueueCount(int shown, int eligible);

  /// No description provided for @musicRadioShuffle.
  ///
  /// In ar, this message translates to:
  /// **'خلط الترتيب'**
  String get musicRadioShuffle;

  /// No description provided for @musicRadioShuffleHonesty.
  ///
  /// In ar, this message translates to:
  /// **'الخلط يعيد ترتيب نفس المقاطع المختارة بالقاعدة فقط — لا يضيف مقاطع من خارجها ولا يحذف منها، والتشغيل يتبع الترتيب المعروض نفسه.'**
  String get musicRadioShuffleHonesty;

  /// No description provided for @musicRadioRegenerate.
  ///
  /// In ar, this message translates to:
  /// **'إعادة التوليد'**
  String get musicRadioRegenerate;

  /// No description provided for @musicRadioPlayQueue.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل المحطة'**
  String get musicRadioPlayQueue;

  /// No description provided for @musicRadioEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا مقاطع تطابق هذه القاعدة بعد'**
  String get musicRadioEmptyTitle;

  /// No description provided for @musicRadioEmptySub.
  ///
  /// In ar, this message translates to:
  /// **'جرّب وضعًا آخر؛ كلما استمعت وأضفت إلى المفضلة امتلأت المحطة من مكتبتك نفسها.'**
  String get musicRadioEmptySub;

  /// No description provided for @musicRadioSearchResults.
  ///
  /// In ar, this message translates to:
  /// **'نتائج البحث داخل المحطة: {count}'**
  String musicRadioSearchResults(int count);

  /// No description provided for @musicRadioSearchEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا نتائج لبحثك داخل هذه المحطة'**
  String get musicRadioSearchEmpty;

  /// No description provided for @musicRadioSaveStation.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كمحطة'**
  String get musicRadioSaveStation;

  /// No description provided for @musicRadioStationNameHint.
  ///
  /// In ar, this message translates to:
  /// **'اسم المحطة'**
  String get musicRadioStationNameHint;

  /// No description provided for @musicRadioStationSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت المحطة «{name}» — قاعدة تُعاد توليدها من مكتبتك، لا قائمة مجمّدة'**
  String musicRadioStationSaved(String name);

  /// No description provided for @musicRadioStationNameTaken.
  ///
  /// In ar, this message translates to:
  /// **'الاسم مستخدم بالفعل'**
  String get musicRadioStationNameTaken;

  /// No description provided for @musicRadioStationCapReached.
  ///
  /// In ar, this message translates to:
  /// **'بلغتَ حد المحطات المحفوظة — احذف محطة أولًا'**
  String get musicRadioStationCapReached;

  /// No description provided for @musicRadioSavedStations.
  ///
  /// In ar, this message translates to:
  /// **'محطاتي المحفوظة'**
  String get musicRadioSavedStations;

  /// No description provided for @musicRadioOrderShuffled.
  ///
  /// In ar, this message translates to:
  /// **'بترتيب مخلوط'**
  String get musicRadioOrderShuffled;

  /// No description provided for @musicRadioOrderRule.
  ///
  /// In ar, this message translates to:
  /// **'بترتيب القاعدة'**
  String get musicRadioOrderRule;

  /// No description provided for @musicRadioStationRule.
  ///
  /// In ar, this message translates to:
  /// **'{mode} • {order}'**
  String musicRadioStationRule(String mode, String order);

  /// No description provided for @musicRadioDeleteStation.
  ///
  /// In ar, this message translates to:
  /// **'حذف المحطة {name}'**
  String musicRadioDeleteStation(String name);

  /// No description provided for @musicRadioStationDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذفت المحطة «{name}»'**
  String musicRadioStationDeleted(String name);

  /// No description provided for @musicRadioFavAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة «{title}» إلى المفضلة'**
  String musicRadioFavAdd(String title);

  /// No description provided for @musicRadioFavRemove.
  ///
  /// In ar, this message translates to:
  /// **'إزالة «{title}» من المفضلة'**
  String musicRadioFavRemove(String title);

  /// No description provided for @musicRadioTrackSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{title}، {reason}'**
  String musicRadioTrackSemantics(String title, String reason);

  /// No description provided for @musicRadioReasonLastPlayed.
  ///
  /// In ar, this message translates to:
  /// **'آخر استماعة محسوبة: {when}'**
  String musicRadioReasonLastPlayed(String when);

  /// No description provided for @musicRadioReasonNoTime.
  ///
  /// In ar, this message translates to:
  /// **'سُمع قبل بدء تسجيل وقت آخر استماعة'**
  String get musicRadioReasonNoTime;

  /// No description provided for @musicRadioReasonAdded.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف: {when}'**
  String musicRadioReasonAdded(String when);

  /// No description provided for @musicRadioReasonUnplayed.
  ///
  /// In ar, this message translates to:
  /// **'لم تُحسب له استماعة بعد'**
  String get musicRadioReasonUnplayed;

  /// No description provided for @moreToolLibraryRadioTitle.
  ///
  /// In ar, this message translates to:
  /// **'محطة مكتبتي'**
  String get moreToolLibraryRadioTitle;

  /// No description provided for @moreToolLibraryRadioSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'طابور مولّد بقواعد من صوتياتك'**
  String get moreToolLibraryRadioSubtitle;

  /// No description provided for @musicRadioModeArtist.
  ///
  /// In ar, this message translates to:
  /// **'فنان واحد'**
  String get musicRadioModeArtist;

  /// No description provided for @musicRadioRuleArtist.
  ///
  /// In ar, this message translates to:
  /// **'مقاطع «{artist}» فقط، الأكثر استماعًا أولًا.'**
  String musicRadioRuleArtist(String artist);

  /// No description provided for @musicRadioPickArtist.
  ///
  /// In ar, this message translates to:
  /// **'اختر فنانًا من مكتبتك لتوليد طابوره.'**
  String get musicRadioPickArtist;

  /// No description provided for @musicRadioArtistCount.
  ///
  /// In ar, this message translates to:
  /// **'{artist} ({count})'**
  String musicRadioArtistCount(String artist, int count);

  /// No description provided for @notifDefaultName.
  ///
  /// In ar, this message translates to:
  /// **'صديقي'**
  String get notifDefaultName;

  /// No description provided for @notifMuezzinDefaultName.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه النظام الافتراضي'**
  String get notifMuezzinDefaultName;

  /// No description provided for @notifMuezzinDefaultNote.
  ///
  /// In ar, this message translates to:
  /// **'نغمة إشعار قياسية'**
  String get notifMuezzinDefaultNote;

  /// No description provided for @notifHijriTasuaaAshura.
  ///
  /// In ar, this message translates to:
  /// **'تاسوعاء وعاشوراء'**
  String get notifHijriTasuaaAshura;

  /// No description provided for @notifHijriAshuraDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم عاشوراء المبارك'**
  String get notifHijriAshuraDay;

  /// No description provided for @notifHijriLastTenStart.
  ///
  /// In ar, this message translates to:
  /// **'بداية العشر الأواخر من رمضان'**
  String get notifHijriLastTenStart;

  /// No description provided for @notifHijriTarwiyah.
  ///
  /// In ar, this message translates to:
  /// **'يوم التروية'**
  String get notifHijriTarwiyah;

  /// No description provided for @notifHijriArafahFull.
  ///
  /// In ar, this message translates to:
  /// **'يوم عرفة المبارك (صيامه يكفّر سنتين)'**
  String get notifHijriArafahFull;

  /// No description provided for @notifHijriWhiteDaysFull.
  ///
  /// In ar, this message translates to:
  /// **'الأيام البيض (13–15 من الشهر الهجري)'**
  String get notifHijriWhiteDaysFull;

  /// No description provided for @notifChannelRafiqName.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات رفيق الإيمانية'**
  String get notifChannelRafiqName;

  /// No description provided for @notifChannelRafiqDesc.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات الأذان والأذكار والمناسبات'**
  String get notifChannelRafiqDesc;

  /// No description provided for @notifTestTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفيق — الواحة الإيمانية'**
  String get notifTestTitle;

  /// No description provided for @notifTestBody.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}، إشعارات رفيق تعمل الآن.'**
  String notifTestBody(String name);

  /// No description provided for @notifTestAdhanTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجربة الأذان المجدول'**
  String get notifTestAdhanTitle;

  /// No description provided for @notifTestAdhanBody.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}، الأذان يعمل بنظام الثعلب الجديد.'**
  String notifTestAdhanBody(String name);

  /// No description provided for @notifTestPluginTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختبار الإشعار المجدول'**
  String get notifTestPluginTitle;

  /// No description provided for @notifTestPluginBody.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}، جدولة المكتبة تعمل.'**
  String notifTestPluginBody(String name);

  /// No description provided for @notifBeforePrayerTitle.
  ///
  /// In ar, this message translates to:
  /// **'اقتربت صلاة {prayer} يا {name}'**
  String notifBeforePrayerTitle(String prayer, String name);

  /// No description provided for @notifBeforePrayerBody.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {minutes} دقيقة على أذان {prayer} — استعد للوضوء والصلاة.'**
  String notifBeforePrayerBody(int minutes, String prayer);

  /// No description provided for @notifAdhanTitle.
  ///
  /// In ar, this message translates to:
  /// **'حان الآن موعد أذان {prayer}{note}'**
  String notifAdhanTitle(String prayer, String note);

  /// No description provided for @notifFajrNote.
  ///
  /// In ar, this message translates to:
  /// **' • الصلاة خير من النوم'**
  String get notifFajrNote;

  /// No description provided for @notifAdhanBody.
  ///
  /// In ar, this message translates to:
  /// **'أقم صلاتك يا {name} ({muezzin})'**
  String notifAdhanBody(String name, String muezzin);

  /// No description provided for @notifIqamaTitle.
  ///
  /// In ar, this message translates to:
  /// **'حان موعد إقامة صلاة {prayer}'**
  String notifIqamaTitle(String prayer);

  /// No description provided for @notifIqamaBody.
  ///
  /// In ar, this message translates to:
  /// **'أقم صلاتك يا {name} — سوِّ الصفوف وتقبّل الله طاعتك.'**
  String notifIqamaBody(String name);

  /// No description provided for @notifChannelPrayersName.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت الصلاة - رفيق'**
  String get notifChannelPrayersName;

  /// No description provided for @notifMorningTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصباح يا {name}'**
  String notifMorningTitle(String name);

  /// No description provided for @notifMorningBody.
  ///
  /// In ar, this message translates to:
  /// **'حصّن يومك بذكر الله — افتح وِرد الصباح في رفيق'**
  String get notifMorningBody;

  /// No description provided for @notifEveningTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار المساء يا {name}'**
  String notifEveningTitle(String name);

  /// No description provided for @notifEveningBody.
  ///
  /// In ar, this message translates to:
  /// **'أمسينا وأمسى الملك لله — موعد أذكار المساء الآن'**
  String get notifEveningBody;

  /// No description provided for @notifSleepTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار النوم يا {name}'**
  String notifSleepTitle(String name);

  /// No description provided for @notifSleepBody.
  ///
  /// In ar, this message translates to:
  /// **'اختم يومك بأذكار النوم وسورة الملك'**
  String get notifSleepBody;

  /// No description provided for @notifWirdTitle.
  ///
  /// In ar, this message translates to:
  /// **'وِردك القرآني اليومي يا {name}'**
  String notifWirdTitle(String name);

  /// No description provided for @notifWirdBody.
  ///
  /// In ar, this message translates to:
  /// **'لا تهجر القرآن اليوم — تابع تقدمك في الختمة'**
  String get notifWirdBody;

  /// No description provided for @notifHijriTimingTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'تبدأ المناسبة غداً'**
  String get notifHijriTimingTomorrow;

  /// No description provided for @notifHijriTimingToday.
  ///
  /// In ar, this message translates to:
  /// **'اغتنم فضل اليوم'**
  String get notifHijriTimingToday;

  /// No description provided for @notifHijriOccasionTitle.
  ///
  /// In ar, this message translates to:
  /// **'مناسبة إسلامية: {label}'**
  String notifHijriOccasionTitle(String label);

  /// No description provided for @notifHijriBody.
  ///
  /// In ar, this message translates to:
  /// **'تذكير من تقويم الثعلب الهجري يا {name} — {timing}.'**
  String notifHijriBody(String name, String timing);

  /// No description provided for @notifChannelEventsName.
  ///
  /// In ar, this message translates to:
  /// **'المناسبات الهجرية - رفيق'**
  String get notifChannelEventsName;

  /// No description provided for @notifChannelAzkarName.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار اليومية - رفيق'**
  String get notifChannelAzkarName;

  /// No description provided for @notifChannelAzkarDesc.
  ///
  /// In ar, this message translates to:
  /// **'تذكير بأذكار الصباح والمساء والورد'**
  String get notifChannelAzkarDesc;

  /// No description provided for @musicPlayNext.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل بعد الحالي'**
  String get musicPlayNext;

  /// No description provided for @musicAddToQueueEnd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة لنهاية الطابور'**
  String get musicAddToQueueEnd;

  /// No description provided for @musicRemoveFromFavorites.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المفضلة'**
  String get musicRemoveFromFavorites;

  /// No description provided for @musicAddToFavorites.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للمفضلة'**
  String get musicAddToFavorites;

  /// No description provided for @musicTrackRename.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تسمية'**
  String get musicTrackRename;

  /// No description provided for @musicSaveCopyToRecordings.
  ///
  /// In ar, this message translates to:
  /// **'حفظ نسخة في Music/Thalab Recordings'**
  String get musicSaveCopyToRecordings;

  /// No description provided for @musicSavedCheck.
  ///
  /// In ar, this message translates to:
  /// **'تم الحفظ ✓'**
  String get musicSavedCheck;

  /// No description provided for @musicSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر الحفظ'**
  String get musicSaveFailed;

  /// No description provided for @musicTrackDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل المقطع'**
  String get musicTrackDetails;

  /// No description provided for @musicDeleteFromDevice.
  ///
  /// In ar, this message translates to:
  /// **'حذف من الجهاز'**
  String get musicDeleteFromDevice;

  /// No description provided for @musicRenameNote.
  ///
  /// In ar, this message translates to:
  /// **'الاسم يتغير داخل الثعلب فقط، ولا يمس الملف الأصلي.'**
  String get musicRenameNote;

  /// No description provided for @musicOriginalName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الأصلي'**
  String get musicOriginalName;

  /// No description provided for @musicDeleteTrackTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف المقطع؟'**
  String get musicDeleteTrackTitle;

  /// No description provided for @musicDeleteTracksTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف {count} مقاطع؟'**
  String musicDeleteTracksTitle(int count);

  /// No description provided for @musicDeleteTrackBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف \"{name}\" من جهازك نهائياً.'**
  String musicDeleteTrackBody(String name);

  /// No description provided for @musicDeleteTracksBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُحذف المقاطع المحددة من جهازك نهائياً.'**
  String get musicDeleteTracksBody;

  /// No description provided for @musicDeletedCount.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف {count} ✓'**
  String musicDeletedCount(int count);

  /// No description provided for @musicDeleteFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم الحذف (ربما رفضت الإذن)'**
  String get musicDeleteFailed;

  /// No description provided for @musicInfoName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get musicInfoName;

  /// No description provided for @musicInfoDuration.
  ///
  /// In ar, this message translates to:
  /// **'المدة'**
  String get musicInfoDuration;

  /// No description provided for @musicInfoSize.
  ///
  /// In ar, this message translates to:
  /// **'الحجم'**
  String get musicInfoSize;

  /// No description provided for @musicInfoFolder.
  ///
  /// In ar, this message translates to:
  /// **'المجلد'**
  String get musicInfoFolder;

  /// No description provided for @musicInfoSource.
  ///
  /// In ar, this message translates to:
  /// **'المصدر'**
  String get musicInfoSource;

  /// No description provided for @musicSourceDevice.
  ///
  /// In ar, this message translates to:
  /// **'مكتبة الجهاز'**
  String get musicSourceDevice;

  /// No description provided for @musicSourceRecording.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الثعلب'**
  String get musicSourceRecording;

  /// No description provided for @musicSourceVideo.
  ///
  /// In ar, this message translates to:
  /// **'مستخرج من فيديو'**
  String get musicSourceVideo;

  /// No description provided for @musicInfoAdded.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف في'**
  String get musicInfoAdded;

  /// No description provided for @musicInfoLocation.
  ///
  /// In ar, this message translates to:
  /// **'المكان'**
  String get musicInfoLocation;

  /// No description provided for @musicSleepTimer.
  ///
  /// In ar, this message translates to:
  /// **'مؤقّت النوم'**
  String get musicSleepTimer;

  /// No description provided for @musicSleepTimerNote.
  ///
  /// In ar, this message translates to:
  /// **'يتوقف التشغيل بهدوء مع خفوت تدريجي في آخر 20 ثانية'**
  String get musicSleepTimerNote;

  /// No description provided for @musicMinutesCount.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String musicMinutesCount(int minutes);

  /// No description provided for @musicUntilTrackEnd.
  ///
  /// In ar, this message translates to:
  /// **'حتى نهاية المقطع'**
  String get musicUntilTrackEnd;

  /// No description provided for @musicStopSleepTimer.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف المؤقّت الحالي'**
  String get musicStopSleepTimer;

  /// No description provided for @musicRelaxTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع التركيز والاسترخاء'**
  String get musicRelaxTitle;

  /// No description provided for @musicRelaxNote.
  ///
  /// In ar, this message translates to:
  /// **'يبدأ تشغيل صوتياتك مع مؤقّت يوقفها بهدوء:'**
  String get musicRelaxNote;

  /// No description provided for @musicPresetFocusLabel.
  ///
  /// In ar, this message translates to:
  /// **'جلسة تركيز (25 د)'**
  String get musicPresetFocusLabel;

  /// No description provided for @musicPresetFocus.
  ///
  /// In ar, this message translates to:
  /// **'جلسة تركيز'**
  String get musicPresetFocus;

  /// No description provided for @musicPresetSleepLabel.
  ///
  /// In ar, this message translates to:
  /// **'استماع قبل النوم (30 د)'**
  String get musicPresetSleepLabel;

  /// No description provided for @musicPresetSleep.
  ///
  /// In ar, this message translates to:
  /// **'استماع قبل النوم'**
  String get musicPresetSleep;

  /// No description provided for @musicPresetReadingLabel.
  ///
  /// In ar, this message translates to:
  /// **'قراءة هادئة (45 د)'**
  String get musicPresetReadingLabel;

  /// No description provided for @musicPresetReading.
  ///
  /// In ar, this message translates to:
  /// **'قراءة هادئة'**
  String get musicPresetReading;

  /// No description provided for @musicShuffleContinuous.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل عشوائي مستمر'**
  String get musicShuffleContinuous;

  /// No description provided for @musicQueueTitle.
  ///
  /// In ar, this message translates to:
  /// **'قائمة التشغيل الحالية ({count})'**
  String musicQueueTitle(int count);

  /// No description provided for @musicClearRest.
  ///
  /// In ar, this message translates to:
  /// **'مسح الباقي'**
  String get musicClearRest;

  /// No description provided for @musicQueueHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب المقبض لإعادة الترتيب، وإضغط على مقطع للقفز إليه.'**
  String get musicQueueHint;

  /// No description provided for @musicQueueEmpty.
  ///
  /// In ar, this message translates to:
  /// **'الطابور فارغ'**
  String get musicQueueEmpty;

  /// No description provided for @musicRemoveFromQueue.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من قائمة التشغيل'**
  String get musicRemoveFromQueue;

  /// No description provided for @musicNothingPlaying.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد مقطع قيد التشغيل'**
  String get musicNothingPlaying;

  /// No description provided for @musicNowPlaying.
  ///
  /// In ar, this message translates to:
  /// **'قيد التشغيل'**
  String get musicNowPlaying;

  /// No description provided for @musicTrackInfoTooltip.
  ///
  /// In ar, this message translates to:
  /// **'معلومات المقطع'**
  String get musicTrackInfoTooltip;

  /// No description provided for @musicSleepAtTrackEnd.
  ///
  /// In ar, this message translates to:
  /// **'سيتوقف عند نهاية المقطع'**
  String get musicSleepAtTrackEnd;

  /// No description provided for @musicShuffleTooltip.
  ///
  /// In ar, this message translates to:
  /// **'التشغيل العشوائي'**
  String get musicShuffleTooltip;

  /// No description provided for @musicPreviousTrack.
  ///
  /// In ar, this message translates to:
  /// **'المقطع السابق'**
  String get musicPreviousTrack;

  /// No description provided for @musicNextTrack.
  ///
  /// In ar, this message translates to:
  /// **'المقطع التالي'**
  String get musicNextTrack;

  /// No description provided for @musicRepeatTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تكرار التشغيل'**
  String get musicRepeatTooltip;

  /// No description provided for @musicBack10.
  ///
  /// In ar, this message translates to:
  /// **'رجوع 10 ثوانٍ'**
  String get musicBack10;

  /// No description provided for @musicSpeedTooltip.
  ///
  /// In ar, this message translates to:
  /// **'السرعة'**
  String get musicSpeedTooltip;

  /// No description provided for @musicQueueTooltip.
  ///
  /// In ar, this message translates to:
  /// **'الطابور'**
  String get musicQueueTooltip;

  /// No description provided for @musicForward10.
  ///
  /// In ar, this message translates to:
  /// **'تقدّم 10 ثوانٍ'**
  String get musicForward10;

  /// No description provided for @musicAudioTitleCount.
  ///
  /// In ar, this message translates to:
  /// **'الصوتيات ({count})'**
  String musicAudioTitleCount(int count);

  /// No description provided for @musicSortTooltip.
  ///
  /// In ar, this message translates to:
  /// **'ترتيب'**
  String get musicSortTooltip;

  /// No description provided for @musicSortNewest.
  ///
  /// In ar, this message translates to:
  /// **'الأحدث إضافة'**
  String get musicSortNewest;

  /// No description provided for @musicSortOldest.
  ///
  /// In ar, this message translates to:
  /// **'الأقدم إضافة'**
  String get musicSortOldest;

  /// No description provided for @musicSortName.
  ///
  /// In ar, this message translates to:
  /// **'أبجدياً (أ - ي)'**
  String get musicSortName;

  /// No description provided for @musicSortLongest.
  ///
  /// In ar, this message translates to:
  /// **'الأطول مدة'**
  String get musicSortLongest;

  /// No description provided for @musicSortShortest.
  ///
  /// In ar, this message translates to:
  /// **'الأقصر مدة'**
  String get musicSortShortest;

  /// No description provided for @musicSortMostPlayed.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر استماعاً'**
  String get musicSortMostPlayed;

  /// No description provided for @musicRefreshLibrary.
  ///
  /// In ar, this message translates to:
  /// **'تحديث المكتبة'**
  String get musicRefreshLibrary;

  /// No description provided for @musicClearSelection.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التحديد'**
  String get musicClearSelection;

  /// No description provided for @musicSelectedCount.
  ///
  /// In ar, this message translates to:
  /// **'تم تحديد {count}'**
  String musicSelectedCount(int count);

  /// No description provided for @musicSelectAll.
  ///
  /// In ar, this message translates to:
  /// **'تحديد الكل'**
  String get musicSelectAll;

  /// No description provided for @musicPlaySelected.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل المحدد'**
  String get musicPlaySelected;

  /// No description provided for @musicAddToPlaylistShort.
  ///
  /// In ar, this message translates to:
  /// **'إضافة لقائمة تشغيل'**
  String get musicAddToPlaylistShort;

  /// No description provided for @musicSavedFilesCount.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ {count} ملف في Music/Thalab Recordings ✓'**
  String musicSavedFilesCount(int count);

  /// No description provided for @musicAddToQueue.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للطابور'**
  String get musicAddToQueue;

  /// No description provided for @musicSaveCopyToMusic.
  ///
  /// In ar, this message translates to:
  /// **'حفظ نسخة في Music'**
  String get musicSaveCopyToMusic;

  /// No description provided for @musicRecorderTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسجل الصوت'**
  String get musicRecorderTitle;

  /// No description provided for @musicRecorderSub.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل وقص وتحرير'**
  String get musicRecorderSub;

  /// No description provided for @musicRelaxMode.
  ///
  /// In ar, this message translates to:
  /// **'وضع الاسترخاء'**
  String get musicRelaxMode;

  /// No description provided for @musicSleepFocusTimer.
  ///
  /// In ar, this message translates to:
  /// **'مؤقّت النوم والتركيز'**
  String get musicSleepFocusTimer;

  /// No description provided for @musicSearchInFolder.
  ///
  /// In ar, this message translates to:
  /// **'ابحث داخل {folder}...'**
  String musicSearchInFolder(String folder);

  /// No description provided for @musicSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم أو المجلد أو المؤدي...'**
  String get musicSearchHint;

  /// No description provided for @musicClearSearch.
  ///
  /// In ar, this message translates to:
  /// **'مسح البحث'**
  String get musicClearSearch;

  /// No description provided for @musicSummaryTracks.
  ///
  /// In ar, this message translates to:
  /// **'{count} مقطع'**
  String musicSummaryTracks(int count);

  /// No description provided for @musicShuffleAction.
  ///
  /// In ar, this message translates to:
  /// **'عشوائي'**
  String get musicShuffleAction;

  /// No description provided for @musicPermissionTitle.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج إذن الوصول للصوتيات'**
  String get musicPermissionTitle;

  /// No description provided for @musicPermissionSub.
  ///
  /// In ar, this message translates to:
  /// **'اسمح للثعلب بقراءة ملفاتك الصوتية ليعرضها لك هنا.'**
  String get musicPermissionSub;

  /// No description provided for @musicGrantPermission.
  ///
  /// In ar, this message translates to:
  /// **'منح الإذن'**
  String get musicGrantPermission;

  /// No description provided for @musicEmptySectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ملفات صوتية في هذا القسم'**
  String get musicEmptySectionTitle;

  /// No description provided for @musicEmptySectionSub.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تغيير البحث أو إعادة فحص صوتيات الجهاز.'**
  String get musicEmptySectionSub;

  /// No description provided for @musicEmptyFavoritesTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مقاطع مفضلة بعد'**
  String get musicEmptyFavoritesTitle;

  /// No description provided for @musicEmptyFavoritesSub.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على القلب بجانب أي مقطع ليظهر هنا.'**
  String get musicEmptyFavoritesSub;

  /// No description provided for @musicEmptyPlaylistTitle.
  ///
  /// In ar, this message translates to:
  /// **'القائمة فارغة'**
  String get musicEmptyPlaylistTitle;

  /// No description provided for @musicEmptyPlaylistSub.
  ///
  /// In ar, this message translates to:
  /// **'أضف مقاطع من قائمة الخيارات ⋮ بجانب أي مقطع.'**
  String get musicEmptyPlaylistSub;

  /// No description provided for @musicEmptyRecordingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تسجيلات أو مقاطع مستخرجة'**
  String get musicEmptyRecordingsTitle;

  /// No description provided for @musicEmptyRecordingsSub.
  ///
  /// In ar, this message translates to:
  /// **'سجّل صوتك من \"مسجل الصوت\" أو استخرج الصوت من فيديو في المعرض.'**
  String get musicEmptyRecordingsSub;

  /// No description provided for @musicRescanDevice.
  ///
  /// In ar, this message translates to:
  /// **'إعادة فحص صوتيات الجهاز'**
  String get musicRescanDevice;

  /// No description provided for @musicEmptyFoldersTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مجلدات صوتية'**
  String get musicEmptyFoldersTitle;

  /// No description provided for @musicEmptyFoldersSub.
  ///
  /// In ar, this message translates to:
  /// **'المجلدات بتتكوّن تلقائياً من أماكن ملفاتك على الجهاز.'**
  String get musicEmptyFoldersSub;

  /// No description provided for @musicPlaylistSemanticsFull.
  ///
  /// In ar, this message translates to:
  /// **'{semantics}، {count}'**
  String musicPlaylistSemanticsFull(String semantics, String count);

  /// No description provided for @musicPlaylistSemanticsUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'، {unavailable}'**
  String musicPlaylistSemanticsUnavailable(String unavailable);

  /// No description provided for @musicStatsEntrySemantics.
  ///
  /// In ar, this message translates to:
  /// **'{title}، {subtitle}'**
  String musicStatsEntrySemantics(String title, String subtitle);

  /// No description provided for @musicPlayPauseTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل أو إيقاف مؤقت'**
  String get musicPlayPauseTooltip;

  /// No description provided for @musicClosePlayer.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق المشغّل'**
  String get musicClosePlayer;

  /// No description provided for @musicMoreOptions.
  ///
  /// In ar, this message translates to:
  /// **'خيارات إضافية'**
  String get musicMoreOptions;

  /// No description provided for @moreToolCollageTitle.
  ///
  /// In ar, this message translates to:
  /// **'لوحاتي'**
  String get moreToolCollageTitle;

  /// No description provided for @moreToolCollageSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'حدّد 2 إلى 9 صور في المعرض واجمعها في لوحة واحدة'**
  String get moreToolCollageSubtitle;

  /// No description provided for @collageTitle.
  ///
  /// In ar, this message translates to:
  /// **'لوحاتي'**
  String get collageTitle;

  /// No description provided for @collageAction.
  ///
  /// In ar, this message translates to:
  /// **'اجمع في لوحة'**
  String get collageAction;

  /// No description provided for @collageCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} صور'**
  String collageCount(int count);

  /// No description provided for @collageLayout.
  ///
  /// In ar, this message translates to:
  /// **'الشبكة'**
  String get collageLayout;

  /// No description provided for @collageGap.
  ///
  /// In ar, this message translates to:
  /// **'المسافة بين الصور'**
  String get collageGap;

  /// No description provided for @collageRadius.
  ///
  /// In ar, this message translates to:
  /// **'استدارة الزوايا'**
  String get collageRadius;

  /// No description provided for @collageBackground.
  ///
  /// In ar, this message translates to:
  /// **'لون الخلفية'**
  String get collageBackground;

  /// No description provided for @collageSave.
  ///
  /// In ar, this message translates to:
  /// **'احفظ اللوحة في المعرض'**
  String get collageSave;

  /// No description provided for @collageSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت اللوحة صورةً جديدة في المعرض، والأصول كما هي.'**
  String get collageSaved;

  /// No description provided for @collageSavedPartial.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت اللوحة، لكن {count} صورة لم تُقرأ فبقيت خليتها فارغة.'**
  String collageSavedPartial(int count);

  /// No description provided for @collageSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ اللوحة. حاول مرة أخرى.'**
  String get collageSaveFailed;

  /// No description provided for @collageHonestyNote.
  ///
  /// In ar, this message translates to:
  /// **'تُحفظ اللوحة بإعادة ترميز كاملة بلا بيانات موقع أو EXIF، والأصول لا تُمسّ.'**
  String get collageHonestyNote;

  /// No description provided for @collagePickHint.
  ///
  /// In ar, this message translates to:
  /// **'حدّد من صورتين إلى 9 صور أولًا.'**
  String get collagePickHint;

  /// No description provided for @recorderQualitySaver.
  ///
  /// In ar, this message translates to:
  /// **'موفّرة'**
  String get recorderQualitySaver;

  /// No description provided for @recorderQualityHigh.
  ///
  /// In ar, this message translates to:
  /// **'عالية'**
  String get recorderQualityHigh;

  /// No description provided for @recorderQualityExcellent.
  ///
  /// In ar, this message translates to:
  /// **'ممتازة'**
  String get recorderQualityExcellent;

  /// No description provided for @recorderMicPermission.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج صلاحية الميكروفون لبدء التسجيل'**
  String get recorderMicPermission;

  /// No description provided for @recorderSettingsAction.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get recorderSettingsAction;

  /// No description provided for @recorderStartFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر بدء التسجيل: {error}'**
  String recorderStartFailed(String error);

  /// No description provided for @recorderSavedToMusic.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التسجيل في Music/Thalab Recordings ✓'**
  String get recorderSavedToMusic;

  /// No description provided for @recorderSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ التسجيل'**
  String get recorderSaveFailed;

  /// No description provided for @recorderCancelTitle.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التسجيل؟'**
  String get recorderCancelTitle;

  /// No description provided for @recorderCancelBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف التسجيل الحالي ولا يمكن استرجاعه.'**
  String get recorderCancelBody;

  /// No description provided for @recorderKeepRecording.
  ///
  /// In ar, this message translates to:
  /// **'متابعة التسجيل'**
  String get recorderKeepRecording;

  /// No description provided for @recorderSavedCheck.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التسجيل ✓'**
  String get recorderSavedCheck;

  /// No description provided for @recorderPlayFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل هذا التسجيل'**
  String get recorderPlayFailed;

  /// No description provided for @recorderRenameTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعادة تسمية التسجيل'**
  String get recorderRenameTitle;

  /// No description provided for @recorderDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف التسجيل؟'**
  String get recorderDeleteTitle;

  /// No description provided for @recorderDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم الحذف'**
  String get recorderDeleted;

  /// No description provided for @recorderDeleteFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم الحذف'**
  String get recorderDeleteFailed;

  /// No description provided for @recorderInfoDate.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ'**
  String get recorderInfoDate;

  /// No description provided for @recorderInProgressTitle.
  ///
  /// In ar, this message translates to:
  /// **'التسجيل جارٍ'**
  String get recorderInProgressTitle;

  /// No description provided for @recorderSaveBeforeExit.
  ///
  /// In ar, this message translates to:
  /// **'تريد حفظ التسجيل قبل الخروج؟'**
  String get recorderSaveBeforeExit;

  /// No description provided for @recorderContinue.
  ///
  /// In ar, this message translates to:
  /// **'متابعة'**
  String get recorderContinue;

  /// No description provided for @recorderSaveAndExit.
  ///
  /// In ar, this message translates to:
  /// **'حفظ وخروج'**
  String get recorderSaveAndExit;

  /// No description provided for @recorderStudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'استوديو التسجيل'**
  String get recorderStudioTitle;

  /// No description provided for @recorderMyRecordings.
  ///
  /// In ar, this message translates to:
  /// **'تسجيلاتي ({count})'**
  String recorderMyRecordings(int count);

  /// No description provided for @recorderAutoSaveNote.
  ///
  /// In ar, this message translates to:
  /// **'تُحفظ تلقائياً في: Music/Thalab Recordings'**
  String get recorderAutoSaveNote;

  /// No description provided for @recorderEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تسجيلات بعد — اضغط الميكروفون للبدء'**
  String get recorderEmpty;

  /// No description provided for @recorderPausedBadge.
  ///
  /// In ar, this message translates to:
  /// **'⏸ متوقف مؤقتاً'**
  String get recorderPausedBadge;

  /// No description provided for @recorderRecordingBadge.
  ///
  /// In ar, this message translates to:
  /// **'● جاري التسجيل'**
  String get recorderRecordingBadge;

  /// No description provided for @recorderReadyBadge.
  ///
  /// In ar, this message translates to:
  /// **'جاهز للتسجيل (AAC / M4A)'**
  String get recorderReadyBadge;

  /// No description provided for @recorderCancelDeleteTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء وحذف'**
  String get recorderCancelDeleteTooltip;

  /// No description provided for @recorderResumeTooltip.
  ///
  /// In ar, this message translates to:
  /// **'استئناف'**
  String get recorderResumeTooltip;

  /// No description provided for @recorderPauseTooltip.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get recorderPauseTooltip;

  /// No description provided for @recorderBookmarkTooltip.
  ///
  /// In ar, this message translates to:
  /// **'علامة مرجعية'**
  String get recorderBookmarkTooltip;

  /// No description provided for @recorderBackgroundNote.
  ///
  /// In ar, this message translates to:
  /// **'يستمر التسجيل لو خرجت من التطبيق، وتقدر تتحكم فيه من الإشعار.'**
  String get recorderBackgroundNote;

  /// No description provided for @recorderPreviewPlayPause.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل أو إيقاف المعاينة'**
  String get recorderPreviewPlayPause;

  /// No description provided for @recorderDetailsAction.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل'**
  String get recorderDetailsAction;

  /// No description provided for @musicTotalDurationHM.
  ///
  /// In ar, this message translates to:
  /// **'{hours} س {minutes} د'**
  String musicTotalDurationHM(int hours, int minutes);

  /// No description provided for @musicTotalDurationM.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} د'**
  String musicTotalDurationM(int minutes);

  /// No description provided for @musicTracksCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{فارغة} =1{مقطع واحد} =2{مقطعان} few{{count} مقاطع} many{{count} مقطعاً} other{{count} مقطعاً}}'**
  String musicTracksCount(int count);

  /// No description provided for @musicFolderAudioFiles.
  ///
  /// In ar, this message translates to:
  /// **'ملفات صوتية'**
  String get musicFolderAudioFiles;

  /// No description provided for @musicFallbackTrackTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملف صوتي'**
  String get musicFallbackTrackTitle;

  /// No description provided for @musicRecordingsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيلات الثعلب'**
  String get musicRecordingsSubtitle;

  /// No description provided for @musicExtractedSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مستخرج من فيديو'**
  String get musicExtractedSubtitle;

  /// No description provided for @musicResumeFrom.
  ///
  /// In ar, this message translates to:
  /// **'نكمل من {time}'**
  String musicResumeFrom(String time);

  /// No description provided for @musicPlayFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعذر تشغيل \"{title}\"'**
  String musicPlayFailedTitle(String title);

  /// No description provided for @musicSleepTrackEndStopped.
  ///
  /// In ar, this message translates to:
  /// **'انتهى المقطع — تم إيقاف التشغيل بحسب المؤقّت'**
  String get musicSleepTrackEndStopped;

  /// No description provided for @musicWillPlayNext.
  ///
  /// In ar, this message translates to:
  /// **'سيُشغَّل بعد المقطع الحالي'**
  String get musicWillPlayNext;

  /// No description provided for @musicAddedToQueueEnd.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف إلى نهاية الطابور'**
  String get musicAddedToQueueEnd;

  /// No description provided for @musicSleepTimerDone.
  ///
  /// In ar, this message translates to:
  /// **'انتهى المؤقّت — تم إيقاف التشغيل بهدوء'**
  String get musicSleepTimerDone;

  /// No description provided for @musicSleepTimerActivated.
  ///
  /// In ar, this message translates to:
  /// **'تم تفعيل \"{label}\" ({minutes} دقيقة)'**
  String musicSleepTimerActivated(String label, int minutes);

  /// No description provided for @musicSleepWillStopAtEnd.
  ///
  /// In ar, this message translates to:
  /// **'سيتوقف التشغيل عند نهاية المقطع الحالي'**
  String get musicSleepWillStopAtEnd;

  /// No description provided for @unitCategoryArea.
  ///
  /// In ar, this message translates to:
  /// **'المساحة'**
  String get unitCategoryArea;

  /// No description provided for @unitCategoryLength.
  ///
  /// In ar, this message translates to:
  /// **'الطول'**
  String get unitCategoryLength;

  /// No description provided for @unitCategoryWeight.
  ///
  /// In ar, this message translates to:
  /// **'الوزن'**
  String get unitCategoryWeight;

  /// No description provided for @unitCategoryVolume.
  ///
  /// In ar, this message translates to:
  /// **'الحجم'**
  String get unitCategoryVolume;

  /// No description provided for @unitCategorySpeed.
  ///
  /// In ar, this message translates to:
  /// **'السرعة'**
  String get unitCategorySpeed;

  /// No description provided for @unitCategoryTime.
  ///
  /// In ar, this message translates to:
  /// **'الوقت'**
  String get unitCategoryTime;

  /// No description provided for @unitCategoryData.
  ///
  /// In ar, this message translates to:
  /// **'البيانات'**
  String get unitCategoryData;

  /// No description provided for @unitCategoryAngles.
  ///
  /// In ar, this message translates to:
  /// **'الزوايا'**
  String get unitCategoryAngles;

  /// No description provided for @unitCategoryTemperature.
  ///
  /// In ar, this message translates to:
  /// **'الحرارة'**
  String get unitCategoryTemperature;

  /// No description provided for @unitNameSqm.
  ///
  /// In ar, this message translates to:
  /// **'متر مربع'**
  String get unitNameSqm;

  /// No description provided for @unitNameFeddan.
  ///
  /// In ar, this message translates to:
  /// **'فدان'**
  String get unitNameFeddan;

  /// No description provided for @unitNameQirat.
  ///
  /// In ar, this message translates to:
  /// **'قيراط'**
  String get unitNameQirat;

  /// No description provided for @unitNameSahm.
  ///
  /// In ar, this message translates to:
  /// **'سهم'**
  String get unitNameSahm;

  /// No description provided for @unitNameSqQasaba.
  ///
  /// In ar, this message translates to:
  /// **'قصبة مربعة'**
  String get unitNameSqQasaba;

  /// No description provided for @unitNameHectare.
  ///
  /// In ar, this message translates to:
  /// **'هكتار'**
  String get unitNameHectare;

  /// No description provided for @unitNameSqKm.
  ///
  /// In ar, this message translates to:
  /// **'كيلومتر مربع'**
  String get unitNameSqKm;

  /// No description provided for @unitNameSqFt.
  ///
  /// In ar, this message translates to:
  /// **'قدم مربع'**
  String get unitNameSqFt;

  /// No description provided for @unitNameSqYd.
  ///
  /// In ar, this message translates to:
  /// **'ياردة مربعة'**
  String get unitNameSqYd;

  /// No description provided for @unitNameAcre.
  ///
  /// In ar, this message translates to:
  /// **'أكر (Acre)'**
  String get unitNameAcre;

  /// No description provided for @unitNameMeter.
  ///
  /// In ar, this message translates to:
  /// **'متر'**
  String get unitNameMeter;

  /// No description provided for @unitNameKm.
  ///
  /// In ar, this message translates to:
  /// **'كيلومتر'**
  String get unitNameKm;

  /// No description provided for @unitNameCm.
  ///
  /// In ar, this message translates to:
  /// **'سنتيمتر'**
  String get unitNameCm;

  /// No description provided for @unitNameMm.
  ///
  /// In ar, this message translates to:
  /// **'مليمتر'**
  String get unitNameMm;

  /// No description provided for @unitNameQasaba.
  ///
  /// In ar, this message translates to:
  /// **'قصبة'**
  String get unitNameQasaba;

  /// No description provided for @unitNameMile.
  ///
  /// In ar, this message translates to:
  /// **'ميل'**
  String get unitNameMile;

  /// No description provided for @unitNameNauticalMile.
  ///
  /// In ar, this message translates to:
  /// **'ميل بحري'**
  String get unitNameNauticalMile;

  /// No description provided for @unitNameYard.
  ///
  /// In ar, this message translates to:
  /// **'ياردة'**
  String get unitNameYard;

  /// No description provided for @unitNameFoot.
  ///
  /// In ar, this message translates to:
  /// **'قدم'**
  String get unitNameFoot;

  /// No description provided for @unitNameInch.
  ///
  /// In ar, this message translates to:
  /// **'بوصة'**
  String get unitNameInch;

  /// No description provided for @unitNameKg.
  ///
  /// In ar, this message translates to:
  /// **'كيلوجرام'**
  String get unitNameKg;

  /// No description provided for @unitNameGram.
  ///
  /// In ar, this message translates to:
  /// **'جرام'**
  String get unitNameGram;

  /// No description provided for @unitNameTonne.
  ///
  /// In ar, this message translates to:
  /// **'طن'**
  String get unitNameTonne;

  /// No description provided for @unitNamePound.
  ///
  /// In ar, this message translates to:
  /// **'رطل (باوند)'**
  String get unitNamePound;

  /// No description provided for @unitNameOunce.
  ///
  /// In ar, this message translates to:
  /// **'أوقية'**
  String get unitNameOunce;

  /// No description provided for @unitNameLiter.
  ///
  /// In ar, this message translates to:
  /// **'لتر'**
  String get unitNameLiter;

  /// No description provided for @unitNameMl.
  ///
  /// In ar, this message translates to:
  /// **'مليلتر'**
  String get unitNameMl;

  /// No description provided for @unitNameCubicMeter.
  ///
  /// In ar, this message translates to:
  /// **'متر مكعب'**
  String get unitNameCubicMeter;

  /// No description provided for @unitNameGallonUs.
  ///
  /// In ar, this message translates to:
  /// **'جالون (US)'**
  String get unitNameGallonUs;

  /// No description provided for @unitNameDegree.
  ///
  /// In ar, this message translates to:
  /// **'درجة'**
  String get unitNameDegree;

  /// No description provided for @unitNameGon.
  ///
  /// In ar, this message translates to:
  /// **'جراد (Gon)'**
  String get unitNameGon;

  /// No description provided for @unitNameRadian.
  ///
  /// In ar, this message translates to:
  /// **'راديان'**
  String get unitNameRadian;

  /// No description provided for @unitNameArcMinute.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة قوسية'**
  String get unitNameArcMinute;

  /// No description provided for @unitNameArcSecond.
  ///
  /// In ar, this message translates to:
  /// **'ثانية قوسية'**
  String get unitNameArcSecond;

  /// No description provided for @unitNameKmh.
  ///
  /// In ar, this message translates to:
  /// **'كيلومتر/ساعة'**
  String get unitNameKmh;

  /// No description provided for @unitNameMs.
  ///
  /// In ar, this message translates to:
  /// **'متر/ثانية'**
  String get unitNameMs;

  /// No description provided for @unitNameMph.
  ///
  /// In ar, this message translates to:
  /// **'ميل/ساعة'**
  String get unitNameMph;

  /// No description provided for @unitNameKnot.
  ///
  /// In ar, this message translates to:
  /// **'عقدة (ميل بحري/ساعة)'**
  String get unitNameKnot;

  /// No description provided for @unitNameSecond.
  ///
  /// In ar, this message translates to:
  /// **'ثانية'**
  String get unitNameSecond;

  /// No description provided for @unitNameMinute.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة'**
  String get unitNameMinute;

  /// No description provided for @unitNameHour.
  ///
  /// In ar, this message translates to:
  /// **'ساعة'**
  String get unitNameHour;

  /// No description provided for @unitNameDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get unitNameDay;

  /// No description provided for @unitNameWeek.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع'**
  String get unitNameWeek;

  /// No description provided for @unitNameByte.
  ///
  /// In ar, this message translates to:
  /// **'بايت'**
  String get unitNameByte;

  /// No description provided for @unitNameKb.
  ///
  /// In ar, this message translates to:
  /// **'كيلوبايت (KB)'**
  String get unitNameKb;

  /// No description provided for @unitNameMb.
  ///
  /// In ar, this message translates to:
  /// **'ميجابايت (MB)'**
  String get unitNameMb;

  /// No description provided for @unitNameGb.
  ///
  /// In ar, this message translates to:
  /// **'جيجابايت (GB)'**
  String get unitNameGb;

  /// No description provided for @unitNameTb.
  ///
  /// In ar, this message translates to:
  /// **'تيرابايت (TB)'**
  String get unitNameTb;

  /// No description provided for @unitNameKib.
  ///
  /// In ar, this message translates to:
  /// **'كيبي بايت (KiB)'**
  String get unitNameKib;

  /// No description provided for @unitNameMib.
  ///
  /// In ar, this message translates to:
  /// **'ميبي بايت (MiB)'**
  String get unitNameMib;

  /// No description provided for @unitNameGib.
  ///
  /// In ar, this message translates to:
  /// **'جيبي بايت (GiB)'**
  String get unitNameGib;

  /// No description provided for @unitNameCelsius.
  ///
  /// In ar, this message translates to:
  /// **'سيلزيوس'**
  String get unitNameCelsius;

  /// No description provided for @unitNameFahrenheit.
  ///
  /// In ar, this message translates to:
  /// **'فهرنهايت'**
  String get unitNameFahrenheit;

  /// No description provided for @unitNameKelvin.
  ///
  /// In ar, this message translates to:
  /// **'كلفن'**
  String get unitNameKelvin;

  /// No description provided for @unitBelowAbsoluteZero.
  ///
  /// In ar, this message translates to:
  /// **'تحت الصفر المطلق (-273.15° سيلزيوس) لا توجد حرارة'**
  String get unitBelowAbsoluteZero;

  /// No description provided for @unitNegativeImpossible.
  ///
  /// In ar, this message translates to:
  /// **'هذه الكمية لا تكون سالبة'**
  String get unitNegativeImpossible;

  /// No description provided for @unitEgyptianSystem.
  ///
  /// In ar, this message translates to:
  /// **'بالنظام المصري: {breakdown}'**
  String unitEgyptianSystem(String breakdown);

  /// No description provided for @unitValueLabel.
  ///
  /// In ar, this message translates to:
  /// **'القيمة'**
  String get unitValueLabel;

  /// No description provided for @unitFromLabel.
  ///
  /// In ar, this message translates to:
  /// **'من'**
  String get unitFromLabel;

  /// No description provided for @unitToLabel.
  ///
  /// In ar, this message translates to:
  /// **'إلى'**
  String get unitToLabel;

  /// No description provided for @unitSwapTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تبديل الوحدتين'**
  String get unitSwapTooltip;

  /// No description provided for @coordLatRange.
  ///
  /// In ar, this message translates to:
  /// **'خط العرض يجب أن يكون بين -90 و 90'**
  String get coordLatRange;

  /// No description provided for @coordLonRange.
  ///
  /// In ar, this message translates to:
  /// **'خط الطول يجب أن يكون بين -180 و 180'**
  String get coordLonRange;

  /// No description provided for @coordMinSecNumeric.
  ///
  /// In ar, this message translates to:
  /// **'الدقائق والثواني أرقام فقط'**
  String get coordMinSecNumeric;

  /// No description provided for @coordMinSecRange.
  ///
  /// In ar, this message translates to:
  /// **'الدقائق والثواني يجب أن تكون من 0 إلى أقل من 60'**
  String get coordMinSecRange;

  /// No description provided for @coordDegreeRange.
  ///
  /// In ar, this message translates to:
  /// **'الدرجات يجب أن تكون بين -180 و 180'**
  String get coordDegreeRange;

  /// No description provided for @coordFractionalDegree.
  ///
  /// In ar, this message translates to:
  /// **'درجة كسرية مع دقائق/ثوانٍ تُحسب مرتين؛ اجعل الدرجة صحيحة'**
  String get coordFractionalDegree;

  /// No description provided for @coordSignConflict.
  ///
  /// In ar, this message translates to:
  /// **'تعارض: إشارة سالبة مع شمال/شرق — اختر واحدًا'**
  String get coordSignConflict;

  /// No description provided for @coordHigherPrecision.
  ///
  /// In ar, this message translates to:
  /// **'بدقة أعلى: {value}°'**
  String coordHigherPrecision(String value);

  /// No description provided for @coordDecimalDegrees.
  ///
  /// In ar, this message translates to:
  /// **'الدرجات العشرية (Decimal Degrees)'**
  String get coordDecimalDegrees;

  /// No description provided for @coordKindGeneral.
  ///
  /// In ar, this message translates to:
  /// **'عام'**
  String get coordKindGeneral;

  /// No description provided for @coordKindLat.
  ///
  /// In ar, this message translates to:
  /// **'خط عرض (N/S)'**
  String get coordKindLat;

  /// No description provided for @coordKindLon.
  ///
  /// In ar, this message translates to:
  /// **'خط طول (E/W)'**
  String get coordKindLon;

  /// No description provided for @coordDegreeField.
  ///
  /// In ar, this message translates to:
  /// **'درجة °'**
  String get coordDegreeField;

  /// No description provided for @coordMinuteField.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة ′'**
  String get coordMinuteField;

  /// No description provided for @coordSecondField.
  ///
  /// In ar, this message translates to:
  /// **'ثانية ″'**
  String get coordSecondField;

  /// No description provided for @coordNoDirection.
  ///
  /// In ar, this message translates to:
  /// **'بدون اتجاه'**
  String get coordNoDirection;

  /// No description provided for @coordNorthEast.
  ///
  /// In ar, this message translates to:
  /// **'شمال / شرق'**
  String get coordNorthEast;

  /// No description provided for @coordSouthWest.
  ///
  /// In ar, this message translates to:
  /// **'جنوب / غرب'**
  String get coordSouthWest;

  /// No description provided for @coordConvertedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإحداثي المحوّل'**
  String get coordConvertedTitle;

  /// No description provided for @coordHint.
  ///
  /// In ar, this message translates to:
  /// **'الجنوب والغرب سالبان في الصيغة العشرية. التقريب لأقرب 0.01 ثانية.'**
  String get coordHint;

  /// No description provided for @agePickHint.
  ///
  /// In ar, this message translates to:
  /// **'اختر تاريخ ميلادك وسيُحفظ على جهازك للمرات القادمة، ويدخل نسختك الاحتياطية إن صدّرتها بنفسك.'**
  String get agePickHint;

  /// No description provided for @ageSummary.
  ///
  /// In ar, this message translates to:
  /// **'عمري {years} سنة و{months} شهر و{days} يوم (إجمالي {totalDays} يوم)'**
  String ageSummary(int years, int months, int days, int totalDays);

  /// No description provided for @ageNowTitle.
  ///
  /// In ar, this message translates to:
  /// **'عمرك الآن'**
  String get ageNowTitle;

  /// No description provided for @ageValue.
  ///
  /// In ar, this message translates to:
  /// **'{years} سنة  •  {months} شهر  •  {days} يوم'**
  String ageValue(int years, int months, int days);

  /// No description provided for @ageSub.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الأيام: {totalDays}  •  الأسابيع: {weeks}  •  الساعات تقريبًا: {hours}'**
  String ageSub(int totalDays, int weeks, int hours);

  /// No description provided for @ageNextBirthday.
  ///
  /// In ar, this message translates to:
  /// **'عيد ميلادك القادم'**
  String get ageNextBirthday;

  /// No description provided for @ageBirthdayToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get ageBirthdayToday;

  /// No description provided for @ageBirthdayInDays.
  ///
  /// In ar, this message translates to:
  /// **'بعد {days} يوم'**
  String ageBirthdayInDays(int days);

  /// No description provided for @ageBornOn.
  ///
  /// In ar, this message translates to:
  /// **'وُلدت يوم'**
  String get ageBornOn;

  /// No description provided for @ageBirthDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الميلاد'**
  String get ageBirthDate;

  /// No description provided for @ageTapToPick.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للاختيار'**
  String get ageTapToPick;

  /// No description provided for @passwordStrengthWeak.
  ///
  /// In ar, this message translates to:
  /// **'ضعيفة'**
  String get passwordStrengthWeak;

  /// No description provided for @passwordStrengthMedium.
  ///
  /// In ar, this message translates to:
  /// **'متوسطة'**
  String get passwordStrengthMedium;

  /// No description provided for @passwordStrengthStrong.
  ///
  /// In ar, this message translates to:
  /// **'قوية'**
  String get passwordStrengthStrong;

  /// No description provided for @passwordStrengthVeryStrong.
  ///
  /// In ar, this message translates to:
  /// **'قوية جداً'**
  String get passwordStrengthVeryStrong;

  /// No description provided for @passwordStrengthTitle.
  ///
  /// In ar, this message translates to:
  /// **'قوة كلمة المرور: {strength}  (إنتروبيا ≈ {bits} بت)'**
  String passwordStrengthTitle(String strength, int bits);

  /// No description provided for @passwordStrengthSemantics.
  ///
  /// In ar, this message translates to:
  /// **'قوة كلمة المرور {strength}، إنتروبيا {bits} بت'**
  String passwordStrengthSemantics(String strength, int bits);

  /// No description provided for @passwordGenerateNew.
  ///
  /// In ar, this message translates to:
  /// **'توليد جديد'**
  String get passwordGenerateNew;

  /// No description provided for @passwordLengthChars.
  ///
  /// In ar, this message translates to:
  /// **'{length} حرف'**
  String passwordLengthChars(int length);

  /// No description provided for @passwordLengthSemantics.
  ///
  /// In ar, this message translates to:
  /// **'طول كلمة المرور {length} حرف'**
  String passwordLengthSemantics(int length);

  /// No description provided for @passwordLengthLabel.
  ///
  /// In ar, this message translates to:
  /// **'الطول: {length} حرف'**
  String passwordLengthLabel(int length);

  /// No description provided for @passwordUpper.
  ///
  /// In ar, this message translates to:
  /// **'أحرف كبيرة (A-Z)'**
  String get passwordUpper;

  /// No description provided for @passwordLower.
  ///
  /// In ar, this message translates to:
  /// **'أحرف صغيرة (a-z)'**
  String get passwordLower;

  /// No description provided for @passwordNumbers.
  ///
  /// In ar, this message translates to:
  /// **'أرقام (0-9)'**
  String get passwordNumbers;

  /// No description provided for @passwordSymbols.
  ///
  /// In ar, this message translates to:
  /// **'رموز خاصة (!@#\$)'**
  String get passwordSymbols;

  /// No description provided for @passwordExcludeAmbiguous.
  ///
  /// In ar, this message translates to:
  /// **'استبعاد الأحرف المتشابهة (O 0 l 1 I)'**
  String get passwordExcludeAmbiguous;

  /// No description provided for @textSecondsShort.
  ///
  /// In ar, this message translates to:
  /// **'{seconds} ث'**
  String textSecondsShort(int seconds);

  /// No description provided for @textMinutesShort.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} د'**
  String textMinutesShort(int minutes);

  /// No description provided for @textMinutesSecondsShort.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} د {seconds} ث'**
  String textMinutesSecondsShort(int minutes, int seconds);

  /// No description provided for @textSummary.
  ///
  /// In ar, this message translates to:
  /// **'الكلمات: {words}، الأحرف: {chars} (بدون مسافات {charsNoSpace})، الجمل: {sentences}، الفقرات: {paragraphs}، زمن القراءة تقريبًا {readTime}'**
  String textSummary(int words, int chars, int charsNoSpace, int sentences,
      int paragraphs, String readTime);

  /// No description provided for @textInputLabel.
  ///
  /// In ar, this message translates to:
  /// **'النص'**
  String get textInputLabel;

  /// No description provided for @textInputHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب أو الصق النص هنا...'**
  String get textInputHint;

  /// No description provided for @textPaste.
  ///
  /// In ar, this message translates to:
  /// **'لصق'**
  String get textPaste;

  /// No description provided for @textClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get textClear;

  /// No description provided for @textStatWords.
  ///
  /// In ar, this message translates to:
  /// **'الكلمات'**
  String get textStatWords;

  /// No description provided for @textStatChars.
  ///
  /// In ar, this message translates to:
  /// **'الأحرف'**
  String get textStatChars;

  /// No description provided for @textStatNoSpaces.
  ///
  /// In ar, this message translates to:
  /// **'بدون مسافات'**
  String get textStatNoSpaces;

  /// No description provided for @textStatSentences.
  ///
  /// In ar, this message translates to:
  /// **'الجمل'**
  String get textStatSentences;

  /// No description provided for @textStatParagraphs.
  ///
  /// In ar, this message translates to:
  /// **'الفقرات'**
  String get textStatParagraphs;

  /// No description provided for @textStatLines.
  ///
  /// In ar, this message translates to:
  /// **'الأسطر'**
  String get textStatLines;

  /// No description provided for @textStatReadingTime.
  ///
  /// In ar, this message translates to:
  /// **'زمن القراءة'**
  String get textStatReadingTime;

  /// No description provided for @textStatSpeakingTime.
  ///
  /// In ar, this message translates to:
  /// **'زمن الإلقاء'**
  String get textStatSpeakingTime;

  /// No description provided for @textTimesHint.
  ///
  /// In ar, this message translates to:
  /// **'زمنا القراءة والإلقاء تقريبيان (180 و130 كلمة/دقيقة)، والأحرف تُعدّ بنقاط يونيكود فلا تتضاعف الرموز التعبيرية.'**
  String get textTimesHint;

  /// No description provided for @percentValue.
  ///
  /// In ar, this message translates to:
  /// **'{value}٪'**
  String percentValue(String value);

  /// No description provided for @profileAvatarClassic.
  ///
  /// In ar, this message translates to:
  /// **'الثعلب القيادي'**
  String get profileAvatarClassic;

  /// No description provided for @profileAvatarScholar.
  ///
  /// In ar, this message translates to:
  /// **'ثعلب الدراسة'**
  String get profileAvatarScholar;

  /// No description provided for @profileAvatarSpiritual.
  ///
  /// In ar, this message translates to:
  /// **'رفيق الطاعة'**
  String get profileAvatarSpiritual;

  /// No description provided for @profileAvatarCreative.
  ///
  /// In ar, this message translates to:
  /// **'المبدع الرقمي'**
  String get profileAvatarCreative;

  /// No description provided for @profileAvatarExplorer.
  ///
  /// In ar, this message translates to:
  /// **'المستكشف'**
  String get profileAvatarExplorer;

  /// No description provided for @profileSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ ملفك الشخصي وتحديث الهوية ✓'**
  String get profileSaved;

  /// No description provided for @profileTitle.
  ///
  /// In ar, this message translates to:
  /// **'الملف الشخصي والهوية'**
  String get profileTitle;

  /// No description provided for @profileEditTooltip.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الملف'**
  String get profileEditTooltip;

  /// No description provided for @profileAddName.
  ///
  /// In ar, this message translates to:
  /// **'أضف اسمك'**
  String get profileAddName;

  /// No description provided for @profileYourName.
  ///
  /// In ar, this message translates to:
  /// **'اسمك'**
  String get profileYourName;

  /// No description provided for @profilePersonalName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم الشخصي'**
  String get profilePersonalName;

  /// No description provided for @profileNameHint.
  ///
  /// In ar, this message translates to:
  /// **'اتركه فارغًا لو لا تريد اسمًا'**
  String get profileNameHint;

  /// No description provided for @profileShortcutCustomize.
  ///
  /// In ar, this message translates to:
  /// **'التخصيص'**
  String get profileShortcutCustomize;

  /// No description provided for @profileChooseAvatar.
  ///
  /// In ar, this message translates to:
  /// **'اختر شخصية الثعلب المعبرة عنك'**
  String get profileChooseAvatar;

  /// No description provided for @profileGender.
  ///
  /// In ar, this message translates to:
  /// **'الجنس'**
  String get profileGender;

  /// No description provided for @profileMale.
  ///
  /// In ar, this message translates to:
  /// **'ذكر'**
  String get profileMale;

  /// No description provided for @profileFemale.
  ///
  /// In ar, this message translates to:
  /// **'أنثى'**
  String get profileFemale;

  /// No description provided for @profileFocusGoal.
  ///
  /// In ar, this message translates to:
  /// **'هدف التركيز المستهدف:'**
  String get profileFocusGoal;

  /// No description provided for @profileFocusGoalMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String profileFocusGoalMinutes(int minutes);

  /// No description provided for @profileSaveChanges.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التغييرات الجديدة'**
  String get profileSaveChanges;

  /// No description provided for @licensesFontAmiri.
  ///
  /// In ar, this message translates to:
  /// **'خط Amiri'**
  String get licensesFontAmiri;

  /// No description provided for @licensesFontAmiriQuran.
  ///
  /// In ar, this message translates to:
  /// **'خط Amiri Quran'**
  String get licensesFontAmiriQuran;

  /// No description provided for @licensesFontReadex.
  ///
  /// In ar, this message translates to:
  /// **'خط Readex Pro'**
  String get licensesFontReadex;

  /// No description provided for @licensesQuranTextTitle.
  ///
  /// In ar, this message translates to:
  /// **'نص القرآن الكريم'**
  String get licensesQuranTextTitle;

  /// No description provided for @licensesQuranTextBody.
  ///
  /// In ar, this message translates to:
  /// **'نص الآيات وبيانات السور والصفحات والأجزاء محزومة داخل التطبيق وتعمل بدون إنترنت، عبر حزمة quran الإصدار 1.3.3 من pub.dev (المشروع: github.com/aqeelshamz/quran، ورخصة الحزمة MIT).\nالحزمة لا توثّق مصدر نصّها الأصلي، لذلك لا ينسب التطبيق النص إلى طبعة أو جهة بعينها. صور صفحات المصحف المصوّرة منفصلة عن هذا النص ومذكور إسنادها في إدخال «صور صفحات المصحف».'**
  String get licensesQuranTextBody;

  /// No description provided for @licensesMushafImagesTitle.
  ///
  /// In ar, this message translates to:
  /// **'صور صفحات المصحف'**
  String get licensesMushafImagesTitle;

  /// No description provided for @licensesMushafImagesBody.
  ///
  /// In ar, this message translates to:
  /// **'حقوق الرسم لمجمع الملك فهد، ومساهمة quran.ws مرخّصة برخصة المشاع الإبداعي CC BY 4.0 (نسب المصنّف 4.0 دولي).\nنص الرخصة: https://creativecommons.org/licenses/by/4.0/\nتفاصيل الإسناد في ملف NOTICE بمستودع thalab-legal.'**
  String get licensesMushafImagesBody;

  /// No description provided for @adhanMigrationNoticeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيّرت أصوات الأذان'**
  String get adhanMigrationNoticeTitle;

  /// No description provided for @adhanMigrationNoticeBody.
  ///
  /// In ar, this message translates to:
  /// **'أزلنا تسجيلات الأذان المدمجة من التطبيق، وحوّلنا اختيارك لتنبيه النظام الافتراضي. تقدر تستورد صوتك الخاص من مركز الإشعارات وتختاره لأي صلاة. صوتك المستورد بنفسك ماتمسّش.'**
  String get adhanMigrationNoticeBody;

  /// No description provided for @adhanMigrationNoticeOk.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get adhanMigrationNoticeOk;

  /// No description provided for @licensesAdhanTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسجيلات الأذان'**
  String get licensesAdhanTitle;

  /// No description provided for @licensesAdhanBody.
  ///
  /// In ar, this message translates to:
  /// **'18 مؤذنًا مدمجًا بأسمائهم يعملون أوفلاين (13 لأي صلاة و5 أذان فجر للفجر فقط)، رفعها مالك التطبيق بنفسه واعتمدها رسميًا، وبجانبهم تنبيه النظام القياسي. الصوت الذي تستورده بنفسك مسؤوليتك وحدك ولا يدخل النسخة الاحتياطية. التفاصيل في NOTICE.md.'**
  String get licensesAdhanBody;

  /// No description provided for @licensesAmbienceTitle.
  ///
  /// In ar, this message translates to:
  /// **'أصوات الأجواء'**
  String get licensesAmbienceTitle;

  /// No description provided for @licensesAmbienceBody.
  ///
  /// In ar, this message translates to:
  /// **'أصوات الأجواء في مؤقّت التركيز (مطر هادئ، غابة، موقد دافئ) تُبث من شبكة Pixabay (cdn.pixabay.com).\nحقوق هذه الأصوات غير موثّقة في مستودع المشروع: لا مؤلف ولا نص رخصة مسجّل، وهي تُبث عند التشغيل ولا تُحزم في التطبيق، والتفاصيل في ملف NOTICE.md بالمستودع.'**
  String get licensesAmbienceBody;

  /// No description provided for @licensesAdhkarTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار والأدعية'**
  String get licensesAdhkarTitle;

  /// No description provided for @licensesAdhkarBody.
  ///
  /// In ar, this message translates to:
  /// **'مرجع كل ذكر مذكور معه داخل التطبيق.'**
  String get licensesAdhkarBody;

  /// No description provided for @licensesLegalese.
  ///
  /// In ar, this message translates to:
  /// **'جميع الحقوق محفوظة للمطوّر، عدا ما تخصّه تراخيص الطرف الثالث أدناه.'**
  String get licensesLegalese;

  /// No description provided for @backupLastInfo.
  ///
  /// In ar, this message translates to:
  /// **'آخر نسخة: {time}  •  {size} كيلوبايت'**
  String backupLastInfo(String time, String size);

  /// No description provided for @backupShareSubject.
  ///
  /// In ar, this message translates to:
  /// **'نسخة احتياطية - تطبيق الثعلب'**
  String get backupShareSubject;

  /// No description provided for @backupCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ البيانات للحافظة ✓ (تُمسح تلقائيًا بعد دقيقتين)'**
  String get backupCopied;

  /// No description provided for @backupCreateFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر إنشاء النسخة: {error}'**
  String backupCreateFailed(String error);

  /// No description provided for @backupSummaryHabits.
  ///
  /// In ar, this message translates to:
  /// **'العادات'**
  String get backupSummaryHabits;

  /// No description provided for @backupSummarySubjects.
  ///
  /// In ar, this message translates to:
  /// **'المواد'**
  String get backupSummarySubjects;

  /// No description provided for @backupRestoreAction.
  ///
  /// In ar, this message translates to:
  /// **'استعادة'**
  String get backupRestoreAction;

  /// No description provided for @backupPasteFirst.
  ///
  /// In ar, this message translates to:
  /// **'الصق محتوى ملف النسخة الاحتياطية أولاً'**
  String get backupPasteFirst;

  /// No description provided for @backupNotThalab.
  ///
  /// In ar, this message translates to:
  /// **'هذا الملف ليس نسخة احتياطية من تطبيق الثعلب'**
  String get backupNotThalab;

  /// No description provided for @backupRestoreTitle.
  ///
  /// In ar, this message translates to:
  /// **'استعادة النسخة؟'**
  String get backupRestoreTitle;

  /// No description provided for @backupRestoreBody.
  ///
  /// In ar, this message translates to:
  /// **'ستُستبدل بياناتك الحالية بالنسخة:\n{summary}\n\nلا يمكن التراجع.'**
  String backupRestoreBody(String summary);

  /// No description provided for @backupRestored.
  ///
  /// In ar, this message translates to:
  /// **'تمت استعادة البيانات ✓'**
  String get backupRestored;

  /// No description provided for @backupRestoreFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشلت الاستعادة، تأكد من محتوى الملف'**
  String get backupRestoreFailed;

  /// No description provided for @backupTitle.
  ///
  /// In ar, this message translates to:
  /// **'النسخ الاحتياطي'**
  String get backupTitle;

  /// No description provided for @backupDataSafe.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك في أمان'**
  String get backupDataSafe;

  /// No description provided for @backupNoneThisSession.
  ///
  /// In ar, this message translates to:
  /// **'لم تُنشأ نسخة في هذه الجلسة بعد'**
  String get backupNoneThisSession;

  /// No description provided for @backupIncludes.
  ///
  /// In ar, this message translates to:
  /// **'يشمل: الملف الشخصي، الإحصائيات، العادات، المواد، الجدول، القرآن، وكل إعدادات التطبيق (مواقيت الصلاة وطريقة الحساب والتعديلات، المؤذن لكل صلاة، الصوت، الأذكار، الورد، المظهر).\nلا يشمل الخزنة (الملاحظات والحسابات والكبسولات): هي مشفّرة برقمك السري، والنسخة ملف نصي عادي. لو تحتاجها احتفظ بها داخل التطبيق.'**
  String get backupIncludes;

  /// No description provided for @backupUnencryptedWarning.
  ///
  /// In ar, this message translates to:
  /// **'\nتنبيه: النسخة غير مشفّرة، وقد تشمل موقعك المحفوظ وتاريخ ميلادك إن أدخلته. احفظها في مكان آمن ولا تشاركها إلا مع نفسك.'**
  String get backupUnencryptedWarning;

  /// No description provided for @backupShareFile.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة ملف'**
  String get backupShareFile;

  /// No description provided for @backupCopyToClipboard.
  ///
  /// In ar, this message translates to:
  /// **'نسخ للحافظة'**
  String get backupCopyToClipboard;

  /// No description provided for @backupRestoreSection.
  ///
  /// In ar, this message translates to:
  /// **'استعادة نسخة'**
  String get backupRestoreSection;

  /// No description provided for @backupRestoreHint.
  ///
  /// In ar, this message translates to:
  /// **'افتح ملف النسخة (JSON) في أي محرر نصوص، انسخ محتواه، والصقه هنا.'**
  String get backupRestoreHint;

  /// No description provided for @backupRestoreData.
  ///
  /// In ar, this message translates to:
  /// **'استعادة البيانات'**
  String get backupRestoreData;

  /// No description provided for @backupCryptoOutOfRange.
  ///
  /// In ar, this message translates to:
  /// **'خارج الحدود'**
  String get backupCryptoOutOfRange;

  /// No description provided for @releaseNote111Split.
  ///
  /// In ar, this message translates to:
  /// **'نسخة مقسومة حسب نوع المعالج، فحجم التحميل أصغر لكل جهاز.'**
  String get releaseNote111Split;

  /// No description provided for @releaseNote111Size.
  ///
  /// In ar, this message translates to:
  /// **'تقليل حجم التطبيق بـR8 وتقليص الموارد.'**
  String get releaseNote111Size;

  /// No description provided for @releaseNote111ErrorLog.
  ///
  /// In ar, this message translates to:
  /// **'سجل أخطاء محلي تقدر تشوفه وتبعته بنفسك.'**
  String get releaseNote111ErrorLog;

  /// No description provided for @releaseNote111Font.
  ///
  /// In ar, this message translates to:
  /// **'تحسين عرض النصوص لما تكبّر خط الموبايل.'**
  String get releaseNote111Font;

  /// No description provided for @releaseNote110First.
  ///
  /// In ar, this message translates to:
  /// **'أول إصدار رسمي: مواقيت الصلاة والأذان، المصحف، الأذكار، القبلة، التقويم الهجري.'**
  String get releaseNote110First;

  /// No description provided for @releaseNote110Gallery.
  ///
  /// In ar, this message translates to:
  /// **'المعرض والصوتيات وأدوات يومية.'**
  String get releaseNote110Gallery;

  /// No description provided for @releaseNote110Vault.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة الموحّدة برقم سري واحد وبصمة.'**
  String get releaseNote110Vault;

  /// No description provided for @moreToolLongShelfTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفّ الصوتيات الطويلة'**
  String get moreToolLongShelfTitle;

  /// No description provided for @moreToolLongShelfSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'دروس وكتب صوتية تستكملها من حيث وقفت'**
  String get moreToolLongShelfSubtitle;

  /// No description provided for @musicShelfTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفّ الصوتيات الطويلة'**
  String get musicShelfTitle;

  /// No description provided for @musicShelfEntrySub.
  ///
  /// In ar, this message translates to:
  /// **'استئناف وعلامات وسرعة لكل درس أو كتاب صوتي'**
  String get musicShelfEntrySub;

  /// No description provided for @musicShelfEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفّك فارغ بعد'**
  String get musicShelfEmptyTitle;

  /// No description provided for @musicShelfEmptySub.
  ///
  /// In ar, this message translates to:
  /// **'أضف درسًا أو كتابًا صوتيًا طويلًا من مكتبتك، وسيحفظ الرف موضعك وعلاماتك.'**
  String get musicShelfEmptySub;

  /// No description provided for @musicShelfCandidates.
  ///
  /// In ar, this message translates to:
  /// **'طويلة في مكتبتك — أضفها للرف'**
  String get musicShelfCandidates;

  /// No description provided for @musicShelfAdd.
  ///
  /// In ar, this message translates to:
  /// **'أضف للرف'**
  String get musicShelfAdd;

  /// No description provided for @musicShelfAdded.
  ///
  /// In ar, this message translates to:
  /// **'أُضيف «{title}» للرف'**
  String musicShelfAdded(String title);

  /// No description provided for @musicShelfRemove.
  ///
  /// In ar, this message translates to:
  /// **'أزل من الرف'**
  String get musicShelfRemove;

  /// No description provided for @musicShelfRemoved.
  ///
  /// In ar, this message translates to:
  /// **'أُزيل «{title}» من الرف'**
  String musicShelfRemoved(String title);

  /// No description provided for @musicShelfResume.
  ///
  /// In ar, this message translates to:
  /// **'استكمل من {time}'**
  String musicShelfResume(String time);

  /// No description provided for @musicShelfStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ الاستماع'**
  String get musicShelfStart;

  /// No description provided for @musicShelfRestart.
  ///
  /// In ar, this message translates to:
  /// **'من البداية'**
  String get musicShelfRestart;

  /// No description provided for @musicShelfRemaining.
  ///
  /// In ar, this message translates to:
  /// **'بقي {time}'**
  String musicShelfRemaining(String time);

  /// No description provided for @musicShelfFinished.
  ///
  /// In ar, this message translates to:
  /// **'أنهيته — أحسنت'**
  String get musicShelfFinished;

  /// No description provided for @musicShelfNotFound.
  ///
  /// In ar, this message translates to:
  /// **'ملفه غير موجود في مكتبة هذا الجهاز — بقي على الرف بموضعه وعلاماته'**
  String get musicShelfNotFound;

  /// No description provided for @musicShelfSpeed.
  ///
  /// In ar, this message translates to:
  /// **'سرعة هذا العنصر'**
  String get musicShelfSpeed;

  /// No description provided for @musicShelfBookmarks.
  ///
  /// In ar, this message translates to:
  /// **'علامات الاستماع'**
  String get musicShelfBookmarks;

  /// No description provided for @musicShelfBookmarkAt.
  ///
  /// In ar, this message translates to:
  /// **'علامة عند {time}'**
  String musicShelfBookmarkAt(String time);

  /// No description provided for @musicShelfBookmarkAdd.
  ///
  /// In ar, this message translates to:
  /// **'علامة هنا'**
  String get musicShelfBookmarkAdd;

  /// No description provided for @musicShelfBookmarkNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة قصيرة (اختيارية)'**
  String get musicShelfBookmarkNoteHint;

  /// No description provided for @musicShelfBookmarkDelete.
  ///
  /// In ar, this message translates to:
  /// **'احذف العلامة عند {time}'**
  String musicShelfBookmarkDelete(String time);

  /// No description provided for @musicShelfBookmarkSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت العلامة عند {time}'**
  String musicShelfBookmarkSaved(String time);

  /// No description provided for @musicShelfBookmarkNeedsPlaying.
  ///
  /// In ar, this message translates to:
  /// **'شغّل هذا العنصر أولًا ثم ضع علامتك عند موضعك الحالي'**
  String get musicShelfBookmarkNeedsPlaying;

  /// No description provided for @musicShelfHonestyNote.
  ///
  /// In ar, this message translates to:
  /// **'ملفاتك المحلية فقط: لا كتالوج بودكاست ولا جلب من الشبكة. المواضع والعلامات تُحفظ بمفتاح الاسم والمدة لا بمسار الجهاز.'**
  String get musicShelfHonestyNote;

  /// No description provided for @moreToolCompareCullTitle.
  ///
  /// In ar, this message translates to:
  /// **'قارن وصفِّ'**
  String get moreToolCompareCullTitle;

  /// No description provided for @moreToolCompareCullSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'قارن صورًا جنبًا لجنب وفرز جلسة تصوير بسرعة'**
  String get moreToolCompareCullSubtitle;

  /// No description provided for @galleryCompareTitle.
  ///
  /// In ar, this message translates to:
  /// **'قارن وصفِّ'**
  String get galleryCompareTitle;

  /// No description provided for @galleryCompareAction.
  ///
  /// In ar, this message translates to:
  /// **'قارن وصفِّ المحدد'**
  String get galleryCompareAction;

  /// No description provided for @galleryCompareModeCompare.
  ///
  /// In ar, this message translates to:
  /// **'مقارنة'**
  String get galleryCompareModeCompare;

  /// No description provided for @galleryCompareModeCull.
  ///
  /// In ar, this message translates to:
  /// **'فرز سريع'**
  String get galleryCompareModeCull;

  /// No description provided for @galleryCompareSyncZoom.
  ///
  /// In ar, this message translates to:
  /// **'تكبير متزامن'**
  String get galleryCompareSyncZoom;

  /// No description provided for @galleryCompareSyncZoomSub.
  ///
  /// In ar, this message translates to:
  /// **'حرّك أو كبّر صورة فتتحرك البقية معها بنفس القدر'**
  String get galleryCompareSyncZoomSub;

  /// No description provided for @galleryCompareKeep.
  ///
  /// In ar, this message translates to:
  /// **'احتفظ'**
  String get galleryCompareKeep;

  /// No description provided for @galleryCompareTrash.
  ///
  /// In ar, this message translates to:
  /// **'للسلة'**
  String get galleryCompareTrash;

  /// No description provided for @galleryCompareSkip.
  ///
  /// In ar, this message translates to:
  /// **'تخطَّ'**
  String get galleryCompareSkip;

  /// No description provided for @galleryCompareUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get galleryCompareUndo;

  /// No description provided for @galleryCompareProgress.
  ///
  /// In ar, this message translates to:
  /// **'{current} من {total}'**
  String galleryCompareProgress(int current, int total);

  /// No description provided for @galleryCompareSummary.
  ///
  /// In ar, this message translates to:
  /// **'احتفظت بـ{keep}، وللسلة {trash}'**
  String galleryCompareSummary(int keep, int trash);

  /// No description provided for @galleryCompareApplyTrash.
  ///
  /// In ar, this message translates to:
  /// **'انقل {count} للسلة'**
  String galleryCompareApplyTrash(int count);

  /// No description provided for @galleryCompareApplyConfirm.
  ///
  /// In ar, this message translates to:
  /// **'ستُنقل {count} صورة لسلة النظام القابلة للاستعادة. لا حذف نهائي هنا.'**
  String galleryCompareApplyConfirm(int count);

  /// No description provided for @galleryCompareDoneTitle.
  ///
  /// In ar, this message translates to:
  /// **'انتهت الجلسة'**
  String get galleryCompareDoneTitle;

  /// No description provided for @galleryCompareDoneSub.
  ///
  /// In ar, this message translates to:
  /// **'راجع قراراتك ثم نفّذ النقل للسلة، أو ارجع وغيّر أي قرار.'**
  String get galleryCompareDoneSub;

  /// No description provided for @galleryCompareKeptBadge.
  ///
  /// In ar, this message translates to:
  /// **'محفوظة'**
  String get galleryCompareKeptBadge;

  /// No description provided for @galleryCompareTrashBadge.
  ///
  /// In ar, this message translates to:
  /// **'للسلة'**
  String get galleryCompareTrashBadge;

  /// No description provided for @galleryComparePhotoSemantics.
  ///
  /// In ar, this message translates to:
  /// **'صورة {index} من {total}'**
  String galleryComparePhotoSemantics(int index, int total);

  /// No description provided for @galleryCompareKeepSemantics.
  ///
  /// In ar, this message translates to:
  /// **'احتفظ بالصورة {index}'**
  String galleryCompareKeepSemantics(int index);

  /// No description provided for @galleryCompareTrashSemantics.
  ///
  /// In ar, this message translates to:
  /// **'انقل الصورة {index} للسلة'**
  String galleryCompareTrashSemantics(int index);

  /// No description provided for @galleryCompareHonestyNote.
  ///
  /// In ar, this message translates to:
  /// **'لا حذف تلقائي ولا «أفضل صورة» يقترحها التطبيق: كل قرار قرارك، والنقل لسلة النظام القابلة للاستعادة فقط.'**
  String get galleryCompareHonestyNote;

  /// No description provided for @galleryCompareTooMany.
  ///
  /// In ar, this message translates to:
  /// **'جلسة الفرز حتى {count} صورة في المرة'**
  String galleryCompareTooMany(int count);

  /// No description provided for @moreToolMedicationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'أدويتي'**
  String get moreToolMedicationsTitle;

  /// No description provided for @moreToolMedicationsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد أدوية وقياسات وتذكير بالجرعات'**
  String get moreToolMedicationsSubtitle;

  /// No description provided for @medTitle.
  ///
  /// In ar, this message translates to:
  /// **'أدويتي'**
  String get medTitle;

  /// No description provided for @medSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد تكتبها بنفسك، وتأكيد بضغطة عند كل جرعة.'**
  String get medSubtitle;

  /// No description provided for @medDisclaimer.
  ///
  /// In ar, this message translates to:
  /// **'التطبيق يذكّرك فقط بما كتبته: لا يقترح جرعات، ولا يعرف تفاعلات الأدوية، ولا يشخّص — لأي سؤال طبي اسأل طبيبك أو الصيدلي.'**
  String get medDisclaimer;

  /// No description provided for @medAdd.
  ///
  /// In ar, this message translates to:
  /// **'دواء أو قياس جديد'**
  String get medAdd;

  /// No description provided for @medEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get medEdit;

  /// No description provided for @medEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا مواعيد بعد'**
  String get medEmptyTitle;

  /// No description provided for @medEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أضف أول دواء أو قياس بمواعيده، وسيذكّرك التطبيق في وقتها.'**
  String get medEmptySubtitle;

  /// No description provided for @medNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم كما تكتبه'**
  String get medNameLabel;

  /// No description provided for @medNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: دواء الضغط'**
  String get medNameHint;

  /// No description provided for @medDoseNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظتك (اختيارية)'**
  String get medDoseNoteLabel;

  /// No description provided for @medDoseNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: بعد الأكل — تُعرض كما كتبتها'**
  String get medDoseNoteHint;

  /// No description provided for @medKindMedication.
  ///
  /// In ar, this message translates to:
  /// **'دواء'**
  String get medKindMedication;

  /// No description provided for @medKindMeasurement.
  ///
  /// In ar, this message translates to:
  /// **'قياس'**
  String get medKindMeasurement;

  /// No description provided for @medTimesLabel.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد اليوم'**
  String get medTimesLabel;

  /// No description provided for @medAddTime.
  ///
  /// In ar, this message translates to:
  /// **'أضف وقتًا'**
  String get medAddTime;

  /// No description provided for @medRemoveTime.
  ///
  /// In ar, this message translates to:
  /// **'احذف وقت {time}'**
  String medRemoveTime(String time);

  /// No description provided for @medRepeatLabel.
  ///
  /// In ar, this message translates to:
  /// **'التكرار'**
  String get medRepeatLabel;

  /// No description provided for @medRepeatDaily.
  ///
  /// In ar, this message translates to:
  /// **'كل يوم'**
  String get medRepeatDaily;

  /// No description provided for @medRepeatWeekdays.
  ///
  /// In ar, this message translates to:
  /// **'أيام محددة'**
  String get medRepeatWeekdays;

  /// No description provided for @medRepeatInterval.
  ///
  /// In ar, this message translates to:
  /// **'كل عدة أيام'**
  String get medRepeatInterval;

  /// No description provided for @medIntervalLabel.
  ///
  /// In ar, this message translates to:
  /// **'كل كم يوم؟ (من اليوم)'**
  String get medIntervalLabel;

  /// No description provided for @medInvalid.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الاسم وأضف وقتًا واحدًا على الأقل، وراجع التكرار.'**
  String get medInvalid;

  /// No description provided for @medSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ الموعد ✓'**
  String get medSaved;

  /// No description provided for @medDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذف الموعد وسجل تأكيداته'**
  String get medDeleted;

  /// No description provided for @medDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف الموعد'**
  String get medDelete;

  /// No description provided for @medDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف هذا الموعد وسجل تأكيداته نهائيًا؟'**
  String get medDeleteConfirm;

  /// No description provided for @medTodayTitle.
  ///
  /// In ar, this message translates to:
  /// **'جرعات اليوم'**
  String get medTodayTitle;

  /// No description provided for @medNoDosesToday.
  ///
  /// In ar, this message translates to:
  /// **'لا جرعات مجدولة اليوم.'**
  String get medNoDosesToday;

  /// No description provided for @medTaken.
  ///
  /// In ar, this message translates to:
  /// **'أخذته ✓'**
  String get medTaken;

  /// No description provided for @medSkipped.
  ///
  /// In ar, this message translates to:
  /// **'تخطيته'**
  String get medSkipped;

  /// No description provided for @medMarkTaken.
  ///
  /// In ar, this message translates to:
  /// **'أخذته'**
  String get medMarkTaken;

  /// No description provided for @medMarkSkipped.
  ///
  /// In ar, this message translates to:
  /// **'تخطيت'**
  String get medMarkSkipped;

  /// No description provided for @medUndoMark.
  ///
  /// In ar, this message translates to:
  /// **'تراجع عن التأكيد'**
  String get medUndoMark;

  /// No description provided for @medDueAt.
  ///
  /// In ar, this message translates to:
  /// **'في {time}'**
  String medDueAt(String time);

  /// No description provided for @medOverdue.
  ///
  /// In ar, this message translates to:
  /// **'فات وقتها بلا تأكيد'**
  String get medOverdue;

  /// No description provided for @medUpcoming.
  ///
  /// In ar, this message translates to:
  /// **'قادمة'**
  String get medUpcoming;

  /// No description provided for @medPaused.
  ///
  /// In ar, this message translates to:
  /// **'موقوف مؤقتًا'**
  String get medPaused;

  /// No description provided for @medPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get medPause;

  /// No description provided for @medResume.
  ///
  /// In ar, this message translates to:
  /// **'استئناف'**
  String get medResume;

  /// No description provided for @medAdherenceTitle.
  ///
  /// In ar, this message translates to:
  /// **'آخر ٧ أيام'**
  String get medAdherenceTitle;

  /// No description provided for @medAdherenceBody.
  ///
  /// In ar, this message translates to:
  /// **'مجدولة {scheduled} — أُخذت {taken}، تُخطيت {skipped}، بلا تأكيد {unconfirmed}. أرقام لمراجعتك أنت، لا تقييم من التطبيق.'**
  String medAdherenceBody(
      int scheduled, int taken, int skipped, int unconfirmed);

  /// No description provided for @medBackupTitle.
  ///
  /// In ar, this message translates to:
  /// **'إدخال الأدوية في النسخة المشفّرة'**
  String get medBackupTitle;

  /// No description provided for @medBackupSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بيانات صحية مستبعدة افتراضيًا. إن فعّلته، تدخل فقط في نسخة مشفّرة بكلمة مرور تصدّرها بنفسك — لا في النسخة العادية أبدًا.'**
  String get medBackupSubtitle;

  /// No description provided for @medHideNameTitle.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء الاسم من الإشعار'**
  String get medHideNameTitle;

  /// No description provided for @medHideNameSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'إشعار عام بلا اسم دواء، لمن لا يريد ظهوره على شاشة القفل.'**
  String get medHideNameSubtitle;

  /// No description provided for @medPrivacyNote.
  ///
  /// In ar, this message translates to:
  /// **'أدويتك وسجل تأكيداتك على هذا الجهاز فقط: لا حساب ولا رفع ولا نسخ سحابي. التذكيرات تخضع لمفتاح الإشعارات العام وإذن المنبهات الدقيقة في جهازك.'**
  String get medPrivacyNote;

  /// No description provided for @notifMedTitle.
  ///
  /// In ar, this message translates to:
  /// **'موعد {name}'**
  String notifMedTitle(String name);

  /// No description provided for @notifMedBody.
  ///
  /// In ar, this message translates to:
  /// **'جرعتك كما كتبتها في «أدويتي» — أكّدها من التطبيق.'**
  String get notifMedBody;

  /// No description provided for @notifMedGenericTitle.
  ///
  /// In ar, this message translates to:
  /// **'موعد جرعتك'**
  String get notifMedGenericTitle;

  /// No description provided for @notifMedMissedTitle.
  ///
  /// In ar, this message translates to:
  /// **'فات موعد {name}؟'**
  String notifMedMissedTitle(String name);

  /// No description provided for @notifMedMissedBody.
  ///
  /// In ar, this message translates to:
  /// **'مرّت ساعة على موعدها بلا تأكيد — راجع «أدويتي».'**
  String get notifMedMissedBody;

  /// No description provided for @notifMedMissedGenericTitle.
  ///
  /// In ar, this message translates to:
  /// **'فات موعد جرعة؟'**
  String get notifMedMissedGenericTitle;

  /// No description provided for @notifChannelCareName.
  ///
  /// In ar, this message translates to:
  /// **'أدويتي'**
  String get notifChannelCareName;

  /// No description provided for @notifChannelCareDesc.
  ///
  /// In ar, this message translates to:
  /// **'تذكيرات جرعات الأدوية والقياسات وتنبيه فواتها'**
  String get notifChannelCareDesc;

  /// No description provided for @moreToolPhotoStoriesTitle.
  ///
  /// In ar, this message translates to:
  /// **'قصصي'**
  String get moreToolPhotoStoriesTitle;

  /// No description provided for @moreToolPhotoStoriesSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'عرض شرائح من صورك بموسيقى مكتبتك'**
  String get moreToolPhotoStoriesSubtitle;

  /// No description provided for @moreToolRingtoneMakerTitle.
  ///
  /// In ar, this message translates to:
  /// **'صانع النغمات'**
  String get moreToolRingtoneMakerTitle;

  /// No description provided for @moreToolRingtoneMakerSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'قصّ مقطع واجعله نغمة رنين أو منبّه أو إشعار'**
  String get moreToolRingtoneMakerSubtitle;

  /// No description provided for @storiesTitle.
  ///
  /// In ar, this message translates to:
  /// **'قصصي'**
  String get storiesTitle;

  /// No description provided for @storiesEntrySub.
  ///
  /// In ar, this message translates to:
  /// **'عرض شرائح من ألبوم أو وسم أو ذكرى بموسيقى من مكتبتك'**
  String get storiesEntrySub;

  /// No description provided for @storiesIntro.
  ///
  /// In ar, this message translates to:
  /// **'القصة وصفة محفوظة (مصدر صور + مقطع + إيقاع) تُعرض داخل التطبيق. لا تصدير فيديو بعد — يمكنك مشاركة أي إطار كصورة.'**
  String get storiesIntro;

  /// No description provided for @storiesNew.
  ///
  /// In ar, this message translates to:
  /// **'قصة جديدة'**
  String get storiesNew;

  /// No description provided for @storiesEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا قصص بعد'**
  String get storiesEmptyTitle;

  /// No description provided for @storiesEmptySub.
  ///
  /// In ar, this message translates to:
  /// **'اصنع أول قصة من ألبوم أو وسم أو ذكرى، واختر لها مقطعًا من مكتبتك.'**
  String get storiesEmptySub;

  /// No description provided for @storiesPermissionTitle.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج إذن الصور'**
  String get storiesPermissionTitle;

  /// No description provided for @storiesPermissionSub.
  ///
  /// In ar, this message translates to:
  /// **'قصصي يعرض صورك من جهازك فقط، ولا يرفع شيئًا لأي مكان.'**
  String get storiesPermissionSub;

  /// No description provided for @storiesGrantPermission.
  ///
  /// In ar, this message translates to:
  /// **'منح الإذن'**
  String get storiesGrantPermission;

  /// No description provided for @storiesSourceAlbum.
  ///
  /// In ar, this message translates to:
  /// **'ألبوم'**
  String get storiesSourceAlbum;

  /// No description provided for @storiesSourceTag.
  ///
  /// In ar, this message translates to:
  /// **'وسم'**
  String get storiesSourceTag;

  /// No description provided for @storiesSourceMemory.
  ///
  /// In ar, this message translates to:
  /// **'ذكرى اليوم'**
  String get storiesSourceMemory;

  /// No description provided for @storiesSourceFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get storiesSourceFavorites;

  /// No description provided for @storiesPickSource.
  ///
  /// In ar, this message translates to:
  /// **'اختر مصدر الصور'**
  String get storiesPickSource;

  /// No description provided for @storiesNoAlbums.
  ///
  /// In ar, this message translates to:
  /// **'لا ألبومات صور على الجهاز بعد'**
  String get storiesNoAlbums;

  /// No description provided for @storiesNoTags.
  ///
  /// In ar, this message translates to:
  /// **'لا وسوم بعد — وسّم صورًا من المعرض أولًا'**
  String get storiesNoTags;

  /// No description provided for @storiesPickTrack.
  ///
  /// In ar, this message translates to:
  /// **'مقطع الموسيقى'**
  String get storiesPickTrack;

  /// No description provided for @storiesNoTrack.
  ///
  /// In ar, this message translates to:
  /// **'بلا موسيقى'**
  String get storiesNoTrack;

  /// No description provided for @storiesNoTracks.
  ///
  /// In ar, this message translates to:
  /// **'لا مقاطع في مكتبة الموسيقى بعد'**
  String get storiesNoTracks;

  /// No description provided for @storiesFromPlaylist.
  ///
  /// In ar, this message translates to:
  /// **'من قائمة: {name}'**
  String storiesFromPlaylist(String name);

  /// No description provided for @storiesInterval.
  ///
  /// In ar, this message translates to:
  /// **'كل صورة {seconds} ثوانٍ'**
  String storiesInterval(int seconds);

  /// No description provided for @storiesShuffle.
  ///
  /// In ar, this message translates to:
  /// **'ترتيب مخلوط'**
  String get storiesShuffle;

  /// No description provided for @storiesNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم القصة'**
  String get storiesNameLabel;

  /// No description provided for @storiesSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ القصة'**
  String get storiesSave;

  /// No description provided for @storiesSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت القصة'**
  String get storiesSaved;

  /// No description provided for @storiesCapReached.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لحد القصص المحفوظة — احذف قصة قديمة أولًا'**
  String get storiesCapReached;

  /// No description provided for @storiesDeleteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف القصة؟'**
  String get storiesDeleteTitle;

  /// No description provided for @storiesDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'تُحذف الوصفة فقط؛ صورك وموسيقاك لا تُمسّ.'**
  String get storiesDeleteBody;

  /// No description provided for @storiesDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حُذفت القصة'**
  String get storiesDeleted;

  /// No description provided for @storiesPlay.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل القصة'**
  String get storiesPlay;

  /// No description provided for @storiesSourceMissing.
  ///
  /// In ar, this message translates to:
  /// **'مصدر الصور «{name}» غير موجود على هذا الجهاز بعد'**
  String storiesSourceMissing(String name);

  /// No description provided for @storiesTrackMissing.
  ///
  /// In ar, this message translates to:
  /// **'المقطع «{name}» غير موجود في مكتبة هذا الجهاز — ستُعرض القصة بلا موسيقى'**
  String storiesTrackMissing(String name);

  /// No description provided for @storiesNoPhotos.
  ///
  /// In ar, this message translates to:
  /// **'لا صور في هذا المصدر الآن'**
  String get storiesNoPhotos;

  /// No description provided for @storiesPhotosCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} صورة'**
  String storiesPhotosCount(int count);

  /// No description provided for @storiesTruncated.
  ///
  /// In ar, this message translates to:
  /// **'يُعرض أول {count} صورة فقط في العرض الواحد'**
  String storiesTruncated(int count);

  /// No description provided for @storiesPause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get storiesPause;

  /// No description provided for @storiesResume.
  ///
  /// In ar, this message translates to:
  /// **'استئناف العرض'**
  String get storiesResume;

  /// No description provided for @storiesNext.
  ///
  /// In ar, this message translates to:
  /// **'الصورة التالية'**
  String get storiesNext;

  /// No description provided for @storiesPrevious.
  ///
  /// In ar, this message translates to:
  /// **'الصورة السابقة'**
  String get storiesPrevious;

  /// No description provided for @storiesShareFrame.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة هذا الإطار كصورة'**
  String get storiesShareFrame;

  /// No description provided for @storiesShareFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت مشاركة الإطار'**
  String get storiesShareFailed;

  /// No description provided for @storiesSlideSemantic.
  ///
  /// In ar, this message translates to:
  /// **'صورة {index} من {count}'**
  String storiesSlideSemantic(int index, int count);

  /// No description provided for @storiesNowPlaying.
  ///
  /// In ar, this message translates to:
  /// **'يُعزف الآن: {name}'**
  String storiesNowPlaying(String name);

  /// No description provided for @storiesMusicPausedOnExit.
  ///
  /// In ar, this message translates to:
  /// **'تتوقف موسيقى القصة عند إغلاق العرض'**
  String get storiesMusicPausedOnExit;

  /// No description provided for @ringtoneTitle.
  ///
  /// In ar, this message translates to:
  /// **'صانع النغمات'**
  String get ringtoneTitle;

  /// No description provided for @ringtoneEntrySub.
  ///
  /// In ar, this message translates to:
  /// **'قصّ مقطع واجعله نغمة رنين أو منبّه أو إشعار'**
  String get ringtoneEntrySub;

  /// No description provided for @ringtoneIntro.
  ///
  /// In ar, this message translates to:
  /// **'اختر مقطعًا وحدّد الجزء (من ثانية إلى 40 ثانية)، ثم عيّنه نغمة. التعيين يحتاج إذن تعديل إعدادات النظام؛ إن لم تمنحه يُحفظ الملف في مجلد النغمات كبديل صريح.'**
  String get ringtoneIntro;

  /// No description provided for @ringtonePickTrack.
  ///
  /// In ar, this message translates to:
  /// **'اختر مقطعًا'**
  String get ringtonePickTrack;

  /// No description provided for @ringtoneSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في مكتبتك'**
  String get ringtoneSearchHint;

  /// No description provided for @ringtoneNoTracks.
  ///
  /// In ar, this message translates to:
  /// **'لا مقاطع في مكتبة الموسيقى بعد'**
  String get ringtoneNoTracks;

  /// No description provided for @ringtoneKindRingtone.
  ///
  /// In ar, this message translates to:
  /// **'نغمة رنين'**
  String get ringtoneKindRingtone;

  /// No description provided for @ringtoneKindAlarm.
  ///
  /// In ar, this message translates to:
  /// **'منبّه'**
  String get ringtoneKindAlarm;

  /// No description provided for @ringtoneKindNotification.
  ///
  /// In ar, this message translates to:
  /// **'إشعار'**
  String get ringtoneKindNotification;

  /// No description provided for @ringtoneNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم النغمة'**
  String get ringtoneNameLabel;

  /// No description provided for @ringtoneStart.
  ///
  /// In ar, this message translates to:
  /// **'البداية'**
  String get ringtoneStart;

  /// No description provided for @ringtoneEnd.
  ///
  /// In ar, this message translates to:
  /// **'النهاية'**
  String get ringtoneEnd;

  /// No description provided for @ringtoneSelectionLength.
  ///
  /// In ar, this message translates to:
  /// **'طول التحديد {seconds} ثانية'**
  String ringtoneSelectionLength(String seconds);

  /// No description provided for @ringtonePreview.
  ///
  /// In ar, this message translates to:
  /// **'سماع التحديد'**
  String get ringtonePreview;

  /// No description provided for @ringtonePreviewStop.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف السماع'**
  String get ringtonePreviewStop;

  /// No description provided for @ringtoneMake.
  ///
  /// In ar, this message translates to:
  /// **'اجعله نغمة'**
  String get ringtoneMake;

  /// No description provided for @ringtoneBusy.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ القصّ والتعيين…'**
  String get ringtoneBusy;

  /// No description provided for @ringtoneSetDone.
  ///
  /// In ar, this message translates to:
  /// **'تم — عُيّنت «{name}» افتراضية'**
  String ringtoneSetDone(String name);

  /// No description provided for @ringtoneSavedOnly.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت «{name}» في مجلد النغمات، ولم تُعيَّن افتراضية'**
  String ringtoneSavedOnly(String name);

  /// No description provided for @ringtoneFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر صنع النغمة — لم يُحفظ شيء'**
  String get ringtoneFailed;

  /// No description provided for @ringtonePermissionTitle.
  ///
  /// In ar, this message translates to:
  /// **'إذن تعديل إعدادات النظام'**
  String get ringtonePermissionTitle;

  /// No description provided for @ringtonePermissionBody.
  ///
  /// In ar, this message translates to:
  /// **'لتعيين النغمة افتراضية يحتاج الثعلب إذن «تعديل إعدادات النظام» من شاشة نظام خاصة. إن لم تمنحه، تُحفظ النغمة في مجلدها وتختارها بنفسك من إعدادات الصوت.'**
  String get ringtonePermissionBody;

  /// No description provided for @ringtoneOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح شاشة الإذن'**
  String get ringtoneOpenSettings;

  /// No description provided for @ringtoneSaveOnlyInstead.
  ///
  /// In ar, this message translates to:
  /// **'حفظ في المجلد فقط'**
  String get ringtoneSaveOnlyInstead;

  /// No description provided for @ringtoneShareFile.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة ملف النغمة'**
  String get ringtoneShareFile;

  /// No description provided for @ringtoneTooShort.
  ///
  /// In ar, this message translates to:
  /// **'التحديد أقصر من ثانية — وسّعه قليلًا'**
  String get ringtoneTooShort;

  /// No description provided for @ringtoneTooLong.
  ///
  /// In ar, this message translates to:
  /// **'التحديد أطول من 40 ثانية — أنظمة الرنين لا تقبل أطول من ذلك عادةً'**
  String get ringtoneTooLong;

  /// No description provided for @ringtoneInvalidRange.
  ///
  /// In ar, this message translates to:
  /// **'تحديد غير صالح داخل هذا المقطع'**
  String get ringtoneInvalidRange;

  /// No description provided for @ringtoneUnknownDuration.
  ///
  /// In ar, this message translates to:
  /// **'مدة هذا المقطع غير معروفة، فلا يمكن قصّه بصدق'**
  String get ringtoneUnknownDuration;

  /// No description provided for @ringtoneHistoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'نغمات صنعتها'**
  String get ringtoneHistoryTitle;

  /// No description provided for @ringtoneHistoryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا نغمات مصنوعة بعد'**
  String get ringtoneHistoryEmpty;

  /// No description provided for @ringtoneHistorySet.
  ///
  /// In ar, this message translates to:
  /// **'عُيّنت افتراضية'**
  String get ringtoneHistorySet;

  /// No description provided for @ringtoneHistorySaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت في المجلد فقط'**
  String get ringtoneHistorySaved;

  /// No description provided for @ringtoneFromSource.
  ///
  /// In ar, this message translates to:
  /// **'من: {name}'**
  String ringtoneFromSource(String name);

  /// No description provided for @ringtoneMakeFromTrimmer.
  ///
  /// In ar, this message translates to:
  /// **'اجعله نغمة'**
  String get ringtoneMakeFromTrimmer;

  /// No description provided for @moreToolPracticeStudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'استوديو التدريب'**
  String get moreToolPracticeStudioTitle;

  /// No description provided for @moreToolPracticeStudioSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'كرّر مقطع A–B بسرعة أبطأ ومترونوم'**
  String get moreToolPracticeStudioSubtitle;

  /// No description provided for @moreToolTranscriptDeskTitle.
  ///
  /// In ar, this message translates to:
  /// **'مكتب التفريغ اليدوي'**
  String get moreToolTranscriptDeskTitle;

  /// No description provided for @moreToolTranscriptDeskSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'فرّغ بيدك بأختام زمنية وصدّر نصًا أو SRT'**
  String get moreToolTranscriptDeskSubtitle;

  /// No description provided for @practiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'استوديو التدريب'**
  String get practiceTitle;

  /// No description provided for @practiceEntrySub.
  ///
  /// In ar, this message translates to:
  /// **'تكرار A–B وإبطاء ومترونوم للتعلم والحفظ'**
  String get practiceEntrySub;

  /// No description provided for @practiceHonest.
  ///
  /// In ar, this message translates to:
  /// **'السرعة من مشغّل التطبيق نفسه، والمترونوم نبضة مولّدة على جهازك — بلا ملفات صوت وبلا شبكة.'**
  String get practiceHonest;

  /// No description provided for @practicePickTrack.
  ///
  /// In ar, this message translates to:
  /// **'اختر مقطعًا للتدريب'**
  String get practicePickTrack;

  /// No description provided for @practiceChangeTrack.
  ///
  /// In ar, this message translates to:
  /// **'تغيير المقطع'**
  String get practiceChangeTrack;

  /// No description provided for @practiceSetA.
  ///
  /// In ar, this message translates to:
  /// **'تعيين A هنا'**
  String get practiceSetA;

  /// No description provided for @practiceSetB.
  ///
  /// In ar, this message translates to:
  /// **'تعيين B هنا'**
  String get practiceSetB;

  /// No description provided for @practiceLoop.
  ///
  /// In ar, this message translates to:
  /// **'تكرار A–B'**
  String get practiceLoop;

  /// No description provided for @practiceSpeed.
  ///
  /// In ar, this message translates to:
  /// **'السرعة'**
  String get practiceSpeed;

  /// No description provided for @practiceMetronome.
  ///
  /// In ar, this message translates to:
  /// **'المترونوم'**
  String get practiceMetronome;

  /// No description provided for @practiceBpm.
  ///
  /// In ar, this message translates to:
  /// **'{bpm} نبضة/دقيقة'**
  String practiceBpm(int bpm);

  /// No description provided for @practiceMetronomeStart.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل المترونوم'**
  String get practiceMetronomeStart;

  /// No description provided for @practiceMetronomeStop.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف المترونوم'**
  String get practiceMetronomeStop;

  /// No description provided for @practiceSaveSegment.
  ///
  /// In ar, this message translates to:
  /// **'حفظ مقطع التدريب'**
  String get practiceSaveSegment;

  /// No description provided for @practiceSegmentName.
  ///
  /// In ar, this message translates to:
  /// **'اسم مقطع التدريب'**
  String get practiceSegmentName;

  /// No description provided for @practiceSegmentNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: المقطع الصعب، آية الحفظ…'**
  String get practiceSegmentNameHint;

  /// No description provided for @practiceSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ مقطع التدريب'**
  String get practiceSaved;

  /// No description provided for @practiceInvalidRange.
  ///
  /// In ar, this message translates to:
  /// **'عيّن A قبل B داخل المقطع أولًا'**
  String get practiceInvalidRange;

  /// No description provided for @practiceSegmentsTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقاطع تدريبي'**
  String get practiceSegmentsTitle;

  /// No description provided for @practiceSegmentsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا مقاطع محفوظة بعد — عيّن A وB واحفظ أول مقطع'**
  String get practiceSegmentsEmpty;

  /// No description provided for @practicePlaySegment.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل مقطع التدريب {name}'**
  String practicePlaySegment(String name);

  /// No description provided for @practiceDeleteSegment.
  ///
  /// In ar, this message translates to:
  /// **'حذف مقطع التدريب {name}'**
  String practiceDeleteSegment(String name);

  /// No description provided for @practiceTrackMissing.
  ///
  /// In ar, this message translates to:
  /// **'ملف هذا المقطع غير موجود على هذا الجهاز'**
  String get practiceTrackMissing;

  /// No description provided for @practiceRange.
  ///
  /// In ar, this message translates to:
  /// **'{start} ← {end}'**
  String practiceRange(String start, String end);

  /// No description provided for @practiceChaptersTitle.
  ///
  /// In ar, this message translates to:
  /// **'من فصول التسجيل'**
  String get practiceChaptersTitle;

  /// No description provided for @practiceChapterHint.
  ///
  /// In ar, this message translates to:
  /// **'نقر فصل يجعله A والفصل التالي B'**
  String get practiceChapterHint;

  /// No description provided for @practicePosition.
  ///
  /// In ar, this message translates to:
  /// **'الموضع {position} من {duration}'**
  String practicePosition(String position, String duration);

  /// No description provided for @transcriptTitle.
  ///
  /// In ar, this message translates to:
  /// **'مكتب التفريغ اليدوي'**
  String get transcriptTitle;

  /// No description provided for @transcriptEntrySub.
  ///
  /// In ar, this message translates to:
  /// **'تفريغ بيدك: أختام زمنية وتصدير وبطاقات مراجعة'**
  String get transcriptEntrySub;

  /// No description provided for @transcriptHonest.
  ///
  /// In ar, this message translates to:
  /// **'تفريغ بيدك صراحة — لا تفريغ تلقائي في التطبيق. شغّل ببطء، واكتب، واختم بضغطة.'**
  String get transcriptHonest;

  /// No description provided for @transcriptPickTrack.
  ///
  /// In ar, this message translates to:
  /// **'اختر تسجيلًا أو درسًا لتفريغه'**
  String get transcriptPickTrack;

  /// No description provided for @transcriptChangeTrack.
  ///
  /// In ar, this message translates to:
  /// **'تغيير المقطع'**
  String get transcriptChangeTrack;

  /// No description provided for @transcriptAddLine.
  ///
  /// In ar, this message translates to:
  /// **'إضافة سطر عند الموضع الحالي'**
  String get transcriptAddLine;

  /// No description provided for @transcriptLineHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب ما تسمعه الآن…'**
  String get transcriptLineHint;

  /// No description provided for @transcriptLinesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا أسطر بعد — شغّل المقطع واكتب أول سطر بختمه الزمني'**
  String get transcriptLinesEmpty;

  /// No description provided for @transcriptExportSrt.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة SRT'**
  String get transcriptExportSrt;

  /// No description provided for @transcriptExportText.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة نص'**
  String get transcriptExportText;

  /// No description provided for @transcriptCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ التفريغ'**
  String get transcriptCopy;

  /// No description provided for @transcriptCopied.
  ///
  /// In ar, this message translates to:
  /// **'نُسخ التفريغ'**
  String get transcriptCopied;

  /// No description provided for @transcriptToFlashcards.
  ///
  /// In ar, this message translates to:
  /// **'تحويل الأسطر لبطاقات مراجعة'**
  String get transcriptToFlashcards;

  /// No description provided for @transcriptFlashcardsAdded.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لا بطاقات جديدة — موجودة أصلًا} =1{أُضيفت بطاقة مراجعة واحدة} =2{أُضيفت بطاقتا مراجعة} few{أُضيفت {count} بطاقات مراجعة} many{أُضيفت {count} بطاقة مراجعة} other{أُضيفت {count} بطاقة مراجعة}}'**
  String transcriptFlashcardsAdded(int count);

  /// No description provided for @transcriptEditLine.
  ///
  /// In ar, this message translates to:
  /// **'تعديل سطر {time}'**
  String transcriptEditLine(String time);

  /// No description provided for @transcriptDeleteLine.
  ///
  /// In ar, this message translates to:
  /// **'حذف سطر {time}'**
  String transcriptDeleteLine(String time);

  /// No description provided for @transcriptSeekLine.
  ///
  /// In ar, this message translates to:
  /// **'القفز إلى {time} وتشغيله'**
  String transcriptSeekLine(String time);

  /// No description provided for @transcriptCardFront.
  ///
  /// In ar, this message translates to:
  /// **'{title} عند {time} — ماذا قيل؟'**
  String transcriptCardFront(String title, String time);

  /// No description provided for @transcriptSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ السطر'**
  String get transcriptSaved;

  /// No description provided for @recorderStartRecording.
  ///
  /// In ar, this message translates to:
  /// **'بدء التسجيل'**
  String get recorderStartRecording;

  /// No description provided for @recorderStopAndSave.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف التسجيل وحفظه'**
  String get recorderStopAndSave;

  /// No description provided for @recorderChapterDeleteHint.
  ///
  /// In ar, this message translates to:
  /// **'ضغط مطوّل لحذف الفصل'**
  String get recorderChapterDeleteHint;

  /// No description provided for @musicLoadingLibrary.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل مكتبتك…'**
  String get musicLoadingLibrary;

  /// No description provided for @recorderLoading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تحميل تسجيلاتك…'**
  String get recorderLoading;

  /// No description provided for @moreToolDashboardTitle.
  ///
  /// In ar, this message translates to:
  /// **'لوحتي'**
  String get moreToolDashboardTitle;

  /// No description provided for @moreToolDashboardSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بلاطات حية من أقسامك الأربعة بترتيبك'**
  String get moreToolDashboardSubtitle;

  /// No description provided for @dashboardTitle.
  ///
  /// In ar, this message translates to:
  /// **'لوحتي'**
  String get dashboardTitle;

  /// No description provided for @dashboardHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب مقبض أي بلاطة لترتيبها، ونقرها يفتح ركنها الأصلي. الأرقام من مصادرها مباشرة، والبلاطة بلا بيانات تقول ذلك.'**
  String get dashboardHint;

  /// No description provided for @dashboardHabitsTitle.
  ///
  /// In ar, this message translates to:
  /// **'عاداتي اليوم'**
  String get dashboardHabitsTitle;

  /// No description provided for @dashboardHabitsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا عادات بعد — أنشئ أول عادة'**
  String get dashboardHabitsEmpty;

  /// No description provided for @dashboardFocusTitle.
  ///
  /// In ar, this message translates to:
  /// **'تركيز اليوم'**
  String get dashboardFocusTitle;

  /// No description provided for @dashboardFocusValue.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} من {goal} دقيقة'**
  String dashboardFocusValue(int minutes, int goal);

  /// No description provided for @dashboardFocusEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا جلسات تركيز اليوم بعد'**
  String get dashboardFocusEmpty;

  /// No description provided for @dashboardMedicationTitle.
  ///
  /// In ar, this message translates to:
  /// **'الدواء القادم'**
  String get dashboardMedicationTitle;

  /// No description provided for @dashboardMedicationValue.
  ///
  /// In ar, this message translates to:
  /// **'{name} • {time}'**
  String dashboardMedicationValue(String name, String time);

  /// No description provided for @dashboardMedicationTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'{name} • غدًا {time}'**
  String dashboardMedicationTomorrow(String name, String time);

  /// No description provided for @dashboardMedicationEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا أدوية مجدولة'**
  String get dashboardMedicationEmpty;

  /// No description provided for @dashboardSmartAlbumsTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبوماتي الذكية'**
  String get dashboardSmartAlbumsTitle;

  /// No description provided for @dashboardSmartAlbumsValue.
  ///
  /// In ar, this message translates to:
  /// **'{count} ألبوم بقواعدك'**
  String dashboardSmartAlbumsValue(int count);

  /// No description provided for @dashboardSmartAlbumsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا ألبومات ذكية بعد'**
  String get dashboardSmartAlbumsEmpty;

  /// No description provided for @dashboardListeningTitle.
  ///
  /// In ar, this message translates to:
  /// **'استماعي'**
  String get dashboardListeningTitle;

  /// No description provided for @dashboardListeningValue.
  ///
  /// In ar, this message translates to:
  /// **'{hours} ساعة و{minutes} دقيقة إجمالًا'**
  String dashboardListeningValue(int hours, int minutes);

  /// No description provided for @dashboardListeningMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة إجمالًا'**
  String dashboardListeningMinutes(int minutes);

  /// No description provided for @dashboardListeningEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا استماع محسوب بعد'**
  String get dashboardListeningEmpty;

  /// No description provided for @dashboardDragHandle.
  ///
  /// In ar, this message translates to:
  /// **'اسحب لترتيب بلاطة {title}'**
  String dashboardDragHandle(String title);

  /// No description provided for @dashboardTileSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{title}: {value}'**
  String dashboardTileSemantics(String title, String value);

  /// No description provided for @privateAlbumTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبومي الخاص'**
  String get privateAlbumTitle;

  /// No description provided for @privateAlbumLockedTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبومك الخاص مقفل'**
  String get privateAlbumLockedTitle;

  /// No description provided for @privateAlbumLockedBody.
  ///
  /// In ar, this message translates to:
  /// **'ما أخفيته لا يظهر في شبكة المعرض ولا بحثه ولا المفضلة داخل الثعلب. افتحه ببصمة جهازك أو رمزه. تنبيه صادق: هذا إخفاء داخل الثعلب فقط وليس تشفيرًا — الملفات تبقى في تخزين الجهاز وتظهر في تطبيقات أخرى.'**
  String get privateAlbumLockedBody;

  /// No description provided for @privateAlbumUnlock.
  ///
  /// In ar, this message translates to:
  /// **'فتح ببصمة الجهاز أو رمزه'**
  String get privateAlbumUnlock;

  /// No description provided for @privateAlbumUnlockFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم تتم المصادقة، وبقي الألبوم مقفلًا.'**
  String get privateAlbumUnlockFailed;

  /// No description provided for @privateAlbumGateUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بصمة ولا رمز قفل على هذا الجهاز، فلا يمكن حماية الألبوم الخاص. فعّل قفل شاشة من إعدادات الجهاز أولًا.'**
  String get privateAlbumGateUnavailable;

  /// No description provided for @privateAlbumAuthReason.
  ///
  /// In ar, this message translates to:
  /// **'افتح ألبومك الخاص'**
  String get privateAlbumAuthReason;

  /// No description provided for @privateAlbumHideAction.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء في ألبومي الخاص'**
  String get privateAlbumHideAction;

  /// No description provided for @privateAlbumUnhideAction.
  ///
  /// In ar, this message translates to:
  /// **'إظهار من ألبومي الخاص'**
  String get privateAlbumUnhideAction;

  /// No description provided for @privateAlbumHideConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء في ألبومك الخاص؟'**
  String get privateAlbumHideConfirmTitle;

  /// No description provided for @privateAlbumHideConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'ستختفي العناصر المحددة من شبكة المعرض وبحثه والمفضلة داخل الثعلب، وتجدها في «ألبومي الخاص» بعد بصمة جهازك أو رمزه. هذا إخفاء داخل الثعلب فقط وليس تشفيرًا: الملفات تبقى على الجهاز وتظهر في تطبيقات أخرى.'**
  String get privateAlbumHideConfirmBody;

  /// No description provided for @privateAlbumHiddenCount.
  ///
  /// In ar, this message translates to:
  /// **'أُخفي {count} عنصر في ألبومك الخاص'**
  String privateAlbumHiddenCount(int count);

  /// No description provided for @privateAlbumUnhiddenCount.
  ///
  /// In ar, this message translates to:
  /// **'أُظهر {count} عنصر من ألبومك الخاص'**
  String privateAlbumUnhiddenCount(int count);

  /// No description provided for @privateAlbumHideAlbum.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء هذا الألبوم كاملًا'**
  String get privateAlbumHideAlbum;

  /// No description provided for @privateAlbumAlbumHidden.
  ///
  /// In ar, this message translates to:
  /// **'أُخفي ألبوم «{name}» كاملًا'**
  String privateAlbumAlbumHidden(String name);

  /// No description provided for @privateAlbumHiddenAlbumsTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبومات مخفية كاملة'**
  String get privateAlbumHiddenAlbumsTitle;

  /// No description provided for @privateAlbumUnhideAlbum.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الألبوم'**
  String get privateAlbumUnhideAlbum;

  /// No description provided for @privateAlbumAlbumUnhidden.
  ///
  /// In ar, this message translates to:
  /// **'أُظهر ألبوم «{name}»'**
  String privateAlbumAlbumUnhidden(String name);

  /// No description provided for @privateAlbumStillHiddenByAlbum.
  ///
  /// In ar, this message translates to:
  /// **'بعض العناصر ما تزال مخفية لأن ألبومها مخفي كاملًا؛ أظهر الألبوم من قسم الألبومات المخفية.'**
  String get privateAlbumStillHiddenByAlbum;

  /// No description provided for @privateAlbumEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا شيء مخفي بعد'**
  String get privateAlbumEmptyTitle;

  /// No description provided for @privateAlbumEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'حدّد صورًا أو فيديوهات في المعرض واختر «إخفاء في ألبومي الخاص»، أو أخفِ ألبومًا كاملًا بالضغط المطوّل عليه.'**
  String get privateAlbumEmptyBody;

  /// No description provided for @privateAlbumHonestNote.
  ///
  /// In ar, this message translates to:
  /// **'الإخفاء داخل الثعلب فقط وليس تشفيرًا: الملفات تبقى في تخزين الجهاز وتظهر في تطبيقات أخرى. قائمة الإخفاء لا تدخل أي نسخة احتياطية.'**
  String get privateAlbumHonestNote;

  /// No description provided for @privateAlbumLockNow.
  ///
  /// In ar, this message translates to:
  /// **'قفل الآن'**
  String get privateAlbumLockNow;

  /// No description provided for @moreToolPrivateAlbumTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألبومي الخاص'**
  String get moreToolPrivateAlbumTitle;

  /// No description provided for @moreToolPrivateAlbumSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'صور مخفية من المعرض خلف بصمة جهازك'**
  String get moreToolPrivateAlbumSubtitle;

  /// No description provided for @moreToolExpensesTitle.
  ///
  /// In ar, this message translates to:
  /// **'مصروفاتي'**
  String get moreToolExpensesTitle;

  /// No description provided for @moreToolExpensesSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مصروفات ودخل وميزانية شهرية على جهازك'**
  String get moreToolExpensesSubtitle;

  /// No description provided for @expensesTitle.
  ///
  /// In ar, this message translates to:
  /// **'مصروفاتي'**
  String get expensesTitle;

  /// No description provided for @expensesAdd.
  ///
  /// In ar, this message translates to:
  /// **'قيد جديد'**
  String get expensesAdd;

  /// No description provided for @expensesEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل القيد'**
  String get expensesEdit;

  /// No description provided for @expensesDeleteConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف هذا القيد؟'**
  String get expensesDeleteConfirmTitle;

  /// No description provided for @expensesDeleteConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف القيد نهائيًا من جهازك.'**
  String get expensesDeleteConfirmBody;

  /// No description provided for @expensesKindExpense.
  ///
  /// In ar, this message translates to:
  /// **'مصروف'**
  String get expensesKindExpense;

  /// No description provided for @expensesKindIncome.
  ///
  /// In ar, this message translates to:
  /// **'دخل'**
  String get expensesKindIncome;

  /// No description provided for @expensesAmountLabel.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get expensesAmountLabel;

  /// No description provided for @expensesAmountHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: 150.50'**
  String get expensesAmountHint;

  /// No description provided for @expensesAmountInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخل مبلغًا موجبًا بخانتين عشريتين على الأكثر.'**
  String get expensesAmountInvalid;

  /// No description provided for @expensesCategoryLabel.
  ///
  /// In ar, this message translates to:
  /// **'الفئة'**
  String get expensesCategoryLabel;

  /// No description provided for @expensesCatFood.
  ///
  /// In ar, this message translates to:
  /// **'طعام وشراب'**
  String get expensesCatFood;

  /// No description provided for @expensesCatTransport.
  ///
  /// In ar, this message translates to:
  /// **'مواصلات'**
  String get expensesCatTransport;

  /// No description provided for @expensesCatHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get expensesCatHome;

  /// No description provided for @expensesCatBills.
  ///
  /// In ar, this message translates to:
  /// **'فواتير وخدمات'**
  String get expensesCatBills;

  /// No description provided for @expensesCatHealth.
  ///
  /// In ar, this message translates to:
  /// **'صحة'**
  String get expensesCatHealth;

  /// No description provided for @expensesCatEducation.
  ///
  /// In ar, this message translates to:
  /// **'تعليم'**
  String get expensesCatEducation;

  /// No description provided for @expensesCatFamily.
  ///
  /// In ar, this message translates to:
  /// **'العائلة'**
  String get expensesCatFamily;

  /// No description provided for @expensesCatCharity.
  ///
  /// In ar, this message translates to:
  /// **'صدقة وزكاة'**
  String get expensesCatCharity;

  /// No description provided for @expensesCatShopping.
  ///
  /// In ar, this message translates to:
  /// **'تسوّق'**
  String get expensesCatShopping;

  /// No description provided for @expensesCatSalary.
  ///
  /// In ar, this message translates to:
  /// **'راتب'**
  String get expensesCatSalary;

  /// No description provided for @expensesCatBusiness.
  ///
  /// In ar, this message translates to:
  /// **'عمل وتجارة'**
  String get expensesCatBusiness;

  /// No description provided for @expensesCatGift.
  ///
  /// In ar, this message translates to:
  /// **'هدية'**
  String get expensesCatGift;

  /// No description provided for @expensesCatOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get expensesCatOther;

  /// No description provided for @expensesNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة (اختيارية)'**
  String get expensesNoteLabel;

  /// No description provided for @expensesNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: سوبر ماركت'**
  String get expensesNoteHint;

  /// No description provided for @expensesDateLabel.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ'**
  String get expensesDateLabel;

  /// No description provided for @expensesIncomeTotal.
  ///
  /// In ar, this message translates to:
  /// **'دخل الشهر'**
  String get expensesIncomeTotal;

  /// No description provided for @expensesExpenseTotal.
  ///
  /// In ar, this message translates to:
  /// **'مصروف الشهر'**
  String get expensesExpenseTotal;

  /// No description provided for @expensesNetTotal.
  ///
  /// In ar, this message translates to:
  /// **'الصافي'**
  String get expensesNetTotal;

  /// No description provided for @expensesBudgetLabel.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية الشهرية'**
  String get expensesBudgetLabel;

  /// No description provided for @expensesBudgetSet.
  ///
  /// In ar, this message translates to:
  /// **'تعيين الميزانية'**
  String get expensesBudgetSet;

  /// No description provided for @expensesBudgetNone.
  ///
  /// In ar, this message translates to:
  /// **'بلا ميزانية شهرية بعد'**
  String get expensesBudgetNone;

  /// No description provided for @expensesBudgetRemaining.
  ///
  /// In ar, this message translates to:
  /// **'تبقّى {amount} من الميزانية'**
  String expensesBudgetRemaining(String amount);

  /// No description provided for @expensesBudgetOver.
  ///
  /// In ar, this message translates to:
  /// **'تجاوزت الميزانية بمقدار {amount}'**
  String expensesBudgetOver(String amount);

  /// No description provided for @expensesBudgetSemantic.
  ///
  /// In ar, this message translates to:
  /// **'مصروف الشهر {spent} من ميزانية {budget}'**
  String expensesBudgetSemantic(String spent, String budget);

  /// No description provided for @expensesByCategoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'المصروف حسب الفئة'**
  String get expensesByCategoryTitle;

  /// No description provided for @expensesEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا قيود هذا الشهر'**
  String get expensesEmptyTitle;

  /// No description provided for @expensesEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'أضف أول مصروف أو دخل بزر «قيد جديد»، وستظهر ملخصات الشهر هنا.'**
  String get expensesEmptyBody;

  /// No description provided for @expensesSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في الملاحظات والفئات'**
  String get expensesSearchHint;

  /// No description provided for @expensesSearchEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا قيود تطابق بحثك.'**
  String get expensesSearchEmpty;

  /// No description provided for @expensesPrevMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر السابق'**
  String get expensesPrevMonth;

  /// No description provided for @expensesNextMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر التالي'**
  String get expensesNextMonth;

  /// No description provided for @expensesCurrencyLabel.
  ///
  /// In ar, this message translates to:
  /// **'رمز العملة'**
  String get expensesCurrencyLabel;

  /// No description provided for @expensesCurrencyHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ج.م أو EGP'**
  String get expensesCurrencyHint;

  /// No description provided for @expensesCurrencyNote.
  ///
  /// In ar, this message translates to:
  /// **'عملة واحدة لكل القيود. تغيير الرمز لا يحوّل المبالغ ولا يعيد تقييمها.'**
  String get expensesCurrencyNote;

  /// No description provided for @expensesBackupTitle.
  ///
  /// In ar, this message translates to:
  /// **'إدخال المصروفات في النسخة المشفّرة'**
  String get expensesBackupTitle;

  /// No description provided for @expensesBackupSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بيانات مالية مستبعدة افتراضيًا. إن فعّلته، تدخل فقط في نسخة مشفّرة بكلمة مرور تصدّرها بنفسك — لا في النسخة العادية أبدًا.'**
  String get expensesBackupSubtitle;

  /// No description provided for @expensesRemindTitle.
  ///
  /// In ar, this message translates to:
  /// **'تذكير نهاية الشهر'**
  String get expensesRemindTitle;

  /// No description provided for @expensesRemindSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه عام آخر يوم من الشهر لمراجعة مصروفاتك، بلا أي مبلغ في نصه.'**
  String get expensesRemindSubtitle;

  /// No description provided for @expensesZakatButton.
  ///
  /// In ar, this message translates to:
  /// **'اقتراح رصيد نقدي للزكاة'**
  String get expensesZakatButton;

  /// No description provided for @expensesZakatConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'فتح حاسبة الزكاة بهذا الرصيد؟'**
  String get expensesZakatConfirmTitle;

  /// No description provided for @expensesZakatConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'صافي كل قيودك المسجّلة {amount}. سيُكتب في خانة النقد بالحاسبة لتعدّله أو تؤكّده بنفسك؛ لا يُحفظ ولا يُرسل لأي مكان.'**
  String expensesZakatConfirmBody(String amount);

  /// No description provided for @expensesZakatConfirmAction.
  ///
  /// In ar, this message translates to:
  /// **'فتح الحاسبة'**
  String get expensesZakatConfirmAction;

  /// No description provided for @expensesZakatNoBalance.
  ///
  /// In ar, this message translates to:
  /// **'صافي قيودك ليس موجبًا، فلا رصيد يُقترح للزكاة.'**
  String get expensesZakatNoBalance;

  /// No description provided for @expensesHonestNote.
  ///
  /// In ar, this message translates to:
  /// **'لا ربط بنكي ولا أسعار صرف: قيود تكتبها بنفسك وتبقى على جهازك.'**
  String get expensesHonestNote;

  /// No description provided for @notifExpensesTitle.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة مصروفات الشهر'**
  String get notifExpensesTitle;

  /// No description provided for @notifExpensesBody.
  ///
  /// In ar, this message translates to:
  /// **'آخر يوم من الشهر: راجع مصروفاتك وميزانيتك في «مصروفاتي».'**
  String get notifExpensesBody;

  /// No description provided for @moreToolScannerTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماسح المستندات'**
  String get moreToolScannerTitle;

  /// No description provided for @moreToolScannerSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر مستندًا وقصّه يدويًا واحفظه PDF'**
  String get moreToolScannerSubtitle;

  /// No description provided for @moreToolShareInboxTitle.
  ///
  /// In ar, this message translates to:
  /// **'صندوق الوارد'**
  String get moreToolShareInboxTitle;

  /// No description provided for @moreToolShareInboxSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'شارك نصًا أو رابطًا أو صورة من أي تطبيق ونظّمها هنا'**
  String get moreToolShareInboxSubtitle;

  /// No description provided for @scannerTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماسح المستندات'**
  String get scannerTitle;

  /// No description provided for @scannerHonestNote.
  ///
  /// In ar, this message translates to:
  /// **'قصّ يدوي بأركان تسحبها بنفسك وتحسين تباين — بلا استخراج نص (OCR) وبلا كشف حواف تلقائي. الكاميرا كاميرا نظامك، والملف يبقى على جهازك.'**
  String get scannerHonestNote;

  /// No description provided for @scannerNew.
  ///
  /// In ar, this message translates to:
  /// **'مستند جديد'**
  String get scannerNew;

  /// No description provided for @scannerCamera.
  ///
  /// In ar, this message translates to:
  /// **'تصوير بالكاميرا'**
  String get scannerCamera;

  /// No description provided for @scannerPickImages.
  ///
  /// In ar, this message translates to:
  /// **'اختيار صور'**
  String get scannerPickImages;

  /// No description provided for @scannerSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالعنوان أو الوسم'**
  String get scannerSearchHint;

  /// No description provided for @scannerFavoritesOnly.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة فقط'**
  String get scannerFavoritesOnly;

  /// No description provided for @scannerEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا مستندات بعد'**
  String get scannerEmptyTitle;

  /// No description provided for @scannerEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر أول مستند أو اختر صوره، ثم قصّ أركانه واحفظه PDF.'**
  String get scannerEmptySubtitle;

  /// No description provided for @scannerPagesCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} صفحة'**
  String scannerPagesCount(int count);

  /// No description provided for @scannerFileMissing.
  ///
  /// In ar, this message translates to:
  /// **'ملف هذا المستند غير موجود على هذا الجهاز (العناوين والوسوم تنتقل في النسخة الاحتياطية، الملفات لا).'**
  String get scannerFileMissing;

  /// No description provided for @scannerSharePdf.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة PDF'**
  String get scannerSharePdf;

  /// No description provided for @scannerSaveDownloads.
  ///
  /// In ar, this message translates to:
  /// **'حفظ نسخة في التنزيلات'**
  String get scannerSaveDownloads;

  /// No description provided for @scannerSaveVault.
  ///
  /// In ar, this message translates to:
  /// **'حفظ في الخزنة'**
  String get scannerSaveVault;

  /// No description provided for @scannerVaultLocked.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة مقفلة — افتحها أولًا ثم عد للحفظ فيها.'**
  String get scannerVaultLocked;

  /// No description provided for @scannerVaultSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ المستند في الخزنة مشفّرًا.'**
  String get scannerVaultSaved;

  /// No description provided for @scannerDownloadsSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت نسخة في مجلد التنزيلات.'**
  String get scannerDownloadsSaved;

  /// No description provided for @scannerDownloadsSavedApp.
  ///
  /// In ar, this message translates to:
  /// **'حُفظت نسخة في مجلد التطبيق (التنزيلات غير متاحة).'**
  String get scannerDownloadsSavedApp;

  /// No description provided for @scannerDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف «{title}» وملفه من هذا الجهاز؟'**
  String scannerDeleteConfirm(String title);

  /// No description provided for @scannerEditTitleTags.
  ///
  /// In ar, this message translates to:
  /// **'العنوان والوسوم'**
  String get scannerEditTitleTags;

  /// No description provided for @scannerTitleHint.
  ///
  /// In ar, this message translates to:
  /// **'عنوان المستند'**
  String get scannerTitleHint;

  /// No description provided for @scannerTagsHint.
  ///
  /// In ar, this message translates to:
  /// **'وسوم مفصولة بفواصل'**
  String get scannerTagsHint;

  /// No description provided for @scannerFavorite.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للمفضلة'**
  String get scannerFavorite;

  /// No description provided for @scannerUnfavorite.
  ///
  /// In ar, this message translates to:
  /// **'إزالة من المفضلة'**
  String get scannerUnfavorite;

  /// No description provided for @scannerEditorTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجهيز الصفحات'**
  String get scannerEditorTitle;

  /// No description provided for @scannerCornersHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب الأركان الأربعة على حدود المستند. لا كشف تلقائي — أنت من يحدّد القص.'**
  String get scannerCornersHint;

  /// No description provided for @scannerCornerInvalid.
  ///
  /// In ar, this message translates to:
  /// **'الأركان متقاطعة أو ضيقة جدًا — حرّكها حتى تحيط بالمستند.'**
  String get scannerCornerInvalid;

  /// No description provided for @scannerCornerLabel.
  ///
  /// In ar, this message translates to:
  /// **'ركن {n}'**
  String scannerCornerLabel(int n);

  /// No description provided for @scannerRotate.
  ///
  /// In ar, this message translates to:
  /// **'تدوير الصفحة'**
  String get scannerRotate;

  /// No description provided for @scannerEnhanceOriginal.
  ///
  /// In ar, this message translates to:
  /// **'أصلية'**
  String get scannerEnhanceOriginal;

  /// No description provided for @scannerEnhanceGrayscale.
  ///
  /// In ar, this message translates to:
  /// **'رمادية'**
  String get scannerEnhanceGrayscale;

  /// No description provided for @scannerEnhanceDocument.
  ///
  /// In ar, this message translates to:
  /// **'مستند'**
  String get scannerEnhanceDocument;

  /// No description provided for @scannerEnhanceColor.
  ///
  /// In ar, this message translates to:
  /// **'ألوان'**
  String get scannerEnhanceColor;

  /// No description provided for @scannerAddPageCamera.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صفحة بالكاميرا'**
  String get scannerAddPageCamera;

  /// No description provided for @scannerAddPagePick.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صفحة من الصور'**
  String get scannerAddPagePick;

  /// No description provided for @scannerRemovePage.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصفحة'**
  String get scannerRemovePage;

  /// No description provided for @scannerMoveEarlier.
  ///
  /// In ar, this message translates to:
  /// **'تقديم الصفحة'**
  String get scannerMoveEarlier;

  /// No description provided for @scannerMoveLater.
  ///
  /// In ar, this message translates to:
  /// **'تأخير الصفحة'**
  String get scannerMoveLater;

  /// No description provided for @scannerPageLabel.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {n} من {total}'**
  String scannerPageLabel(int n, int total);

  /// No description provided for @scannerSaveDocument.
  ///
  /// In ar, this message translates to:
  /// **'حفظ المستند PDF'**
  String get scannerSaveDocument;

  /// No description provided for @scannerProcessing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تجهيز الصفحات…'**
  String get scannerProcessing;

  /// No description provided for @scannerPickFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر اختيار الصور.'**
  String get scannerPickFailed;

  /// No description provided for @scannerCameraFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الكاميرا.'**
  String get scannerCameraFailed;

  /// No description provided for @scannerNoCamera.
  ///
  /// In ar, this message translates to:
  /// **'لا تطبيق كاميرا متاح على هذا الجهاز — اختر صورًا بدلًا من ذلك.'**
  String get scannerNoCamera;

  /// No description provided for @scannerPageUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'صفحة لم تُقرأ وتُخطّيت — تحقق من باقي الصفحات.'**
  String get scannerPageUnreadable;

  /// No description provided for @scannerSaved.
  ///
  /// In ar, this message translates to:
  /// **'حُفظ المستند.'**
  String get scannerSaved;

  /// No description provided for @scannerDefaultTitle.
  ///
  /// In ar, this message translates to:
  /// **'مستند ممسوح'**
  String get scannerDefaultTitle;

  /// No description provided for @scannerDiscardConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل الصفحات غير المحفوظة؟'**
  String get scannerDiscardConfirm;

  /// No description provided for @inboxTitle.
  ///
  /// In ar, this message translates to:
  /// **'صندوق الوارد'**
  String get inboxTitle;

  /// No description provided for @inboxHonestNote.
  ///
  /// In ar, this message translates to:
  /// **'شارك نصًا أو رابطًا أو صورة من أي تطبيق إلى الثعلب فتصل هنا. لا نجلب محتوى الروابط ولا معايناتها — يُحفظ ما شاركته حرفيًا، والرابط لا يُفتح إلا بضغطتك.'**
  String get inboxHonestNote;

  /// No description provided for @inboxSearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في العنوان أو النص أو الوسم'**
  String get inboxSearchHint;

  /// No description provided for @inboxFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get inboxFilterAll;

  /// No description provided for @inboxFilterFavorites.
  ///
  /// In ar, this message translates to:
  /// **'المفضلة'**
  String get inboxFilterFavorites;

  /// No description provided for @inboxFilterArchived.
  ///
  /// In ar, this message translates to:
  /// **'المؤرشفة'**
  String get inboxFilterArchived;

  /// No description provided for @inboxEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الصندوق فارغ'**
  String get inboxEmptyTitle;

  /// No description provided for @inboxEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'من أي تطبيق اضغط مشاركة واختر «حفظ في صندوق وارد الثعلب»، أو أضف نصًا يدويًا هنا.'**
  String get inboxEmptySubtitle;

  /// No description provided for @inboxAddManual.
  ///
  /// In ar, this message translates to:
  /// **'إضافة يدوية'**
  String get inboxAddManual;

  /// No description provided for @inboxAddHint.
  ///
  /// In ar, this message translates to:
  /// **'الصق نصًا أو رابطًا لحفظه لاحقًا'**
  String get inboxAddHint;

  /// No description provided for @inboxOpen.
  ///
  /// In ar, this message translates to:
  /// **'فتح'**
  String get inboxOpen;

  /// No description provided for @inboxOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح هذا الرابط.'**
  String get inboxOpenFailed;

  /// No description provided for @inboxArchive.
  ///
  /// In ar, this message translates to:
  /// **'أرشفة'**
  String get inboxArchive;

  /// No description provided for @inboxUnarchive.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء الأرشفة'**
  String get inboxUnarchive;

  /// No description provided for @inboxDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف هذا العنصر من الصندوق؟'**
  String get inboxDeleteConfirm;

  /// No description provided for @inboxEditTitleTags.
  ///
  /// In ar, this message translates to:
  /// **'العنوان والوسوم'**
  String get inboxEditTitleTags;

  /// No description provided for @inboxTitleHint.
  ///
  /// In ar, this message translates to:
  /// **'عنوان العنصر'**
  String get inboxTitleHint;

  /// No description provided for @inboxTagsHint.
  ///
  /// In ar, this message translates to:
  /// **'وسوم مفصولة بفواصل'**
  String get inboxTagsHint;

  /// No description provided for @inboxRedactedNote.
  ///
  /// In ar, this message translates to:
  /// **'حُجب محتوى حساس عند الحفظ (كلمة سر أو مخطط خطر) فلا يُخزَّن ولا يُفتح.'**
  String get inboxRedactedNote;

  /// No description provided for @inboxImageMissing.
  ///
  /// In ar, this message translates to:
  /// **'صورة هذا العنصر غير موجودة على هذا الجهاز (العناوين تنتقل في النسخة الاحتياطية، الصور لا).'**
  String get inboxImageMissing;

  /// No description provided for @inboxReceived.
  ///
  /// In ar, this message translates to:
  /// **'وصل {count} إلى صندوق الوارد'**
  String inboxReceived(int count);

  /// No description provided for @inboxOpenInbox.
  ///
  /// In ar, this message translates to:
  /// **'فتح الصندوق'**
  String get inboxOpenInbox;

  /// No description provided for @inboxKindLink.
  ///
  /// In ar, this message translates to:
  /// **'رابط'**
  String get inboxKindLink;

  /// No description provided for @inboxKindText.
  ///
  /// In ar, this message translates to:
  /// **'نص'**
  String get inboxKindText;

  /// No description provided for @inboxKindImage.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get inboxKindImage;

  /// No description provided for @inboxAlreadySaved.
  ///
  /// In ar, this message translates to:
  /// **'موجود في الصندوق أصلًا.'**
  String get inboxAlreadySaved;

  /// No description provided for @vaultUnlockReason.
  ///
  /// In ar, this message translates to:
  /// **'افتح خزنة الثعلب'**
  String get vaultUnlockReason;

  /// No description provided for @vaultEnterPinHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الرقم السري لفتح الملاحظات المشفّرة'**
  String get vaultEnterPinHint;

  /// No description provided for @vaultWeakPin.
  ///
  /// In ar, this message translates to:
  /// **'رقم مكرّر بالكامل سهل التخمين، اختر رقمًا آخر'**
  String get vaultWeakPin;

  /// No description provided for @vaultReenterPin.
  ///
  /// In ar, this message translates to:
  /// **'أعد إدخال الرقم للتأكيد'**
  String get vaultReenterPin;

  /// No description provided for @vaultCryptoSetupFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تجهيز تشفير الخزنة، حاول مرة أخرى'**
  String get vaultCryptoSetupFailed;

  /// No description provided for @vaultPinSet.
  ///
  /// In ar, this message translates to:
  /// **'تم تعيين الرقم السري للخزنة ✓'**
  String get vaultPinSet;

  /// No description provided for @vaultOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح المحتوى المشفّر. لم يُحذف شيء، حاول مرة أخرى.'**
  String get vaultOpenFailed;

  /// No description provided for @vaultConfirmIdentityReason.
  ///
  /// In ar, this message translates to:
  /// **'أكّد هويتك لتغيير رقم الخزنة'**
  String get vaultConfirmIdentityReason;

  /// No description provided for @vaultLockedChangePin.
  ///
  /// In ar, this message translates to:
  /// **'انقفلت الخزنة، افتحها من جديد ثم غيّر الرقم'**
  String get vaultLockedChangePin;

  /// No description provided for @vaultCurrentPinTitle.
  ///
  /// In ar, this message translates to:
  /// **'الرقم السري الحالي'**
  String get vaultCurrentPinTitle;

  /// No description provided for @vaultWrongPin.
  ///
  /// In ar, this message translates to:
  /// **'الرقم غير صحيح'**
  String get vaultWrongPin;

  /// No description provided for @vaultForgotPin.
  ///
  /// In ar, this message translates to:
  /// **'نسيت الرقم السري؟'**
  String get vaultForgotPin;

  /// No description provided for @vaultForgotPinBody.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن استرجاع الرقم، وملاحظاتك مشفّرة به. الخيار الوحيد هو مسح الخزنة بالكامل (كل الملاحظات والكبسولات) ثم البدء برقم جديد. لا يمكن التراجع.'**
  String get vaultForgotPinBody;

  /// No description provided for @vaultWipeAll.
  ///
  /// In ar, this message translates to:
  /// **'مسح كل شيء'**
  String get vaultWipeAll;

  /// No description provided for @vaultLegacyWiped.
  ///
  /// In ar, this message translates to:
  /// **'تم مسح الخزنة. أنشئ رقماً جديداً'**
  String get vaultLegacyWiped;

  /// No description provided for @vaultBiometricOn.
  ///
  /// In ar, this message translates to:
  /// **'تم تفعيل الفتح بالبصمة ✓'**
  String get vaultBiometricOn;

  /// No description provided for @vaultBiometricOff.
  ///
  /// In ar, this message translates to:
  /// **'تم إيقاف الفتح بالبصمة'**
  String get vaultBiometricOff;

  /// No description provided for @vaultCreatePin.
  ///
  /// In ar, this message translates to:
  /// **'أنشئ رقماً سرياً (4 أرقام)'**
  String get vaultCreatePin;

  /// No description provided for @vaultEnterPin.
  ///
  /// In ar, this message translates to:
  /// **'أدخل الرقم السري'**
  String get vaultEnterPin;

  /// No description provided for @vaultLegacyTitle.
  ///
  /// In ar, this message translates to:
  /// **'خزنة الثعلب'**
  String get vaultLegacyTitle;

  /// No description provided for @vaultOpenBiometric.
  ///
  /// In ar, this message translates to:
  /// **'فتح بالبصمة'**
  String get vaultOpenBiometric;

  /// No description provided for @vaultDeletePin.
  ///
  /// In ar, this message translates to:
  /// **'حذف رقم'**
  String get vaultDeletePin;

  /// No description provided for @vaultForgotPinShort.
  ///
  /// In ar, this message translates to:
  /// **'نسيت الرقم؟'**
  String get vaultForgotPinShort;

  /// No description provided for @vaultLockNow.
  ///
  /// In ar, this message translates to:
  /// **'قفل الخزنة'**
  String get vaultLockNow;

  /// No description provided for @vaultNewVaultEntry.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة الجديدة (صور وملفات)'**
  String get vaultNewVaultEntry;

  /// No description provided for @vaultNewCapsule.
  ///
  /// In ar, this message translates to:
  /// **'كبسولة جديدة'**
  String get vaultNewCapsule;

  /// No description provided for @vaultLegacySearchHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في ملاحظاتك...'**
  String get vaultLegacySearchHint;

  /// No description provided for @vaultEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الخزنة فارغة حالياً'**
  String get vaultEmptyTitle;

  /// No description provided for @vaultEmptySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'احفظ ملاحظاتك أو بيانات الحسابات المهمة هنا.'**
  String get vaultEmptySubtitle;

  /// No description provided for @vaultPinAction.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت'**
  String get vaultPinAction;

  /// No description provided for @vaultEditAction.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get vaultEditAction;

  /// No description provided for @vaultUserLabel.
  ///
  /// In ar, this message translates to:
  /// **'المستخدم'**
  String get vaultUserLabel;

  /// No description provided for @vaultPasswordLabel.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور'**
  String get vaultPasswordLabel;

  /// No description provided for @vaultHide.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء'**
  String get vaultHide;

  /// No description provided for @vaultShow.
  ///
  /// In ar, this message translates to:
  /// **'إظهار'**
  String get vaultShow;

  /// No description provided for @vaultCopy.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get vaultCopy;

  /// No description provided for @vaultDeleteNoteTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الملاحظة؟'**
  String get vaultDeleteNoteTitle;

  /// No description provided for @vaultDeleteNoteBody.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن التراجع عن الحذف.'**
  String get vaultDeleteNoteBody;

  /// No description provided for @vaultFieldTitle.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get vaultFieldTitle;

  /// No description provided for @vaultAccountDataTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيانات حساب (مستخدم وكلمة مرور)'**
  String get vaultAccountDataTitle;

  /// No description provided for @vaultUsernameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم'**
  String get vaultUsernameLabel;

  /// No description provided for @vaultNoSelfDestruct.
  ///
  /// In ar, this message translates to:
  /// **'بدون تدمير ذاتي'**
  String get vaultNoSelfDestruct;

  /// No description provided for @vaultDestroyWeek.
  ///
  /// In ar, this message translates to:
  /// **'تدمير بعد أسبوع'**
  String get vaultDestroyWeek;

  /// No description provided for @vaultSaveNew.
  ///
  /// In ar, this message translates to:
  /// **'حفظ في الخزنة'**
  String get vaultSaveNew;

  /// No description provided for @vaultSaveEdits.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التعديلات'**
  String get vaultSaveEdits;

  /// No description provided for @vaultCapsuleTitle.
  ///
  /// In ar, this message translates to:
  /// **'كبسولة الزمن'**
  String get vaultCapsuleTitle;

  /// No description provided for @vaultCapsuleSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتب رسالة لنفسك في المستقبل، وتُفتح في التاريخ الذي تحدده.'**
  String get vaultCapsuleSubtitle;

  /// No description provided for @vaultToggleMessage.
  ///
  /// In ar, this message translates to:
  /// **'إظهار / إخفاء الرسالة'**
  String get vaultToggleMessage;

  /// No description provided for @vaultCapsuleOpenTap.
  ///
  /// In ar, this message translates to:
  /// **'مفتوحة. اضغط لإظهار الرسالة'**
  String get vaultCapsuleOpenTap;

  /// No description provided for @vaultDeleteCapsule.
  ///
  /// In ar, this message translates to:
  /// **'حذف الكبسولة'**
  String get vaultDeleteCapsule;

  /// No description provided for @vaultCapsuleDeleteLocked.
  ///
  /// In ar, this message translates to:
  /// **'لا يمكن حذف كبسولة قبل موعد فتحها'**
  String get vaultCapsuleDeleteLocked;

  /// No description provided for @vaultMessageToSelf.
  ///
  /// In ar, this message translates to:
  /// **'رسالتك لنفسك'**
  String get vaultMessageToSelf;

  /// No description provided for @vaultPickUnlockDate.
  ///
  /// In ar, this message translates to:
  /// **'اختر تاريخ الفتح'**
  String get vaultPickUnlockDate;

  /// No description provided for @vaultTagAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get vaultTagAll;

  /// No description provided for @vaultTagPersonal.
  ///
  /// In ar, this message translates to:
  /// **'شخصي'**
  String get vaultTagPersonal;

  /// No description provided for @vaultWrongPinRemaining.
  ///
  /// In ar, this message translates to:
  /// **'الرقم السري غير صحيح ({count} محاولات متبقية)'**
  String vaultWrongPinRemaining(int count);

  /// No description provided for @vaultLockedRetry.
  ///
  /// In ar, this message translates to:
  /// **'مقفولة مؤقتاً، حاول بعد {seconds} ث'**
  String vaultLockedRetry(int seconds);

  /// No description provided for @vaultNotesTab.
  ///
  /// In ar, this message translates to:
  /// **'🔐 الملاحظات ({count})'**
  String vaultNotesTab(int count);

  /// No description provided for @vaultCapsulesTab.
  ///
  /// In ar, this message translates to:
  /// **'⏳ كبسولة ({count})'**
  String vaultCapsulesTab(int count);

  /// No description provided for @vaultExpiresIn.
  ///
  /// In ar, this message translates to:
  /// **'ينتهي خلال {hours} س'**
  String vaultExpiresIn(int hours);

  /// No description provided for @vaultCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ {label} ✓ (يُمسح من الحافظة بعد 30 ث)'**
  String vaultCopied(String label);

  /// No description provided for @vaultDestroyAfter.
  ///
  /// In ar, this message translates to:
  /// **'تدمير بعد {hours} س'**
  String vaultDestroyAfter(int hours);

  /// No description provided for @vaultOpensAt.
  ///
  /// In ar, this message translates to:
  /// **'تُفتح في {date}'**
  String vaultOpensAt(String date);

  /// No description provided for @moreToolCalendarTitle.
  ///
  /// In ar, this message translates to:
  /// **'التقويم'**
  String get moreToolCalendarTitle;

  /// No description provided for @moreToolCalendarSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'المناسبات الهجرية وتقويمي الشخصي في مكان واحد'**
  String get moreToolCalendarSubtitle;

  /// No description provided for @musicLibraryTitle.
  ///
  /// In ar, this message translates to:
  /// **'مكتبة الموسيقى'**
  String get musicLibraryTitle;

  /// No description provided for @moreToolRamadanTitle.
  ///
  /// In ar, this message translates to:
  /// **'رمضان'**
  String get moreToolRamadanTitle;

  /// No description provided for @moreToolRamadanSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الإفطار والسحور والعدّاد'**
  String get moreToolRamadanSubtitle;

  /// No description provided for @profileGoalTitle.
  ///
  /// In ar, this message translates to:
  /// **'هدفك اليومي'**
  String get profileGoalTitle;

  /// No description provided for @rafiqHomeLiveShortcuts.
  ///
  /// In ar, this message translates to:
  /// **'اختصارات حيّة'**
  String get rafiqHomeLiveShortcuts;

  /// No description provided for @rafiqHomeStateNow.
  ///
  /// In ar, this message translates to:
  /// **'حالتك الآن'**
  String get rafiqHomeStateNow;

  /// No description provided for @rafiqHomeGreetingSub.
  ///
  /// In ar, this message translates to:
  /// **'صباحك عطر بذكر الله 🌿'**
  String get rafiqHomeGreetingSub;

  /// No description provided for @rafiqHomeArkanak.
  ///
  /// In ar, this message translates to:
  /// **'أركانك'**
  String get rafiqHomeArkanak;

  /// No description provided for @rafiqHomeArkanakSub.
  ///
  /// In ar, this message translates to:
  /// **'كل ركن بطابعه الهادئ'**
  String get rafiqHomeArkanakSub;

  /// No description provided for @rafiqHomeContinueShort.
  ///
  /// In ar, this message translates to:
  /// **'أكمل'**
  String get rafiqHomeContinueShort;

  /// No description provided for @rafiqHomeOpenShort.
  ///
  /// In ar, this message translates to:
  /// **'افتح'**
  String get rafiqHomeOpenShort;

  /// No description provided for @rafiqHomePageLabel.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page}'**
  String rafiqHomePageLabel(String page);

  /// No description provided for @rafiqHomeYourDay.
  ///
  /// In ar, this message translates to:
  /// **'يومك'**
  String get rafiqHomeYourDay;

  /// No description provided for @rafiqHomeTimelyMiddayShort.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الظهيرة'**
  String get rafiqHomeTimelyMiddayShort;

  /// No description provided for @rafiqHomeMushafSurahSub.
  ///
  /// In ar, this message translates to:
  /// **'{surah} • أكمل وردك'**
  String rafiqHomeMushafSurahSub(String surah);

  /// No description provided for @rafiqHomeRamadanRemaining.
  ///
  /// In ar, this message translates to:
  /// **'باقي {days} يومًا'**
  String rafiqHomeRamadanRemaining(int days);

  /// No description provided for @rafiqHomeNowTime.
  ///
  /// In ar, this message translates to:
  /// **'الآن وقتها'**
  String get rafiqHomeNowTime;

  /// No description provided for @rafiqHomeContinueNow.
  ///
  /// In ar, this message translates to:
  /// **'أكمل الآن'**
  String get rafiqHomeContinueNow;

  /// No description provided for @rafiqHomeQuickTasbih.
  ///
  /// In ar, this message translates to:
  /// **'سبحة سريعة'**
  String get rafiqHomeQuickTasbih;

  /// No description provided for @rafiqHomeOpenTasbih.
  ///
  /// In ar, this message translates to:
  /// **'افتح السبحة'**
  String get rafiqHomeOpenTasbih;

  /// No description provided for @rafiqHomeCountOf.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String rafiqHomeCountOf(String done, String total);

  /// No description provided for @rafiqHomeTileRafiqi.
  ///
  /// In ar, this message translates to:
  /// **'رفيقي'**
  String get rafiqHomeTileRafiqi;

  /// No description provided for @rafiqHomeRafiqiValue.
  ///
  /// In ar, this message translates to:
  /// **'يومك في مكان واحد'**
  String get rafiqHomeRafiqiValue;

  /// No description provided for @rafiqHomeRafiqiSub.
  ///
  /// In ar, this message translates to:
  /// **'وردك • أذكارك • تنبيهاتك'**
  String get rafiqHomeRafiqiSub;

  /// No description provided for @rafiqHomeAdhkarAll.
  ///
  /// In ar, this message translates to:
  /// **'كل الأقسام'**
  String get rafiqHomeAdhkarAll;

  /// No description provided for @rafiqHomeAdhkarSub.
  ///
  /// In ar, this message translates to:
  /// **'صباح • مساء • نوم • صلاة'**
  String get rafiqHomeAdhkarSub;

  /// No description provided for @rafiqHomeQiblaReady.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه حيّ جاهز'**
  String get rafiqHomeQiblaReady;

  /// No description provided for @rafiqHomeCalendarSub.
  ///
  /// In ar, this message translates to:
  /// **'مناسبة قريبة'**
  String get rafiqHomeCalendarSub;

  /// No description provided for @rafiqHomeRamadanSub.
  ///
  /// In ar, this message translates to:
  /// **'خطة الاستعداد'**
  String get rafiqHomeRamadanSub;

  /// No description provided for @rafiqHomeMushafSub.
  ///
  /// In ar, this message translates to:
  /// **'أكمل وردك'**
  String get rafiqHomeMushafSub;

  /// No description provided for @rafiqHomeUntilAdhan.
  ///
  /// In ar, this message translates to:
  /// **'حتى أذان {name} • {time}'**
  String rafiqHomeUntilAdhan(String name, String time);

  /// No description provided for @prayerDetails.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get prayerDetails;

  /// No description provided for @prayerDaySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'يومك من الفجر إلى العشاء'**
  String get prayerDaySubtitle;

  /// No description provided for @prayerChange.
  ///
  /// In ar, this message translates to:
  /// **'تغيير'**
  String get prayerChange;

  /// No description provided for @prayerRawatibTitle.
  ///
  /// In ar, this message translates to:
  /// **'السنن الرواتب اليوم'**
  String get prayerRawatibTitle;

  /// No description provided for @prayerRawatibCount.
  ///
  /// In ar, this message translates to:
  /// **'١٢ ركعة'**
  String get prayerRawatibCount;

  /// No description provided for @prayerRawatibHadith.
  ///
  /// In ar, this message translates to:
  /// **'من صلّى اثنتي عشرة ركعة في يوم وليلة بُني له بهنّ بيت في الجنة'**
  String get prayerRawatibHadith;

  /// No description provided for @prayerNawafilSub.
  ///
  /// In ar, this message translates to:
  /// **'صدقة عن كل مفصل'**
  String get prayerNawafilSub;

  /// No description provided for @prayerMethodMadhab.
  ///
  /// In ar, this message translates to:
  /// **'طريقة الحساب والمذهب'**
  String get prayerMethodMadhab;

  /// No description provided for @prayerSourcesNote.
  ///
  /// In ar, this message translates to:
  /// **'المصادر بأمانة: الرواتب الاثنتا عشرة في صحيح مسلم (٧٢٨)، وركعتا الفجر في صحيح مسلم (٧٢٥)، وأربع العصر قبلها سنة غير مؤكدة ومُعلَّمة كذلك. الأوقات تُحسب من موقعك وطريقة حسابك، ولو اختلف وقت مسجدك عدّله يدويًا بالدقائق من الإعدادات.'**
  String get prayerSourcesNote;

  /// No description provided for @prayerSunriseSub.
  ///
  /// In ar, this message translates to:
  /// **'نهاية وقت الفجر • يبدأ وقت الضحى بعده بربع ساعة تقريبًا'**
  String get prayerSunriseSub;

  /// No description provided for @prayerCurrentWindow.
  ///
  /// In ar, this message translates to:
  /// **'الوقت الحالي'**
  String get prayerCurrentWindow;

  /// No description provided for @prayerEndedWindow.
  ///
  /// In ar, this message translates to:
  /// **'انتهى وقته'**
  String get prayerEndedWindow;

  /// No description provided for @prayerNextIn.
  ///
  /// In ar, this message translates to:
  /// **'القادمة • بعد {time}'**
  String prayerNextIn(String time);

  /// No description provided for @prayerSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات المواقيت والموقع'**
  String get prayerSettingsTitle;

  /// No description provided for @prayerHijriAdjust.
  ///
  /// In ar, this message translates to:
  /// **'تقديم أو تأخير الهجري'**
  String get prayerHijriAdjust;

  /// No description provided for @prayerManualAdjust.
  ///
  /// In ar, this message translates to:
  /// **'تعديل يدوي بالدقائق — لو اختلف مسجدك'**
  String get prayerManualAdjust;

  /// No description provided for @prayerLocationPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'لو رفضت إذن الموقع، اختر مدينتك يدويًا وكل شيء هيشتغل عادي. موقعك لا يغادر جهازك.'**
  String get prayerLocationPrivacy;

  /// No description provided for @prayerSaveApply.
  ///
  /// In ar, this message translates to:
  /// **'حفظ وتطبيق'**
  String get prayerSaveApply;

  /// No description provided for @prayerRestOfDay.
  ///
  /// In ar, this message translates to:
  /// **'باقي يومك بعد {name}'**
  String prayerRestOfDay(String name);

  /// No description provided for @prayerNotifSummary.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه هذه الصلاة'**
  String get prayerNotifSummary;

  /// No description provided for @prayerQiblaFromHere.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه القبلة من موقعك'**
  String get prayerQiblaFromHere;

  /// No description provided for @notifHubSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'يومك بهدوء — كل تنبيه في مكانه'**
  String get notifHubSubtitle;

  /// No description provided for @notifPrayersSub.
  ///
  /// In ar, this message translates to:
  /// **'كل صلاة على مزاجها'**
  String get notifPrayersSub;

  /// No description provided for @notifEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get notifEdit;

  /// No description provided for @notifApplyToAll.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق إعداد صلاة على الكل'**
  String get notifApplyToAll;

  /// No description provided for @notifApplyThisToAll.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق هذا الإعداد على كل الصلوات'**
  String get notifApplyThisToAll;

  /// No description provided for @notifSoundsDesignNote.
  ///
  /// In ar, this message translates to:
  /// **'المؤذنون المدمجون يعملون أوفلاين، ومؤذنو الفجر للفجر فقط.'**
  String get notifSoundsDesignNote;

  /// No description provided for @notifAdhkarSection.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get notifAdhkarSection;

  /// No description provided for @notifAdhkarSub.
  ///
  /// In ar, this message translates to:
  /// **'صباح ومساء وبعد الصلاة والنوم'**
  String get notifAdhkarSub;

  /// No description provided for @notifRestSection.
  ///
  /// In ar, this message translates to:
  /// **'باقي تنبيهات رفيق'**
  String get notifRestSection;

  /// No description provided for @notifRestSub.
  ///
  /// In ar, this message translates to:
  /// **'المصحف والتقويم ورمضان ورفيقي'**
  String get notifRestSub;

  /// No description provided for @notifAfterPrayer.
  ///
  /// In ar, this message translates to:
  /// **'أذكار بعد الصلاة'**
  String get notifAfterPrayer;

  /// No description provided for @notifAfterPrayerSub.
  ///
  /// In ar, this message translates to:
  /// **'بعد كل صلاة بـ {minutes} دقائق'**
  String notifAfterPrayerSub(String minutes);

  /// No description provided for @notifDailyDhikr.
  ///
  /// In ar, this message translates to:
  /// **'ذكر يومي من رفيقي'**
  String get notifDailyDhikr;

  /// No description provided for @notifDailyDhikrSub.
  ///
  /// In ar, this message translates to:
  /// **'ذكر واحد كل صباح'**
  String get notifDailyDhikrSub;

  /// No description provided for @notifRamadan.
  ///
  /// In ar, this message translates to:
  /// **'رمضان'**
  String get notifRamadan;

  /// No description provided for @notifRamadanSub.
  ///
  /// In ar, this message translates to:
  /// **'السحور والإفطار والتراويح في رمضان'**
  String get notifRamadanSub;

  /// No description provided for @notifTasbihGoal.
  ///
  /// In ar, this message translates to:
  /// **'هدف السبحة'**
  String get notifTasbihGoal;

  /// No description provided for @notifTasbihGoalSub.
  ///
  /// In ar, this message translates to:
  /// **'عند إكمال {count} تسبيحة في اليوم'**
  String notifTasbihGoalSub(String count);

  /// No description provided for @notifRafiqiDaily.
  ///
  /// In ar, this message translates to:
  /// **'رفيقي اليومي'**
  String get notifRafiqiDaily;

  /// No description provided for @notifRafiqiDailySub.
  ///
  /// In ar, this message translates to:
  /// **'رسالة صباحية هادئة'**
  String get notifRafiqiDailySub;

  /// No description provided for @notifQuietHours.
  ///
  /// In ar, this message translates to:
  /// **'ساعات الهدوء'**
  String get notifQuietHours;

  /// No description provided for @notifQuietSub.
  ///
  /// In ar, this message translates to:
  /// **'الأذان مستثنى دائمًا'**
  String get notifQuietSub;

  /// No description provided for @notifFajrSpecial.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه فجر خاص'**
  String get notifFajrSpecial;

  /// No description provided for @notifFajrSpecialSub.
  ///
  /// In ar, this message translates to:
  /// **'تكرار التنبيه بعد ٥ دقائق مع اهتزاز'**
  String get notifFajrSpecialSub;

  /// No description provided for @notifSavePrayer.
  ///
  /// In ar, this message translates to:
  /// **'حفظ إعداد {name}'**
  String notifSavePrayer(String name);

  /// No description provided for @tasbihSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سبّح بهدوء، عدّة بعد عدّة'**
  String get tasbihSubtitle;

  /// No description provided for @tasbihFeelTap.
  ///
  /// In ar, this message translates to:
  /// **'نقر'**
  String get tasbihFeelTap;

  /// No description provided for @tasbihFeelVibrate.
  ///
  /// In ar, this message translates to:
  /// **'اهتزاز'**
  String get tasbihFeelVibrate;

  /// No description provided for @tasbihFeelSilent.
  ///
  /// In ar, this message translates to:
  /// **'صامت'**
  String get tasbihFeelSilent;

  /// No description provided for @tasbihFeelCycle.
  ///
  /// In ar, this message translates to:
  /// **'إحساس العدّة: {mode}، اضغط للتبديل'**
  String tasbihFeelCycle(String mode);

  /// No description provided for @tasbihPrevPhrase.
  ///
  /// In ar, this message translates to:
  /// **'الذكر السابق'**
  String get tasbihPrevPhrase;

  /// No description provided for @tasbihNextPhrase.
  ///
  /// In ar, this message translates to:
  /// **'الذكر التالي'**
  String get tasbihNextPhrase;

  /// No description provided for @tasbihMyPhrases.
  ///
  /// In ar, this message translates to:
  /// **'أذكاري'**
  String get tasbihMyPhrases;

  /// No description provided for @tasbihReorderHint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب من المقبض لتغيير الترتيب، والأسهم في الشاشة الرئيسية تقلّب بنفس الترتيب.'**
  String get tasbihReorderHint;

  /// No description provided for @tasbihGoalOpen.
  ///
  /// In ar, this message translates to:
  /// **'مفتوح'**
  String get tasbihGoalOpen;

  /// No description provided for @tasbihRepeatRounds.
  ///
  /// In ar, this message translates to:
  /// **'تكرار الجولات'**
  String get tasbihRepeatRounds;

  /// No description provided for @tasbihRepeatRoundsSub.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ جولة جديدة تلقائيًا بعد اكتمال الهدف'**
  String get tasbihRepeatRoundsSub;

  /// No description provided for @tasbihAutoNext.
  ///
  /// In ar, this message translates to:
  /// **'الانتقال للذكر التالي'**
  String get tasbihAutoNext;

  /// No description provided for @tasbihAutoNextSub.
  ///
  /// In ar, this message translates to:
  /// **'بعد اكتمال الهدف انتقل للذكر التالي تلقائيًا'**
  String get tasbihAutoNextSub;

  /// No description provided for @tasbihCompletedTitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت جولتك'**
  String get tasbihCompletedTitle;

  /// No description provided for @tasbihCompletedBody.
  ///
  /// In ar, this message translates to:
  /// **'تقبّل الله منك، أتممت {count} تسبيحة من {phrase}.'**
  String tasbihCompletedBody(int count, String phrase);

  /// No description provided for @tasbihNextPhraseButton.
  ///
  /// In ar, this message translates to:
  /// **'الذكر التالي: {phrase}'**
  String tasbihNextPhraseButton(String phrase);

  /// No description provided for @tasbihNewRound.
  ///
  /// In ar, this message translates to:
  /// **'جولة جديدة'**
  String get tasbihNewRound;

  /// No description provided for @tasbihBackHome.
  ///
  /// In ar, this message translates to:
  /// **'رجوع للرئيسية'**
  String get tasbihBackHome;

  /// No description provided for @tasbihGoalShort.
  ///
  /// In ar, this message translates to:
  /// **'الهدف {target}'**
  String tasbihGoalShort(int target);

  /// No description provided for @tasbihCurrentBadge.
  ///
  /// In ar, this message translates to:
  /// **'الحالي'**
  String get tasbihCurrentBadge;

  /// No description provided for @tasbihCustomBadge.
  ///
  /// In ar, this message translates to:
  /// **'ذكرك الخاص'**
  String get tasbihCustomBadge;

  /// No description provided for @tasbihNowLabel.
  ///
  /// In ar, this message translates to:
  /// **'ذكرك الآن'**
  String get tasbihNowLabel;

  /// No description provided for @tasbihMeaning0.
  ///
  /// In ar, this message translates to:
  /// **'تنزيه الله عن كل نقص'**
  String get tasbihMeaning0;

  /// No description provided for @tasbihMeaning1.
  ///
  /// In ar, this message translates to:
  /// **'شكر الله على نعمه'**
  String get tasbihMeaning1;

  /// No description provided for @tasbihMeaning2.
  ///
  /// In ar, this message translates to:
  /// **'الله أعظم من كل شيء'**
  String get tasbihMeaning2;

  /// No description provided for @tasbihMeaning3.
  ///
  /// In ar, this message translates to:
  /// **'طلب مغفرة الله ورحمته'**
  String get tasbihMeaning3;

  /// No description provided for @tasbihMeaning4.
  ///
  /// In ar, this message translates to:
  /// **'كلمة التوحيد'**
  String get tasbihMeaning4;

  /// No description provided for @tasbihMeaning5.
  ///
  /// In ar, this message translates to:
  /// **'الصلاة على النبي ﷺ'**
  String get tasbihMeaning5;

  /// No description provided for @tasbihMeaning6.
  ///
  /// In ar, this message translates to:
  /// **'تنزيه الله وحمده'**
  String get tasbihMeaning6;

  /// No description provided for @tasbihMeaning7.
  ///
  /// In ar, this message translates to:
  /// **'الاستعانة بالله وحده'**
  String get tasbihMeaning7;

  /// No description provided for @tasbihOfTarget.
  ///
  /// In ar, this message translates to:
  /// **'من {target}'**
  String tasbihOfTarget(int target);

  /// No description provided for @tasbihRoundFirst.
  ///
  /// In ar, this message translates to:
  /// **'الجولة الأولى'**
  String get tasbihRoundFirst;

  /// No description provided for @tasbihRoundLabel.
  ///
  /// In ar, this message translates to:
  /// **'الجولة {round}'**
  String tasbihRoundLabel(int round);

  /// No description provided for @tasbihResetSub.
  ///
  /// In ar, this message translates to:
  /// **'من الصفر'**
  String get tasbihResetSub;

  /// No description provided for @tasbihGoalName.
  ///
  /// In ar, this message translates to:
  /// **'الهدف'**
  String get tasbihGoalName;

  /// No description provided for @tasbihTimesCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} مرة'**
  String tasbihTimesCount(int count);

  /// No description provided for @tasbihAddSub.
  ///
  /// In ar, this message translates to:
  /// **'أضف ذكرك'**
  String get tasbihAddSub;

  /// No description provided for @tasbihPhrasesCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} أذكار'**
  String tasbihPhrasesCount(int count);

  /// No description provided for @tasbihFeelNote.
  ///
  /// In ar, this message translates to:
  /// **'وضع العدّ: {mode} — اضغط الزر فوق للتبديل'**
  String tasbihFeelNote(String mode);

  /// No description provided for @tasbihShortcutSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{label}، {sub}'**
  String tasbihShortcutSemantics(String label, String sub);

  /// No description provided for @tasbihGoalSheetDesc.
  ///
  /// In ar, this message translates to:
  /// **'اختر عدد كل جولة، وتتكرر الجولات بهدوء.'**
  String get tasbihGoalSheetDesc;

  /// No description provided for @tasbihSaveGoal.
  ///
  /// In ar, this message translates to:
  /// **'حفظ الهدف'**
  String get tasbihSaveGoal;

  /// No description provided for @tasbihAddDesc.
  ///
  /// In ar, this message translates to:
  /// **'اكتب ذكرك وهدفًا مقترحًا له.'**
  String get tasbihAddDesc;

  /// No description provided for @tasbihPhraseTextLabel.
  ///
  /// In ar, this message translates to:
  /// **'نص الذكر'**
  String get tasbihPhraseTextLabel;

  /// No description provided for @tasbihSuggestedGoal.
  ///
  /// In ar, this message translates to:
  /// **'الهدف المقترح'**
  String get tasbihSuggestedGoal;

  /// No description provided for @tasbihMineDesc.
  ///
  /// In ar, this message translates to:
  /// **'اضغط أي ذكر لبدئه. الأذكار الخاصة قابلة للحذف.'**
  String get tasbihMineDesc;

  /// No description provided for @tasbihStayHere.
  ///
  /// In ar, this message translates to:
  /// **'البقاء هنا'**
  String get tasbihStayHere;

  /// No description provided for @qiblaSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه الكعبة من مكانك، بهدوء'**
  String get qiblaSubtitle;

  /// No description provided for @qiblaChangeLocation.
  ///
  /// In ar, this message translates to:
  /// **'تغيير'**
  String get qiblaChangeLocation;

  /// No description provided for @qiblaLocationSet.
  ///
  /// In ar, this message translates to:
  /// **'الموقع محدد'**
  String get qiblaLocationSet;

  /// No description provided for @qiblaDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الاتجاه'**
  String get qiblaDetails;

  /// No description provided for @qiblaDetailsSub.
  ///
  /// In ar, this message translates to:
  /// **'الاهتزاز، الشاشة، وحدة المسافة'**
  String get qiblaDetailsSub;

  /// No description provided for @qiblaAngleFromTrueNorth.
  ///
  /// In ar, this message translates to:
  /// **'من الشمال الحقيقي'**
  String get qiblaAngleFromTrueNorth;

  /// No description provided for @qiblaDistanceStraight.
  ///
  /// In ar, this message translates to:
  /// **'خط مستقيم تقريبًا'**
  String get qiblaDistanceStraight;

  /// No description provided for @qiblaVibrateOnArrive.
  ///
  /// In ar, this message translates to:
  /// **'اهتزاز عند الوصول'**
  String get qiblaVibrateOnArrive;

  /// No description provided for @qiblaVibrateOnArriveSub.
  ///
  /// In ar, this message translates to:
  /// **'نبضة خفيفة لما تقف باتجاه القبلة'**
  String get qiblaVibrateOnArriveSub;

  /// No description provided for @qiblaDistanceUnit.
  ///
  /// In ar, this message translates to:
  /// **'وحدة المسافة'**
  String get qiblaDistanceUnit;

  /// No description provided for @qiblaUnitKm.
  ///
  /// In ar, this message translates to:
  /// **'كيلومتر'**
  String get qiblaUnitKm;

  /// No description provided for @qiblaUnitMile.
  ///
  /// In ar, this message translates to:
  /// **'ميل'**
  String get qiblaUnitMile;

  /// No description provided for @qiblaDistanceMiles.
  ///
  /// In ar, this message translates to:
  /// **'{distance} ميل'**
  String qiblaDistanceMiles(int distance);

  /// No description provided for @qiblaPrivacyNote.
  ///
  /// In ar, this message translates to:
  /// **'موقعك بيُستخدم لحساب الزاوية والمسافة على جهازك، ومش بيتبعت لحد.'**
  String get qiblaPrivacyNote;

  /// No description provided for @qiblaUseCurrentLocation.
  ///
  /// In ar, this message translates to:
  /// **'استخدم الموقع الحالي'**
  String get qiblaUseCurrentLocation;

  /// No description provided for @qiblaQuickCities.
  ///
  /// In ar, this message translates to:
  /// **'مدن سريعة'**
  String get qiblaQuickCities;

  /// No description provided for @qiblaPermissionTitle.
  ///
  /// In ar, this message translates to:
  /// **'محتاجين موقعك لحساب القبلة'**
  String get qiblaPermissionTitle;

  /// No description provided for @qiblaPermissionBody.
  ///
  /// In ar, this message translates to:
  /// **'من غير موقع مش هنعرف زاوية القبلة ولا المسافة لمكة من مكانك. تقدر تختار مدينة بنفسك من غير ما تفعّل الموقع، والزاوية هتتحسب منها.'**
  String get qiblaPermissionBody;

  /// No description provided for @qiblaEnablePermission.
  ///
  /// In ar, this message translates to:
  /// **'فعّل إذن الموقع'**
  String get qiblaEnablePermission;

  /// No description provided for @qiblaPickManually.
  ///
  /// In ar, this message translates to:
  /// **'اختار مدينة يدويًا'**
  String get qiblaPickManually;

  /// No description provided for @qiblaCalibrateStep1.
  ///
  /// In ar, this message translates to:
  /// **'امسك الهاتف بعيد عن الحديد والمغناطيس والسماعات'**
  String get qiblaCalibrateStep1;

  /// No description provided for @qiblaCalibrateStep2.
  ///
  /// In ar, this message translates to:
  /// **'حرّكه على شكل ٨، لفّه في الهواء كام مرة بهدوء'**
  String get qiblaCalibrateStep2;

  /// No description provided for @qiblaCalibrateStep3.
  ///
  /// In ar, this message translates to:
  /// **'ارجع للبوصلة ولف لحد علامة الكعبة ما تقف تحت السهم'**
  String get qiblaCalibrateStep3;

  /// No description provided for @qiblaCalibrateDone.
  ///
  /// In ar, this message translates to:
  /// **'عملت المعايرة'**
  String get qiblaCalibrateDone;

  /// No description provided for @qiblaRetry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get qiblaRetry;

  /// No description provided for @qiblaRemaining.
  ///
  /// In ar, this message translates to:
  /// **'باقي {degrees}° لحد اتجاه القبلة'**
  String qiblaRemaining(int degrees);

  /// No description provided for @qiblaTurnRightRemaining.
  ///
  /// In ar, this message translates to:
  /// **'لف يمين شوية — باقي {degrees}°'**
  String qiblaTurnRightRemaining(int degrees);

  /// No description provided for @qiblaTurnLeftRemaining.
  ///
  /// In ar, this message translates to:
  /// **'لف شمال شوية — باقي {degrees}°'**
  String qiblaTurnLeftRemaining(int degrees);

  /// No description provided for @qiblaLocationAccuracyGood.
  ///
  /// In ar, this message translates to:
  /// **'دقة الموقع جيدة'**
  String get qiblaLocationAccuracyGood;

  /// No description provided for @qiblaLocationAccuracyMedium.
  ///
  /// In ar, this message translates to:
  /// **'دقة الموقع متوسطة'**
  String get qiblaLocationAccuracyMedium;

  /// No description provided for @qiblaSearchCity.
  ///
  /// In ar, this message translates to:
  /// **'ابحث عن مدينة'**
  String get qiblaSearchCity;

  /// No description provided for @qiblaDontEnableLocation.
  ///
  /// In ar, this message translates to:
  /// **'مش عايز أفعّل الموقع'**
  String get qiblaDontEnableLocation;

  /// No description provided for @qiblaCalibrateRowSub.
  ///
  /// In ar, this message translates to:
  /// **'لو الاتجاه بيتحرك أو مش ثابت'**
  String get qiblaCalibrateRowSub;

  /// No description provided for @qiblaAccuracyGood.
  ///
  /// In ar, this message translates to:
  /// **'دقة جيدة'**
  String get qiblaAccuracyGood;

  /// No description provided for @qiblaAccuracyMedium.
  ///
  /// In ar, this message translates to:
  /// **'دقة متوسطة'**
  String get qiblaAccuracyMedium;

  /// No description provided for @qiblaAccuracyLow.
  ///
  /// In ar, this message translates to:
  /// **'دقة منخفضة'**
  String get qiblaAccuracyLow;

  /// No description provided for @qiblaAccuracyUnknown.
  ///
  /// In ar, this message translates to:
  /// **'الدقة غير معروفة'**
  String get qiblaAccuracyUnknown;

  /// No description provided for @qiblaCalibrateNowAccuracy.
  ///
  /// In ar, this message translates to:
  /// **'دقة البوصلة دلوقتي: {level}. لو السهم لسه بيهتز، جرّب مكان تاني بعيد عن أي معدن.'**
  String qiblaCalibrateNowAccuracy(String level);

  /// No description provided for @qiblaNoCompassQuestion.
  ///
  /// In ar, this message translates to:
  /// **'الهاتف مفيهوش بوصلة؟'**
  String get qiblaNoCompassQuestion;

  /// No description provided for @qiblaDetailsSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الاتجاه وإعداداته'**
  String get qiblaDetailsSettingsTitle;

  /// No description provided for @qiblaKeepAwake.
  ///
  /// In ar, this message translates to:
  /// **'الشاشة تفضل منورة'**
  String get qiblaKeepAwake;

  /// No description provided for @qiblaKeepAwakeSub.
  ///
  /// In ar, this message translates to:
  /// **'أثناء شاشة القبلة بس'**
  String get qiblaKeepAwakeSub;

  /// No description provided for @qiblaLastCalibration.
  ///
  /// In ar, this message translates to:
  /// **'آخر معايرة'**
  String get qiblaLastCalibration;

  /// No description provided for @qiblaNeverCalibrated.
  ///
  /// In ar, this message translates to:
  /// **'لسه ما عملتش معايرة'**
  String get qiblaNeverCalibrated;

  /// No description provided for @qiblaCalibratedJustNow.
  ///
  /// In ar, this message translates to:
  /// **'منذ قليل'**
  String get qiblaCalibratedJustNow;

  /// No description provided for @qiblaCalibratedOn.
  ///
  /// In ar, this message translates to:
  /// **'يوم {date}'**
  String qiblaCalibratedOn(String date);

  /// No description provided for @qiblaCalibrateAction.
  ///
  /// In ar, this message translates to:
  /// **'معايرة'**
  String get qiblaCalibrateAction;

  /// No description provided for @qiblaKaabaMark.
  ///
  /// In ar, this message translates to:
  /// **'الكعبة'**
  String get qiblaKaabaMark;

  /// No description provided for @qiblaChangeLocationTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيير الموقع'**
  String get qiblaChangeLocationTitle;

  /// No description provided for @qiblaLocationPrivacyBody.
  ///
  /// In ar, this message translates to:
  /// **'الزاوية والمسافة يتحسبوا من موقعك على الجهاز نفسه، والموقع مش بيتبعت لحد.'**
  String get qiblaLocationPrivacyBody;

  /// No description provided for @calendarTitle.
  ///
  /// In ar, this message translates to:
  /// **'التقويم'**
  String get calendarTitle;

  /// No description provided for @calendarHijriMode.
  ///
  /// In ar, this message translates to:
  /// **'هجري'**
  String get calendarHijriMode;

  /// No description provided for @calendarGregorianMode.
  ///
  /// In ar, this message translates to:
  /// **'ميلادي'**
  String get calendarGregorianMode;

  /// No description provided for @calendarTodayCard.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get calendarTodayCard;

  /// No description provided for @calendarDaysToRajab.
  ///
  /// In ar, this message translates to:
  /// **'باقي {days} يوم على رجب'**
  String calendarDaysToRajab(int days);

  /// No description provided for @calendarJumpMonth.
  ///
  /// In ar, this message translates to:
  /// **'الانتقال لشهر'**
  String get calendarJumpMonth;

  /// No description provided for @calendarSettings.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات التقويم'**
  String get calendarSettings;

  /// No description provided for @calendarWeekStart.
  ///
  /// In ar, this message translates to:
  /// **'بداية الأسبوع'**
  String get calendarWeekStart;

  /// No description provided for @calendarWeekStartSaturday.
  ///
  /// In ar, this message translates to:
  /// **'السبت'**
  String get calendarWeekStartSaturday;

  /// No description provided for @calendarWeekStartSunday.
  ///
  /// In ar, this message translates to:
  /// **'الأحد'**
  String get calendarWeekStartSunday;

  /// No description provided for @calendarShowWhiteDays.
  ///
  /// In ar, this message translates to:
  /// **'إظهار الأيام البيض'**
  String get calendarShowWhiteDays;

  /// No description provided for @calendarShowWhiteDaysSub.
  ///
  /// In ar, this message translates to:
  /// **'١٣ و١٤ و١٥ من كل شهر هجري'**
  String get calendarShowWhiteDaysSub;

  /// No description provided for @calendarShowEvents.
  ///
  /// In ar, this message translates to:
  /// **'إظهار المناسبات'**
  String get calendarShowEvents;

  /// No description provided for @calendarShowEventsSub.
  ///
  /// In ar, this message translates to:
  /// **'نقطة خضراء على يوم المناسبة'**
  String get calendarShowEventsSub;

  /// No description provided for @calendarEventNotifications.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه المناسبات'**
  String get calendarEventNotifications;

  /// No description provided for @calendarEventNotificationsSub.
  ///
  /// In ar, this message translates to:
  /// **'يُضبط من إشعارات رفيق'**
  String get calendarEventNotificationsSub;

  /// No description provided for @calendarNoPersonalNote.
  ///
  /// In ar, this message translates to:
  /// **'لا مناسبات شخصية ولا إضافة أحداث في التقويم — المناسبات إسلامية عامة فقط.'**
  String get calendarNoPersonalNote;

  /// No description provided for @calendarDayDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل اليوم'**
  String get calendarDayDetails;

  /// No description provided for @calendarPrayerTimesDay.
  ///
  /// In ar, this message translates to:
  /// **'مواقيت الصلاة في هذا اليوم'**
  String get calendarPrayerTimesDay;

  /// No description provided for @calendarPrayerTimesNote.
  ///
  /// In ar, this message translates to:
  /// **'المواقيت حسب موقعك وطريقة الحساب في إعدادات المواقيت.'**
  String get calendarPrayerTimesNote;

  /// No description provided for @calendarKahf.
  ///
  /// In ar, this message translates to:
  /// **'سورة الكهف'**
  String get calendarKahf;

  /// No description provided for @calendarKahfSub.
  ///
  /// In ar, this message translates to:
  /// **'افتحها في المصحف'**
  String get calendarKahfSub;

  /// No description provided for @calendarEveningAdhkarSub.
  ///
  /// In ar, this message translates to:
  /// **'تفتح ذكر الوقت المناسب'**
  String get calendarEveningAdhkarSub;

  /// No description provided for @calendarShareDate.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة التاريخ'**
  String get calendarShareDate;

  /// No description provided for @calendarCopyDate.
  ///
  /// In ar, this message translates to:
  /// **'نسخ التاريخ'**
  String get calendarCopyDate;

  /// No description provided for @calendarDateCopied.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ التاريخ'**
  String get calendarDateCopied;

  /// No description provided for @calendarShowInCalendar.
  ///
  /// In ar, this message translates to:
  /// **'عرضها في التقويم'**
  String get calendarShowInCalendar;

  /// No description provided for @calendarMoonSightingNote.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ الهجري قد يتقدم أو يتأخر يومًا حسب رؤية الهلال في بلدك، وإعداد التقديم والتأخير في إعدادات التقويم.'**
  String get calendarMoonSightingNote;

  /// No description provided for @calendarEventsYear.
  ///
  /// In ar, this message translates to:
  /// **'مناسبات السنة'**
  String get calendarEventsYear;

  /// No description provided for @calendarMonthEvents.
  ///
  /// In ar, this message translates to:
  /// **'مناسبات هذا الشهر'**
  String get calendarMonthEvents;

  /// No description provided for @calendarFriday.
  ///
  /// In ar, this message translates to:
  /// **'الجمعة مظللة'**
  String get calendarFriday;

  /// No description provided for @hijriEventRajabStartTitle.
  ///
  /// In ar, this message translates to:
  /// **'غرة رجب'**
  String get hijriEventRajabStartTitle;

  /// No description provided for @hijriEventRajabStartDescription.
  ///
  /// In ar, this message translates to:
  /// **'أول أيام شهر رجب، أحد الأشهر الحرم.'**
  String get hijriEventRajabStartDescription;

  /// No description provided for @hijriEventRajabStartVirtue.
  ///
  /// In ar, this message translates to:
  /// **'شهر حرام تُعظّم فيه الطاعات ويُجتنب الظلم.'**
  String get hijriEventRajabStartVirtue;

  /// No description provided for @hijriEventIsraTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإسراء والمعراج'**
  String get hijriEventIsraTitle;

  /// No description provided for @hijriEventIsraDescription.
  ///
  /// In ar, this message translates to:
  /// **'ذكرى إسراء النبي ﷺ ومعراجه في السابع والعشرين من رجب.'**
  String get hijriEventIsraDescription;

  /// No description provided for @hijriEventIsraVirtue.
  ///
  /// In ar, this message translates to:
  /// **'ليلة فُرضت فيها الصلوات الخمس.'**
  String get hijriEventIsraVirtue;

  /// No description provided for @ramadanSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'شهر القرآن والقيام، بهدوء'**
  String get ramadanSubtitle;

  /// No description provided for @ramadanUntilStart.
  ///
  /// In ar, this message translates to:
  /// **'باقي على رمضان {days} يومًا'**
  String ramadanUntilStart(int days);

  /// No description provided for @ramadanStartNote.
  ///
  /// In ar, this message translates to:
  /// **'يبدأ تقريبًا حسب تقويم أم القرى، ويتأكد التاريخ برؤية الهلال وإعداد تقديم/تأخير الهجري.'**
  String get ramadanStartNote;

  /// No description provided for @ramadanNotificationsEntry.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات رمضان من إشعارات رفيق'**
  String get ramadanNotificationsEntry;

  /// No description provided for @ramadanIftarAt.
  ///
  /// In ar, this message translates to:
  /// **'الإفطار مع أذان المغرب'**
  String get ramadanIftarAt;

  /// No description provided for @ramadanSuhurEnds.
  ///
  /// In ar, this message translates to:
  /// **'السحور ينتهي عند الفجر'**
  String get ramadanSuhurEnds;

  /// No description provided for @ramadanDayStations.
  ///
  /// In ar, this message translates to:
  /// **'محطات اليوم من السحور للتراويح'**
  String get ramadanDayStations;

  /// No description provided for @ramadanStationSuhur.
  ///
  /// In ar, this message translates to:
  /// **'السحور والإمساك'**
  String get ramadanStationSuhur;

  /// No description provided for @ramadanStationSuhurSub.
  ///
  /// In ar, this message translates to:
  /// **'آخر وقت للأكل قبل الفجر'**
  String get ramadanStationSuhurSub;

  /// No description provided for @ramadanStationFajr.
  ///
  /// In ar, this message translates to:
  /// **'الفجر وأذكار الصباح'**
  String get ramadanStationFajr;

  /// No description provided for @ramadanStationFajrSub.
  ///
  /// In ar, this message translates to:
  /// **'بداية الصيام'**
  String get ramadanStationFajrSub;

  /// No description provided for @ramadanStationDuha.
  ///
  /// In ar, this message translates to:
  /// **'الضحى وورد المصحف'**
  String get ramadanStationDuha;

  /// No description provided for @ramadanStationDuhaSub.
  ///
  /// In ar, this message translates to:
  /// **'وردك اليومي في المصحف'**
  String get ramadanStationDuhaSub;

  /// No description provided for @ramadanStationAsr.
  ///
  /// In ar, this message translates to:
  /// **'العصر وأذكار المساء'**
  String get ramadanStationAsr;

  /// No description provided for @ramadanStationAsrSub.
  ///
  /// In ar, this message translates to:
  /// **'أذكار المساء قبل الإفطار'**
  String get ramadanStationAsrSub;

  /// No description provided for @ramadanStationIftar.
  ///
  /// In ar, this message translates to:
  /// **'الإفطار والمغرب'**
  String get ramadanStationIftar;

  /// No description provided for @ramadanStationIftarSub.
  ///
  /// In ar, this message translates to:
  /// **'دعاء عند الإفطار'**
  String get ramadanStationIftarSub;

  /// No description provided for @ramadanStationTaraweeh.
  ///
  /// In ar, this message translates to:
  /// **'العشاء والتراويح'**
  String get ramadanStationTaraweeh;

  /// No description provided for @ramadanStationTaraweehSub.
  ///
  /// In ar, this message translates to:
  /// **'ثماني ركعات أو عشرون، على اختيارك'**
  String get ramadanStationTaraweehSub;

  /// No description provided for @ramadanStationWitr.
  ///
  /// In ar, this message translates to:
  /// **'الوتر وقيام الليل'**
  String get ramadanStationWitr;

  /// No description provided for @ramadanStationWitrSub.
  ///
  /// In ar, this message translates to:
  /// **'قبل النوم أو في الثلث الأخير'**
  String get ramadanStationWitrSub;

  /// No description provided for @ramadanStationsNote.
  ///
  /// In ar, this message translates to:
  /// **'كل محطة تفتح مكانها: الأذكار، المصحف، أو السبحة.'**
  String get ramadanStationsNote;

  /// No description provided for @ramadanKhatmaTitle.
  ///
  /// In ar, this message translates to:
  /// **'ختمة وورد'**
  String get ramadanKhatmaTitle;

  /// No description provided for @ramadanKhatmaProgress.
  ///
  /// In ar, this message translates to:
  /// **'أنجزت {done} من {total} جزءًا'**
  String ramadanKhatmaProgress(int done, int total);

  /// No description provided for @ramadanKhatmaTapHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط أي جزء لتسجيل إنجازه أو التراجع عنه'**
  String get ramadanKhatmaTapHint;

  /// No description provided for @ramadanPlanOne.
  ///
  /// In ar, this message translates to:
  /// **'جزء يوميًا'**
  String get ramadanPlanOne;

  /// No description provided for @ramadanPlanOneSub.
  ///
  /// In ar, this message translates to:
  /// **'ختمة واحدة في الشهر'**
  String get ramadanPlanOneSub;

  /// No description provided for @ramadanPlanTwo.
  ///
  /// In ar, this message translates to:
  /// **'جزآن يوميًا'**
  String get ramadanPlanTwo;

  /// No description provided for @ramadanPlanTwoSub.
  ///
  /// In ar, this message translates to:
  /// **'ختمتان، واحدة فجرًا وواحدة ليلًا'**
  String get ramadanPlanTwoSub;

  /// No description provided for @ramadanOpenMushaf.
  ///
  /// In ar, this message translates to:
  /// **'افتح المصحف'**
  String get ramadanOpenMushaf;

  /// No description provided for @ramadanLastTenTitle.
  ///
  /// In ar, this message translates to:
  /// **'العشر الأواخر'**
  String get ramadanLastTenTitle;

  /// No description provided for @ramadanLastTenSub.
  ///
  /// In ar, this message translates to:
  /// **'ليلة القدر تُتحرى في الليالي الوترية: ٢١ و٢٣ و٢٥ و٢٧ و٢٩.'**
  String get ramadanLastTenSub;

  /// No description provided for @ramadanNightOdd.
  ///
  /// In ar, this message translates to:
  /// **'وترية'**
  String get ramadanNightOdd;

  /// No description provided for @ramadanNightEven.
  ///
  /// In ar, this message translates to:
  /// **'زوجية'**
  String get ramadanNightEven;

  /// No description provided for @ramadanNightFinal.
  ///
  /// In ar, this message translates to:
  /// **'الختام'**
  String get ramadanNightFinal;

  /// No description provided for @ramadanQadrDua.
  ///
  /// In ar, this message translates to:
  /// **'اللهم إنك عفو تحب العفو فاعف عني'**
  String get ramadanQadrDua;

  /// No description provided for @ramadanQadrDuaSource.
  ///
  /// In ar, this message translates to:
  /// **'علّمه النبي ﷺ عائشة رضي الله عنها — رواه الترمذي وابن ماجه'**
  String get ramadanQadrDuaSource;

  /// No description provided for @ramadanNightProgram.
  ///
  /// In ar, this message translates to:
  /// **'برنامج الليلة'**
  String get ramadanNightProgram;

  /// No description provided for @ramadanProgramQiyam.
  ///
  /// In ar, this message translates to:
  /// **'قيام وتهجد'**
  String get ramadanProgramQiyam;

  /// No description provided for @ramadanProgramQiyamSub.
  ///
  /// In ar, this message translates to:
  /// **'من بعد التراويح للثلث الأخير'**
  String get ramadanProgramQiyamSub;

  /// No description provided for @ramadanProgramWird.
  ///
  /// In ar, this message translates to:
  /// **'ورد المصحف والدعاء وسبحة الاستغفار'**
  String get ramadanProgramWird;

  /// No description provided for @ramadanProgramSadaqa.
  ///
  /// In ar, this message translates to:
  /// **'صدقة كل ليلة'**
  String get ramadanProgramSadaqa;

  /// No description provided for @ramadanProgramSadaqaSub.
  ///
  /// In ar, this message translates to:
  /// **'تذكير هادئ قبل المغرب من إشعارات رفيق'**
  String get ramadanProgramSadaqaSub;

  /// No description provided for @adhkarHubSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'وردك اليومي بهدوء'**
  String get adhkarHubSubtitle;

  /// No description provided for @adhkarNowTime.
  ///
  /// In ar, this message translates to:
  /// **'الآن وقتها'**
  String get adhkarNowTime;

  /// No description provided for @adhkarContinueNow.
  ///
  /// In ar, this message translates to:
  /// **'أكمل الآن'**
  String get adhkarContinueNow;

  /// No description provided for @adhkarSectionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'أقسام الأذكار'**
  String get adhkarSectionsTitle;

  /// No description provided for @adhkarSourceHonesty.
  ///
  /// In ar, this message translates to:
  /// **'كل ذكر موثّق بمصدره: آية أو حديث برقمه. وما لم يُوثّق بعد يُعلَّم بصراحة «لم يُوثق مصدره بعد».'**
  String get adhkarSourceHonesty;

  /// No description provided for @adhkarUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get adhkarUndo;

  /// No description provided for @adhkarTapCardHint.
  ///
  /// In ar, this message translates to:
  /// **'الضغط في أي مكان من البطاقة يعدّ، وعند اكتمال العدد ينتقل للذكر التالي تلقائيًا.'**
  String get adhkarTapCardHint;

  /// No description provided for @adhkarNightMode.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الليلي'**
  String get adhkarNightMode;

  /// No description provided for @rafiqiDayTitle.
  ///
  /// In ar, this message translates to:
  /// **'يومك في مكان واحد'**
  String get rafiqiDayTitle;

  /// No description provided for @rafiqiDaySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'وردك • أذكارك • تنبيهاتك'**
  String get rafiqiDaySubtitle;

  /// No description provided for @rafiqiProgressTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقدّم يومك'**
  String get rafiqiProgressTitle;

  /// No description provided for @rafiqiProgressDone.
  ///
  /// In ar, this message translates to:
  /// **'أنجزت {percent}٪ من وردك وأذكارك وسبحتك'**
  String rafiqiProgressDone(int percent);

  /// No description provided for @rafiqiWirdTitle.
  ///
  /// In ar, this message translates to:
  /// **'ورد المصحف'**
  String get rafiqiWirdTitle;

  /// No description provided for @rafiqiWirdValue.
  ///
  /// In ar, this message translates to:
  /// **'آخر صفحة وقفت عندها: {page}'**
  String rafiqiWirdValue(int page);

  /// No description provided for @rafiqiAdhkarTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الوقت'**
  String get rafiqiAdhkarTitle;

  /// No description provided for @rafiqiTasbihTitle.
  ///
  /// In ar, this message translates to:
  /// **'سبحة اليوم'**
  String get rafiqiTasbihTitle;

  /// No description provided for @rafiqiCalendarTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقويمك الهجري'**
  String get rafiqiCalendarTitle;

  /// No description provided for @rafiqiRamadanTitle.
  ///
  /// In ar, this message translates to:
  /// **'رمضان'**
  String get rafiqiRamadanTitle;

  /// No description provided for @rafiqiNotificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهاتك'**
  String get rafiqiNotificationsTitle;

  /// No description provided for @rafiqiNotificationsSub.
  ///
  /// In ar, this message translates to:
  /// **'الأذان والأذكار والورد في مواعيدها'**
  String get rafiqiNotificationsSub;

  /// No description provided for @rafiqiQiblaTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتجاه القبلة'**
  String get rafiqiQiblaTitle;

  /// No description provided for @rafiqiQiblaSub.
  ///
  /// In ar, this message translates to:
  /// **'بوصلة حيّة من موقعك المحفوظ'**
  String get rafiqiQiblaSub;

  /// No description provided for @notifAfterPrayerTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار بعد صلاة {prayer}'**
  String notifAfterPrayerTitle(String prayer);

  /// No description provided for @notifAfterPrayerBody.
  ///
  /// In ar, this message translates to:
  /// **'أتممت الصلاة يا {name} — وقت أذكار ما بعد الصلاة في رفيق.'**
  String notifAfterPrayerBody(String name);

  /// No description provided for @notifDailyDhikrTitle.
  ///
  /// In ar, this message translates to:
  /// **'ذكرك اليومي يا {name}'**
  String notifDailyDhikrTitle(String name);

  /// No description provided for @notifDailyDhikrBody.
  ///
  /// In ar, this message translates to:
  /// **'ذكر واحد بهدوء يفتح يومك — افتح رفيق وردّده.'**
  String get notifDailyDhikrBody;

  /// No description provided for @notifRafiqiTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفيقي اليومي يا {name}'**
  String notifRafiqiTitle(String name);

  /// No description provided for @notifRafiqiBody.
  ///
  /// In ar, this message translates to:
  /// **'صباح هادئ: صلاتك وأذكارك ووردك بانتظارك في رفيق.'**
  String get notifRafiqiBody;

  /// No description provided for @notifRamadanSuhoorTitle.
  ///
  /// In ar, this message translates to:
  /// **'وقت السحور يا {name}'**
  String notifRamadanSuhoorTitle(String name);

  /// No description provided for @notifRamadanSuhoorBody.
  ///
  /// In ar, this message translates to:
  /// **'تسحّر قبل الفجر، وتقبّل الله صيامك.'**
  String get notifRamadanSuhoorBody;

  /// No description provided for @notifRamadanIftarTitle.
  ///
  /// In ar, this message translates to:
  /// **'حان وقت الإفطار يا {name}'**
  String notifRamadanIftarTitle(String name);

  /// No description provided for @notifRamadanIftarBody.
  ///
  /// In ar, this message translates to:
  /// **'ذهب الظمأ وابتلّت العروق وثبت الأجر إن شاء الله.'**
  String get notifRamadanIftarBody;

  /// No description provided for @notifRamadanTaraweehTitle.
  ///
  /// In ar, this message translates to:
  /// **'صلاة التراويح يا {name}'**
  String notifRamadanTaraweehTitle(String name);

  /// No description provided for @notifRamadanTaraweehBody.
  ///
  /// In ar, this message translates to:
  /// **'قيام رمضان بعد العشاء — تقبّل الله منك.'**
  String get notifRamadanTaraweehBody;

  /// No description provided for @notifTasbihGoalTitle.
  ///
  /// In ar, this message translates to:
  /// **'أكملت هدف السبحة يا {name}'**
  String notifTasbihGoalTitle(String name);

  /// No description provided for @notifTasbihGoalBody.
  ///
  /// In ar, this message translates to:
  /// **'وصلت إلى {count} تسبيحة اليوم — تقبّل الله ذكرك.'**
  String notifTasbihGoalBody(String count);

  /// No description provided for @notifFajrRepeatTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه فجر ثانٍ — الصلاة خير من النوم'**
  String get notifFajrRepeatTitle;

  /// No description provided for @notifCatalogTitle.
  ///
  /// In ar, this message translates to:
  /// **'كتالوج المؤذنين'**
  String get notifCatalogTitle;

  /// No description provided for @notifCatalogIntro.
  ///
  /// In ar, this message translates to:
  /// **'المؤذنون المدمجون بأسمائهم العربية في منتقي كل صلاة، ومؤذنو الفجر في تخصيص الفجر فقط.'**
  String get notifCatalogIntro;

  /// No description provided for @notifCatalogGeneral.
  ///
  /// In ar, this message translates to:
  /// **'مؤذنون لكل الصلوات'**
  String get notifCatalogGeneral;

  /// No description provided for @notifCatalogFajrOnly.
  ///
  /// In ar, this message translates to:
  /// **'أذان فجر فقط'**
  String get notifCatalogFajrOnly;

  /// No description provided for @notifCatalogNoFile.
  ///
  /// In ar, this message translates to:
  /// **'لا تسجيل مربوط بعد — يعمل تنبيه النظام'**
  String get notifCatalogNoFile;

  /// No description provided for @notifCatalogLinked.
  ///
  /// In ar, this message translates to:
  /// **'مربوط بملفك المستورد: {name}'**
  String notifCatalogLinked(String name);

  /// No description provided for @notifCatalogImportLink.
  ///
  /// In ar, this message translates to:
  /// **'استورد واربط'**
  String get notifCatalogImportLink;

  /// No description provided for @notifCatalogSelectAll.
  ///
  /// In ar, this message translates to:
  /// **'اختر لكل الصلوات'**
  String get notifCatalogSelectAll;

  /// No description provided for @notifCatalogSelectFajr.
  ///
  /// In ar, this message translates to:
  /// **'اختر للفجر'**
  String get notifCatalogSelectFajr;

  /// No description provided for @notifCatalogSelected.
  ///
  /// In ar, this message translates to:
  /// **'مختار'**
  String get notifCatalogSelected;

  /// No description provided for @notifCatalogPreviewUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'لا تسجيل لهذا المؤذن على جهازك بعد، فلا معاينة. استورد ملفه واربطه أولًا.'**
  String get notifCatalogPreviewUnavailable;

  /// No description provided for @notifCatalogChosen.
  ///
  /// In ar, this message translates to:
  /// **'اخترت {name}. اربطه بملف مستورد ليُشغَّل صوته فعلًا.'**
  String notifCatalogChosen(String name);

  /// No description provided for @notifBundledNote.
  ///
  /// In ar, this message translates to:
  /// **'مدمج — يعمل أوفلاين'**
  String get notifBundledNote;

  /// No description provided for @notifBundledTitle.
  ///
  /// In ar, this message translates to:
  /// **'مؤذنون مدمجون يعملون أوفلاين'**
  String get notifBundledTitle;

  /// No description provided for @notifSoundsSub.
  ///
  /// In ar, this message translates to:
  /// **'مدمجة ومستوردة وكتالوج المؤذنين'**
  String get notifSoundsSub;

  /// No description provided for @notifStatusSub.
  ///
  /// In ar, this message translates to:
  /// **'أذونات واختبار وإعادة جدولة'**
  String get notifStatusSub;

  /// No description provided for @adhkarChooseSection.
  ///
  /// In ar, this message translates to:
  /// **'اختر قسمك'**
  String get adhkarChooseSection;

  /// No description provided for @adhkarHubFooter.
  ///
  /// In ar, this message translates to:
  /// **'ورد اليوم يكتمل بهدوء • المصادر الموثقة {verified} من {total}'**
  String adhkarHubFooter(int verified, int total);

  /// No description provided for @adhkarWirdProgress.
  ///
  /// In ar, this message translates to:
  /// **'تقدم الورد'**
  String get adhkarWirdProgress;

  /// No description provided for @adhkarRemainingLine.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي {remaining} من {count}'**
  String adhkarRemainingLine(int remaining, int count);

  /// No description provided for @adhkarBackToCurrent.
  ///
  /// In ar, this message translates to:
  /// **'العودة إلى الذكر الحالي'**
  String get adhkarBackToCurrent;

  /// No description provided for @adhkarPrevDhikr.
  ///
  /// In ar, this message translates to:
  /// **'الذكر السابق'**
  String get adhkarPrevDhikr;

  /// No description provided for @adhkarNextDhikr.
  ///
  /// In ar, this message translates to:
  /// **'الذكر التالي'**
  String get adhkarNextDhikr;

  /// No description provided for @adhkarSceneSabah.
  ///
  /// In ar, this message translates to:
  /// **'صباحك عطر بذكر الله 🌿'**
  String get adhkarSceneSabah;

  /// No description provided for @adhkarSceneMasaa.
  ///
  /// In ar, this message translates to:
  /// **'مساؤك سكينة بذكر الله 🌙'**
  String get adhkarSceneMasaa;

  /// No description provided for @adhkarSceneSalah.
  ///
  /// In ar, this message translates to:
  /// **'تقبّل الله صلاتك وذكرك'**
  String get adhkarSceneSalah;

  /// No description provided for @adhkarSceneNawm.
  ///
  /// In ar, this message translates to:
  /// **'نم على ذكر الله وطمأنينته'**
  String get adhkarSceneNawm;

  /// No description provided for @adhkarSceneIstiqaz.
  ///
  /// In ar, this message translates to:
  /// **'يومك يبدأ بذكر الله'**
  String get adhkarSceneIstiqaz;

  /// No description provided for @adhkarSceneRuqyah.
  ///
  /// In ar, this message translates to:
  /// **'حصّن نفسك بكلام الله'**
  String get adhkarSceneRuqyah;

  /// No description provided for @adhkarSceneAsma.
  ///
  /// In ar, this message translates to:
  /// **'تعرّف على أسمائه الحسنى'**
  String get adhkarSceneAsma;

  /// No description provided for @adhkarSceneFavorites.
  ///
  /// In ar, this message translates to:
  /// **'أذكارك المحفوظة قريبة من قلبك'**
  String get adhkarSceneFavorites;

  /// No description provided for @adhkarReaderSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'وردك بهدوء • إتمام الذكر ينقلك للتالي على طول'**
  String get adhkarReaderSubtitle;

  /// No description provided for @adhkarCountOnce.
  ///
  /// In ar, this message translates to:
  /// **'مرة واحدة ويكتمل الذكر'**
  String get adhkarCountOnce;

  /// No description provided for @adhkarNextPeek.
  ///
  /// In ar, this message translates to:
  /// **'التالي: {text}'**
  String adhkarNextPeek(String text);

  /// No description provided for @adhkarLastInWird.
  ///
  /// In ar, this message translates to:
  /// **'هذا آخر ذكر في الورد'**
  String get adhkarLastInWird;

  /// No description provided for @adhkarFinishedWirdTitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل وردك 🌿'**
  String get adhkarFinishedWirdTitle;

  /// No description provided for @adhkarFinishedBody.
  ///
  /// In ar, this message translates to:
  /// **'أتممت {title}. تقبّل الله منك وجعل يومك عطرًا بذكره.'**
  String adhkarFinishedBody(String title);

  /// No description provided for @adhkarRestartWird.
  ///
  /// In ar, this message translates to:
  /// **'إعادة الورد من البداية'**
  String get adhkarRestartWird;

  /// No description provided for @adhkarBackToHub.
  ///
  /// In ar, this message translates to:
  /// **'رجوع لواجهة الأذكار'**
  String get adhkarBackToHub;

  /// No description provided for @rafiqHomeScrollDown.
  ///
  /// In ar, this message translates to:
  /// **'مرّر لتحت ↓'**
  String get rafiqHomeScrollDown;

  /// No description provided for @rafiqHomeAfter.
  ///
  /// In ar, this message translates to:
  /// **'بعد'**
  String get rafiqHomeAfter;

  /// No description provided for @rafiqHomeContinueReading.
  ///
  /// In ar, this message translates to:
  /// **'أكمل القراءة'**
  String get rafiqHomeContinueReading;

  /// No description provided for @rafiqHomeFromPage.
  ///
  /// In ar, this message translates to:
  /// **'من صفحة {page}'**
  String rafiqHomeFromPage(String page);

  /// No description provided for @rafiqHomeRoundOf.
  ///
  /// In ar, this message translates to:
  /// **'جولة {target}'**
  String rafiqHomeRoundOf(String target);

  /// No description provided for @rafiqHomeHijriShort.
  ///
  /// In ar, this message translates to:
  /// **'هـ'**
  String get rafiqHomeHijriShort;

  /// No description provided for @rafiqHomeRamadanRemainingLong.
  ///
  /// In ar, this message translates to:
  /// **'باقي {days} يومًا على الشهر الكريم'**
  String rafiqHomeRamadanRemainingLong(int days);

  /// No description provided for @rafiqHomeTodayWird.
  ///
  /// In ar, this message translates to:
  /// **'وردك اليوم'**
  String get rafiqHomeTodayWird;

  /// No description provided for @rafiqHomeTodayWirdSub.
  ///
  /// In ar, this message translates to:
  /// **'ملخص هادي ليومك'**
  String get rafiqHomeTodayWirdSub;

  /// No description provided for @rafiqHomeTasbihCountLabel.
  ///
  /// In ar, this message translates to:
  /// **'تسبيحات'**
  String get rafiqHomeTasbihCountLabel;

  /// No description provided for @rafiqHomeEndTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقبل الله منك يا أحمد'**
  String get rafiqHomeEndTitle;

  /// No description provided for @rafiqHomeEndSub.
  ///
  /// In ar, this message translates to:
  /// **'ده آخر الصفحة — ارجع لفوق وقت ما تحب ↑'**
  String get rafiqHomeEndSub;

  /// No description provided for @calendarGregorianMonthYear.
  ///
  /// In ar, this message translates to:
  /// **'{month} {year} م'**
  String calendarGregorianMonthYear(String month, int year);

  /// No description provided for @calendarMoonPhase.
  ///
  /// In ar, this message translates to:
  /// **'طور القمر: {phase}'**
  String calendarMoonPhase(String phase);

  /// No description provided for @calendarMoonCrescent.
  ///
  /// In ar, this message translates to:
  /// **'هلال'**
  String get calendarMoonCrescent;

  /// No description provided for @calendarMoonWaxingCrescent.
  ///
  /// In ar, this message translates to:
  /// **'هلال متزايد'**
  String get calendarMoonWaxingCrescent;

  /// No description provided for @calendarMoonFirstQuarter.
  ///
  /// In ar, this message translates to:
  /// **'تربيع أول'**
  String get calendarMoonFirstQuarter;

  /// No description provided for @calendarMoonWaxingGibbous.
  ///
  /// In ar, this message translates to:
  /// **'أحدب متزايد'**
  String get calendarMoonWaxingGibbous;

  /// No description provided for @calendarMoonFull.
  ///
  /// In ar, this message translates to:
  /// **'بدر'**
  String get calendarMoonFull;

  /// No description provided for @calendarMoonWaningGibbous.
  ///
  /// In ar, this message translates to:
  /// **'أحدب متناقص'**
  String get calendarMoonWaningGibbous;

  /// No description provided for @calendarMoonLastQuarter.
  ///
  /// In ar, this message translates to:
  /// **'تربيع أخير'**
  String get calendarMoonLastQuarter;

  /// No description provided for @calendarMoonWaningCrescent.
  ///
  /// In ar, this message translates to:
  /// **'هلال متناقص'**
  String get calendarMoonWaningCrescent;

  /// No description provided for @calendarMoonNew.
  ///
  /// In ar, this message translates to:
  /// **'محاق'**
  String get calendarMoonNew;

  /// No description provided for @calendarDaysToNextMonth.
  ///
  /// In ar, this message translates to:
  /// **'باقي على {month} {days} يومًا'**
  String calendarDaysToNextMonth(String month, int days);

  /// No description provided for @calendarLastDayOfMonth.
  ///
  /// In ar, this message translates to:
  /// **'آخر يوم في الشهر'**
  String get calendarLastDayOfMonth;

  /// No description provided for @calendarConverterFromHijri.
  ///
  /// In ar, this message translates to:
  /// **'من هجري إلى ميلادي'**
  String get calendarConverterFromHijri;

  /// No description provided for @calendarConverterFromGregorian.
  ///
  /// In ar, this message translates to:
  /// **'من ميلادي إلى هجري'**
  String get calendarConverterFromGregorian;

  /// No description provided for @calendarConverterMonth.
  ///
  /// In ar, this message translates to:
  /// **'الشهر'**
  String get calendarConverterMonth;

  /// No description provided for @calendarConverterGregorianYear.
  ///
  /// In ar, this message translates to:
  /// **'السنة الميلادية'**
  String get calendarConverterGregorianYear;

  /// No description provided for @calendarConverterConvert.
  ///
  /// In ar, this message translates to:
  /// **'حوّل التاريخ'**
  String get calendarConverterConvert;

  /// No description provided for @calendarConverterResultLabel.
  ///
  /// In ar, this message translates to:
  /// **'النتيجة'**
  String get calendarConverterResultLabel;

  /// No description provided for @calendarConverterCorresponds.
  ///
  /// In ar, this message translates to:
  /// **'يوافق {date}'**
  String calendarConverterCorresponds(String date);

  /// No description provided for @calendarConverterInvalid.
  ///
  /// In ar, this message translates to:
  /// **'أدخل يومًا وشهرًا وسنة صحيحة'**
  String get calendarConverterInvalid;

  /// No description provided for @calendarConverterNote.
  ///
  /// In ar, this message translates to:
  /// **'التحويل بتقويم أم القرى، وقد يختلف يومًا بحسب رؤية الهلال في بلدك — اضبطه من تبويب المناسبات.'**
  String get calendarConverterNote;

  /// No description provided for @mushafContinueReading.
  ///
  /// In ar, this message translates to:
  /// **'أكمل القراءة — سورة {name}'**
  String mushafContinueReading(String name);

  /// No description provided for @mushafContinueWard.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page} • وردك اليوم {done} من {total} صفحة'**
  String mushafContinueWard(int page, int done, int total);

  /// No description provided for @mushafContinuePageOnly.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page} • اضغط للمتابعة من موضعك'**
  String mushafContinuePageOnly(int page);

  /// No description provided for @mushafBookmarksTab.
  ///
  /// In ar, this message translates to:
  /// **'العلامات'**
  String get mushafBookmarksTab;

  /// No description provided for @mushafBookmarksFavoritesTitle.
  ///
  /// In ar, this message translates to:
  /// **'علاماتي والمفضلة'**
  String get mushafBookmarksFavoritesTitle;

  /// No description provided for @mushafSearchTitle.
  ///
  /// In ar, this message translates to:
  /// **'بحث في المصحف'**
  String get mushafSearchTitle;

  /// No description provided for @mushafSearchScannedNote.
  ///
  /// In ar, this message translates to:
  /// **'البحث بالسورة ورقم الصفحة فقط — القراءة من المصحف المصوّر، ونص الآية يظهر في كارتها عند الضغط على رقمها.'**
  String get mushafSearchScannedNote;

  /// No description provided for @mushafSearchFieldScanned.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم سورة أو رقم صفحة...'**
  String get mushafSearchFieldScanned;

  /// No description provided for @mushafSearchPageResult.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page}'**
  String mushafSearchPageResult(int page);

  /// No description provided for @mushafSearchNoResultsScannedHint.
  ///
  /// In ar, this message translates to:
  /// **'جرّب اسم سورة أو رقم صفحة من ١ إلى ٦٠٤.'**
  String get mushafSearchNoResultsScannedHint;

  /// No description provided for @mushafSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعدادات المصحف'**
  String get mushafSettingsTitle;

  /// No description provided for @mushafApprovedTitle.
  ///
  /// In ar, this message translates to:
  /// **'المصحف المعتمد'**
  String get mushafApprovedTitle;

  /// No description provided for @mushafScannedOnlyTitle.
  ///
  /// In ar, this message translates to:
  /// **'المصحف المصوّر فقط'**
  String get mushafScannedOnlyTitle;

  /// No description provided for @mushafScannedOnlyBody.
  ///
  /// In ar, this message translates to:
  /// **'القراءة من صفحات المصحف المصوّرة فقط — لا يوجد مصحف نصي للقراءة ولا بحث داخل الآيات. نص الآية يظهر في كارتها للنسخ والمشاركة عند الضغط على رقمها في شريط الآيات.'**
  String get mushafScannedOnlyBody;

  /// No description provided for @mushafKeepAwake.
  ///
  /// In ar, this message translates to:
  /// **'إبقاء الشاشة مضيئة أثناء القراءة'**
  String get mushafKeepAwake;

  /// No description provided for @mushafShowPageNumber.
  ///
  /// In ar, this message translates to:
  /// **'إظهار رقم الصفحة'**
  String get mushafShowPageNumber;

  /// No description provided for @mushafPageVersesStrip.
  ///
  /// In ar, this message translates to:
  /// **'آيات الصفحة'**
  String get mushafPageVersesStrip;

  /// No description provided for @mushafTapVerseNumber.
  ///
  /// In ar, this message translates to:
  /// **'اضغط رقم الآية لعرضها'**
  String get mushafTapVerseNumber;

  /// No description provided for @mushafVerseNumberTitle.
  ///
  /// In ar, this message translates to:
  /// **'الآية {verse}'**
  String mushafVerseNumberTitle(int verse);

  /// No description provided for @mushafVerseMeta.
  ///
  /// In ar, this message translates to:
  /// **'سورة {name} • صفحة {page} • {juz}'**
  String mushafVerseMeta(String name, int page, String juz);

  /// No description provided for @mushafCompletePage.
  ///
  /// In ar, this message translates to:
  /// **'إتمام الصفحة ✓'**
  String get mushafCompletePage;

  /// No description provided for @mushafPageCompleted.
  ///
  /// In ar, this message translates to:
  /// **'أتممت الصفحة {page} ✓'**
  String mushafPageCompleted(int page);

  /// No description provided for @mushafWardCompletedToast.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل ورد اليوم، بارك الله فيك ✓'**
  String get mushafWardCompletedToast;

  /// No description provided for @mushafShareCardEdit.
  ///
  /// In ar, this message translates to:
  /// **'تحرير كارت المشاركة'**
  String get mushafShareCardEdit;

  /// No description provided for @mushafCardTemplate.
  ///
  /// In ar, this message translates to:
  /// **'قالب الكارت'**
  String get mushafCardTemplate;

  /// No description provided for @mushafCardSize.
  ///
  /// In ar, this message translates to:
  /// **'مقاس الكارت'**
  String get mushafCardSize;

  /// No description provided for @mushafCardFontSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم خط الآية'**
  String get mushafCardFontSize;

  /// No description provided for @mushafCardLineHeight.
  ///
  /// In ar, this message translates to:
  /// **'تباعد الأسطر'**
  String get mushafCardLineHeight;

  /// No description provided for @mushafCardPadding.
  ///
  /// In ar, this message translates to:
  /// **'حشوة الكارت'**
  String get mushafCardPadding;

  /// No description provided for @mushafCardAlign.
  ///
  /// In ar, this message translates to:
  /// **'محاذاة الآية'**
  String get mushafCardAlign;

  /// No description provided for @mushafAlignCenter.
  ///
  /// In ar, this message translates to:
  /// **'في النص'**
  String get mushafAlignCenter;

  /// No description provided for @mushafAlignStart.
  ///
  /// In ar, this message translates to:
  /// **'يمين'**
  String get mushafAlignStart;

  /// No description provided for @mushafAlignJustify.
  ///
  /// In ar, this message translates to:
  /// **'مضبوطة'**
  String get mushafAlignJustify;

  /// No description provided for @mushafCardGoldFrame.
  ///
  /// In ar, this message translates to:
  /// **'إطار ذهبي حول الكارت'**
  String get mushafCardGoldFrame;

  /// No description provided for @mushafCardOrnament.
  ///
  /// In ar, this message translates to:
  /// **'زخرفة أعلى الكارت'**
  String get mushafCardOrnament;

  /// No description provided for @mushafCardMedallion.
  ///
  /// In ar, this message translates to:
  /// **'ميدالية رقم الآية'**
  String get mushafCardMedallion;

  /// No description provided for @mushafCardShowRef.
  ///
  /// In ar, this message translates to:
  /// **'إظهار مرجع الآية'**
  String get mushafCardShowRef;

  /// No description provided for @mushafCardShowApp.
  ///
  /// In ar, this message translates to:
  /// **'إظهار اسم التطبيق «الثعلب»'**
  String get mushafCardShowApp;

  /// No description provided for @mushafCardShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الكارت'**
  String get mushafCardShare;

  /// No description provided for @mushafCardSaveImage.
  ///
  /// In ar, this message translates to:
  /// **'حفظ كصورة'**
  String get mushafCardSaveImage;

  /// No description provided for @mushafCardReset.
  ///
  /// In ar, this message translates to:
  /// **'إعادة ضبط التحرير'**
  String get mushafCardReset;

  /// No description provided for @mushafCardSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ الكارت كصورة ✓'**
  String get mushafCardSaved;

  /// No description provided for @mushafCardSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر حفظ الكارت، جرّب المشاركة بدلًا من الحفظ.'**
  String get mushafCardSaveFailed;

  /// No description provided for @mushafTplGold.
  ///
  /// In ar, this message translates to:
  /// **'ذهبي'**
  String get mushafTplGold;

  /// No description provided for @mushafTplGreen.
  ///
  /// In ar, this message translates to:
  /// **'أخضر'**
  String get mushafTplGreen;

  /// No description provided for @mushafTplNight.
  ///
  /// In ar, this message translates to:
  /// **'ليلي'**
  String get mushafTplNight;

  /// No description provided for @mushafTplWhite.
  ///
  /// In ar, this message translates to:
  /// **'أبيض'**
  String get mushafTplWhite;

  /// No description provided for @mushafTplRose.
  ///
  /// In ar, this message translates to:
  /// **'وردي'**
  String get mushafTplRose;

  /// No description provided for @mushafTplMint.
  ///
  /// In ar, this message translates to:
  /// **'نعناعي'**
  String get mushafTplMint;

  /// No description provided for @mushafSizeSquare.
  ///
  /// In ar, this message translates to:
  /// **'مربع ١:١'**
  String get mushafSizeSquare;

  /// No description provided for @mushafSizePost.
  ///
  /// In ar, this message translates to:
  /// **'منشور ٤:٥'**
  String get mushafSizePost;

  /// No description provided for @mushafSizeStory.
  ///
  /// In ar, this message translates to:
  /// **'ستوري ٩:١٦'**
  String get mushafSizeStory;

  /// No description provided for @mushafSizeWide.
  ///
  /// In ar, this message translates to:
  /// **'عريض ١٦:٩'**
  String get mushafSizeWide;

  /// No description provided for @mushafKhatmaAddNew.
  ///
  /// In ar, this message translates to:
  /// **'＋ ختمة جديدة'**
  String get mushafKhatmaAddNew;

  /// No description provided for @mushafKhatmaOfTotal.
  ///
  /// In ar, this message translates to:
  /// **'من الختمة'**
  String get mushafKhatmaOfTotal;

  /// No description provided for @mushafKhatmaWardRange.
  ///
  /// In ar, this message translates to:
  /// **'ورد اليوم: الصفحات {start} – {end}'**
  String mushafKhatmaWardRange(int start, int end);

  /// No description provided for @mushafKhatmaWardSummary.
  ///
  /// In ar, this message translates to:
  /// **'أتممت {done} من {total} صفحة اليوم • أنت في {juz} • باقي {days} يومًا على خطتك'**
  String mushafKhatmaWardSummary(int done, int total, String juz, int days);

  /// No description provided for @mushafKhatmaContinueWard.
  ///
  /// In ar, this message translates to:
  /// **'أكمل ورد اليوم من صفحة {page}'**
  String mushafKhatmaContinueWard(int page);

  /// No description provided for @mushafKhatmaTasks.
  ///
  /// In ar, this message translates to:
  /// **'مهام اليوم'**
  String get mushafKhatmaTasks;

  /// No description provided for @mushafKhatmaTasksCount.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String mushafKhatmaTasksCount(int done, int total);

  /// No description provided for @mushafTaskFirstPages.
  ///
  /// In ar, this message translates to:
  /// **'قراءة أول {count} صفحات من الورد'**
  String mushafTaskFirstPages(int count);

  /// No description provided for @mushafTaskFirstPagesSub.
  ///
  /// In ar, this message translates to:
  /// **'الصفحات {start} – {end}'**
  String mushafTaskFirstPagesSub(int start, int end);

  /// No description provided for @mushafTaskDoneSub.
  ///
  /// In ar, this message translates to:
  /// **'تمت'**
  String get mushafTaskDoneSub;

  /// No description provided for @mushafTaskRemaining.
  ///
  /// In ar, this message translates to:
  /// **'إكمال {count} صفحة متبقية'**
  String mushafTaskRemaining(int count);

  /// No description provided for @mushafTaskRemainingSub.
  ///
  /// In ar, this message translates to:
  /// **'الصفحات {start} – {end} • اضغط «إتمام الصفحة» في وضع الختمة'**
  String mushafTaskRemainingSub(int start, int end);

  /// No description provided for @mushafTaskBookmark.
  ///
  /// In ar, this message translates to:
  /// **'وضع علامة عند موضع الوقوف'**
  String get mushafTaskBookmark;

  /// No description provided for @mushafTaskBookmarkSub.
  ///
  /// In ar, this message translates to:
  /// **'حتى تكمل غدًا من نفس الموضع'**
  String get mushafTaskBookmarkSub;

  /// No description provided for @mushafTaskFinishJuz.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء {juz}'**
  String mushafTaskFinishJuz(String juz);

  /// No description provided for @mushafTaskFinishJuzSub.
  ///
  /// In ar, this message translates to:
  /// **'ينتهي عند صفحة {page} • ضمن ورد اليوم'**
  String mushafTaskFinishJuzSub(int page);

  /// No description provided for @mushafKhatmaPlanDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الخطة'**
  String get mushafKhatmaPlanDetails;

  /// No description provided for @mushafKhatmaDonePages.
  ///
  /// In ar, this message translates to:
  /// **'{count} صفحة'**
  String mushafKhatmaDonePages(int count);

  /// No description provided for @mushafKhatmaDoneOf.
  ///
  /// In ar, this message translates to:
  /// **'منجزة من {total} ({percent}٪)'**
  String mushafKhatmaDoneOf(int total, int percent);

  /// No description provided for @mushafKhatmaRemainingPages.
  ///
  /// In ar, this message translates to:
  /// **'{count} صفحة'**
  String mushafKhatmaRemainingPages(int count);

  /// No description provided for @mushafKhatmaRemainingOf.
  ///
  /// In ar, this message translates to:
  /// **'متبقية على الإتمام'**
  String get mushafKhatmaRemainingOf;

  /// No description provided for @mushafKhatmaDailyWard.
  ///
  /// In ar, this message translates to:
  /// **'{count} صفحة'**
  String mushafKhatmaDailyWard(int count);

  /// No description provided for @mushafKhatmaDailyWardSub.
  ///
  /// In ar, this message translates to:
  /// **'وردك اليومي في خطة {days} يومًا'**
  String mushafKhatmaDailyWardSub(int days);

  /// No description provided for @mushafKhatmaDaysLeft.
  ///
  /// In ar, this message translates to:
  /// **'{count} يومًا'**
  String mushafKhatmaDaysLeft(int count);

  /// No description provided for @mushafKhatmaDaysLeftSub.
  ///
  /// In ar, this message translates to:
  /// **'باقية • بدأت قبل {age} يومًا'**
  String mushafKhatmaDaysLeftSub(int age);

  /// No description provided for @mushafKhatmaWardsRatio.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String mushafKhatmaWardsRatio(int done, int total);

  /// No description provided for @mushafKhatmaWardsRatioSub.
  ///
  /// In ar, this message translates to:
  /// **'أيام مكتملة الورد'**
  String get mushafKhatmaWardsRatioSub;

  /// No description provided for @mushafKhatmaStreak.
  ///
  /// In ar, this message translates to:
  /// **'{count} أيام'**
  String mushafKhatmaStreak(int count);

  /// No description provided for @mushafKhatmaStreakSub.
  ///
  /// In ar, this message translates to:
  /// **'أطول سلسلة إتمام متتالية'**
  String get mushafKhatmaStreakSub;

  /// No description provided for @mushafKhatmaLastSeven.
  ///
  /// In ar, this message translates to:
  /// **'آخر ٧ أيام'**
  String get mushafKhatmaLastSeven;

  /// No description provided for @mushafKhatmaCompensateNote.
  ///
  /// In ar, this message translates to:
  /// **'أي ورد ناقص يتعوّض تلقائيًا بتوزيعه على الأيام التالية من غير ما يضيع تقدمك.'**
  String get mushafKhatmaCompensateNote;

  /// No description provided for @mushafKhatmaDuration.
  ///
  /// In ar, this message translates to:
  /// **'مدة الختمة'**
  String get mushafKhatmaDuration;

  /// No description provided for @mushafKhatmaDurationNote.
  ///
  /// In ar, this message translates to:
  /// **'تغيير المدة يعيد توزيع الورد ولا يمس تقدمك.'**
  String get mushafKhatmaDurationNote;

  /// No description provided for @mushafKhatmaJuzGrid.
  ///
  /// In ar, this message translates to:
  /// **'الأجزاء الثلاثون'**
  String get mushafKhatmaJuzGrid;

  /// No description provided for @mushafKhatmaJuzLegend.
  ///
  /// In ar, this message translates to:
  /// **'الأخضر تمّ • البرتقالي الحالي • الأبيض قادم — اضغط أي جزء للقراءة منه.'**
  String get mushafKhatmaJuzLegend;

  /// No description provided for @mushafKhatmaNewTitle.
  ///
  /// In ar, this message translates to:
  /// **'ختمة جديدة'**
  String get mushafKhatmaNewTitle;

  /// No description provided for @mushafKhatmaNewNote.
  ///
  /// In ar, this message translates to:
  /// **'ختمتك الحالية هتفضل زي ما هي بتقدمها ومهامها، والجديدة هتتضاف جنبها وتقدر تبدّل بينهم.'**
  String get mushafKhatmaNewNote;

  /// No description provided for @mushafKhatmaName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الختمة'**
  String get mushafKhatmaName;

  /// No description provided for @mushafKhatmaNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ختمة رمضان'**
  String get mushafKhatmaNameHint;

  /// No description provided for @mushafKhatmaStartWhere.
  ///
  /// In ar, this message translates to:
  /// **'هتبدأ منين؟'**
  String get mushafKhatmaStartWhere;

  /// No description provided for @mushafKhatmaStartFirst.
  ///
  /// In ar, this message translates to:
  /// **'من أول المصحف'**
  String get mushafKhatmaStartFirst;

  /// No description provided for @mushafKhatmaStartFirstSub.
  ///
  /// In ar, this message translates to:
  /// **'سورة الفاتحة • صفحة ١'**
  String get mushafKhatmaStartFirstSub;

  /// No description provided for @mushafKhatmaStartCurrent.
  ///
  /// In ar, this message translates to:
  /// **'من موضعي الحالي'**
  String get mushafKhatmaStartCurrent;

  /// No description provided for @mushafKhatmaStartCurrentSub.
  ///
  /// In ar, this message translates to:
  /// **'سورة {name} • صفحة {page}'**
  String mushafKhatmaStartCurrentSub(String name, int page);

  /// No description provided for @mushafKhatmaStartJuz.
  ///
  /// In ar, this message translates to:
  /// **'من جزء أختاره'**
  String get mushafKhatmaStartJuz;

  /// No description provided for @mushafKhatmaStartJuzSub.
  ///
  /// In ar, this message translates to:
  /// **'اختر الجزء عند بدء القراءة'**
  String get mushafKhatmaStartJuzSub;

  /// No description provided for @mushafKhatmaDailyComputed.
  ///
  /// In ar, this message translates to:
  /// **'وردك اليومي: {count} صفحة'**
  String mushafKhatmaDailyComputed(int count);

  /// No description provided for @mushafKhatmaDailyComputedSub.
  ///
  /// In ar, this message translates to:
  /// **'٦٠٤ صفحات على {days} يومًا • تقدر تغيّر المدة بعدين من غير ما يضيع تقدمك.'**
  String mushafKhatmaDailyComputedSub(int days);

  /// No description provided for @mushafKhatmaReminderDaily.
  ///
  /// In ar, this message translates to:
  /// **'ذكّرني كل يوم'**
  String get mushafKhatmaReminderDaily;

  /// No description provided for @mushafKhatmaCreateStart.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء الختمة وبدء الورد'**
  String get mushafKhatmaCreateStart;

  /// No description provided for @mushafKhatmaSaveChanges.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التغييرات'**
  String get mushafKhatmaSaveChanges;

  /// No description provided for @mushafTodayLabel.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get mushafTodayLabel;

  /// No description provided for @notifTabPrayers.
  ///
  /// In ar, this message translates to:
  /// **'الصلوات'**
  String get notifTabPrayers;

  /// No description provided for @notifTabAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'الأذكار'**
  String get notifTabAdhkar;

  /// No description provided for @notifTabQuiet.
  ///
  /// In ar, this message translates to:
  /// **'الهدوء'**
  String get notifTabQuiet;

  /// No description provided for @notifHeroNext.
  ///
  /// In ar, this message translates to:
  /// **'الأذان القادم'**
  String get notifHeroNext;

  /// No description provided for @notifPermOkOffline.
  ///
  /// In ar, this message translates to:
  /// **'الأذونات سليمة • يعمل دون إنترنت'**
  String get notifPermOkOffline;

  /// No description provided for @notifPermCheckOffline.
  ///
  /// In ar, this message translates to:
  /// **'راجع حالة الأذونات • يعمل دون إنترنت'**
  String get notifPermCheckOffline;

  /// No description provided for @notifApplyMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق إعداد المغرب على كل الصلوات (عدا الفجر)'**
  String get notifApplyMaghrib;

  /// No description provided for @notifChooseMuezzin.
  ///
  /// In ar, this message translates to:
  /// **'اختر المؤذن'**
  String get notifChooseMuezzin;

  /// No description provided for @notifChooseMuezzinSub.
  ///
  /// In ar, this message translates to:
  /// **'بالاسم الحقيقي • مدمج يعمل أوفلاين'**
  String get notifChooseMuezzinSub;

  /// No description provided for @notifBundledSheikhs.
  ///
  /// In ar, this message translates to:
  /// **'مؤذنون مدمجون'**
  String get notifBundledSheikhs;

  /// No description provided for @notifFajrSheikhs.
  ///
  /// In ar, this message translates to:
  /// **'مؤذنو الفجر فقط'**
  String get notifFajrSheikhs;

  /// No description provided for @notifOwnSound.
  ///
  /// In ar, this message translates to:
  /// **'صوتي الخاص'**
  String get notifOwnSound;

  /// No description provided for @notifOwnSoundSub.
  ///
  /// In ar, this message translates to:
  /// **'ملف تستورده من هاتفك'**
  String get notifOwnSoundSub;

  /// No description provided for @notifSearchMuezzin.
  ///
  /// In ar, this message translates to:
  /// **'ابحث باسم المؤذن…'**
  String get notifSearchMuezzin;

  /// No description provided for @notifPrayersHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط «تعديل» لاختيار المؤذن والتنبيه قبل الأذان وبعده'**
  String get notifPrayersHint;

  /// No description provided for @notifAdhkarHint.
  ///
  /// In ar, this message translates to:
  /// **'كل ذكر له وقته الخاص جنب مفتاح التفعيل — اضغط الوقت واختر الساعة اللي تناسبك.'**
  String get notifAdhkarHint;

  /// No description provided for @notifQuietSection.
  ///
  /// In ar, this message translates to:
  /// **'الهدوء والحالة'**
  String get notifQuietSection;

  /// No description provided for @notifOtherSection.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات أخرى'**
  String get notifOtherSection;

  /// No description provided for @notifAfterPrayerMinsTitle.
  ///
  /// In ar, this message translates to:
  /// **'وقت أذكار بعد الصلاة'**
  String get notifAfterPrayerMinsTitle;

  /// No description provided for @notifRamadanTiming.
  ///
  /// In ar, this message translates to:
  /// **'سحور • إفطار • تراويح'**
  String get notifRamadanTiming;

  /// No description provided for @notifSummaryMuezzinBeforeAfter.
  ///
  /// In ar, this message translates to:
  /// **'المؤذن • قبل • بعد'**
  String get notifSummaryMuezzinBeforeAfter;

  /// No description provided for @notifTapTimeChange.
  ///
  /// In ar, this message translates to:
  /// **'اضغط الوقت لتغييره'**
  String get notifTapTimeChange;

  /// No description provided for @ramadanGateTitle.
  ///
  /// In ar, this message translates to:
  /// **'رمضان'**
  String get ramadanGateTitle;

  /// No description provided for @ramadanWelcome.
  ///
  /// In ar, this message translates to:
  /// **'أهلًا بالشهر الكريم'**
  String get ramadanWelcome;

  /// No description provided for @ramadanWaitingTitle.
  ///
  /// In ar, this message translates to:
  /// **'باقي على رمضان'**
  String get ramadanWaitingTitle;

  /// No description provided for @ramadanWaitingDua.
  ///
  /// In ar, this message translates to:
  /// **'اللهم بلّغنا رمضان وأعنّا فيه على الصيام والقيام'**
  String get ramadanWaitingDua;

  /// No description provided for @ramadanCountDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم'**
  String get ramadanCountDay;

  /// No description provided for @ramadanCountHour.
  ///
  /// In ar, this message translates to:
  /// **'ساعة'**
  String get ramadanCountHour;

  /// No description provided for @ramadanCountMinute.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة'**
  String get ramadanCountMinute;

  /// No description provided for @ramadanCountSecond.
  ///
  /// In ar, this message translates to:
  /// **'ثانية'**
  String get ramadanCountSecond;

  /// No description provided for @ramadanStartDate.
  ///
  /// In ar, this message translates to:
  /// **'١ رمضان {year}هـ • {date}'**
  String ramadanStartDate(int year, String date);

  /// No description provided for @ramadanAlertWeek.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه قبلها بأسبوع'**
  String get ramadanAlertWeek;

  /// No description provided for @ramadanAlertWeekSub.
  ///
  /// In ar, this message translates to:
  /// **'استعد بهدوء'**
  String get ramadanAlertWeekSub;

  /// No description provided for @ramadanAlertSighting.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه ليلة الرؤية'**
  String get ramadanAlertSighting;

  /// No description provided for @ramadanAlertSightingSub.
  ///
  /// In ar, this message translates to:
  /// **'أول ما يثبت الهلال'**
  String get ramadanAlertSightingSub;

  /// No description provided for @ramadanGateNote.
  ///
  /// In ar, this message translates to:
  /// **'يُحسب موعد الشهر حسب إعداد رؤية الهلال عندك'**
  String get ramadanGateNote;

  /// No description provided for @ramadanTabCrescent.
  ///
  /// In ar, this message translates to:
  /// **'الهلال'**
  String get ramadanTabCrescent;

  /// No description provided for @ramadanTabDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم الصائم'**
  String get ramadanTabDay;

  /// No description provided for @ramadanTabKhatma.
  ///
  /// In ar, this message translates to:
  /// **'الختمة'**
  String get ramadanTabKhatma;

  /// No description provided for @ramadanTabLastTen.
  ///
  /// In ar, this message translates to:
  /// **'العشر الأواخر'**
  String get ramadanTabLastTen;

  /// No description provided for @ramadanDayOfMonth.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day} من رمضان'**
  String ramadanDayOfMonth(int day);

  /// No description provided for @ramadanHeroSub.
  ///
  /// In ar, this message translates to:
  /// **'شهر القرآن والقيام، بهدوء'**
  String get ramadanHeroSub;

  /// No description provided for @ramadanEntryDaySub.
  ///
  /// In ar, this message translates to:
  /// **'محطات يومك من السحور إلى الوتر'**
  String get ramadanEntryDaySub;

  /// No description provided for @ramadanEntryKhatma.
  ///
  /// In ar, this message translates to:
  /// **'ختمة رمضان'**
  String get ramadanEntryKhatma;

  /// No description provided for @ramadanEntryTenSub.
  ///
  /// In ar, this message translates to:
  /// **'تحرَّ ليلة القدر في الوترية منها'**
  String get ramadanEntryTenSub;

  /// No description provided for @ramadanAlertsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات رمضان'**
  String get ramadanAlertsTitle;

  /// No description provided for @ramadanAlertWeekFull.
  ///
  /// In ar, this message translates to:
  /// **'قبل رمضان بأسبوع'**
  String get ramadanAlertWeekFull;

  /// No description provided for @ramadanAlertSightingFull.
  ///
  /// In ar, this message translates to:
  /// **'ليلة رؤية الهلال'**
  String get ramadanAlertSightingFull;

  /// No description provided for @ramadanAlertSightingFullSub.
  ///
  /// In ar, this message translates to:
  /// **'إعلان بداية الشهر'**
  String get ramadanAlertSightingFullSub;

  /// No description provided for @ramadanAlertSuhoor.
  ///
  /// In ar, this message translates to:
  /// **'السحور'**
  String get ramadanAlertSuhoor;

  /// No description provided for @ramadanAlertSuhoorSub.
  ///
  /// In ar, this message translates to:
  /// **'قبل الفجر بنصف ساعة'**
  String get ramadanAlertSuhoorSub;

  /// No description provided for @ramadanAlertIftar.
  ///
  /// In ar, this message translates to:
  /// **'الإفطار'**
  String get ramadanAlertIftar;

  /// No description provided for @ramadanAlertIftarSub.
  ///
  /// In ar, this message translates to:
  /// **'عند أذان المغرب'**
  String get ramadanAlertIftarSub;

  /// No description provided for @ramadanAlertTaraweeh.
  ///
  /// In ar, this message translates to:
  /// **'التراويح'**
  String get ramadanAlertTaraweeh;

  /// No description provided for @ramadanAlertTaraweehSub.
  ///
  /// In ar, this message translates to:
  /// **'بعد العشاء'**
  String get ramadanAlertTaraweehSub;

  /// No description provided for @ramadanTimesNote.
  ///
  /// In ar, this message translates to:
  /// **'تُحسب الأوقات فعليًا حسب موقعك وطريقة الحساب وإعداد رؤية الهلال.'**
  String get ramadanTimesNote;

  /// No description provided for @ramadanDayHeroSub.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day} رمضان • المغرب {time}'**
  String ramadanDayHeroSub(int day, String time);

  /// No description provided for @ramadanNowBadge.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get ramadanNowBadge;

  /// No description provided for @ramadanDayNote.
  ///
  /// In ar, this message translates to:
  /// **'اضغط أي محطة لفتح مكانها: أذكار، مصحف، أو سبحة. بلا سجل صيام ولا إحصاءات.'**
  String get ramadanDayNote;

  /// No description provided for @ramadanKhatmaRemaining.
  ///
  /// In ar, this message translates to:
  /// **'باقي {count} جزءًا'**
  String ramadanKhatmaRemaining(int count);

  /// No description provided for @ramadanKhatmaPercent.
  ///
  /// In ar, this message translates to:
  /// **'{percent}٪ من الختمة'**
  String ramadanKhatmaPercent(int percent);

  /// No description provided for @ramadanJuzGridTitle.
  ///
  /// In ar, this message translates to:
  /// **'أجزاؤك الثلاثون'**
  String get ramadanJuzGridTitle;

  /// No description provided for @ramadanPlanTitle.
  ///
  /// In ar, this message translates to:
  /// **'خطة الورد'**
  String get ramadanPlanTitle;

  /// No description provided for @ramadanPlanLine.
  ///
  /// In ar, this message translates to:
  /// **'{plan} — تختم في {days} يومًا'**
  String ramadanPlanLine(String plan, int days);

  /// No description provided for @ramadanWirdReminder.
  ///
  /// In ar, this message translates to:
  /// **'تذكير الورد بعد الفجر'**
  String get ramadanWirdReminder;

  /// No description provided for @ramadanWirdReminderSub.
  ///
  /// In ar, this message translates to:
  /// **'{time} كل يوم'**
  String ramadanWirdReminderSub(String time);

  /// No description provided for @ramadanCompleteWird.
  ///
  /// In ar, this message translates to:
  /// **'أكمل ورد اليوم'**
  String get ramadanCompleteWird;

  /// No description provided for @ramadanLastTenHeroSub.
  ///
  /// In ar, this message translates to:
  /// **'تبدأ ليلة ٢١ رمضان'**
  String get ramadanLastTenHeroSub;

  /// No description provided for @ramadanLastTenStartsIn.
  ///
  /// In ar, this message translates to:
  /// **'تبدأ ليلة ٢١ رمضان • بعد {days} أيام'**
  String ramadanLastTenStartsIn(int days);

  /// No description provided for @ramadanLastTenNow.
  ///
  /// In ar, this message translates to:
  /// **'أنت في العشر الأواخر • الليلة {night} رمضان'**
  String ramadanLastTenNow(int night);

  /// No description provided for @ramadanNightsTitle.
  ///
  /// In ar, this message translates to:
  /// **'ليالي العشر'**
  String get ramadanNightsTitle;

  /// No description provided for @ramadanNightLabel.
  ///
  /// In ar, this message translates to:
  /// **'ليلة {night}'**
  String ramadanNightLabel(int night);

  /// No description provided for @ramadanNightFirst.
  ///
  /// In ar, this message translates to:
  /// **'ليلة ٢١ — أولى ليالي العشر'**
  String get ramadanNightFirst;

  /// No description provided for @ramadanNightOddDesc.
  ///
  /// In ar, this message translates to:
  /// **'ليلة وترية — تُتحرى فيها ليلة القدر، بلا جزم بليلة بعينها.'**
  String get ramadanNightOddDesc;

  /// No description provided for @ramadanNightEvenDesc.
  ///
  /// In ar, this message translates to:
  /// **'ليلة زوجية من العشر الأواخر — اجتهد فيها بالقيام والدعاء.'**
  String get ramadanNightEvenDesc;

  /// No description provided for @ramadanQadrDuaTitle.
  ///
  /// In ar, this message translates to:
  /// **'دعاء ليلة القدر'**
  String get ramadanQadrDuaTitle;

  /// No description provided for @ramadanCopyDua.
  ///
  /// In ar, this message translates to:
  /// **'نسخ الدعاء'**
  String get ramadanCopyDua;

  /// No description provided for @ramadanDuaCopied.
  ///
  /// In ar, this message translates to:
  /// **'اتنسخ الدعاء'**
  String get ramadanDuaCopied;

  /// No description provided for @ramadanProgramDua.
  ///
  /// In ar, this message translates to:
  /// **'دعاء واستغفار'**
  String get ramadanProgramDua;

  /// No description provided for @ramadanSadaqaReminder.
  ///
  /// In ar, this message translates to:
  /// **'تذكير صدقة كل ليلة'**
  String get ramadanSadaqaReminder;

  /// No description provided for @ramadanSadaqaReminderSub.
  ///
  /// In ar, this message translates to:
  /// **'{time} في العشر الأواخر'**
  String ramadanSadaqaReminderSub(String time);

  /// No description provided for @notifRamadanWeekTitle.
  ///
  /// In ar, this message translates to:
  /// **'باقي أسبوع على رمضان 🌙'**
  String get notifRamadanWeekTitle;

  /// No description provided for @notifRamadanWeekBody.
  ///
  /// In ar, this message translates to:
  /// **'استعد بهدوء لشهر القرآن والقيام.'**
  String get notifRamadanWeekBody;

  /// No description provided for @notifRamadanSightingTitle.
  ///
  /// In ar, this message translates to:
  /// **'ليلة رؤية هلال رمضان 🌙'**
  String get notifRamadanSightingTitle;

  /// No description provided for @notifRamadanSightingBody.
  ///
  /// In ar, this message translates to:
  /// **'تابع إعلان بداية الشهر، وكل عام وأنت بخير.'**
  String get notifRamadanSightingBody;

  /// No description provided for @notifRamadanSadaqaTitle.
  ///
  /// In ar, this message translates to:
  /// **'صدقة الليلة 🌙'**
  String get notifRamadanSadaqaTitle;

  /// No description provided for @notifRamadanSadaqaBody.
  ///
  /// In ar, this message translates to:
  /// **'صدقة ولو قليلة في العشر الأواخر.'**
  String get notifRamadanSadaqaBody;

  /// No description provided for @rafiqiSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'رفيق يومك، خطوة بخطوة'**
  String get rafiqiSubtitle;

  /// No description provided for @rafiqiPeriodMorning.
  ///
  /// In ar, this message translates to:
  /// **'الصباح'**
  String get rafiqiPeriodMorning;

  /// No description provided for @rafiqiPeriodNight.
  ///
  /// In ar, this message translates to:
  /// **'الليل'**
  String get rafiqiPeriodNight;

  /// No description provided for @rafiqiGreetFajr.
  ///
  /// In ar, this message translates to:
  /// **'صباحك نور'**
  String get rafiqiGreetFajr;

  /// No description provided for @rafiqiGreetFajrNamed.
  ///
  /// In ar, this message translates to:
  /// **'صباحك نور يا {name}'**
  String rafiqiGreetFajrNamed(String name);

  /// No description provided for @rafiqiGreetMorning.
  ///
  /// In ar, this message translates to:
  /// **'صباحك عطر بذكر الله'**
  String get rafiqiGreetMorning;

  /// No description provided for @rafiqiGreetMorningNamed.
  ///
  /// In ar, this message translates to:
  /// **'صباحك عطر بذكر الله يا {name}'**
  String rafiqiGreetMorningNamed(String name);

  /// No description provided for @rafiqiGreetAsr.
  ///
  /// In ar, this message translates to:
  /// **'أهلًا بك'**
  String get rafiqiGreetAsr;

  /// No description provided for @rafiqiGreetAsrNamed.
  ///
  /// In ar, this message translates to:
  /// **'أهلًا يا {name}'**
  String rafiqiGreetAsrNamed(String name);

  /// No description provided for @rafiqiGreetMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'مساءك هادي'**
  String get rafiqiGreetMaghrib;

  /// No description provided for @rafiqiGreetMaghribNamed.
  ///
  /// In ar, this message translates to:
  /// **'مساءك هادي يا {name}'**
  String rafiqiGreetMaghribNamed(String name);

  /// No description provided for @rafiqiGreetNight.
  ///
  /// In ar, this message translates to:
  /// **'ليلك سكينة'**
  String get rafiqiGreetNight;

  /// No description provided for @rafiqiGreetNightNamed.
  ///
  /// In ar, this message translates to:
  /// **'ليلك سكينة يا {name}'**
  String rafiqiGreetNightNamed(String name);

  /// No description provided for @rafiqiSubFajr.
  ///
  /// In ar, this message translates to:
  /// **'يوم جديد، نبدأه بهدوء قبل ما الدنيا تزحمك.'**
  String get rafiqiSubFajr;

  /// No description provided for @rafiqiSubMorning.
  ///
  /// In ar, this message translates to:
  /// **'أنا معاك طول اليوم، أقولك خطوتك الجاية بهدوء حسب وقتك وصلاتك.'**
  String get rafiqiSubMorning;

  /// No description provided for @rafiqiSubAsr.
  ///
  /// In ar, this message translates to:
  /// **'نص اليوم عدى، ولسه في وقت حلو تكمل فيه بهدوء.'**
  String get rafiqiSubAsr;

  /// No description provided for @rafiqiSubMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'المغرب قرب، خلينا نقفل اليوم على مهل.'**
  String get rafiqiSubMaghrib;

  /// No description provided for @rafiqiSubNight.
  ///
  /// In ar, this message translates to:
  /// **'اليوم بيخلص، آخر خطواتك بهدوء قبل النوم.'**
  String get rafiqiSubNight;

  /// No description provided for @rafiqiNextStepLabel.
  ///
  /// In ar, this message translates to:
  /// **'خطوتك الجاية الآن'**
  String get rafiqiNextStepLabel;

  /// No description provided for @rafiqiHeroFajrTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار الصباح ووردك قبل الشروق'**
  String get rafiqiHeroFajrTitle;

  /// No description provided for @rafiqiHeroFajrBody.
  ///
  /// In ar, this message translates to:
  /// **'عشر دقائق دلوقتي تظبط يومك كله. ابدأ بالأذكار وبعدها صفحات من وردك.'**
  String get rafiqiHeroFajrBody;

  /// No description provided for @rafiqiHeroFajrGo.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ أذكار الصباح'**
  String get rafiqiHeroFajrGo;

  /// No description provided for @rafiqiHeroMorningTitle.
  ///
  /// In ar, this message translates to:
  /// **'صفحات من وردك دلوقتي'**
  String get rafiqiHeroMorningTitle;

  /// No description provided for @rafiqiHeroMorningBody.
  ///
  /// In ar, this message translates to:
  /// **'وردك اليوم {total} صفحة، خلصت {done}. كمّل بهدوء وهتفضل قريب من هدفك من غير ضغط.'**
  String rafiqiHeroMorningBody(String done, String total);

  /// No description provided for @rafiqiHeroMorningGo.
  ///
  /// In ar, this message translates to:
  /// **'أكمل القراءة'**
  String get rafiqiHeroMorningGo;

  /// No description provided for @rafiqiHeroAsrTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار المساء بعد العصر'**
  String get rafiqiHeroAsrTitle;

  /// No description provided for @rafiqiHeroAsrBody.
  ///
  /// In ar, this message translates to:
  /// **'وقتها دلوقتي. خلصها وبعدها سبحتك، وتبقى قفلت عصرّك صح.'**
  String get rafiqiHeroAsrBody;

  /// No description provided for @rafiqiHeroAsrGo.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ أذكار المساء'**
  String get rafiqiHeroAsrGo;

  /// No description provided for @rafiqiHeroMaghribTitle.
  ///
  /// In ar, this message translates to:
  /// **'استعد للمغرب وكمّل وردك'**
  String get rafiqiHeroMaghribTitle;

  /// No description provided for @rafiqiHeroMaghribBody.
  ///
  /// In ar, this message translates to:
  /// **'باقي على الأذان وقت قصير. اقرأ من وردك وبعد الصلاة أذكارها على طول.'**
  String get rafiqiHeroMaghribBody;

  /// No description provided for @rafiqiHeroMaghribGo.
  ///
  /// In ar, this message translates to:
  /// **'أكمل وردك'**
  String get rafiqiHeroMaghribGo;

  /// No description provided for @rafiqiHeroNightTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار النوم ووترك'**
  String get rafiqiHeroNightTitle;

  /// No description provided for @rafiqiHeroNightBody.
  ///
  /// In ar, this message translates to:
  /// **'اقرأ أذكار النوم، وصلِّ الوتر، وبكرة نكمل ختمتك من مكان ما وقفت.'**
  String get rafiqiHeroNightBody;

  /// No description provided for @rafiqiHeroNightGo.
  ///
  /// In ar, this message translates to:
  /// **'أذكار النوم'**
  String get rafiqiHeroNightGo;

  /// No description provided for @rafiqiLater.
  ///
  /// In ar, this message translates to:
  /// **'بعدين'**
  String get rafiqiLater;

  /// No description provided for @rafiqiLaterToast.
  ///
  /// In ar, this message translates to:
  /// **'تمام، خليها بعد شوية'**
  String get rafiqiLaterToast;

  /// No description provided for @rafiqiPrayerWhen.
  ///
  /// In ar, this message translates to:
  /// **'أذان {name} {time} • {location}'**
  String rafiqiPrayerWhen(String name, String time, String location);

  /// No description provided for @rafiqiPrayerSunriseWhen.
  ///
  /// In ar, this message translates to:
  /// **'الشروق {time} • {location}'**
  String rafiqiPrayerSunriseWhen(String time, String location);

  /// No description provided for @rafiqiRemainingToAdhan.
  ///
  /// In ar, this message translates to:
  /// **'باقي على الأذان'**
  String get rafiqiRemainingToAdhan;

  /// No description provided for @rafiqiPathTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسار يومك'**
  String get rafiqiPathTitle;

  /// No description provided for @rafiqiPathProgress.
  ///
  /// In ar, this message translates to:
  /// **'أنجزت {done} من {total} اليوم'**
  String rafiqiPathProgress(String done, String total);

  /// No description provided for @rafiqiStepSabahSub.
  ///
  /// In ar, this message translates to:
  /// **'بعد الفجر'**
  String get rafiqiStepSabahSub;

  /// No description provided for @rafiqiStepWirdTitle.
  ///
  /// In ar, this message translates to:
  /// **'ورد المصحف'**
  String get rafiqiStepWirdTitle;

  /// No description provided for @rafiqiStepWirdSub.
  ///
  /// In ar, this message translates to:
  /// **'{total} صفحة على مدار اليوم'**
  String rafiqiStepWirdSub(String total);

  /// No description provided for @rafiqiStepMasaaSub.
  ///
  /// In ar, this message translates to:
  /// **'بعد العصر'**
  String get rafiqiStepMasaaSub;

  /// No description provided for @rafiqiStepTasbihTitle.
  ///
  /// In ar, this message translates to:
  /// **'السبحة'**
  String get rafiqiStepTasbihTitle;

  /// No description provided for @rafiqiStepTasbihSub.
  ///
  /// In ar, this message translates to:
  /// **'{target} مرة'**
  String rafiqiStepTasbihSub(String target);

  /// No description provided for @rafiqiStepNightTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار النوم والوتر'**
  String get rafiqiStepNightTitle;

  /// No description provided for @rafiqiStepNightSub.
  ///
  /// In ar, this message translates to:
  /// **'قبل النوم'**
  String get rafiqiStepNightSub;

  /// No description provided for @rafiqiNowBadge.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get rafiqiNowBadge;

  /// No description provided for @rafiqiStepDoneToast.
  ///
  /// In ar, this message translates to:
  /// **'أحسنت، خلصت {step}'**
  String rafiqiStepDoneToast(String step);

  /// No description provided for @rafiqiDhikrTitle.
  ///
  /// In ar, this message translates to:
  /// **'ذكر وقتك'**
  String get rafiqiDhikrTitle;

  /// No description provided for @rafiqiDhikrFajr.
  ///
  /// In ar, this message translates to:
  /// **'أصبحنا وأصبح الملك لله'**
  String get rafiqiDhikrFajr;

  /// No description provided for @rafiqiDhikrFajrSource.
  ///
  /// In ar, this message translates to:
  /// **'من أذكار الصباح — صحيح مسلم'**
  String get rafiqiDhikrFajrSource;

  /// No description provided for @rafiqiDhikrMorning.
  ///
  /// In ar, this message translates to:
  /// **'سبحان الله وبحمده'**
  String get rafiqiDhikrMorning;

  /// No description provided for @rafiqiDhikrMorningSource.
  ///
  /// In ar, this message translates to:
  /// **'من قالها مائة مرة حُطت خطاياه — متفق عليه'**
  String get rafiqiDhikrMorningSource;

  /// No description provided for @rafiqiDhikrAsr.
  ///
  /// In ar, this message translates to:
  /// **'أستغفر الله وأتوب إليه'**
  String get rafiqiDhikrAsr;

  /// No description provided for @rafiqiDhikrAsrSource.
  ///
  /// In ar, this message translates to:
  /// **'من قالها مائة مرة — رواه البخاري ومسلم'**
  String get rafiqiDhikrAsrSource;

  /// No description provided for @rafiqiDhikrMaghrib.
  ///
  /// In ar, this message translates to:
  /// **'اللهم بك أمسينا وبك أصبحنا'**
  String get rafiqiDhikrMaghrib;

  /// No description provided for @rafiqiDhikrMaghribSource.
  ///
  /// In ar, this message translates to:
  /// **'من أذكار المساء — الترمذي'**
  String get rafiqiDhikrMaghribSource;

  /// No description provided for @rafiqiDhikrNight.
  ///
  /// In ar, this message translates to:
  /// **'باسمك اللهم أموت وأحيا'**
  String get rafiqiDhikrNight;

  /// No description provided for @rafiqiDhikrNightSource.
  ///
  /// In ar, this message translates to:
  /// **'من أذكار النوم — صحيح البخاري'**
  String get rafiqiDhikrNightSource;

  /// No description provided for @rafiqiDhikrTap.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للعدّ • الهدف {target}'**
  String rafiqiDhikrTap(String target);

  /// No description provided for @rafiqiDhikrLeft.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للعدّ • باقي {remaining}'**
  String rafiqiDhikrLeft(String remaining);

  /// No description provided for @rafiqiDhikrDone.
  ///
  /// In ar, this message translates to:
  /// **'اكتمل ذكرك، تقبل الله'**
  String get rafiqiDhikrDone;

  /// No description provided for @rafiqiCardsTitle.
  ///
  /// In ar, this message translates to:
  /// **'وردك وختمتك'**
  String get rafiqiCardsTitle;

  /// No description provided for @rafiqiWirdCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'ورد اليوم'**
  String get rafiqiWirdCardTitle;

  /// No description provided for @rafiqiWirdCardValue.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total} صفحة • سورة {surah}'**
  String rafiqiWirdCardValue(String done, String total, String surah);

  /// No description provided for @rafiqiWirdCardPageValue.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page} • سورة {surah}'**
  String rafiqiWirdCardPageValue(String page, String surah);

  /// No description provided for @rafiqiCompletePage.
  ///
  /// In ar, this message translates to:
  /// **'أكمل صفحة'**
  String get rafiqiCompletePage;

  /// No description provided for @rafiqiKhatmaCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'ختمتك'**
  String get rafiqiKhatmaCardTitle;

  /// No description provided for @rafiqiKhatmaCardValue.
  ///
  /// In ar, this message translates to:
  /// **'{juz} • {percent}٪'**
  String rafiqiKhatmaCardValue(String juz, String percent);

  /// No description provided for @rafiqiKhatmaNone.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ ختمة جديدة'**
  String get rafiqiKhatmaNone;

  /// No description provided for @rafiqiOpenKhatma.
  ///
  /// In ar, this message translates to:
  /// **'افتح الختمة'**
  String get rafiqiOpenKhatma;

  /// No description provided for @rafiqiTasbihCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'سبحتك'**
  String get rafiqiTasbihCardTitle;

  /// No description provided for @rafiqiTasbihCardValue.
  ///
  /// In ar, this message translates to:
  /// **'{count} من {target} • {phrase}'**
  String rafiqiTasbihCardValue(String count, String target, String phrase);

  /// No description provided for @rafiqiTasbihOnce.
  ///
  /// In ar, this message translates to:
  /// **'سبّح مرة'**
  String get rafiqiTasbihOnce;

  /// No description provided for @rafiqiTasbihRoundDone.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت جولتك'**
  String get rafiqiTasbihRoundDone;

  /// No description provided for @rafiqiAdhkarCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'أذكار وقتك'**
  String get rafiqiAdhkarCardTitle;

  /// No description provided for @rafiqiAdhkarCardValue.
  ///
  /// In ar, this message translates to:
  /// **'{category} • {done} من {total}'**
  String rafiqiAdhkarCardValue(String category, String done, String total);

  /// No description provided for @rafiqiCompleteAdhkar.
  ///
  /// In ar, this message translates to:
  /// **'أكملها'**
  String get rafiqiCompleteAdhkar;

  /// No description provided for @rafiqiNote.
  ///
  /// In ar, this message translates to:
  /// **'رفيقي مش بيكرر الأركان، هو بيرتب يومك حواليها:\nيصحيك على وردك، يفكرك بذكر وقتك، ويتابع ختمتك وسبحتك.'**
  String get rafiqiNote;

  /// No description provided for @rafiqiTasbihPhrase1.
  ///
  /// In ar, this message translates to:
  /// **'سبحان الله'**
  String get rafiqiTasbihPhrase1;

  /// No description provided for @rafiqiTasbihPhrase2.
  ///
  /// In ar, this message translates to:
  /// **'الحمد لله'**
  String get rafiqiTasbihPhrase2;

  /// No description provided for @rafiqiTasbihPhrase3.
  ///
  /// In ar, this message translates to:
  /// **'الله أكبر'**
  String get rafiqiTasbihPhrase3;

  /// No description provided for @rafiqiTasbihPhrase4.
  ///
  /// In ar, this message translates to:
  /// **'أستغفر الله العظيم وأتوب إليه'**
  String get rafiqiTasbihPhrase4;

  /// No description provided for @rafiqiTasbihPhrase5.
  ///
  /// In ar, this message translates to:
  /// **'لا إله إلا الله وحده لا شريك له'**
  String get rafiqiTasbihPhrase5;

  /// No description provided for @rafiqiTasbihPhrase6.
  ///
  /// In ar, this message translates to:
  /// **'اللهم صلِّ وسلِّم على نبينا محمد'**
  String get rafiqiTasbihPhrase6;

  /// No description provided for @rafiqiTasbihPhrase7.
  ///
  /// In ar, this message translates to:
  /// **'سبحان الله وبحمده، سبحان الله العظيم'**
  String get rafiqiTasbihPhrase7;

  /// No description provided for @rafiqiTasbihPhrase8.
  ///
  /// In ar, this message translates to:
  /// **'لا حول ولا قوة إلا بالله'**
  String get rafiqiTasbihPhrase8;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
