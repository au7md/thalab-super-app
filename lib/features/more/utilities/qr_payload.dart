import 'dart:convert';

import 'package:qr/qr.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/corrupt_json_quarantine.dart';
import '../../../core/error_log.dart';

/// منطق أداة رمز QR: بناء الحمولات (نص/رابط/واي فاي/جهة اتصال)،
/// التحقق، وسجل/مفضلة محليان.
///
/// الاعتماد: حزمة `qr` (BSD-3-Clause، Dart خالصة) كانت موجودة أصلًا
/// في شجرة الاعتماديات كاعتماد غير مباشر عبر `pdf`، فرفعناها لاعتماد
/// مباشر بدل إضافة qr_flutter (التي تعتمد عليها هي نفسها) — صفر
/// حزم جديدة وصفر زيادة في حجم التطبيق، والرسم عندنا بـCustomPainter
/// حتى نتحكم في الشكل والتصدير. لا قارئ كاميرا: لا توجد إضافة كاميرا
/// في المشروع، وإضافتها قرار منفصل (أذونات + حجم + اختبار جهاز).

/// نوع القالب الذي يبني الحمولة.
enum QrKind { text, url, wifi, contact }

/// تشفير شبكة الواي فاي كما يفهمه ماسح أندرويد/آيفون.
enum QrWifiSecurity { wpa, wep, none }

/// مستوى تصحيح الخطأ: الأعلى يتحمّل تلفًا/حجبًا أكبر لكنه يكثّف
/// الرمز ويقلّل سعة النص.
enum QrErrorLevel { low, medium, quartile, high }

extension QrErrorLevelValue on QrErrorLevel {
  int get qrValue => switch (this) {
    QrErrorLevel.low => QrErrorCorrectLevel.L,
    QrErrorLevel.medium => QrErrorCorrectLevel.M,
    QrErrorLevel.quartile => QrErrorCorrectLevel.Q,
    QrErrorLevel.high => QrErrorCorrectLevel.H,
  };
}

/// أخطاء بناء الحمولة — الشاشة تترجمها، والمنطق يبقى بلا نصوص واجهة.
enum QrPayloadError {
  empty,
  invalidUrl,
  missingSsid,
  missingWifiPassword,
  missingContactName,
  invalidEmail,
  tooLong,
}

/// نتيجة بناء حمولة: إما [payload] جاهزة للترميز أو [error] واضح.
class QrPayloadResult {
  final String? payload;
  final QrPayloadError? error;

  const QrPayloadResult.ok(this.payload) : error = null;
  const QrPayloadResult.fail(this.error) : payload = null;

  bool get isOk => payload != null;
}

/// أقصى طول عملي لحمولة واحدة؛ فوقه يصبح الرمز كثيفًا لدرجة أن
/// أغلب الكاميرات تعجز عن قراءته حتى لو اتسع نظريًا (نسخة 40).
/// الحد الفعلي الأضيق يفرضه [tryBuildQrImage] حسب مستوى التصحيح.
const int qrMaxPayloadChars = 1200;

QrPayloadResult _checked(String payload) {
  if (payload.trim().isEmpty) {
    return const QrPayloadResult.fail(QrPayloadError.empty);
  }
  if (payload.length > qrMaxPayloadChars) {
    return const QrPayloadResult.fail(QrPayloadError.tooLong);
  }
  return QrPayloadResult.ok(payload);
}

/// نص حر كما هو (تُقصّ الأطراف فقط، والداخل يبقى حرفيًا).
QrPayloadResult buildTextPayload(String text) => _checked(text.trim());

/// رابط: يُكمل https:// عند غياب المخطط، ويقبل http/https فقط —
/// مخططات مثل javascript: أو data: لا مكان لها في رمز يُمسح بالكاميرا،
/// وكذلك المضيفات بلا نقطة (localhost على هاتف الماسح لا يعني شيئًا).
QrPayloadResult buildUrlPayload(String raw) {
  var value = raw.trim();
  if (value.isEmpty) {
    return const QrPayloadResult.fail(QrPayloadError.empty);
  }
  if (value.contains(RegExp(r'\s'))) {
    return const QrPayloadResult.fail(QrPayloadError.invalidUrl);
  }
  final hasScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(value);
  if (!hasScheme) {
    // مخطط بلا // مثل javascript:alert(1) أو mailto: — ارفضه صراحة
    // بدل لصق https:// قبله وتحويله لرابط غريب.
    if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(value) &&
        !RegExp(r'^[^/:]+:\d+([/?#]|$)').hasMatch(value)) {
      return const QrPayloadResult.fail(QrPayloadError.invalidUrl);
    }
    value = 'https://$value';
  }
  final uri = Uri.tryParse(value);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty ||
      !uri.host.contains('.')) {
    return const QrPayloadResult.fail(QrPayloadError.invalidUrl);
  }
  return _checked(uri.toString());
}

/// هروب صيغة WIFI: كما في مواصفة ZXing — هذه الأحرف لها معنى بنيوي.
String _escapeWifi(String value) =>
    value.replaceAllMapped(RegExp(r'([\\;,:"])'), (m) => '\\${m[1]}');

/// حمولة انضمام لشبكة واي فاي: `WIFI:T:WPA;S:الاسم;P:السر;H:true;;`
QrPayloadResult buildWifiPayload({
  required String ssid,
  String password = '',
  QrWifiSecurity security = QrWifiSecurity.wpa,
  bool hidden = false,
}) {
  final name = ssid.trim();
  if (name.isEmpty) {
    return const QrPayloadResult.fail(QrPayloadError.missingSsid);
  }
  if (security != QrWifiSecurity.none && password.isEmpty) {
    return const QrPayloadResult.fail(QrPayloadError.missingWifiPassword);
  }
  final type = switch (security) {
    QrWifiSecurity.wpa => 'WPA',
    QrWifiSecurity.wep => 'WEP',
    QrWifiSecurity.none => 'nopass',
  };
  final buffer = StringBuffer('WIFI:T:$type;S:${_escapeWifi(name)};');
  if (security != QrWifiSecurity.none) {
    buffer.write('P:${_escapeWifi(password)};');
  }
  if (hidden) buffer.write('H:true;');
  buffer.write(';');
  return _checked(buffer.toString());
}

/// هروب vCard 3.0: الفاصلة والفاصلة المنقوطة والشرطة المائلة والسطر.
String _escapeVCard(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('\r\n', '\\n')
    .replaceAll('\n', '\\n')
    .replaceAll(',', '\\,')
    .replaceAll(';', '\\;');

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

/// بطاقة جهة اتصال vCard 3.0 (أوسع صيغة تفهمها هواتف أندرويد وآيفون).
/// الاسم إلزامي، والباقي اختياري ولا يُكتب إلا إن وُجد.
QrPayloadResult buildContactPayload({
  required String name,
  String phone = '',
  String email = '',
  String org = '',
  String url = '',
}) {
  final cleanName = name.trim();
  if (cleanName.isEmpty) {
    return const QrPayloadResult.fail(QrPayloadError.missingContactName);
  }
  final cleanEmail = email.trim();
  if (cleanEmail.isNotEmpty && !_emailPattern.hasMatch(cleanEmail)) {
    return const QrPayloadResult.fail(QrPayloadError.invalidEmail);
  }
  String? cleanUrl;
  if (url.trim().isNotEmpty) {
    final built = buildUrlPayload(url);
    if (!built.isOk) return built;
    cleanUrl = built.payload;
  }
  final lines = <String>[
    'BEGIN:VCARD',
    'VERSION:3.0',
    'FN:${_escapeVCard(cleanName)}',
    if (org.trim().isNotEmpty) 'ORG:${_escapeVCard(org.trim())}',
    if (phone.trim().isNotEmpty) 'TEL;TYPE=CELL:${_escapeVCard(phone.trim())}',
    if (cleanEmail.isNotEmpty) 'EMAIL:${_escapeVCard(cleanEmail)}',
    if (cleanUrl != null) 'URL:$cleanUrl',
    'END:VCARD',
  ];
  return _checked(lines.join('\r\n'));
}

/// يبني مصفوفة وحدات الرمز، أو null إن تجاوزت الحمولة سعة المستوى
/// المطلوب — بدل استثناء يصل للواجهة.
QrImage? tryBuildQrImage(String payload, QrErrorLevel level) {
  if (payload.isEmpty) return null;
  try {
    final code = QrCode.fromData(
      data: payload,
      errorCorrectLevel: level.qrValue,
    );
    return QrImage(code);
  } on InputTooLongException {
    return null;
  } catch (e) {
    ErrorLog.instance.record(
      'qr: code exceeds capacity',
      StackTrace.current,
      kind: 'qr',
      where: 'qr:encode-too-long',
      errorType: '${e.runtimeType}',
    );
    // حزمة qr ترمي أيضًا أخطاء عامة عند تجاوز سعة النسخة 40.
    return null;
  }
}

/// عنوان افتراضي لعنصر السجل من نوعه وحمولته (أول سطر مقصوص).
String qrDefaultTitle(QrKind kind, String payload) {
  final firstLine = payload.split(RegExp(r'\r?\n')).first.trim();
  final title = switch (kind) {
    QrKind.wifi => _wifiSsidOf(payload) ?? firstLine,
    QrKind.contact => _vCardNameOf(payload) ?? firstLine,
    QrKind.text || QrKind.url => firstLine,
  };
  return title.length <= 48 ? title : '${title.substring(0, 48)}…';
}

String? _wifiSsidOf(String payload) {
  final match = RegExp(r';S:((?:\\.|[^;])*)').firstMatch(payload);
  final raw = match?.group(1);
  if (raw == null || raw.isEmpty) return null;
  return raw.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!);
}

String? _vCardNameOf(String payload) {
  for (final line in payload.split(RegExp(r'\r?\n'))) {
    if (line.startsWith('FN:')) return line.substring(3).trim();
  }
  return null;
}

// ---------------------------------------------------------------------------
// السجل والمفضلة (محلي فقط)
// ---------------------------------------------------------------------------

/// مفتاح التخزين. السجل قد يحمل كلمات سر واي فاي وبيانات اتصال،
/// لذلك هو مستثنى صراحة من النسخة الاحتياطية النصية في backup_prefs.
const String qrHistoryPrefsKey = 'qr_history_v1';

/// أقصى عدد عناصر محفوظة؛ الأقدم غير المفضّل يخرج أولًا.
const int qrHistoryCap = 50;

class QrHistoryEntry {
  final String id;
  final QrKind kind;
  final String title;
  final String payload;
  final bool favorite;
  final int createdAtMs;

  const QrHistoryEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.payload,
    required this.favorite,
    required this.createdAtMs,
  });

  QrHistoryEntry copyWith({bool? favorite, int? createdAtMs}) => QrHistoryEntry(
    id: id,
    kind: kind,
    title: title,
    payload: payload,
    favorite: favorite ?? this.favorite,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'payload': payload,
    'favorite': favorite,
    'createdAtMs': createdAtMs,
  };

  static QrHistoryEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final payload = raw['payload'];
    if (payload is! String || payload.isEmpty) return null;
    final kind = QrKind.values.asNameMap()[raw['kind']] ?? QrKind.text;
    return QrHistoryEntry(
      id: '${raw['id'] ?? payload.hashCode}',
      kind: kind,
      title: raw['title'] is String && (raw['title'] as String).isNotEmpty
          ? raw['title'] as String
          : qrDefaultTitle(kind, payload),
      payload: payload,
      favorite: raw['favorite'] == true,
      createdAtMs: raw['createdAtMs'] is int ? raw['createdAtMs'] as int : 0,
    );
  }
}

/// يُدخل عنصرًا في المقدمة: نفس الحمولة+النوع لا تتكرر (تُحدّث
/// وقتها وتحتفظ بمفضلتها)، والسقف يطرد الأقدم غير المفضّل أولًا.
List<QrHistoryEntry> upsertQrHistory(
  List<QrHistoryEntry> current,
  QrHistoryEntry entry, {
  int cap = qrHistoryCap,
}) {
  final existing = current.where(
    (e) => e.kind == entry.kind && e.payload == entry.payload,
  );
  final merged = entry.copyWith(
    favorite:
        entry.favorite || (existing.isNotEmpty && existing.first.favorite),
  );
  final rest = current
      .where((e) => !(e.kind == entry.kind && e.payload == entry.payload))
      .toList();
  final out = [merged, ...rest];
  while (out.length > cap) {
    final dropAt = out.lastIndexWhere((e) => !e.favorite);
    if (dropAt < 0) break; // كلها مفضلة: لا نطرد مفضلة بصمت
    out.removeAt(dropAt);
  }
  return out;
}

/// مخزن السجل فوق SharedPreferences (نفس نمط باقي أدوات المزيد).
class QrHistoryStore {
  QrHistoryStore._();

  static Future<List<QrHistoryEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(qrHistoryPrefsKey));
  }

  static List<QrHistoryEntry> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(QrHistoryEntry.fromJson)
          .whereType<QrHistoryEntry>()
          .toList();
    } catch (e) {
      CorruptJsonQuarantine.preserve(where: 'qr:history-decode', raw: raw);
      ErrorLog.instance.record(
        'qr: history JSON unreadable',
        StackTrace.current,
        kind: 'qr',
        where: 'qr:history-decode',
        errorType: '${e.runtimeType}',
      );
      return const [];
    }
  }

  static Future<List<QrHistoryEntry>> save(List<QrHistoryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      qrHistoryPrefsKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
    return entries;
  }

  static Future<List<QrHistoryEntry>> record(QrHistoryEntry entry) async {
    final next = upsertQrHistory(await load(), entry);
    return save(next);
  }

  static Future<List<QrHistoryEntry>> clear() => save(const []);
}

// ---------------------------------------------------------------------------
// إعادة فتح عنصر سجل في قالبه الأصلي (تحليل الحمولة رجوعًا لحقول)
// ---------------------------------------------------------------------------

String _unescapeWifi(String value) =>
    value.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!);

/// يفكّ حمولة WIFI: لحقولها، أو null إن لم تكن حمولة واي فاي.
({String ssid, String password, QrWifiSecurity security, bool hidden})?
parseWifiPayload(String payload) {
  if (!payload.startsWith('WIFI:')) return null;
  String? field(String key) {
    // الحقل الأول يسبقه ':' من WIFI: نفسها لا ';' — بدونها يضيع
    // نوع التشفير T (أول حقل دائمًا) ويُقرأ WPA دائمًا.
    final match = RegExp('(?:^|[;:])$key:((?:\\\\.|[^;])*)')
        .firstMatch(payload);
    final raw = match?.group(1);
    return raw == null ? null : _unescapeWifi(raw);
  }

  final ssid = field('S');
  if (ssid == null || ssid.isEmpty) return null;
  final security = switch (field('T')?.toUpperCase()) {
    'WEP' => QrWifiSecurity.wep,
    'NOPASS' => QrWifiSecurity.none,
    _ => QrWifiSecurity.wpa,
  };
  return (
    ssid: ssid,
    password: field('P') ?? '',
    security: security,
    hidden: field('H')?.toLowerCase() == 'true',
  );
}

String _unescapeVCard(String value) => value
    .replaceAll('\\n', '\n')
    .replaceAll('\\,', ',')
    .replaceAll('\\;', ';')
    .replaceAll('\\\\', '\\');

/// يفكّ بطاقة vCard لحقولها، أو null إن لم تكن بطاقة.
({String name, String phone, String email, String org, String url})?
parseContactPayload(String payload) {
  if (!payload.contains('BEGIN:VCARD')) return null;
  var name = '', phone = '', email = '', org = '', url = '';
  for (final line in payload.split(RegExp(r'\r?\n'))) {
    final sep = line.indexOf(':');
    if (sep < 0) continue;
    final key = line.substring(0, sep).split(';').first.toUpperCase();
    final value = _unescapeVCard(line.substring(sep + 1).trim());
    switch (key) {
      case 'FN':
        name = value;
      case 'TEL':
        phone = value;
      case 'EMAIL':
        email = value;
      case 'ORG':
        org = value;
      case 'URL':
        url = value;
    }
  }
  if (name.isEmpty) return null;
  return (name: name, phone: phone, email: email, org: org, url: url);
}
