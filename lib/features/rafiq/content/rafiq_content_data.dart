import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

/// بيانات محتوى رفيق V6: تفسير وغريب وحديث وتجويد مدمجة أوفلاين،
/// وتلاوة بثّ من Islamic Network. لا نص ديني مكتوب يدويًا هنا؛
/// كل النصوص من ملفات الأصول الموثقة المصدر (انظر docs/CONTENT_SOURCES.md).
abstract final class RafiqContentData {
  static Map<String, String>? _tafsir;
  static Map<String, String>? _gharib;
  static Map<String, List<TajweedSpan>>? _tajweed;
  static List<String> _tajweedRules = const [];

  static Future<Map<String, String>> _loadVerseMap(String asset) async {
    final data = await rootBundle.load(asset);
    final raw = gzip.decode(data.buffer.asUint8List());
    final rows = jsonDecode(utf8.decode(raw)) as List<dynamic>;
    return {
      for (final r in rows.cast<List<dynamic>>())
        '${r[0]}:${r[1]}': r[2] as String,
    };
  }

  static Future<String?> tafsirOf(int surah, int verse) async {
    _tafsir ??= await _loadVerseMap('assets/content/tafsir_moyassar.json.gz');
    return _tafsir!['$surah:$verse'];
  }

  static Future<String?> gharibOf(int surah, int verse) async {
    _gharib ??= await _loadVerseMap('assets/content/gharib_seraj.json.gz');
    return _gharib!['$surah:$verse'];
  }

  static Future<int> tafsirCount() async {
    _tafsir ??= await _loadVerseMap('assets/content/tafsir_moyassar.json.gz');
    return _tafsir!.length;
  }

  static Future<List<TajweedSpan>> tajweedOf(int surah, int verse) async {
    if (_tajweed == null) {
      final data = await rootBundle.load('assets/content/tajweed_hafs.json.gz');
      final decoded = jsonDecode(
        utf8.decode(gzip.decode(data.buffer.asUint8List())),
      ) as Map<String, dynamic>;
      _tajweedRules = (decoded['rules'] as List<dynamic>).cast<String>();
      _tajweed = {
        for (final r
            in (decoded['verses'] as List<dynamic>).cast<List<dynamic>>())
          '${r[0]}:${r[1]}': [
            for (final s in (r[2] as List<dynamic>).cast<List<dynamic>>())
              TajweedSpan(
                start: s[0] as int,
                end: s[1] as int,
                rule: _tajweedRules[s[2] as int],
              ),
          ],
      };
    }
    return _tajweed!['$surah:$verse'] ?? const [];
  }

  static List<String> get tajweedRuleIds => _tajweedRules;

  static Future<List<HadithEntry>> hadithCollection(String asset) async {
    final raw = await rootBundle.loadString(asset);
    final rows = jsonDecode(raw) as List<dynamic>;
    return [
      for (final r in rows.cast<List<dynamic>>())
        HadithEntry(number: r[0] as int, text: r[1] as String),
    ];
  }
}

class TajweedSpan {
  final int start;
  final int end;
  final String rule;
  const TajweedSpan(
      {required this.start, required this.end, required this.rule});
}

class HadithEntry {
  final int number;
  final String text;
  const HadithEntry({required this.number, required this.text});
}

/// أسماء قواعد التجويد بالعربية والإنجليزية (أسماء قواعد لا نصوص دينية).
const Map<String, (String, String)> tajweedRuleNames = {
  'ghunnah': ('غنة', 'Ghunnah'),
  'hamzat_wasl': ('همزة وصل', 'Hamzat al-Wasl'),
  'idghaam_ghunnah': ('إدغام بغنة', 'Idghaam with Ghunnah'),
  'idghaam_mutajanisayn': ('إدغام متجانسين', 'Idghaam Mutajaanisain'),
  'idghaam_mutaqaribayn': ('إدغام متقاربين', 'Idghaam Mutaqaaribain'),
  'idghaam_no_ghunnah': ('إدغام بلا غنة', 'Idghaam without Ghunnah'),
  'idghaam_shafawi': ('إدغام شفوي', 'Idghaam Shafawi'),
  'ikhfa': ('إخفاء', 'Ikhfa'),
  'ikhfa_shafawi': ('إخفاء شفوي', 'Ikhfa Shafawi'),
  'iqlab': ('إقلاب', 'Iqlab'),
  'lam_shamsiyyah': ('لام شمسية', 'Lam Shamsiyyah'),
  'madd_2': ('مد طبيعي (حركتان)', 'Madd (2)'),
  'madd_246': ('مد عارض/لين (2/4/6)', 'Madd Aarid/Leen (2/4/6)'),
  'madd_6': ('مد لازم (6)', 'Madd Laazim (6)'),
  'madd_munfasil': ('مد منفصل', 'Madd Munfasil'),
  'madd_muttasil': ('مد متصل', 'Madd Muttasil'),
  'qalqalah': ('قلقلة', 'Qalqalah'),
  'silent': ('حرف لا يُنطق', 'Silent letter'),
};

class Reciter {
  final String edition;
  final String nameAr;
  final String nameEn;
  const Reciter(this.edition, this.nameAr, this.nameEn);
}

/// قرّاء آية-بآية من قائمة Islamic Network الحية (تم التحقق 2026-12-14).
/// البثّ من CDN المصدر نفسه؛ لا دمج ولا إعادة استضافة.
const List<Reciter> rafiqReciters = [
  Reciter('ar.alafasy', 'مشاري راشد العفاسي', 'Mishary Rashid Alafasy'),
  Reciter('ar.abdulsamad', 'عبد الباسط عبد الصمد', 'Abdul Basit Abdul Samad'),
  Reciter('ar.husary', 'محمود خليل الحصري', 'Mahmoud Khalil Al-Husary'),
  Reciter('ar.husarymujawwad', 'محمود خليل الحصري (المجوّد)',
      'Mahmoud Khalil Al-Husary (Mujawwad)'),
  Reciter('ar.minshawi', 'محمد صديق المنشاوي', 'Mohamed Siddiq El-Minshawi'),
  Reciter(
      'ar.abdurrahmaansudais', 'عبد الرحمن السديس', 'Abdul Rahman Al-Sudais'),
  Reciter('ar.saoodshuraym', 'سعود الشريم', 'Saood ash-Shuraym'),
  Reciter('ar.mahermuaiqly', 'ماهر المعيقلي', 'Maher Al-Muaiqly'),
  Reciter('ar.ahmedajamy', 'أحمد بن علي العجمي', 'Ahmed ibn Ali al-Ajamy'),
  Reciter('ar.hanirifai', 'هاني الرفاعي', 'Hani ar-Rifai'),
  Reciter('ar.shaatree', 'أبو بكر الشاطري', 'Abu Bakr al-Shatri'),
  Reciter('ar.hudhaify', 'علي الحذيفي', 'Ali Al-Hudhaify'),
  Reciter('ar.muhammadayyoub', 'محمد أيوب', 'Muhammad Ayyoub'),
  Reciter('ar.muhammadjibreel', 'محمد جبريل', 'Muhammad Jibreel'),
  Reciter('ar.abdullahbasfar', 'عبد الله بصفر', 'Abdullah Basfar'),
  Reciter('ar.ibrahimakhbar', 'إبراهيم الأخضر', 'Ibrahim Akhdar'),
];

const String kReciterPrefsKey = 'rafiq_reciter_edition';

Future<Reciter> loadSelectedReciter() async {
  final prefs = await SharedPreferences.getInstance();
  final edition = prefs.getString(kReciterPrefsKey);
  return rafiqReciters.firstWhere(
    (r) => r.edition == edition,
    orElse: () => rafiqReciters.first,
  );
}

Future<void> saveSelectedReciter(Reciter reciter) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(kReciterPrefsKey, reciter.edition);
}

/// رقم الآية العالمي 1..6236 كما تتطلبه روابط CDN.
int globalAyahNumber(int surah, int verse) {
  var n = verse;
  for (var s = 1; s < surah; s++) {
    n += quran.getVerseCount(s);
  }
  return n;
}

String ayahAudioUrl(Reciter reciter, int surah, int verse) =>
    'https://cdn.islamic.network/quran/audio/128/${reciter.edition}/'
    '${globalAyahNumber(surah, verse)}.mp3';
