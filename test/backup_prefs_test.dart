import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:thalab_app/core/backup_prefs.dart';

void main() {
  test('المفاتيح السرّية ومفاتيح الخزنة مستثناة', () {
    expect(isBackupSecretKey('vault_pin_hash_v2'), isTrue);
    expect(isBackupSecretKey('vault2_dek_wrapped'), isTrue);
    expect(isBackupSecretKey('vault_biometric_enabled'), isTrue);
    expect(isBackupSecretKey('pin_salt'), isTrue);
    expect(isBackupSecretKey('some_token'), isTrue);
    // إعدادات عادية لازم تعدّي
    expect(isBackupSecretKey('prayer_muezzin_fajr'), isFalse);
    expect(isBackupSecretKey('prayer_method_override'), isFalse);
    expect(isBackupSecretKey('saved_lat'), isFalse);
    expect(isBackupSecretKey('quran_last_page'), isFalse);
    expect(isBackupSecretKey('user_bio'), isFalse);
  });

  test('التصدير بياخد كل الإعدادات ويسيب الأسرار', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_muezzin_fajr': 'haram',
      'prayer_method_override': 'ummalqura',
      'prayer_offset_fajr': 3,
      'saved_lat': 30.0444,
      'notif_master_enabled': true,
      'quran_bookmarks': <String>['2:255', '18:10'],
      'vault_pin_hash_v2': 'deadbeef',
      'vault2_dek_wrapped': 'cipher',
    });
    final prefs = await SharedPreferences.getInstance();
    final snap = backupSnapshotPrefs(prefs);
    expect(snap['prayer_muezzin_fajr'], 'haram');
    expect(snap['prayer_method_override'], 'ummalqura');
    expect(snap['prayer_offset_fajr'], 3);
    expect(snap['saved_lat'], closeTo(30.0444, 0.0001));
    expect(snap['notif_master_enabled'], true);
    expect(snap['quran_bookmarks'], ['2:255', '18:10']);
    expect(snap.containsKey('vault_pin_hash_v2'), isFalse);
    expect(snap.containsKey('vault2_dek_wrapped'), isFalse);
  });

  test('الاسترجاع بيرجّع القيم ويرفض المفاتيح السرّية', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final applied = await restoreBackupPrefs(prefs, <String, dynamic>{
      'prayer_muezzin_isha': 'nasser_qatami',
      'prayer_offset_isha': -2,
      'adhan_volume_pct': 80,
      'user_name': 'أحمد',
      'quran_fav_surahs': ['الفاتحة', 'يس'],
      'vault_pin_hash_v2': 'hack',
    });
    expect(applied, 5);
    expect(prefs.getString('prayer_muezzin_isha'), 'nasser_qatami');
    expect(prefs.getInt('prayer_offset_isha'), -2);
    expect(prefs.getInt('adhan_volume_pct'), 80);
    expect(prefs.getString('user_name'), 'أحمد');
    expect(prefs.getStringList('quran_fav_surahs'), ['الفاتحة', 'يس']);
    expect(prefs.getString('vault_pin_hash_v2'), isNull);
  });

  test('دورة كاملة: تصدير ثم استرجاع بيرجّع نفس القيم', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_method_override': 'karachi',
      'prayer_offset_asr': 4,
      'prayer_muezzin_maghrib': 'mishary_afasy',
    });
    final before = await SharedPreferences.getInstance();
    final snap = backupSnapshotPrefs(before);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final after = await SharedPreferences.getInstance();
    await restoreBackupPrefs(after, snap);
    expect(after.getString('prayer_method_override'), 'karachi');
    expect(after.getInt('prayer_offset_asr'), 4);
    expect(after.getString('prayer_muezzin_maghrib'), 'mishary_afasy');
  });
}
