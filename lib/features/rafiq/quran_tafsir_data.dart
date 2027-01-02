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

/// فكّ JSON التفسير داخل عزلة خلفية: الملف ٢٫٤MB و٦٢٣٦ مدخلًا،
/// وفكّه المتزامن على خيط الواجهة كان يجمّد الإطار عند أول فتح
/// للتفسير — وطلبات الصفحة المتوازية كانت تكرّره معًا.
Map<String, dynamic>? _decodeTafsirJson(String raw) {
  final decoded = jsonDecode(raw);
  return decoded is Map<String, dynamic> ? decoded : null;
}

/// تحميل جارٍ واحد مشترك: تفسير صفحة كاملة يطلب آياته بالتوازي،
/// فبلا هذا كان كل طلب يقرأ الملف ويفكّه من الصفر في اللحظة نفسها.
/// الفشل لا يُحفظ: يُصفَّر التحميل فيُعاد المحاولة عند الطلب التالي.
Future<Map<String, dynamic>?>? _tafsirFuture;

Future<Map<String, dynamic>?> _tafsirAll() {
  return _tafsirFuture ??= _loadTafsirAsset().then((value) {
    if (value == null) _tafsirFuture = null;
    return value;
  });
}

Future<Map<String, dynamic>?> _loadTafsirAsset() async {
  try {
    final raw = await rootBundle.loadString(kTafsirAssetPath);
    return await compute(_decodeTafsirJson, raw);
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

/// نسخة المستندات بعد فكّها، بمفتاح مسارها وختمها (حجم + تعديل):
/// تغيير الملف على القرص يبطل الكاش، وثباته يعني فكًّا واحدًا
/// مهما تكرر الطلب. سقف الحجم حماية من ملف غريب يخنق الذاكرة؛
/// المحزَّم نفسه ٢٫٤MB فالسقف واسع ولا يمسّ نسخة سليمة.
const int _kDocsTafsirMaxBytes = 32 * 1024 * 1024;
String? _docsTafsirKey;
Map<String, dynamic>? _docsTafsirCache;
Future<Map<String, dynamic>?>? _docsTafsirFuture;
String? _docsTafsirFutureKey;

Future<Map<String, dynamic>?> _docsTafsirAll(String docsPath) async {
  final file = File('$docsPath/$kTafsirFileName');
  final stat = await file.stat();
  if (stat.type != FileSystemEntityType.file ||
      stat.size <= 0 ||
      stat.size > _kDocsTafsirMaxBytes) {
    return null;
  }
  final key =
      '${file.path}|${stat.size}|${stat.modified.millisecondsSinceEpoch}';
  if (_docsTafsirKey == key) return _docsTafsirCache;
  final inFlight = _docsTafsirFuture;
  if (inFlight != null && _docsTafsirFutureKey == key) return inFlight;
  final future = () async {
    final decoded = await compute(_decodeTafsirJson, await file.readAsString());
    if (decoded != null) {
      _docsTafsirKey = key;
      _docsTafsirCache = decoded;
    }
    return decoded;
  }();
  _docsTafsirFuture = future;
  _docsTafsirFutureKey = key;
  try {
    return await future;
  } finally {
    if (identical(_docsTafsirFuture, future)) {
      _docsTafsirFuture = null;
      _docsTafsirFutureKey = null;
    }
  }
}

/// نص تفسير آية من الملف المحزَّم. [docsPath] اختياري: لو فيه ملف
/// `tafsir_muyassar.json` في مستندات التطبيق (نسخة يوفّرها المستخدم
/// بنفسه) يُقرأ منه الأول، وإلا فالمحزَّم، وإلا العيّنة الاحتياطية.
/// يرجّع null لو مفيش نص للآية في أي مصدر.
Future<String?> loadTafsirText(String docsPath, int surah, int verse) async {
  final key = '$surah:$verse';
  if (docsPath.isNotEmpty) {
    try {
      final text = _tafsirEntry(await _docsTafsirAll(docsPath), key);
      if (text != null) return text;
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
