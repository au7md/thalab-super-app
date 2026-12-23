part of 'quran_screen.dart';

// التفسير الميسر: عمل مجمع الملك فهد لطباعة المصحف الشريف، والنص
// الكامل محزَّم داخل التطبيق في assets/tafsir كما نُزِّل من مورد
// QUL/Tarteel، بلا أي تعديل على بايتاته (المصدر والبصمة في
// assets/tafsir/README.md).
//
// قرار صاحب المنتج (2026-12-21، وصل عبر الوالد 9:59 م): يُستخدم النص
// كاملًا بنسبة صريحة للمجمع، ومع كل عرض سطر حقوق ورابط بيان الحقوق.
//
// الاستخراج للعرض فقط: إزالة عنوان «[التفسير]» ومقدمة السورة ووسوم
// HTML وتوحيد المسافات. كلام التفسير نفسه لا يُختصر ولا يُعدَّل.

/// مسار النص الكامل داخل حزمة التطبيق.
const String kTafsirAssetPath = 'assets/tafsir/ar-tafsir-muyassar.json';

/// بيان حقوق مجمع الملك فهد — يُعرض مع أي نص تفسير
/// ([kQuranComplexRightsUrl] في core/content_sources.dart).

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
    ErrorLog.instance.record(
      'quran: tafsir asset unreadable',
      StackTrace.current,
      kind: 'quran',
      where: 'quran:tafsir-asset',
      errorType: '${e.runtimeType}',
    );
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
      ErrorLog.instance.record(
        'quran: tafsir docs file unreadable',
        StackTrace.current,
        kind: 'quran',
        where: 'quran:tafsir-docs',
        errorType: '${e.runtimeType}',
      );
    }
  }
  return _tafsirEntry(await _tafsirAll(), key);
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
