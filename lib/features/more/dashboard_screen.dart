import 'package:adhan/adhan.dart';
// material_ui migration is blocked: google_fonts and flutter_localizations
// still return package:flutter/material types.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_routes.dart';
import '../../core/dashboard_tiles.dart';
import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';
import '../../core/khatma_plan.dart';
import '../../core/medications.dart';
import '../../core/prayer_calc.dart';
import '../../core/prayer_settings.dart';
import '../../core/thalab_hub_service.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../media/gallery_screen.dart';
import '../media/gallery_smart_albums.dart';
import '../music/listening_stats.dart';
import '../music/music_studio_screen.dart';
import '../rafiq/hifz.dart';
import '../rafiq/hifz_screen.dart';
import '../rafiq/prayer_times_screen.dart';
import '../rafiq/quran_screen.dart';
import 'medications_screen.dart';

/// «لوحتي» (Mo5): بلاطات حالة حية قراءة فقط من مصادرها القائمة،
/// بترتيب يسحبه المستخدم ويُحفظ (ويدخل النسخة الاحتياطية — انظر
/// dashboard_tiles.dart). لا حالة مكررة ولا أرقام تجميلية: البلاطة
/// بلا بيانات تقول ذلك، ونقر أي بلاطة يفتح ركنها الأصلي، وعند
/// الرجوع تُقرأ المصادر من جديد.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _TileData {
  final String value;
  final bool hasData;
  const _TileData(this.value, {this.hasData = true});
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<DashboardTileId> _order = DashboardTiles.defaultOrder;
  List<String> _storedIds = const [];
  Map<DashboardTileId, _TileData> _data = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    await PrayerSettings.load();
    final hub = ThalabHubService.instance;
    await hub.init();
    final meds = await MedicationsStore.load();
    final hifzItems = await HifzStore.load();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    _storedIds = prefs.getStringList(DashboardTiles.orderKey) ?? const [];
    setState(() {
      _order = DashboardTiles.resolve(_storedIds);
      _data = {
        DashboardTileId.prayer: _prayerTile(l10n, prefs, now),
        DashboardTileId.wird: _wirdTile(l10n, prefs, now),
        DashboardTileId.habits: hub.habits.isEmpty
            ? _TileData(l10n.dashboardHabitsEmpty, hasData: false)
            : _TileData(
                l10n.habitsDoneOfTotal(
                  '${hub.completedHabitsCount}',
                  '${hub.habits.length}',
                ),
              ),
        DashboardTileId.focus: hub.focusTodayMinutes <= 0
            ? _TileData(l10n.dashboardFocusEmpty, hasData: false)
            : _TileData(
                l10n.dashboardFocusValue(
                  hub.focusTodayMinutes,
                  hub.dailyFocusGoalMinutes,
                ),
              ),
        DashboardTileId.medication: _medicationTile(l10n, meds, now),
        DashboardTileId.hifz: hifzItems.isEmpty
            ? _TileData(l10n.dashboardHifzEmpty, hasData: false)
            : _TileData(
                l10n.hifzDueToday(
                  HifzStore.dueCount(hifzItems, hifzDayNumber(now)),
                ),
              ),
        DashboardTileId.smartAlbums: _smartAlbumsTile(l10n, prefs),
        DashboardTileId.listening: _listeningTile(l10n, prefs),
      };
      _loading = false;
    });
  }

  String _time(DateTime at) => MaterialLocalizations.of(
    context,
  ).formatTimeOfDay(TimeOfDay.fromDateTime(at));

  _TileData _prayerTile(
    AppLocalizations l10n,
    SharedPreferences prefs,
    DateTime now,
  ) {
    final lat = prefs.getDouble('saved_lat') ?? prefs.getDouble('prayer_lat');
    final lng = prefs.getDouble('saved_lng') ?? prefs.getDouble('prayer_lng');
    // بلا موقع محفوظ لا نخترع مدينة افتراضية: البلاطة تقول ذلك.
    if (lat == null || lng == null) {
      return _TileData(l10n.dashboardPrayerNoLocation, hasData: false);
    }
    final times = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents.from(now),
      prayerParamsFor(lat, lng),
    );
    var next = times.nextPrayer();
    DateTime? at = times.timeForPrayer(next);
    if (next == Prayer.none || at == null) {
      next = Prayer.fajr;
      at = tomorrowFajr(times, now);
    }
    final name = switch (next) {
      Prayer.fajr => l10n.prayerFajr,
      Prayer.sunrise => l10n.prayerSunrise,
      Prayer.dhuhr => l10n.prayerDhuhr,
      Prayer.asr => l10n.prayerAsr,
      Prayer.maghrib => l10n.prayerMaghrib,
      Prayer.isha => l10n.prayerIsha,
      Prayer.none => l10n.prayerFajr,
    };
    return _TileData(l10n.dashboardPrayerValue(name, _time(at)));
  }

  _TileData _wirdTile(
    AppLocalizations l10n,
    SharedPreferences prefs,
    DateTime now,
  ) {
    final plan = KhatmaPlanStore.load(prefs);
    final done = plan.pagesOn(now);
    if (done <= 0) {
      return _TileData(l10n.dashboardWirdEmpty, hasData: false);
    }
    if (plan.todayRemaining(now) <= 0) {
      return _TileData(l10n.khatmaTodayComplete);
    }
    return _TileData(l10n.khatmaTodayProgress('$done', '${plan.pagesPerDay}'));
  }

  _TileData _medicationTile(
    AppLocalizations l10n,
    List<Medication> meds,
    DateTime now,
  ) {
    // أقرب جرعة قادمة خلال شهر (تكرار كل كم يوم قد يتجاوز الأسبوع).
    for (var d = 0; d <= 31; d++) {
      final day = DateTime(now.year, now.month, now.day + d);
      for (final dose in dosesOn(meds, day)) {
        if (!dose.at.isAfter(now)) continue;
        final time = _time(dose.at);
        if (d == 0) {
          return _TileData(
            l10n.dashboardMedicationValue(dose.medication.name, time),
          );
        }
        if (d == 1) {
          return _TileData(
            l10n.dashboardMedicationTomorrow(dose.medication.name, time),
          );
        }
        final date =
            '${dose.at.year}-'
            '${dose.at.month.toString().padLeft(2, '0')}-'
            '${dose.at.day.toString().padLeft(2, '0')}';
        return _TileData(
          l10n.dashboardMedicationValue(dose.medication.name, '$date $time'),
        );
      }
    }
    return _TileData(l10n.dashboardMedicationEmpty, hasData: false);
  }

  _TileData _smartAlbumsTile(AppLocalizations l10n, SharedPreferences prefs) {
    final albums = SmartAlbums.decode(
      prefs.getString(gallerySmartAlbumsPrefsKey),
    );
    if (albums.isEmpty) {
      return _TileData(l10n.dashboardSmartAlbumsEmpty, hasData: false);
    }
    return _TileData(l10n.dashboardSmartAlbumsValue(albums.length));
  }

  _TileData _listeningTile(AppLocalizations l10n, SharedPreferences prefs) {
    final stats = decodeListeningStats(prefs.getString(listeningStatsPrefsKey));
    final totalMinutes =
        stats.values.fold<double>(0, (sum, s) => sum + s.listenedSeconds) ~/ 60;
    if (totalMinutes <= 0) {
      return _TileData(l10n.dashboardListeningEmpty, hasData: false);
    }
    if (totalMinutes < 60) {
      return _TileData(l10n.dashboardListeningMinutes(totalMinutes));
    }
    return _TileData(
      l10n.dashboardListeningValue(totalMinutes ~/ 60, totalMinutes % 60),
    );
  }

  String _titleFor(AppLocalizations l10n, DashboardTileId id) => switch (id) {
    DashboardTileId.prayer => l10n.dashboardPrayerTitle,
    DashboardTileId.wird => l10n.dashboardWirdTitle,
    DashboardTileId.habits => l10n.dashboardHabitsTitle,
    DashboardTileId.focus => l10n.dashboardFocusTitle,
    DashboardTileId.medication => l10n.dashboardMedicationTitle,
    DashboardTileId.hifz => l10n.dashboardHifzTitle,
    DashboardTileId.smartAlbums => l10n.dashboardSmartAlbumsTitle,
    DashboardTileId.listening => l10n.dashboardListeningTitle,
  };

  IconData _iconFor(DashboardTileId id) => switch (id) {
    DashboardTileId.prayer => Icons.mosque_rounded,
    DashboardTileId.wird => Icons.menu_book_rounded,
    DashboardTileId.habits => Icons.checklist_rounded,
    DashboardTileId.focus => Icons.timer_rounded,
    DashboardTileId.medication => Icons.medication_rounded,
    DashboardTileId.hifz => Icons.record_voice_over_rounded,
    DashboardTileId.smartAlbums => Icons.auto_awesome_rounded,
    DashboardTileId.listening => Icons.headphones_rounded,
  };

  Future<void> _open(DashboardTileId id) async {
    Haptics.selectionClick();
    switch (id) {
      case DashboardTileId.prayer:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PrayerTimesScreen()),
        );
      case DashboardTileId.wird:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const QuranScreen()),
        );
      case DashboardTileId.habits:
        await AppRoutes.push(context, AppRoute.habits);
      case DashboardTileId.focus:
        await AppRoutes.push(context, AppRoute.pomodoro);
      case DashboardTileId.medication:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MedicationsScreen()),
        );
      case DashboardTileId.hifz:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const HifzScreen()),
        );
      case DashboardTileId.smartAlbums:
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const GalleryScreen(initialCategoryIndex: 10),
          ),
        );
      case DashboardTileId.listening:
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MusicStudioScreen()),
        );
    }
    if (mounted) _load();
  }

  Future<void> _onReorder(int oldIndex, int newIndex) async {
    final next = DashboardTiles.reorder(_order, oldIndex, newIndex);
    setState(() => _order = next);
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    _storedIds = DashboardTiles.stored(next, _storedIds);
    await prefs.setStringList(DashboardTiles.orderKey, _storedIds);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(l10n.dashboardTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
              header: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  l10n.dashboardHint,
                  style: TextStyle(
                    color: thalabMuted(context),
                    fontSize: ThalabType.bodySm,
                    height: ThalabType.bodyLineHeight,
                  ),
                ),
              ),
              itemCount: _order.length,
              onReorderItem: _onReorder,
              proxyDecorator: (child, index, animation) => AnimatedBuilder(
                animation: animation,
                builder: (context, child) =>
                    Material(color: Colors.transparent, child: child),
                child: child,
              ),
              itemBuilder: (context, index) {
                final id = _order[index];
                final title = _titleFor(l10n, id);
                final data = _data[id] ?? const _TileData('', hasData: false);
                return Padding(
                  key: ValueKey<DashboardTileId>(id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FadeSlideIn(
                    delay: Duration(milliseconds: 40 * index),
                    child: PressableScale(
                      onTap: () => _open(id),
                      semanticLabel: l10n.dashboardTileSemantics(
                        title,
                        data.value,
                      ),
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: ThalabTouch.min,
                        ),
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          14,
                          12,
                          4,
                          12,
                        ),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: ThalabRadius.cardAll,
                          border: Border.all(color: theme.dividerColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.14,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _iconFor(id),
                                color: theme.colorScheme.primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: ThalabType.bodyLg,
                                      fontWeight: ThalabType.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    data.value,
                                    style: TextStyle(
                                      fontSize: ThalabType.body,
                                      height: ThalabType.captionLineHeight,
                                      color: data.hasData
                                          ? theme.colorScheme.onSurface
                                          : thalabMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // مقبض السحب وحده يرتّب (48) حتى يبقى نقر
                            // البلاطة فتحًا لركنها لا بداية سحب.
                            ReorderableDragStartListener(
                              index: index,
                              child: Semantics(
                                container: true,
                                label: l10n.dashboardDragHandle(title),
                                child: const SizedBox(
                                  width: ThalabTouch.min,
                                  height: ThalabTouch.min,
                                  child: Icon(Icons.drag_handle_rounded),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
