import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'qr_payload.dart';

/// منطق قارئ QR: تحليل وتصنيف محتوى رمز (ملصوق يدويًا) إلى نوع
/// معروف مع إجراءات آمنة فقط.
///
/// لماذا لصق يدوي وليس كاميرا/صورة؟ المشروع لا يحمل أي حزمة كاميرا
/// أو ماسح باركود (لا mobile_scanner ولا camera ولا image_picker)،
/// وحزمة `qr` الموجودة ترميز فقط (توليد) لا فكّ، و`image` تفكّ
/// البكسلات لكن بلا فكّ QR. إضافة ماسح قرار منفصل (أذونات كاميرا +
/// حجم + اختبار جهاز حقيقي)، فالبديل الصادق هنا: المستخدم يلصق
/// محتوى الرمز (من كاميرا النظام أو أي ماسح) ونحن نصنّفه ونعرضه
/// بأمان — لا فتح تلقائي لأي رابط، ولا مشاركة لكلمة سر الواي فاي.

/// نوع المحتوى المصنّف.
enum QrReadKind {
  url,
  wifi,
  contact,
  email,
  phone,
  sms,
  geo,
  text,

  /// مخطط غير مسموح بفتحه (javascript: ‏data: ‏file: ‏intent: ‏otpauth:…
  /// أو أي مخطط مجهول): يُعرض كنص للاطّلاع فقط، بلا زر فتح/مشاركة.
  blocked,
}

/// تنبيهات أمان/جودة ترافق التصنيف — الشاشة تترجمها.
enum QrReadWarning {
  /// رابط http بلا تشفير.
  insecureHttp,

  /// مضيف عبارة عن عنوان IP مباشر بدل اسم نطاق.
  ipHost,

  /// مضيف punycode ‏(xn--) قد ينتحل اسمًا معروفًا بحروف مشابهة.
  punycodeHost,

  /// الرابط يحمل بيانات دخول مضمّنة (user:pass@host).
  urlCredentials,

  /// مختصر روابط معروف: الوجهة الحقيقية مخفية.
  urlShortener,

  /// شبكة مفتوحة بلا كلمة سر.
  wifiOpen,

  /// تشفير WEP القديم المكسور عمليًا.
  wifiWep,

  /// أضفنا https:// لأن المحتوى كان نطاقًا مجردًا.
  assumedHttps,
}

/// نتيجة تصنيف واحدة: الحقول غير ذات الصلة تبقى فارغة/null.
class QrReadResult {
  final QrReadKind kind;

  /// المحتوى الخام كما لُصق (بعد قصّ الأطراف).
  final String raw;

  /// رابط/عنوان قابل للفتح بعد تأكيد صريح من المستخدم، مبني عندنا
  /// من حقول متحقق منها — أبدًا الخام كما هو لمخططات غير مسموحة.
  /// null يعني: لا يوجد إجراء فتح آمن لهذا المحتوى.
  final String? openUri;

  final List<QrReadWarning> warnings;

  // حقول الرابط
  final String? url;
  final String? host;

  // حقول الواي فاي
  final String? ssid;
  final String? wifiPassword;
  final QrWifiSecurity? wifiSecurity;
  final bool wifiHidden;

  // حقول جهة الاتصال / البريد / الهاتف / الرسائل / الموقع
  final String? name;
  final String? phone;
  final String? email;
  final String? org;
  final String? subject;
  final String? body;
  final double? latitude;
  final double? longitude;
  final String? geoLabel;

  /// اسم المخطط المحظور (للعرض فقط) عند [QrReadKind.blocked].
  final String? blockedScheme;

  const QrReadResult({
    required this.kind,
    required this.raw,
    this.openUri,
    this.warnings = const [],
    this.url,
    this.host,
    this.ssid,
    this.wifiPassword,
    this.wifiSecurity,
    this.wifiHidden = false,
    this.name,
    this.phone,
    this.email,
    this.org,
    this.subject,
    this.body,
    this.latitude,
    this.longitude,
    this.geoLabel,
    this.blockedScheme,
  });

  /// عنوان آمن للسجل/العرض المختصر: لا يحمل كلمة سر واي فاي أبدًا،
  /// ولا محتوى مخطط محظور (قد يكون سر TOTP مثلًا).
  String get safeTitle {
    final title = switch (kind) {
      QrReadKind.wifi => ssid ?? '',
      QrReadKind.contact => name ?? '',
      QrReadKind.url => host ?? url ?? '',
      QrReadKind.email => email ?? '',
      QrReadKind.phone || QrReadKind.sms => phone ?? '',
      QrReadKind.geo => geoLabel ?? '$latitude, $longitude',
      QrReadKind.blocked => '${blockedScheme ?? ''}:…',
      QrReadKind.text => raw.split(RegExp(r'\r?\n')).first.trim(),
    };
    final clean =
        title.isEmpty ? raw.split(RegExp(r'\r?\n')).first.trim() : title;
    return clean.length <= 48 ? clean : '${clean.substring(0, 48)}…';
  }
}

/// أقصى طول محتوى نقبله للتحليل؛ رموز QR الحقيقية أقصر من هذا بكثير.
const int qrReaderMaxChars = 8000;

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
final RegExp _schemePattern = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*):');
final RegExp _ipv4Pattern = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

const Set<String> _shortenerHosts = {
  'bit.ly',
  'tinyurl.com',
  't.co',
  'goo.gl',
  'rb.gy',
  'cutt.ly',
  'is.gd',
  'ow.ly',
  'shorturl.at',
  'rebrand.ly',
};

/// يصنّف [input] أو يعيد null إن كان فارغًا.
QrReadResult? classifyQrContent(String input) {
  final raw = input.trim();
  if (raw.isEmpty) return null;
  final lower = raw.toLowerCase();

  if (lower.startsWith('wifi:')) {
    final wifi = parseWifiPayload('WIFI:${raw.substring(5)}');
    if (wifi != null) {
      return QrReadResult(
        kind: QrReadKind.wifi,
        raw: raw,
        ssid: wifi.ssid,
        wifiPassword: wifi.password,
        wifiSecurity: wifi.security,
        wifiHidden: wifi.hidden,
        warnings: [
          if (wifi.security == QrWifiSecurity.none) QrReadWarning.wifiOpen,
          if (wifi.security == QrWifiSecurity.wep) QrReadWarning.wifiWep,
        ],
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.contains('begin:vcard')) {
    final contact = parseContactPayload(raw);
    if (contact != null) {
      return QrReadResult(
        kind: QrReadKind.contact,
        raw: raw,
        name: contact.name,
        // أزرار الاتصال/البريد تستخدم هذه الحقول مباشرة، فلا تمر
        // إلا منظّفة ومتحققًا منها (USSD وبريد/رابط فاسد يسقط).
        phone: _cleanPhone(contact.phone),
        email: _cleanEmail(contact.email),
        org: contact.org.isEmpty ? null : contact.org,
        url: _cleanContactUrl(contact.url),
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.startsWith('mecard:')) {
    final fields = _semicolonFields(raw.substring(7));
    final name = fields['N'];
    if (name != null && name.isNotEmpty) {
      return QrReadResult(
        kind: QrReadKind.contact,
        raw: raw,
        name: name,
        phone: _cleanPhone(fields['TEL'] ?? ''),
        email: _cleanEmail(fields['EMAIL'] ?? ''),
        org: _emptyToNull(fields['ORG']),
        url: _cleanContactUrl(fields['URL'] ?? ''),
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.startsWith('mailto:')) {
    final uri = Uri.tryParse(raw);
    final address = uri == null ? '' : Uri.decodeComponent(uri.path).trim();
    if (_emailPattern.hasMatch(address)) {
      final subject = _emptyToNull(uri?.queryParameters['subject']);
      final body = _emptyToNull(uri?.queryParameters['body']);
      return QrReadResult(
        kind: QrReadKind.email,
        raw: raw,
        email: address,
        subject: subject,
        body: body,
        // الموضوع والجسم جزء من الرسالة: لا يسقطان عند الفتح.
        openUri: _mailtoUri(address, subject: subject, body: body),
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.startsWith('matmsg:')) {
    final fields = _semicolonFields(raw.substring(7));
    final to = fields['TO']?.trim() ?? '';
    if (_emailPattern.hasMatch(to)) {
      final subject = _emptyToNull(fields['SUB']);
      final body = _emptyToNull(fields['BODY']);
      return QrReadResult(
        kind: QrReadKind.email,
        raw: raw,
        email: to,
        subject: subject,
        body: body,
        openUri: _mailtoUri(to, subject: subject, body: body),
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.startsWith('tel:')) {
    if (_isUssd(raw.substring(4))) return _ussdBlocked(raw);
    final number = _cleanPhone(raw.substring(4));
    if (number != null) {
      return QrReadResult(
        kind: QrReadKind.phone,
        raw: raw,
        phone: number,
        // tel: يفتح لوحة الاتصال فقط، لا يتصل تلقائيًا.
        openUri: 'tel:$number',
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.startsWith('smsto:') || lower.startsWith('sms:')) {
    final rest = raw.substring(lower.startsWith('smsto:') ? 6 : 4);
    final sep = rest.indexOf(RegExp(r'[:?]'));
    final numberPart = sep < 0 ? rest : rest.substring(0, sep);
    if (_isUssd(numberPart)) return _ussdBlocked(raw);
    final number = _cleanPhone(numberPart);
    if (number != null) {
      String? body;
      if (sep >= 0) {
        final tail = rest.substring(sep + 1);
        body = rest[sep] == '?'
            ? Uri.tryParse('sms:$number?$tail')?.queryParameters['body']
            : tail;
      }
      final cleanBody = _emptyToNull(body?.trim());
      return QrReadResult(
        kind: QrReadKind.sms,
        raw: raw,
        phone: number,
        body: cleanBody,
        // نص الرسالة يرافق الفتح كما هو، لا يسقط.
        openUri: cleanBody == null
            ? 'sms:$number'
            : 'sms:$number?body=${Uri.encodeComponent(cleanBody)}',
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.startsWith('geo:')) {
    final uri = Uri.tryParse(raw);
    final coords = (uri?.path ?? '').split(',');
    final lat = coords.isNotEmpty ? double.tryParse(coords[0]) : null;
    final lng = coords.length > 1 ? double.tryParse(coords[1]) : null;
    if (lat != null &&
        lng != null &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180) {
      final label = _emptyToNull(uri?.queryParameters['q']);
      return QrReadResult(
        kind: QrReadKind.geo,
        raw: raw,
        latitude: lat,
        longitude: lng,
        geoLabel: label,
        openUri:
            'geo:$lat,$lng${label == null ? '' : '?q=${Uri.encodeComponent(label)}'}',
      );
    }
    return QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    return _classifyUrl(raw, raw) ??
        QrReadResult(kind: QrReadKind.text, raw: raw);
  }

  // أي مخطط آخر بلا مسافات (javascript:/data:/file:/intent:/otpauth:…
  // أو مخطط مجهول): محظور الفتح صراحة، لا يُعامل كنص عادي قابل للمشاركة.
  final schemeMatch = _schemePattern.firstMatch(raw);
  if (schemeMatch != null && !raw.contains(RegExp(r'\s'))) {
    return QrReadResult(
      kind: QrReadKind.blocked,
      raw: raw,
      blockedScheme: schemeMatch.group(1)!.toLowerCase(),
    );
  }

  // بريد مجرد.
  if (_emailPattern.hasMatch(raw)) {
    return QrReadResult(
      kind: QrReadKind.email,
      raw: raw,
      email: raw,
      openUri: 'mailto:$raw',
    );
  }

  // نطاق مجرد (example.com/path): رابط مرشح مع https مضافة ومعلنة.
  if (!raw.contains(RegExp(r'\s')) &&
      RegExp(r'^(www\.)?[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+([/?#].*)?$')
          .hasMatch(raw) &&
      RegExp(r'\.[a-zA-Z]{2,}([/?#]|$)').hasMatch(raw)) {
    final result = _classifyUrl(raw, 'https://$raw');
    if (result != null) {
      return QrReadResult(
        kind: result.kind,
        raw: raw,
        openUri: result.openUri,
        url: result.url,
        host: result.host,
        warnings: [...result.warnings, QrReadWarning.assumedHttps],
      );
    }
  }

  return QrReadResult(kind: QrReadKind.text, raw: raw);
}

QrReadResult? _classifyUrl(String raw, String candidate) {
  final uri = Uri.tryParse(candidate);
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty ||
      (!uri.host.contains('.') && !_ipv4Pattern.hasMatch(uri.host))) {
    return null;
  }
  final host = uri.host.toLowerCase();
  return QrReadResult(
    kind: QrReadKind.url,
    raw: raw,
    url: uri.toString(),
    host: host,
    openUri: uri.toString(),
    warnings: [
      if (uri.scheme == 'http') QrReadWarning.insecureHttp,
      if (_ipv4Pattern.hasMatch(host) || host.contains(':'))
        QrReadWarning.ipHost,
      if (host.split('.').any((part) => part.startsWith('xn--')))
        QrReadWarning.punycodeHost,
      if (uri.userInfo.isNotEmpty) QrReadWarning.urlCredentials,
      if (_shortenerHosts.contains(host)) QrReadWarning.urlShortener,
    ],
  );
}

String? _emptyToNull(String? value) =>
    (value == null || value.trim().isEmpty) ? null : value.trim();

/// رقم هاتف نظيف للعرض والفتح، أو null إن لم يكن رقمًا معقولًا.
/// نبقي + والأرقام فقط: أكواد USSD ‏(*123#) لا تمر للوحة الاتصال
/// أبدًا — تنفيذها قد يخصم رصيدًا أو يغيّر إعدادات الشبكة.
String? _cleanPhone(String value) {
  if (value.trim().isEmpty) return null;
  final decoded = Uri.decodeComponent(value.trim());
  final cleaned = decoded.replaceAll(RegExp(r'[\s\-().]'), '');
  if (!RegExp(r'^\+?[0-9]{3,20}$').hasMatch(cleaned)) return null;
  return cleaned;
}

/// هل الرقم كود USSD/خدمة ‏(* أو #)؟ يُحظر صراحة لا يُعامل كنص.
bool _isUssd(String value) {
  final decoded = Uri.decodeComponent(value.trim());
  final cleaned = decoded.replaceAll(RegExp(r'[\s\-().]'), '');
  return cleaned.contains('*') || cleaned.contains('#');
}

QrReadResult _ussdBlocked(String raw) => QrReadResult(
      kind: QrReadKind.blocked,
      raw: raw,
      blockedScheme: 'ussd',
    );

String? _cleanEmail(String value) {
  final v = value.trim();
  return _emailPattern.hasMatch(v) ? v : null;
}

/// رابط جهة اتصال: http/https بمضيف حقيقي فقط، وإلا يسقط.
String? _cleanContactUrl(String value) {
  final v = value.trim();
  if (v.isEmpty) return null;
  final lower = v.toLowerCase();
  final candidate =
      (lower.startsWith('http://') || lower.startsWith('https://'))
          ? v
          : 'https://$v';
  return _classifyUrl(v, candidate)?.url;
}

/// mailto مبني من حقول متحقق منها مع الموضوع والجسم مرمّزين.
String _mailtoUri(String address, {String? subject, String? body}) {
  final params = <String>[
    if (subject != null) 'subject=${Uri.encodeComponent(subject)}',
    if (body != null) 'body=${Uri.encodeComponent(body)}',
  ];
  return params.isEmpty ? 'mailto:$address' : 'mailto:$address?${params.join('&')}';
}

/// حقول `KEY:value;` بصيغة MECARD/MATMSG مع فكّ هروب \; و\\ و\:.
Map<String, String> _semicolonFields(String body) {
  final fields = <String, String>{};
  final pattern = RegExp(r'([A-Za-z]+):((?:\\.|[^;])*)');
  for (final match in pattern.allMatches(body)) {
    final value =
        match.group(2)!.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!).trim();
    if (value.isNotEmpty) fields[match.group(1)!.toUpperCase()] = value;
  }
  return fields;
}

// ---------------------------------------------------------------------------
// سجل القراءة (محلي فقط، مستثنى من النسخة الاحتياطية كسجل المنشئ)
// ---------------------------------------------------------------------------

/// مفتاح التخزين. السجل قد يحمل كلمات سر واي فاي وبيانات اتصال
/// ملصوقة، لذلك هو مستثنى صراحة في backup_prefs.
const String qrReaderHistoryPrefsKey = 'qr_reader_history_v1';

const int qrReaderHistoryCap = 50;

class QrReaderHistoryEntry {
  final String id;
  final QrReadKind kind;

  /// عنوان آمن (بلا كلمة سر) — انظر [QrReadResult.safeTitle].
  final String title;
  final String raw;
  final int createdAtMs;

  const QrReaderHistoryEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.raw,
    required this.createdAtMs,
  });

  factory QrReaderHistoryEntry.fromResult(QrReadResult result, int nowMs) =>
      QrReaderHistoryEntry(
        id: '$nowMs-${result.raw.hashCode}',
        kind: result.kind,
        title: result.safeTitle,
        raw: result.raw,
        createdAtMs: nowMs,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'raw': raw,
        'createdAtMs': createdAtMs,
      };

  static QrReaderHistoryEntry? fromJson(Object? rawJson) {
    if (rawJson is! Map) return null;
    final raw = rawJson['raw'];
    if (raw is! String || raw.isEmpty) return null;
    final kind =
        QrReadKind.values.asNameMap()[rawJson['kind']] ?? QrReadKind.text;
    return QrReaderHistoryEntry(
      id: '${rawJson['id'] ?? raw.hashCode}',
      kind: kind,
      title:
          rawJson['title'] is String && (rawJson['title'] as String).isNotEmpty
              ? rawJson['title'] as String
              : (classifyQrContent(raw)?.safeTitle ?? ''),
      raw: raw,
      createdAtMs:
          rawJson['createdAtMs'] is int ? rawJson['createdAtMs'] as int : 0,
    );
  }
}

/// إدخال في المقدمة بلا تكرار لنفس المحتوى، وسقف يطرد الأقدم.
List<QrReaderHistoryEntry> upsertQrReaderHistory(
  List<QrReaderHistoryEntry> current,
  QrReaderHistoryEntry entry, {
  int cap = qrReaderHistoryCap,
}) {
  final out = [
    entry,
    ...current.where((e) => e.raw != entry.raw),
  ];
  return out.length <= cap ? out : out.sublist(0, cap);
}

class QrReaderHistoryStore {
  QrReaderHistoryStore._();

  static Future<List<QrReaderHistoryEntry>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return decode(prefs.getString(qrReaderHistoryPrefsKey));
  }

  static List<QrReaderHistoryEntry> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(QrReaderHistoryEntry.fromJson)
          .whereType<QrReaderHistoryEntry>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<QrReaderHistoryEntry>> save(
    List<QrReaderHistoryEntry> entries,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      qrReaderHistoryPrefsKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
    return entries;
  }

  static Future<List<QrReaderHistoryEntry>> record(
    QrReaderHistoryEntry entry,
  ) async {
    final next = upsertQrReaderHistory(await load(), entry);
    return save(next);
  }

  static Future<List<QrReaderHistoryEntry>> clear() => save(const []);
}
