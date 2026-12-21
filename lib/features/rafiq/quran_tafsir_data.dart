part of 'quran_screen.dart';

// التفسير الميسر: النص الكامل محزَّم داخل التطبيق في assets/tafsir كما
// نُزِّل من مجمع الملك فهد لطباعة المصحف الشريف، بلا أي تعديل على
// بايتاته (المصدر والبصمة في assets/tafsir/README.md).
//
// قرار صاحب المنتج (2026-12-21، وصل عبر الوالد 9:59 م): يُستخدم النص
// كاملًا بنسبة صريحة للمجمع، ومع كل عرض سطر حقوق ورابط بيان الحقوق.
//
// الاستخراج للعرض فقط: إزالة عنوان «[التفسير]» ومقدمة السورة ووسوم
// HTML وتوحيد المسافات. كلام التفسير نفسه لا يُختصر ولا يُعدَّل.

/// مسار النص الكامل داخل حزمة التطبيق.
const String kTafsirAssetPath = 'assets/tafsir/ar-tafsir-muyassar.json';

/// بيان حقوق مجمع الملك فهد — يُعرض مع أي نص تفسير.
const String kTafsirRightsUrl = 'https://qurancomplex.gov.sa/';

/// عيّنة احتياطية صغيرة (٥ آيات) من نفس النص، تُستخدم فقط لو تعذّر
/// فكّ الملف المحزَّم. ليست بديلًا عن النص الكامل.
const Map<String, String> kTafsirFixture = {
  '1:1': 'أبتدئ قراءة القرآن باسم الله مستعينًا به، ﴿ ٱللَّهِ﴾ علم على الرب -تبارك وتعالى- المعبود بحق دون سواه، وهو أخص أسماء الله تعالى، ولا يسمى به غيره سبحانه. ﴿ٱلرَّحۡمَٰنِ﴾ ذي الرحمة العامة الذي وسعت رحمته جميع الخلق، ﴿ٱلرَّحِيمِ﴾ بالمؤمنين، وهما اسمان من أسمائه تعالى، يتضمنان إثبات صفة الرحمة لله تعالى، كما يليق بجلاله.',
  '1:2': 'الثناء على الله بصفاته التي كلُّها أوصاف كمال، وبنعمه الظاهرة والباطنة، الدينية والدنيوية. وفي ضمنه أَمْرٌ لعباده أن يحمدوه، فهو المستحق له وحده، وهو سبحانه المنشئ للخلق، القائم بأمورهم، المربي لجميع خلقه بنعمه، ولأوليائه بالإيمان والعمل الصالح.',
  '18:2': 'جعله الله كتابًا مستقيمًا، لا اختلاف فيه ولا تناقض؛ لينذر الكافرين من عذاب شديد من عنده، ويبشر المصدقين بالله ورسوله الذين يعملون الأعمال الصالحات، بأن لهم ثوابًا جزيلًا هو الجنة، يقيمون في هذا النعيم لا يفارقونه أبدًا.',
  '2:255': 'الله الذي لا يستحق الألوهية والعبودية إلا هو، الحيُّ الذي له جميع معاني الحياة الكاملة كما يليق بجلاله، القائم على كل شيء، لا تأخذه سِنَة أي: نعاس، ولا نوم، كل ما في السموات وما في الأرض ملك له، ولا يتجاسر أحد أن يشفع عنده إلا بإذنه، محيط علمه بجميع الكائنات ماضيها وحاضرها ومستقبلها، يعلم ما بين أيدي الخلائق من الأمور المستقبلة، وما خلفهم من الأمور الماضية، ولا يَطَّلِعُ أحد من الخلق على شيء من علمه إلا بما أعلمه الله وأطلعه عليه، وسع كرسيه السموات والأرض، والكرسي: هو موضع قدمي الرب -جل جلاله- ولا يعلم كيفيته إلا الله سبحانه، ولا يثقله سبحانه حفظهما، وهو العلي بذاته وصفاته على جميع مخلوقاته، الجامع لجميع صفات العظمة والكبرياء. وهذه الآية أعظم آية في القرآن، وتسمى: (آية الكرسي).',
  '112:1': 'قل -أيها الرسول-: هو الله المتفرد بالألوهية والربوبية، والأسماء والصفات لا يشاركه أحد فيها.',
};

/// الملف الكامل بعد فكّه مرة واحدة فقط (٦٢٣٦ آية)؛ يُعاد استخدامه.
Map<String, dynamic>? _tafsirCache;

Future<Map<String, dynamic>?> _tafsirAll() async {
  final cached = _tafsirCache;
  if (cached != null) return cached;
  try {
    final raw = jsonDecode(await rootBundle.loadString(kTafsirAssetPath));
    if (raw is Map<String, dynamic>) {
      _tafsirCache = raw;
      return raw;
    }
  } catch (e) {
    debugPrint('tafsir asset: $e');
  }
  return null;
}

/// نص تفسير آية من الملف المحزَّم. [docsPath] اختياري: لو فيه ملف
/// `tafsir_muyassar.json` في مستندات التطبيق (نسخة يوفّرها المستخدم
/// بنفسه) يُقرأ منه الأول، وإلا فالمحزَّم، وإلا العيّنة الاحتياطية.
/// يرجّع null لو مفيش نص للآية في أي مصدر.
Future<String?> loadTafsirText(String docsPath, int surah, int verse) async {
  final key = '$surah:$verse';
  if (docsPath.isNotEmpty) {
    try {
      final file = File('$docsPath/$kTafsirFileName');
      if (await file.exists()) {
        final text = _tafsirEntry(jsonDecode(await file.readAsString()), key);
        if (text != null) return text;
      }
    } catch (e) {
      debugPrint('tafsir docs: $e');
    }
  }
  final text = _tafsirEntry(await _tafsirAll(), key);
  if (text != null) return text;
  return kTafsirFixture[key];
}

/// اسم ملف تفسير اختياري يوضع في مستندات التطبيق.
const String kTafsirFileName = 'tafsir_muyassar.json';

String? _tafsirEntry(Object? all, String key) {
  if (all is! Map) return null;
  final entry = all[key];
  if (entry is! Map) return null;
  final text = entry['text'];
  if (text is! String) return null;
  final stripped = stripTafsirHtml(text);
  return stripped.isEmpty ? null : stripped;
}

/// HTML المصدر إلى نص بسيط بلا تغيير كلام التفسير: شيل عنوان
/// «[التفسير]» ومقدمة السورة، وبعدين الوسوم وتوحيد المسافات.
String stripTafsirHtml(String html) {
  var text = html;
  final heading = RegExp(r'<h3>\s*\[?التفسير\]?\s*</h3>');
  final match = heading.firstMatch(text);
  if (match != null) text = text.substring(match.end);
  text = text.replaceAll(RegExp(r'<[^>]+>'), ' ');
  text = text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"');
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}
