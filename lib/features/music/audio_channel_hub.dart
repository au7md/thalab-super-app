import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

import 'recording_chapters.dart';
import '../../core/error_log.dart';

/// نقطة واحدة للتعامل مع قناة الصوتيات (Kotlin).
/// قناة Flutter لا تقبل إلا مستمعاً واحداً، فهذا الصنف يوزّع الأحداث القادمة
/// من النظام (أزرار الإشعار، إيقاف التسجيل...) على من يهمّه الأمر.
class AudioChannelHub {
  AudioChannelHub._();
  static final AudioChannelHub instance = AudioChannelHub._();

  static const MethodChannel channel = MethodChannel(
    'com.au7md.thalab_app/audio_studio',
  );

  final StreamController<Map<String, dynamic>> _media =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<String> _rec = StreamController<String>.broadcast();
  bool _inited = false;

  /// مالك جلسة وسائط الجهاز الحالية: 'music' للصوتيات أو
  /// 'recitations' للتلاوات. جلسة وإشعار واحد في التطبيق كله
  /// (MainActivity) فلا ازدواج؛ من يبدأ التشغيل يملكها، وأفعال
  /// السماعة/القفل تذهب للمالك وحده، والآخر يوقف نفسه.
  String? mediaOwner;
  final StreamController<String?> _owner =
      StreamController<String?>.broadcast();
  Stream<String?> get mediaOwnerChanges => _owner.stream;

  void claimMedia(String owner) {
    if (mediaOwner == owner) return;
    mediaOwner = owner;
    _owner.add(owner);
  }

  void releaseMedia(String owner) {
    if (mediaOwner != owner) return;
    mediaOwner = null;
    _owner.add(null);
  }

  /// إخفاء إشعار الوسائط بفحص مالك (AUD-03): إشعار واحد للجلسة
  /// كلها، فإخفاء غير المالك كان يقتل إشعار الطرف الجاري (موسيقى
  /// تنتهي فتخفي تلاوة، والعكس). لا يخفي إلا المالك نفسه، أو حين
  /// لا مالك (إشعار موقوف مؤقتًا بلا ادعاء ملكية). بعد الإخفاء
  /// تُحرَّر الملكية، وتحريرها محروس فلا يمس مالكًا ادّعى أثناء
  /// الإخفاء؛ وأمر الإخفاء يُرسل قبل أي تحديث لاحق فيصل النظام
  /// بالترتيب فلا يمحو إشعار المالك الجديد.
  Future<void> hideMediaNotification(String owner) async {
    if (mediaOwner != null && mediaOwner != owner) return;
    await invoke<bool>('hideMediaNotification');
    releaseMedia(owner);
  }

  /// أحداث أزرار إشعار التشغيل: {action: play_pause | next | prev | seekTo, positionMs?}
  Stream<Map<String, dynamic>> get mediaActions => _media.stream;

  /// أحداث إشعار التسجيل: ``paused | resumed | stopped:<path> | cancelled``
  Stream<String> get recActions => _rec.stream;

  void init() {
    if (_inited) return;
    _inited = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'onMediaAction') {
        final args = call.arguments;
        if (args is Map) {
          _media.add(Map<String, dynamic>.from(args));
        } else if (args != null) {
          _media.add(<String, dynamic>{'action': args.toString()});
        }
      } else if (call.method == 'onRecNotificationAction') {
        _rec.add(call.arguments?.toString() ?? '');
      }
      return null;
    });
  }

  /// استدعاء آمن: يرجع null بدل رمي استثناء لو الطريقة غير موجودة أو فشلت.
  Future<T?> invoke<T>(String method, [dynamic args]) async {
    try {
      return await channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

/// أدوات صغيرة مشتركة بين شاشات الصوتيات والمسجل والقاصّ.
class AudioStudioUtils {
  AudioStudioUtils._();

  /// يحوّل الثواني إلى mm:ss.cc
  static String clock(double seconds, {bool hundredths = true}) {
    final s = seconds < 0 ? 0.0 : seconds;
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s.floor() % 60).toString().padLeft(2, '0');
    if (!hundredths) return '$m:$sec';
    final cs = ((s * 100).floor() % 100).toString().padLeft(2, '0');
    return '$m:$sec.$cs';
  }

  /// اسم ملف آمن (بدون رموز ممنوعة في المسارات).
  static String safeFileName(String raw) {
    var t = raw.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ');
    t = t.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (t.length > 80) t = t.substring(0, 80).trim();
    return t.isEmpty ? 'تسجيل' : t;
  }

  /// مفتاح ثابت للملف (اسمه بدون الامتداد) لحفظ العلامات المرجعية.
  static String bookmarkKey(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  /// فصول تسجيل واحد (ثوانٍ مرتبة بلا تكرار)، فارغة إن لا فصول.
  static Future<List<int>> loadBookmarks(String path) async {
    final all = await loadAllBookmarks();
    return all[bookmarkKey(path)] ?? <int>[];
  }

  /// كل الفصول المحفوظة بمفتاح اسم الملف — لقائمة التسجيلات دفعة واحدة
  /// بدل قراءة التخزين لكل عنصر.
  static Future<Map<String, List<int>>> loadAllBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return decodeChaptersMap(prefs.getString('audio_bookmarks'));
    } catch (e) {
      debugPrint('audio_channel_hub.dart: read audio bookmarks failed: $e');
    }
    return <String, List<int>>{};
  }

  /// يحفظ فصول تسجيل منظّفة. قائمة فارغة تحذف مدخل الملف فعلًا
  /// (قبلًا كانت ترجع مبكرًا فلا يمكن مسح الفصول أبدًا).
  static Future<void> saveBookmarks(String path, List<int> seconds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = decodeChaptersMap(prefs.getString('audio_bookmarks'));
      final chapters = normalizeChapters(seconds);
      if (chapters.isEmpty) {
        map.remove(bookmarkKey(path));
      } else {
        map[bookmarkKey(path)] = chapters;
      }
      await prefs.setString('audio_bookmarks', encodeChaptersMap(map));
    } catch (e) {
      debugPrint('audio_channel_hub.dart: save audio bookmark failed: $e');
    }
  }

  /// يحذف فصول ملف (عند حذف التسجيل نفسه) حتى لا تبقى يتيمة.
  static Future<void> removeBookmarks(String path) =>
      saveBookmarks(path, const <int>[]);

  static Future<Map<String, String>> loadCustomTitles() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('audio_custom_titles');
      if (raw == null || raw.isEmpty) return <String, String>{};
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(k, v.toString()));
    } catch (e) {
      ErrorLog.instance.record(
        'music: channel state JSON unreadable',
        StackTrace.current,
        kind: 'music',
        where: 'music:channel-state-decode',
        errorType: '${e.runtimeType}',
      );
      return <String, String>{};
    }
  }

  static Future<void> saveCustomTitles(Map<String, String> titles) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('audio_custom_titles', jsonEncode(titles));
    } catch (e) {
      debugPrint('audio_channel_hub.dart: save custom titles failed: $e');
    }
  }
}
