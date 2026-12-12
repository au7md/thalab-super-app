/// جنس المستخدم كقيمة ثابتة مستقلة عن لغة الواجهة.
///
/// كان يُخزَّن نصًّا عربيًّا («ذكر»/«أنثى»)، وترجمة التسمية مع بقاء القيمة
/// عربية كانت ستكسر صيغ المخاطبة. الآن التخزين برمز ثابت (`male`/`female`)،
/// والقراءة تقبل القيم العربية القديمة (ترحيل تلقائي عند أول قراءة/استيراد)،
/// والتسمية المعروضة تأتي من طبقة الواجهة/التوطين لا من قيمة التخزين.
enum UserGender {
  male,
  female;

  /// الرمز الثابت الذي يُكتب في التخزين والنسخة الاحتياطية.
  String get storageValue => name;

  bool get isFemale => this == UserGender.female;

  /// قراءة قيمة مخزنة: الرمز الثابت، أو القيمة العربية القديمة،
  /// وأي قيمة مجهولة/غياب تعود للافتراضي التاريخي (ذكر).
  static UserGender fromStorage(Object? raw) {
    switch ('$raw'.trim()) {
      case 'female':
      case 'أنثى':
        return UserGender.female;
      case 'male':
      case 'ذكر':
      default:
        return UserGender.male;
    }
  }

  /// هل القيمة المخزنة بصيغة قديمة تحتاج إعادة كتابة بالرمز الثابت؟
  static bool needsMigration(Object? raw) =>
      raw == 'ذكر' || raw == 'أنثى';
}
