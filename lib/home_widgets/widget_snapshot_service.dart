import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/adhkar_data.dart';
import '../core/adhkar_progress.dart';
import '../core/locale_controller.dart';
import '../core/locale_format.dart';
import '../core/qibla_math.dart';
import '../core/tasbih_stats.dart';
import '../features/music/music_controller.dart';
import '../features/rafiq/prayer_times_ui.dart'
    show offlineCityPresets, resolveLocationLabel;
import '../l10n/app_localizations.dart';
import 'widget_data.dart';

/// دفع لقطة بيانات حقيقية لويدجت الشاشة الرئيسية العشر عبر نفس
/// قناة الويدجت القائمة، ومزامنة أفعال الويدجت الراجعة (عدّ سبحة،
/// «التالي» في الأذكار، «آمين» الصدقة) إلى تخزين التطبيق نفسه
/// عند فتحه، فلا تعيش نسختان من الحقيقة.
///
/// حدود بصدق: اللقطة تُدفع عند فتح التطبيق والعودة إليه وعند تغير
/// حالة الصوتيات؛ الويدجت نفسها تتحدث كل دقيقة من اللقطة ومواقيت
/// الصلاة المحفوظة (7 أيام)، وآيات وتواريخ هجرية 14 يومًا قادمة
/// داخل اللقطة، فلا يبلى المحتوى اليومي لو لم يُفتح التطبيق
/// أيامًا. لا صور معرض ولا محتوى جيب في أي لقطة؛ وصورة «ذكرى
/// المعرض» القديمة (ويدجت محذوفة) تُمسح من الجهاز عند أول دفع.
abstract final class WidgetSnapshotService {
  static const MethodChannel _channel =
      MethodChannel('com.au7md.thalab_app/widgets');

  static bool _pushing = false;
  static bool _dirty = false;

  static AppLocalizations get _l10n =>
      lookupAppLocalizations(LocaleController.instance.locale.value);

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// دفع كامل: أفعال راجعة أولًا ثم لقطة طازجة. لا يرمي أبدًا؛
  /// ويدجت بلا لقطة تعرض حالة «افتح الثعلب» الصادقة.
  static Future<void> push() async {
    if (_pushing) {
      _dirty = true;
      return;
    }
    _pushing = true;
    try {
      do {
        _dirty = false;
        await _purgeDeletedMemoryThumb();
        await _applyPendingActions();
        final snapshot = await _build();
        await _channel.invokeMethod('saveSnapshot', {
          'json': jsonEncode(snapshot),
        });
      } while (_dirty);
    } catch (e) {
      debugPrint('widget snapshot push: $e');
    } finally {
      _pushing = false;
    }
  }

  /// ويدجت «ذكرى المعرض» حُذفت نهائيًا: صورتها المصغّرة القديمة
  /// تُمسح من تخزين التطبيق فلا تبقى صورة معرض خارج المعرض.
  static Future<void> _purgeDeletedMemoryThumb() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final thumb = File('${dir.path}/widget_memory.jpg');
      if (await thumb.exists()) await thumb.delete();
    } catch (_) {
      // مسح فاشل يُعاد عند الدفع التالي؛ لا يوقف اللقطة.
    }
  }

  /// تحديث خفيف لحالة الصوتيات وحدها عند تغير المقطع/التشغيل،
  /// بلا إعادة بناء اللقطة كلها ولا استعلام معرض.
  static Future<void> pushMusicState() async {
    try {
      final music = MusicController.instance;
      final track = music.current;
      await _channel.invokeMethod('saveMusic', {
        'title': track == null ? '' : music.titleOf(track),
        'subtitle': track?.subtitle ?? '',
        'playing': track != null && music.playing.value,
        'hasTrack': track != null,
      });
    } catch (e) {
      debugPrint('widget music push: $e');
    }
  }

  // ---------------------------------------------------------------------
  // أفعال الويدجت الراجعة
  // ---------------------------------------------------------------------

  static Future<void> _applyPendingActions() async {
    Map<dynamic, dynamic>? actions;
    try {
      actions = await _channel.invokeMapMethod<dynamic, dynamic>(
        'takeActions',
      );
    } catch (_) {
      return;
    }
    if (actions == null || actions.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();

    // سبحة: عدّات متراكمة من الويدجت تُطبق على عدّاد الشاشة نفسه
    // (حالي/يوم/عمر/جولات) بمنطق إتمام الحلقة نفسه.
    final tasbihDelta = (actions['tasbihDelta'] as num?)?.toInt() ?? 0;
    if (tasbihDelta > 0) {
      final target = TasbihPhrase.sanitizeTarget(
        prefs.getInt('tasbih_custom_target'),
      );
      final open = prefs.getBool('tasbih_open_target') ?? false;
      var count = prefs.getInt('tasbih_current') ?? 0;
      if (count < 0 || (!open && count >= target)) count = 0;
      var rounds = (prefs.getInt('tasbih_rounds') ?? 0).clamp(0, 1 << 62);
      if (open) {
        count += tasbihDelta;
      } else {
        final total = count + tasbihDelta;
        rounds += total ~/ target;
        count = total % target;
      }
      final todayKey = TasbihStats.dayKey(now);
      await prefs.setInt('tasbih_current', count);
      await prefs.setInt('tasbih_rounds', rounds);
      await prefs.setInt(
        'tasbih_lifetime',
        ((prefs.getInt('tasbih_lifetime') ?? 0).clamp(0, 1 << 62)) +
            tasbihDelta,
      );
      await prefs.setInt(
        todayKey,
        ((prefs.getInt(todayKey) ?? 0).clamp(0, 1 << 62)) + tasbihDelta,
      );
    }

    // أذكار: «التالي» من الويدجت أكمل أذكارًا بالترتيب؛ تُزرع
    // عدّاتها كاملة في مفتاح القارئ نفسه فلا يرجع القارئ للخلف.
    final adhkarKey = actions['adhkarKey'] as String?;
    final adhkarDone = (actions['adhkarDone'] as num?)?.toInt() ?? 0;
    final adhkarDay = actions['adhkarDay'] as String?;
    if (adhkarKey != null &&
        adhkarDone > 0 &&
        adhkarDay == '${now.year}-${now.month}-${now.day}') {
      final items = _adhkarItems(adhkarKey);
      if (items.isNotEmpty) {
        final done = adhkarDone.clamp(0, items.length);
        final countsKey = 'adhkar_counts_v1_$adhkarKey';
        final dateKey = '${now.year}-${now.month}-${now.day}';
        final byHash = <String, int>{};
        final saved = prefs.getString(countsKey) ?? '';
        final sep = saved.indexOf('|');
        if (sep > 0 && saved.substring(0, sep) == dateKey) {
          for (final part in saved.substring(sep + 1).split(',')) {
            final kv = part.split(':');
            if (kv.length == 2) {
              byHash[kv[0]] = int.tryParse(kv[1]) ?? 0;
            }
          }
        }
        for (var i = 0; i < done; i++) {
          final hash = items[i].text.hashCode.toString();
          if ((byHash[hash] ?? 0) < items[i].count) {
            byHash[hash] = items[i].count;
          }
        }
        final encoded = byHash.entries
            .where((e) => e.value > 0)
            .map((e) => '${e.key}:${e.value}')
            .join(',');
        await prefs.setString(countsKey, '$dateKey|$encoded');
        final completed = items
            .where(
              (item) =>
                  (byHash[item.text.hashCode.toString()] ?? 0) >= item.count,
            )
            .length;
        await AdhkarProgress.recordCategoryDone(
          prefs,
          categoryKey: adhkarKey,
          doneCount: completed,
        );
      }
    }

    // صدقة جارية: «آمين» من الويدجت تدخل عدّاد الجهاز المحلي نفسه.
    final ameenDelta = (actions['ameenDelta'] as num?)?.toInt() ?? 0;
    if (ameenDelta > 0) {
      await prefs.setInt(
        'sadaqah_dua_count',
        ((prefs.getInt('sadaqah_dua_count') ?? 0).clamp(0, 10000000)) +
            ameenDelta,
      );
    }
  }

  static List<DhikrItem> _adhkarItems(String key) => switch (key) {
        'sabah' => AdhkarRepository.morningAdhkar,
        'masaa' => AdhkarRepository.eveningAdhkar,
        'istiqaz' => AdhkarRepository.wakingUpAdhkar,
        'nawm' => AdhkarRepository.sleepAdhkar,
        _ => const [],
      };

  static String _adhkarTitle(AppLocalizations l10n, String key) =>
      switch (key) {
        'sabah' => l10n.adhkarCatSabahTitle,
        'masaa' => l10n.adhkarCatMasaaTitle,
        'istiqaz' => l10n.adhkarCatIstiqazTitle,
        _ => l10n.adhkarCatNawmTitle,
      };

  // ---------------------------------------------------------------------
  // بناء اللقطة
  // ---------------------------------------------------------------------

  static Future<Map<String, Object?>> _build() async {
    final prefs = await SharedPreferences.getInstance();
    final l10n = _l10n;
    final now = DateTime.now();
    final dateKey = '${now.year}-${now.month}-${now.day}';
    final hijriOffset = (prefs.getInt('hijri_day_offset') ?? 0).clamp(-2, 2);
    final hijri = HijriCalendar.fromDate(
      DateTime(now.year, now.month, now.day + hijriOffset),
    );
    final locationLabel = resolveLocationLabel(
      l10n,
      prefs.getString('saved_loc_name') ?? offlineCityPresets.first.labelAr,
    );

    // الأذكار: الأقسام الأربعة المرتبطة بالوقت، بتقدم اليوم
    // الحقيقي ونصوصها ومصادرها من مستودع التطبيق نفسه.
    final adhkar = <String, Object?>{};
    final adhkarDoneByKey = <String, int>{};
    final adhkarTotalByKey = <String, int>{};
    for (final key in const ['sabah', 'masaa', 'istiqaz', 'nawm']) {
      final items = _adhkarItems(key);
      final done = (prefs.getInt('adhkar_v2_${key}_$dateKey') ?? 0).clamp(
        0,
        items.length,
      );
      adhkarDoneByKey[key] = done;
      adhkarTotalByKey[key] = items.length;
      adhkar[key] = {
        'title': _adhkarTitle(l10n, key),
        'done': done,
        'total': items.length,
        'items': [
          for (final item in items)
            {
              'text': item.text,
              'count': item.count,
              // المصدر الموثّق فقط؛ غير الموثّق يُقال صراحة كما
              // في القارئ، ولا يُنسب لأي كتاب.
              'source': item.hasVerifiedSource
                  ? item.source
                  : l10n.adhkarSourceUnverified,
            },
        ],
      };
    }

    // الورد والختمة من خطة المصحف نفسها.
    var hasKhatma = false;
    var wirdDone = 0;
    var wirdTotal = 20;
    var khatmaPercent = 0;
    var wardDoneToday = false;
    var currentPage = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
    try {
      final raw = prefs.getString('khatma_plan_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        final list = decoded is List
            ? decoded
            : decoded is Map && decoded['plans'] is List
                ? decoded['plans'] as List
                : const [];
        final plans = list.whereType<Map>().toList()
          ..sort(
            (a, b) => ((a['number'] as num?)?.toInt() ?? 1).compareTo(
              (b['number'] as num?)?.toInt() ?? 1,
            ),
          );
        Map? active;
        for (final plan in plans) {
          final completed = plan['completedPages'];
          if (completed is! List || completed.length < 604) {
            active = plan;
            break;
          }
        }
        active ??= plans.isEmpty ? null : plans.last;
        if (active != null) {
          hasKhatma = true;
          wirdTotal = ((active['pagesPerDay'] as num?)?.toInt() ?? 20).clamp(
            1,
            604,
          );
          final completedRaw = active['completedPages'];
          final completed = <int>{
            if (completedRaw is List)
              for (final v in completedRaw)
                if (v is num && v >= 1 && v <= 604) v.toInt(),
          };
          final wardDates = active['wardDates'];
          wardDoneToday = active['lastCompletedDate'] == _dayKey(now) ||
              (wardDates is List && wardDates.contains(_dayKey(now)));
          wirdDone = wardDoneToday ? wirdTotal : completed.length % wirdTotal;
          khatmaPercent = (completed.length / 604 * 100).round();
          final startPage =
              ((active['startPage'] as num?)?.toInt() ?? 1).clamp(1, 604);
          for (var i = 0; i < 604; i++) {
            final page = ((startPage - 1 + i) % 604) + 1;
            if (!completed.contains(page)) {
              currentPage = page;
              break;
            }
          }
        }
      }
    } catch (_) {
      // خطة تالفة: حالة البدء الصادقة، بلا اختراع تقدم.
    }
    final pageFirst = quran.getPageData(currentPage).first;
    final juz = quran.getJuzNumber(
      pageFirst['surah'] as int,
      pageFirst['start'] as int,
    );

    // السبحة بذكرها المختار وترتيب شاشتها.
    final defaultPhrases = [
      l10n.rafiqiTasbihPhrase1,
      l10n.rafiqiTasbihPhrase2,
      l10n.rafiqiTasbihPhrase3,
      l10n.rafiqiTasbihPhrase4,
      l10n.rafiqiTasbihPhrase5,
      l10n.rafiqiTasbihPhrase6,
      l10n.rafiqiTasbihPhrase7,
      l10n.rafiqiTasbihPhrase8,
    ];
    final custom = TasbihPhrase.decodeCustomList(
      prefs.getStringList('tasbih_custom_phrases') ?? const [],
    ).map((p) => p.text).toList();
    var phrases = [...defaultPhrases, ...custom];
    final order = prefs.getStringList('tasbih_phrase_order') ?? const [];
    if (order.isNotEmpty && phrases.isNotEmpty) {
      final byText = {for (final p in phrases) p: p};
      phrases = [
        for (final text in order)
          if (byText.containsKey(text)) byText.remove(text)!,
        ...byText.values,
      ];
    }
    final selectedPhrase = phrases.isEmpty
        ? 0
        : (prefs.getInt('tasbih_phrase_idx') ?? 0).clamp(
            0,
            phrases.length - 1,
          );
    final tasbihTarget = TasbihPhrase.sanitizeTarget(
      prefs.getInt('tasbih_custom_target'),
    );
    final tasbihOpen = prefs.getBool('tasbih_open_target') ?? false;
    final savedCount = prefs.getInt('tasbih_current') ?? 0;
    final tasbihCount = savedCount < 0
        ? 0
        : (!tasbihOpen && savedCount >= tasbihTarget)
            ? 0
            : savedCount;
    final tasbihToday = (prefs.getInt(TasbihStats.dayKey(now)) ?? 0).clamp(
      0,
      1 << 62,
    );

    // القبلة من موقع الصلاة المحفوظ؛ بلا موقع لا نخترع اتجاهًا.
    final lat = prefs.getDouble('saved_lat') ?? prefs.getDouble('prayer_lat');
    final lng = prefs.getDouble('saved_lng') ?? prefs.getDouble('prayer_lng');
    final hasLocation = lat != null && lng != null;

    // رفيقي: خطوات اليوم من التقدم الحقيقي + تعليم يدوي، بنفس
    // منطق الشاشة.
    bool categoryComplete(String key) =>
        (adhkarTotalByKey[key] ?? 0) > 0 &&
        (adhkarDoneByKey[key] ?? 0) >= (adhkarTotalByKey[key] ?? 0);
    final inferred = <bool>[
      categoryComplete('sabah'),
      wardDoneToday,
      categoryComplete('masaa'),
      tasbihToday >= tasbihTarget,
      categoryComplete('nawm'),
    ];
    final overrides = <int, bool>{};
    for (final entry in prefs.getStringList('rafiqi_step_overrides_$dateKey') ??
        const <String>[]) {
      final parts = entry.split('=');
      final index = parts.length == 2 ? int.tryParse(parts[0]) : null;
      if (index != null && index >= 0 && index < 5) {
        overrides[index] = parts[1] == '1';
      }
    }
    final steps = [
      for (var i = 0; i < 5; i++) overrides[i] ?? inferred[i],
    ];
    final stepTitles = [
      l10n.adhkarCatSabahTitle,
      l10n.rafiqiStepWirdTitle,
      l10n.adhkarCatMasaaTitle,
      l10n.rafiqiStepTasbihTitle,
      l10n.rafiqiStepNightTitle,
    ];
    final stepSubs = [
      l10n.rafiqiStepSabahSub,
      l10n.rafiqiStepWirdSub('$wirdTotal'),
      l10n.rafiqiStepMasaaSub,
      l10n.rafiqiStepTasbihSub('$tasbihTarget'),
      l10n.rafiqiStepNightSub,
    ];
    final nextStep = widgetRafiqiNextStep(steps);

    // الصوتيات: الحالي من المتحكم، أو آخر مقطع محفوظ بلا ادعاء
    // تشغيل.
    final music = MusicController.instance;
    final track = music.current;
    final lastAudioPath = prefs.getString('last_audio_path') ?? '';
    final musicTitle = track != null
        ? music.titleOf(track)
        : lastAudioPath.isEmpty
            ? ''
            : lastAudioPath.split('/').last.replaceAll(RegExp(r'\.[^.]+$'), '');

    final nextEvent = widgetNextHijriEvent(now, hijriOffset);
    final ramadan = widgetRamadanState(now, hijriOffset);

    return {
      'v': 1,
      'generatedAt': now.millisecondsSinceEpoch,
      'day': _dayKey(now),
      'locale': l10n.localeName,
      'locationLabel': locationLabel,
      'adhkar': adhkar,
      'wird': {
        'hasKhatma': hasKhatma,
        'done': wirdDone.clamp(0, wirdTotal),
        'total': wirdTotal,
        'percent': khatmaPercent,
        'currentPage': currentPage,
        'juz': juz,
      },
      'tasbih': {
        'phrase': phrases.isEmpty ? '' : phrases[selectedPhrase],
        'count': tasbihCount,
        'target': tasbihTarget,
        'open': tasbihOpen,
        'today': tasbihToday,
      },
      'qibla': {
        'hasLocation': hasLocation,
        'bearing': hasLocation ? QiblaMath.qiblaBearing(lat, lng) : 0,
        'distanceKm':
            hasLocation ? QiblaMath.distanceToKaabaKm(lat, lng).round() : 0,
        'locationLabel': locationLabel,
      },
      'hijri': {
        'day': hijri.hDay,
        'month': hijri.hMonth,
        'monthName': LocaleFormat.hijriMonthName(l10n, hijri.hMonth),
        'year': hijri.hYear,
        'gregorianLine':
            '${LocaleFormat.weekdayName(l10n, now.weekday)} ${now.day} '
                '${LocaleFormat.monthName(l10n, now.month)}',
        'nextEventTitle': _hijriEventTitle(l10n, nextEvent.id),
        'nextEventDays': nextEvent.daysUntil,
        'offset': hijriOffset,
      },
      'ramadan': {
        'inRamadan': ramadan.inRamadan,
        'hijriDay': ramadan.hijriDay,
        'daysUntil': ramadan.daysUntil,
        // يوم الحساب: الويدجت تنقص العدّاد بنفسها بعد منتصف
        // الليل من هذا الأساس، بلا حاجة لفتح التطبيق.
        'computedDay': _dayKey(now),
      },
      'music': {
        'title': musicTitle,
        'subtitle': track?.subtitle ?? '',
        'playing': track != null && music.playing.value,
        'hasTrack': track != null || lastAudioPath.isNotEmpty,
      },
      'verses': [
        for (var i = 0; i < 14; i++) _verseEntry(now, i),
      ],
      // تواريخ هجرية 14 يومًا: ويدجت التقويم تبقى صحيحة بعد
      // منتصف الليل بلا فتح التطبيق، بنفس إزاحة الهلال.
      'hijriDays': [
        for (var i = 0; i < 14; i++) _hijriDayEntry(l10n, now, i, hijriOffset),
      ],
      // صدقة جارية: دعوة بظهر الغيب وعدّات «آمين» المحلية على
      // هذا الجهاز فقط، بلا تبرعات ولا ادعاءات.
      'sadaqah': {
        'title': l10n.developerDuaTitle,
        'body': l10n.developerDuaBody,
        'count': (prefs.getInt('sadaqah_dua_count') ?? 0).clamp(
          0,
          10000000,
        ),
        // استمرارية «يوم متتالٍ» من مفاتيح شاشة الصدقة نفسها؛
        // الويدجت تحسب الفعلية من تاريخ آخر إتمام بعد منتصف الليل.
        'streak': (prefs.getInt('more_sadaqah_streak_days') ?? 0).clamp(
          0,
          100000,
        ),
        'total': (prefs.getInt('more_sadaqah_total_days') ?? 0).clamp(
          0,
          100000,
        ),
        'lastDoneDate': prefs.getString('more_sadaqah_last_done_date') ?? '',
      },
      'rafiqi': {
        'nextStepTitle': nextStep < 0 ? '' : stepTitles[nextStep],
        'nextStepSub': nextStep < 0 ? '' : stepSubs[nextStep],
        'doneSteps': steps.where((s) => s).length,
        'totalSteps': steps.length,
      },
    };
  }

  static String _hijriEventTitle(AppLocalizations l10n, String id) =>
      switch (id) {
        'newYear' => l10n.hijriEventNewYearTitle,
        'ashura' => l10n.hijriEventAshuraTitle,
        'rajabStart' => l10n.hijriEventRajabStartTitle,
        'isra' => l10n.hijriEventIsraTitle,
        'midShaban' => l10n.hijriEventMidShabanTitle,
        'ramadanStart' => l10n.hijriEventRamadanStartTitle,
        'laylatAlQadr' => l10n.hijriEventLaylatAlQadrTitle,
        'eidAlFitr' => l10n.hijriEventEidAlFitrTitle,
        'arafah' => l10n.hijriEventArafahTitle,
        _ => l10n.hijriEventEidAlAdhaTitle,
      };

  static Map<String, Object?> _hijriDayEntry(
    AppLocalizations l10n,
    DateTime now,
    int offsetDays,
    int hijriOffset,
  ) {
    final day = DateTime(now.year, now.month, now.day + offsetDays);
    final h = HijriCalendar.fromDate(
      DateTime(day.year, day.month, day.day + hijriOffset),
    );
    final event = widgetNextHijriEvent(day, hijriOffset);
    return {
      'day': _dayKey(day),
      'hijriDay': h.hDay,
      'monthName': LocaleFormat.hijriMonthName(l10n, h.hMonth),
      'year': h.hYear,
      'gregorianLine':
          '${LocaleFormat.weekdayName(l10n, day.weekday)} ${day.day} '
              '${LocaleFormat.monthName(l10n, day.month)}',
      'nextEventTitle': _hijriEventTitle(l10n, event.id),
      'nextEventDays': event.daysUntil,
    };
  }

  static Map<String, Object?> _verseEntry(DateTime now, int offsetDays) {
    final day = DateTime(now.year, now.month, now.day + offsetDays);
    final (surah, verse) = widgetVerseRefFor(day);
    final l10n = _l10n;
    final surahName = l10n.localeName == 'en'
        ? quran.getSurahName(surah)
        : quran.getSurahNameArabic(surah);
    return {
      'day': _dayKey(day),
      'text': quran.getVerse(surah, verse, verseEndSymbol: false),
      'source': '$surahName · $verse',
      'surah': surah,
      'verse': verse,
    };
  }

}
