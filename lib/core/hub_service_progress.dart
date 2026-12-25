part of 'thalab_hub_service.dart';

/// الملف الشخصي — اتقصّت من thalab_hub_service.dart زي ما هي.
extension ThalabHubProgress on ThalabHubService {
  /// الملف الشخصي: اسم ونبذة وصورة أو ثعلب تعبيري وجنس ويوم ميلاد
  /// اختياري. كلها بمفاتيح قائمة تنعكس حيث تظهر:
  /// user_name على تحية الرئيسية، user_avatar_id على بطاقة المزيد،
  /// age_birth_date_ms على أداة حساب العمر؛ والجديد الموثق
  /// profile_bio وprofile_photo_b64.
  /// profile_color يبقى محفوظًا كما هو لتوافق النسخ القديمة فقط —
  /// دوائر الألوان لم تعد خيارًا في الواجهة.
  Future<void> updateProfileBasic({
    required String name,
    required String bio,
    required String photoB64,
    required int colorValue,
    UserGender? gender,
    String? moodId,
    String? birthdate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    userName = name.trim();
    profileBio = bio.trim();
    profilePhotoB64 = photoB64;
    profileColorValue = colorValue;
    if (gender != null) userGender = gender;
    if (moodId != null && moodId.isNotEmpty) profileMoodId = moodId;
    if (birthdate != null) profileBirthdate = birthdate.trim();
    await prefs.setString('user_name', userName);
    await prefs.setString('profile_bio', profileBio);
    if (profilePhotoB64.isEmpty) {
      await prefs.remove('profile_photo_b64');
    } else {
      await prefs.setString('profile_photo_b64', profilePhotoB64);
    }
    await prefs.setInt('profile_color', profileColorValue);
    await prefs.setString('user_gender', userGender.storageValue);
    await prefs.setString('profile_mood', profileMoodId);
    if (profileBirthdate.isEmpty) {
      await prefs.remove('profile_birthdate');
      await prefs.remove('age_birth_date_ms');
    } else {
      await prefs.setString('profile_birthdate', profileBirthdate);
      final parsed = DateTime.tryParse(profileBirthdate);
      if (parsed != null) {
        await prefs.setInt(
          'age_birth_date_ms',
          DateTime(
            parsed.year,
            parsed.month,
            parsed.day,
          ).millisecondsSinceEpoch,
        );
      }
    }
    _notify();
  }
}
