import 'dart:io';

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/theme.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import 'geo_math.dart';
import 'gis_projects.dart';
import 'quick_utilities.dart';
import 'tool_kit.dart';
import '../../../core/design/thalab_design.dart';

/// أدوات المساحة و GIS (تُفتح عبر QuickUtilitiesSheet.present).
/// كل نصوصها موطّنة (ar/en)؛ الأرقام والإحداثيات تبقى بصيغة عشرية
/// لاتينية كما تتوقعها برامج المساحة وGIS.
class GisTools {
  static void showUtm(BuildContext c) => QuickUtilitiesSheet.present(
        c,
        AppLocalizations.of(c).gisUtmTitle,
        const _UtmBody(),
      );

  static void showBearingDistance(BuildContext c) =>
      QuickUtilitiesSheet.present(
        c,
        AppLocalizations.of(c).gisBearingTitle,
        const _BearingBody(),
      );

  static void showPolygonArea(BuildContext c) => QuickUtilitiesSheet.present(
        c,
        AppLocalizations.of(c).gisPolygonTitle,
        const _PolygonBody(),
      );

  static void showScale(BuildContext c) => QuickUtilitiesSheet.present(
        c,
        AppLocalizations.of(c).gisScaleTitle,
        const _ScaleBody(),
      );

  static void showLeveling(BuildContext c) => QuickUtilitiesSheet.present(
        c,
        AppLocalizations.of(c).gisLevelingTitle,
        const _LevelingBody(),
      );
}

/// تحذير يُعلن لقارئ الشاشة عند ظهوره (live region) لا لون فقط.
class _WarningText extends StatelessWidget {
  final String text;
  const _WarningText(this.text);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: MoreSunny.ember,
          fontWeight: FontWeight.bold,
          height: 1.4,
        ),
      ),
    );
  }
}

/// تبديل ناعم بين التحذير والنتيجة يحترم تقليل الحركة.
class _AnimatedResult extends StatelessWidget {
  final Widget child;
  const _AnimatedResult({required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: ThalabMotion.effective(context, ThalabMotion.navItem),
      switchInCurve: ThalabMotion.enter,
      switchOutCurve: ThalabMotion.exit,
      child: child,
    );
  }
}

String _feddanText(AppLocalizations l10n, double m2) {
  final p = feddanBreakdown(m2);
  return l10n.gisFeddanParts(
    '${p.feddan}',
    '${p.qirat}',
    p.sahm.toStringAsFixed(2),
  );
}

// =========================================================================
// 1. UTM ⇄ Lat/Lon (WGS84)
// =========================================================================
class _UtmBody extends StatefulWidget {
  const _UtmBody();

  @override
  State<_UtmBody> createState() => _UtmBodyState();
}

class _UtmBodyState extends State<_UtmBody> {
  int _mode = 0;
  bool _north = true;
  final _lat = TextEditingController();
  final _lon = TextEditingController();
  final _zone = TextEditingController();
  final _east = TextEditingController();
  final _north_ = TextEditingController();

  @override
  void dispose() {
    _lat.dispose();
    _lon.dispose();
    _zone.dispose();
    _east.dispose();
    _north_.dispose();
    super.dispose();
  }

  Widget _num(TextEditingController c, String label, {String? hint}) =>
      TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        onChanged: (_) => setState(() {}),
        decoration: toolInput(context, label, hint: hint),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? warning;
    String? value;
    String? sub;
    String? copy;

    if (_mode == 0) {
      final lat = parseNum(_lat.text);
      final lon = parseNum(_lon.text);
      if (lat != null && lon != null) {
        // UTM من 80°S إلى 84°N فقط؛ القبول السابق حتى -84 كان خطأ.
        if (!isValidUtmLat(lat) || lon.abs() > 180) {
          warning = l10n.gisUtmRangeWarning;
        } else {
          final u = latLonToUtm(lat, lon);
          final zl = '${u.zone}${u.north ? 'N' : 'S'}';
          value =
              'E ${u.easting.toStringAsFixed(3)}\nN ${u.northing.toStringAsFixed(3)}';
          sub = l10n.gisZoneCentralMeridian(
            zl,
            '${(u.zone - 1) * 6 - 180 + 3}',
          );
          copy =
              '$zl ${u.easting.toStringAsFixed(3)} ${u.northing.toStringAsFixed(3)}';
        }
      }
    } else {
      final zNum = parseNum(_zone.text);
      final e = parseNum(_east.text);
      final n = parseNum(_north_.text);
      if (zNum != null && e != null && n != null) {
        if (zNum != zNum.truncateToDouble() || zNum < 1 || zNum > 60) {
          // 36.9 لا تُقتطع صامتة إلى 36.
          warning = l10n.gisZoneRangeWarning;
        } else if (e < 100000 || e > 900000) {
          warning = l10n.gisEastingWarning;
        } else if (n < 0 || n > 10000000) {
          warning = l10n.gisNorthingWarning;
        } else {
          final ll = utmToLatLon(Utm(zNum.toInt(), _north, e, n));
          value = '${ll.lat.toStringAsFixed(7)}, ${ll.lon.toStringAsFixed(7)}';
          sub = '${formatLatDms(ll.lat)}   ${formatLonDms(ll.lon)}';
          copy = value;
        }
      }
    }

    return Column(
      children: [
        ToolModeSwitch(
          labels: const ['Lat/Lon → UTM', 'UTM → Lat/Lon'],
          selected: _mode,
          onChanged: (i) => setState(() => _mode = i),
        ),
        const SizedBox(height: 14),
        if (_mode == 0) ...[
          Row(
            children: [
              Expanded(child: _num(_lat, l10n.gisLat, hint: '29.0661')),
              const SizedBox(width: 8),
              Expanded(child: _num(_lon, l10n.gisLon, hint: '31.0994')),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () {
                Haptics.selectionClick();
                _lat.text = '29.0661';
                _lon.text = '31.0994';
                setState(() {});
              },
              icon: const Icon(Icons.pin_drop_rounded, size: 16),
              label: Text(l10n.gisExampleBeniSuef),
            ),
          ),
        ] else ...[
          Row(
            children: [
              SizedBox(width: 90, child: _num(_zone, l10n.gisZone, hint: '36')),
              const SizedBox(width: 8),
              Expanded(child: _num(_east, l10n.gisEasting)),
              const SizedBox(width: 8),
              Expanded(child: _num(_north_, l10n.gisNorthing)),
            ],
          ),
          const SizedBox(height: 10),
          ToolModeSwitch(
            labels: [l10n.gisNorthHemisphere, l10n.gisSouthHemisphere],
            selected: _north ? 0 : 1,
            onChanged: (i) => setState(() => _north = i == 0),
          ),
        ],
        const SizedBox(height: 16),
        _AnimatedResult(
          child: warning != null
              ? _WarningText(warning)
              : ToolResultCard(
                  title: _mode == 0 ? l10n.gisUtmResult : l10n.gisGeoResult,
                  value: value ?? '—',
                  sub: sub,
                  copyText: copy,
                  valueSize: _mode == 0 ? 22 : 18,
                ),
        ),
        ToolHint(l10n.gisUtmHint),
      ],
    );
  }
}

// =========================================================================
// 2. المسافة والاتجاه
// =========================================================================
class _BearingBody extends StatefulWidget {
  const _BearingBody();

  @override
  State<_BearingBody> createState() => _BearingBodyState();
}

class _BearingBodyState extends State<_BearingBody> {
  int _mode = 1; // 0: جغرافي ، 1: مستوي ، 2: نقطة من سمت ومسافة
  final _a1 = TextEditingController();
  final _a2 = TextEditingController();
  final _b1 = TextEditingController();
  final _b2 = TextEditingController();

  @override
  void dispose() {
    _a1.dispose();
    _a2.dispose();
    _b1.dispose();
    _b2.dispose();
    super.dispose();
  }

  Widget _num(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        onChanged: (_) => setState(() {}),
        decoration: toolInput(context, label),
      );

  Widget _pair(
    TextEditingController x,
    String lx,
    TextEditingController y,
    String ly,
  ) =>
      Row(
        children: [
          Expanded(child: _num(x, lx)),
          const SizedBox(width: 8),
          Expanded(child: _num(y, ly)),
        ],
      );

  String _distanceText(AppLocalizations l10n, double d) => d >= 1000
      ? l10n.gisKm(fmtNum(d / 1000, decimals: 3))
      : l10n.gisM(fmtNum(d, decimals: 2));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final v1 = parseNum(_a1.text);
    final v2 = parseNum(_a2.text);
    final v3 = parseNum(_b1.text);
    final v4 = parseNum(_b2.text);
    final ready = v1 != null && v2 != null && v3 != null && v4 != null;

    String title = l10n.gisHorizontalDistance;
    String value = '—';
    String? sub;
    String? copy;
    String? warning;

    if (ready) {
      if (_mode == 0) {
        if (v1.abs() > 90 || v3.abs() > 90) {
          warning = l10n.gisLatRangeWarning;
        } else if (v2.abs() > 180 || v4.abs() > 180) {
          warning = l10n.gisLonRangeWarning;
        } else {
          final p1 = LatLon(v1, v2);
          final p2 = LatLon(v3, v4);
          // Vincenty على الإهليجي أولًا؛ هافرساين الكروي بديل معلن
          // عند عدم التقارب قرب النقطتين المتقابلتين فقط.
          final geo = vincentyInverse(p1, p2);
          if (geo != null && geo.distanceMeters == 0) {
            warning = l10n.gisSamePointWarning;
          } else if (geo != null) {
            final az = geo.forwardAzimuthDeg!;
            title = l10n.gisGeodesicDistance;
            value = _distanceText(l10n, geo.distanceMeters);
            sub =
                '${l10n.gisAzimuthLine(formatDms(az), fmtNum(az, decimals: 4))}\n${quadrantBearing(az)}\n${l10n.gisBackAzimuthLine(formatDms(geo.backAzimuthDeg!))}';
            copy = '$value | ${formatDms(az)}';
          } else {
            final d = haversineMeters(p1, p2);
            final az = initialBearingDeg(p1, p2);
            title = l10n.gisSphericalDistance;
            value = _distanceText(l10n, d);
            sub =
                '${l10n.gisAzimuthLine(formatDms(az), fmtNum(az, decimals: 4))}\n${quadrantBearing(az)}';
            copy = '$value | ${formatDms(az)}';
          }
        }
      } else if (_mode == 1) {
        final d = planarDistance(v1, v2, v3, v4);
        if (d == 0) {
          warning = l10n.gisSamePointWarning;
        } else {
          final az = planarAzimuthDeg(v1, v2, v3, v4);
          title = l10n.gisHorizontalDistance;
          value = l10n.gisM(fmtNum(d, decimals: 3));
          sub =
              '${l10n.gisAzimuthLine(formatDms(az), fmtNum(az, decimals: 4))}\n${quadrantBearing(az)}\n${l10n.gisBackAzimuthLine(formatDms(normalizeDeg(az + 180)))}';
          copy = '$value | ${formatDms(az)}';
        }
      } else {
        if (v4 < 0) {
          warning = l10n.gisNegativeDistanceWarning;
        } else {
          final r = planarForward(v1, v2, v3, v4);
          title = l10n.gisNewPoint;
          value = 'E ${r[0].toStringAsFixed(3)}\nN ${r[1].toStringAsFixed(3)}';
          copy = '${r[0].toStringAsFixed(3)} ${r[1].toStringAsFixed(3)}';
        }
      }
    }

    return Column(
      children: [
        ToolModeSwitch(
          labels: [
            l10n.gisModeGeographic,
            l10n.gisModePlanar,
            l10n.gisModeForward,
          ],
          selected: _mode,
          onChanged: (i) => setState(() {
            _mode = i;
            _a1.clear();
            _a2.clear();
            _b1.clear();
            _b2.clear();
          }),
        ),
        const SizedBox(height: 14),
        if (_mode == 0) ...[
          _pair(_a1, l10n.gisP1Lat, _a2, l10n.gisP1Lon),
          const SizedBox(height: 10),
          _pair(_b1, l10n.gisP2Lat, _b2, l10n.gisP2Lon),
        ] else if (_mode == 1) ...[
          _pair(_a1, l10n.gisP1E, _a2, l10n.gisP1N),
          const SizedBox(height: 10),
          _pair(_b1, l10n.gisP2E, _b2, l10n.gisP2N),
        ] else ...[
          _pair(_a1, l10n.gisStartE, _a2, l10n.gisStartN),
          const SizedBox(height: 10),
          _pair(_b1, l10n.gisAzimuthDecimal, _b2, l10n.gisDistanceM),
        ],
        const SizedBox(height: 16),
        _AnimatedResult(
          child: warning != null
              ? _WarningText(warning)
              : ToolResultCard(
                  title: title,
                  value: value,
                  sub: sub,
                  copyText: copy,
                  valueSize: 22,
                ),
        ),
        ToolHint(l10n.gisBearingHint),
      ],
    );
  }
}

// =========================================================================
// 3. مساحة ومحيط قطعة أرض + مشاريع محفوظة + GPS + تصدير CSV/GPX
// =========================================================================
class _PolygonBody extends StatefulWidget {
  const _PolygonBody();

  @override
  State<_PolygonBody> createState() => _PolygonBodyState();
}

class _PolygonBodyState extends State<_PolygonBody> {
  int _mode = 0; // 0: مستوي E N ، 1: جغرافي lat lon
  final _ctrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  List<GisProject> _projects = const [];
  bool _gpsBusy = false;
  String? _gpsMessage;
  bool _gpsDeniedForever = false;

  GisPointMode get _pointMode =>
      _mode == 1 ? GisPointMode.geographic : GisPointMode.planar;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProjects() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _projects = decodeGisProjects(prefs.getString(gisProjectsPrefsKey)),
    );
  }

  Future<void> _persistProjects() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(gisProjectsPrefsKey, encodeGisProjects(_projects));
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  GisProject? _currentProject({bool requireName = false}) {
    final (pts, err) = parsePolygonPointsText(_ctrl.text);
    final name = _nameCtrl.text.trim();
    if (err != null || pts.length < 3) return null;
    if (requireName && name.isEmpty) return null;
    if (_pointMode == GisPointMode.geographic &&
        pts.any((p) => !isValidLatLon(p[0], p[1]))) {
      return null;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    return GisProject(
      id: '$now',
      name: name.isEmpty ? 'thalab-gis' : name,
      mode: _pointMode,
      points: pts,
      createdAtMs: now,
    );
  }

  Future<void> _saveProject() async {
    final l10n = AppLocalizations.of(context);
    final project = _currentProject(requireName: true);
    if (project == null) {
      _toast(l10n.gisProjectNeedsNamePoints);
      return;
    }
    if (_projects.length >= gisMaxProjects) {
      _toast(l10n.gisProjectsFull);
      return;
    }
    setState(() => _projects = [project, ..._projects]);
    await _persistProjects();
    _toast(l10n.gisProjectSaved);
  }

  Future<void> _deleteProject(GisProject p) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _projects = _projects.where((e) => e.id != p.id).toList());
    await _persistProjects();
    _toast(l10n.gisProjectDeleted);
  }

  void _loadProject(GisProject p) {
    Haptics.selectionClick();
    setState(() {
      _mode = p.mode == GisPointMode.geographic ? 1 : 0;
      _nameCtrl.text = p.name;
      _ctrl.text = pointsToText(p.points, p.mode);
      _gpsMessage = null;
    });
  }

  Future<void> _export({required bool gpx}) async {
    final l10n = AppLocalizations.of(context);
    final project = _currentProject();
    if (project == null) {
      _toast(l10n.gisExportNeedsPoints);
      return;
    }
    final content = gpx ? gisProjectToGpx(project) : gisProjectToCsv(project);
    if (content == null) {
      _toast(l10n.gisGpxGeoOnly);
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/${gisExportFileName(project.name, gpx ? 'gpx' : 'csv')}',
      );
      await file.writeAsString(content, flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: gpx ? 'application/gpx+xml' : 'text/csv'),
      ], subject: project.name);
    } catch (_) {
      _toast(l10n.gisExportFailed);
    }
  }

  /// نقطة GPS حية بأمانة كاملة: خدمة مغلقة/إذن مرفوض/مرفوض نهائيًا
  /// حالات معلنة، والدقة المعلنة من الجهاز تُعرض مع النقطة وتنبيه
  /// صريح إن ضعفت — GPS الهاتف لا يصلح وحده لتثبيت حدود أرض.
  Future<void> _addGpsPoint() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _gpsBusy = true;
      _gpsMessage = null;
      _gpsDeniedForever = false;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) setState(() => _gpsMessage = l10n.gisGpsServiceOff);
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied) {
        if (mounted) setState(() => _gpsMessage = l10n.gisGpsDenied);
        return;
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() {
            _gpsMessage = l10n.gisGpsDeniedForever;
            _gpsDeniedForever = true;
          });
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      final line =
          '${pos.latitude.toStringAsFixed(7)} ${pos.longitude.toStringAsFixed(7)}';
      setState(() {
        _ctrl.text =
            _ctrl.text.trim().isEmpty ? line : '${_ctrl.text.trim()}\n$line';
        final acc = pos.accuracy.toStringAsFixed(1);
        _gpsMessage = pos.accuracy > 10
            ? l10n.gisGpsLowAccuracy(acc)
            : l10n.gisGpsAccuracy(acc);
      });
    } catch (_) {
      if (mounted) setState(() => _gpsMessage = l10n.gisGpsFailed);
    } finally {
      if (mounted) setState(() => _gpsBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (pts, errLine) = parsePolygonPointsText(_ctrl.text);
    String? warning = errLine == null ? null : l10n.gisLineInvalid('$errLine');
    PolygonStats? stats;
    var selfIntersects = false;

    if (warning == null && pts.length >= 3) {
      var planar = pts;
      if (_mode == 1) {
        if (pts.any((p) => !isValidUtmLat(p[0]) || p[1].abs() > 180)) {
          warning = l10n.gisGeoPointsWarning;
        } else {
          final zone = utmZoneForLatLon(pts.first[0], pts.first[1]);
          planar = pts.map((p) {
            final u = latLonToUtm(p[0], p[1], zone: zone);
            return [u.easting, u.northing];
          }).toList();
        }
      }
      if (warning == null) {
        stats = polygonStats(planar);
        selfIntersects = planar.length <= 500 && polygonSelfIntersects(planar);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ToolModeSwitch(
          labels: [l10n.gisModePlanarEN, l10n.gisModeGeoLatLon],
          selected: _mode,
          onChanged: (i) => setState(() => _mode = i),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _ctrl,
          minLines: 5,
          maxLines: 9,
          keyboardType: TextInputType.multiline,
          onChanged: (_) => setState(() {}),
          decoration: toolInput(
            context,
            l10n.gisBoundaryPoints,
            hint: _mode == 0
                ? '314981.5 3216800.1\n315081.5 3216800.1\n...'
                : '29.0661 31.0994\n29.0670 31.1003\n...',
          ),
        ),
        if (_mode == 1) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _gpsBusy ? null : _addGpsPoint,
            icon: _gpsBusy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded, size: 18),
            label: Text(_gpsBusy ? l10n.gisGpsBusy : l10n.gisGpsAddPoint),
          ),
          if (_gpsMessage != null) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                _gpsMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: thalabMuted(context),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
            if (_gpsDeniedForever)
              TextButton(
                onPressed: () => Geolocator.openAppSettings(),
                child: Text(l10n.gisOpenSettings),
              ),
          ],
        ],
        const SizedBox(height: 14),
        _AnimatedResult(
          child: warning != null
              ? _WarningText(warning)
              : stats == null
                  ? ToolHint(
                      l10n.gisNeedPoints(
                        '${3 - pts.length > 0 ? 3 - pts.length : 0}',
                        '${pts.length}',
                      ),
                    )
                  : Column(
                      children: [
                        ToolResultCard(
                          title: l10n.gisArea,
                          value: l10n
                              .gisAreaValue(fmtNum(stats.area, decimals: 2)),
                          sub:
                              '${_feddanText(l10n, stats.area)}\n${l10n.gisAreaSub(fmtNum(stats.area / 10000, decimals: 4), fmtNum(stats.perimeter, decimals: 2), '${pts.length}')}',
                          copyText:
                              '${l10n.gisAreaValue(fmtNum(stats.area, decimals: 2))} = ${_feddanText(l10n, stats.area)}',
                        ),
                        if (selfIntersects) ...[
                          const SizedBox(height: 8),
                          _WarningText(l10n.gisSelfIntersectWarning),
                        ],
                      ],
                    ),
        ),
        ToolHint(
          _mode == 1 ? l10n.gisPolygonHintGeo : l10n.gisPolygonHintPlanar,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _nameCtrl,
          maxLength: gisMaxProjectNameLength,
          decoration: toolInput(context, l10n.gisProjectName),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              onPressed: _saveProject,
              icon: const Icon(Icons.save_rounded, size: 18),
              label: Text(l10n.gisSaveProject),
            ),
            OutlinedButton.icon(
              onPressed: () => _export(gpx: false),
              icon: const Icon(Icons.table_view_rounded, size: 18),
              label: Text(l10n.gisExportCsv),
            ),
            OutlinedButton.icon(
              onPressed: _mode == 1 ? () => _export(gpx: true) : null,
              icon: const Icon(Icons.route_rounded, size: 18),
              label: Text(l10n.gisExportGpx),
            ),
          ],
        ),
        if (_mode == 0) ToolHint(l10n.gisGpxGeoOnly),
        const SizedBox(height: 14),
        Text(
          l10n.gisSavedProjects,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
        ),
        const SizedBox(height: 6),
        if (_projects.isEmpty)
          Text(
            l10n.gisNoProjects,
            style: TextStyle(color: thalabMuted(context), fontSize: 12),
          )
        else
          for (final p in _projects)
            Semantics(
              button: true,
              label: l10n.gisLoadProject(p.name),
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  p.mode == GisPointMode.geographic
                      ? Icons.public_rounded
                      : Icons.grid_on_rounded,
                  size: 20,
                ),
                title:
                    Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${p.points.length}'),
                onTap: () => _loadProject(p),
                trailing: IconButton(
                  tooltip: l10n.gisDeleteProject(p.name),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: MoreSunny.ember,
                    size: 20,
                  ),
                  onPressed: () => _deleteProject(p),
                ),
              ),
            ),
        ToolHint(l10n.gisProjectsBackupHint),
      ],
    );
  }
}

// =========================================================================
// 4. مقياس الرسم
// =========================================================================
class _ScaleBody extends StatefulWidget {
  const _ScaleBody();

  @override
  State<_ScaleBody> createState() => _ScaleBodyState();
}

class _ScaleBodyState extends State<_ScaleBody> {
  static const _presets = [500, 1000, 2500, 5000, 10000, 25000, 50000, 100000];
  final _scale = TextEditingController(text: '1000');
  final _mapCm = TextEditingController();
  final _groundM = TextEditingController();
  final _mapArea = TextEditingController();

  double get _n => parseNum(_scale.text) ?? 0;

  @override
  void dispose() {
    _scale.dispose();
    _mapCm.dispose();
    _groundM.dispose();
    _mapArea.dispose();
    super.dispose();
  }

  void _fromMap() {
    final v = parseNum(_mapCm.text);
    _groundM.text = (v == null || _n <= 0 || v < 0)
        ? ''
        : fmtNum(mapCmToGroundM(v, _n), decimals: 4);
    setState(() {});
  }

  void _fromGround() {
    final v = parseNum(_groundM.text);
    _mapCm.text = (v == null || _n <= 0 || v < 0)
        ? ''
        : fmtNum(groundMToMapCm(v, _n), decimals: 4);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final n = _n;
    final mapArea = parseNum(_mapArea.text);
    final hasNegative = (_scale.text.trim().isNotEmpty && n <= 0) ||
        (parseNum(_mapCm.text) ?? 0) < 0 ||
        (parseNum(_groundM.text) ?? 0) < 0 ||
        (mapArea ?? 0) < 0;
    final groundArea = (mapArea != null && n > 0 && mapArea >= 0)
        ? mapAreaCm2ToGroundM2(mapArea, n)
        : null;

    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final p in _presets)
              ChoiceChip(
                label: Text('1:$p'),
                selected: n == p.toDouble(),
                showCheckmark: false,
                selectedColor: ThalabTheme.foxOrange,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: n == p.toDouble()
                      ? ThalabTheme.onAccent
                      : Theme.of(context).colorScheme.onSurface,
                ),
                onSelected: (_) {
                  Haptics.selectionClick();
                  _scale.text = '$p';
                  _fromMap();
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _scale,
          keyboardType: TextInputType.number,
          onChanged: (_) => _fromMap(),
          decoration: toolInput(context, l10n.gisScaleDenominator),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _mapCm,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => _fromMap(),
                decoration: toolInput(
                  context,
                  l10n.gisMapLength,
                  suffix: l10n.gisCm,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Icon(
                Icons.swap_horiz_rounded,
                color: ThalabTheme.foxOrange,
              ),
            ),
            Expanded(
              child: TextField(
                controller: _groundM,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => _fromGround(),
                decoration: toolInput(
                  context,
                  l10n.gisGroundLength,
                  suffix: l10n.gisMetreSuffix,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _mapArea,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(context, l10n.gisMapArea, suffix: l10n.gisCm2),
        ),
        const SizedBox(height: 14),
        _AnimatedResult(
          child: hasNegative
              ? _WarningText(l10n.gisNegativeWarning)
              : ToolResultCard(
                  title: l10n.gisGroundArea,
                  value: groundArea == null
                      ? '—'
                      : l10n.gisAreaValue(fmtNum(groundArea, decimals: 2)),
                  sub:
                      groundArea == null ? null : _feddanText(l10n, groundArea),
                  copyText: groundArea == null
                      ? null
                      : l10n.gisAreaValue(fmtNum(groundArea, decimals: 2)),
                ),
        ),
        ToolHint(l10n.gisScaleHint),
      ],
    );
  }
}

// =========================================================================
// 5. جدول الميزانية (طريقة ارتفاع الجهاز HI + خطأ إغلاق حقيقي)
// =========================================================================
class _LevelRow {
  final name = TextEditingController();
  final bs = TextEditingController();
  final fs = TextEditingController();
  void dispose() {
    name.dispose();
    bs.dispose();
    fs.dispose();
  }
}

class _LevelingBody extends StatefulWidget {
  const _LevelingBody();

  @override
  State<_LevelingBody> createState() => _LevelingBodyState();
}

class _LevelingBodyState extends State<_LevelingBody> {
  final _bmRl = TextEditingController();
  final _closingRl = TextEditingController();
  final List<_LevelRow> _rows = [_LevelRow()..name.text = 'BM', _LevelRow()];

  @override
  void dispose() {
    _bmRl.dispose();
    _closingRl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Widget _cell(
    TextEditingController c,
    String label, {
    bool enabled = true,
    bool text = false,
  }) {
    return TextField(
      controller: c,
      enabled: enabled,
      keyboardType: text
          ? TextInputType.text
          : const TextInputType.numberWithOptions(decimal: true, signed: true),
      onChanged: (_) => setState(() {}),
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        filled: true,
        fillColor: Theme.of(context).cardColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = computeLeveling(
      bmRl: parseNum(_bmRl.text),
      rows: [
        for (final r in _rows)
          LevelRowInput(bs: parseNum(r.bs.text), fs: parseNum(r.fs.text)),
      ],
      closingRl: parseNum(_closingRl.text),
    );
    final levels = result.levels;
    final lastRl = result.lastLevel;

    final notes = <String>[
      if (result.misclosure != null)
        l10n.gisMisclosure(fmtNum(result.misclosure!, decimals: 4)),
      if (result.arithmeticDiff != null)
        result.arithmeticDiff!.abs() < 1e-6
            ? l10n.gisArithmeticCheckOk
            : l10n.gisArithmeticCheckBad(
                fmtNum(result.arithmeticDiff!, decimals: 4),
              ),
      if (result.hasIncompleteRows && lastRl != null) l10n.gisIncompleteRows,
    ];

    return Column(
      children: [
        TextField(
          controller: _bmRl,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(
            context,
            l10n.gisBmRl,
            suffix: l10n.gisMetreSuffix,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _closingRl,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(
            context,
            l10n.gisClosingRl,
            suffix: l10n.gisMetreSuffix,
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: _cell(_rows[i].name, l10n.gisPointName, text: true),
                ),
                const SizedBox(width: 6),
                Expanded(flex: 3, child: _cell(_rows[i].bs, 'BS')),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: _cell(_rows[i].fs, 'FS', enabled: i != 0),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 62,
                  child: Semantics(
                    label: levels[i] == null
                        ? '—'
                        : l10n.gisLevelValue(levels[i]!.toStringAsFixed(3)),
                    child: Text(
                      levels[i] == null ? '—' : levels[i]!.toStringAsFixed(3),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                        color: ThalabTheme.foxOrange,
                      ),
                    ),
                  ),
                ),
                if (i == 0)
                  const SizedBox(width: 48)
                else
                  SizedBox(
                    width: 48,
                    child: IconButton(
                      tooltip: l10n.gisRemoveRow,
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: MoreSunny.ember,
                        size: 18,
                      ),
                      onPressed: () {
                        setState(() {
                          _rows.removeAt(i).dispose();
                        });
                      },
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _rows.add(_LevelRow())),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.gisAddPoint),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _AnimatedResult(
          child: ToolGradientCard(
            title: l10n.gisLastLevel,
            value: lastRl == null
                ? '—'
                : l10n.gisLevelValue(lastRl.toStringAsFixed(3)),
            sub: notes.isEmpty ? l10n.gisLevelingStartHint : notes.join('\n'),
          ),
        ),
        ToolHint(l10n.gisLevelingHint),
      ],
    );
  }
}
