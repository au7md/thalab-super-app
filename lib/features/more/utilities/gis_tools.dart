// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import 'geo_math.dart';
import 'quick_utilities.dart';
import 'tool_kit.dart';

/// أدوات المساحة و GIS (تُفتح عبر QuickUtilitiesSheet.present).
class GisTools {
  static void showUtm(BuildContext c) => QuickUtilitiesSheet.present(
        c,
        'UTM ⇄ إحداثيات جغرافية',
        const _UtmBody(),
      );

  static void showBearingDistance(BuildContext c) =>
      QuickUtilitiesSheet.present(
        c,
        'المسافة والاتجاه (Azimuth)',
        const _BearingBody(),
      );

  static void showPolygonArea(BuildContext c) => QuickUtilitiesSheet.present(
        c,
        'مساحة ومحيط قطعة أرض',
        const _PolygonBody(),
      );

  static void showScale(BuildContext c) =>
      QuickUtilitiesSheet.present(c, 'حاسبة مقياس الرسم', const _ScaleBody());

  static void showLeveling(BuildContext c) => QuickUtilitiesSheet.present(
        c,
        'جدول الميزانية (Leveling)',
        const _LevelingBody(),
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
    String? warning;
    String? value;
    String? sub;
    String? copy;

    if (_mode == 0) {
      final lat = parseNum(_lat.text);
      final lon = parseNum(_lon.text);
      if (lat != null && lon != null) {
        if (lat.abs() > 84 || lon.abs() > 180) {
          warning = 'UTM يغطي من 80°S إلى 84°N وخط الطول بين -180 و 180';
        } else {
          final u = latLonToUtm(lat, lon);
          final zl = '${u.zone}${u.north ? 'N' : 'S'}';
          value =
              'E ${u.easting.toStringAsFixed(3)}\nN ${u.northing.toStringAsFixed(3)}';
          sub =
              'النطاق $zl  •  خط الطول المركزي ${(u.zone - 1) * 6 - 180 + 3}°';
          copy =
              '$zl ${u.easting.toStringAsFixed(3)} ${u.northing.toStringAsFixed(3)}';
        }
      }
    } else {
      final z = int.tryParse((parseNum(_zone.text) ?? -1).toInt().toString());
      final e = parseNum(_east.text);
      final n = parseNum(_north_.text);
      if (z != null && e != null && n != null) {
        if (z < 1 || z > 60) {
          warning = 'رقم النطاق يجب أن يكون بين 1 و 60';
        } else if (e < 100000 || e > 900000) {
          warning = 'قيمة Easting غير منطقية (المعتاد بين 100000 و 900000)';
        } else {
          final ll = utmToLatLon(Utm(z, _north, e, n));
          value = '${ll.lat.toStringAsFixed(7)}, ${ll.lon.toStringAsFixed(7)}';
          sub = '${formatLatDms(ll.lat)}   ${formatLonDms(ll.lon)}';
          copy = '${ll.lat.toStringAsFixed(7)}, ${ll.lon.toStringAsFixed(7)}';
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
              Expanded(child: _num(_lat, 'خط العرض (Lat)', hint: '29.0661')),
              const SizedBox(width: 8),
              Expanded(child: _num(_lon, 'خط الطول (Lon)', hint: '31.0994')),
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
              label: const Text('مثال: بني سويف'),
            ),
          ),
        ] else ...[
          Row(
            children: [
              SizedBox(width: 90, child: _num(_zone, 'النطاق', hint: '36')),
              const SizedBox(width: 8),
              Expanded(child: _num(_east, 'Easting (م)')),
              const SizedBox(width: 8),
              Expanded(child: _num(_north_, 'Northing (م)')),
            ],
          ),
          const SizedBox(height: 10),
          ToolModeSwitch(
            labels: const ['نصف الكرة الشمالي N', 'الجنوبي S'],
            selected: _north ? 0 : 1,
            onChanged: (i) => setState(() => _north = i == 0),
          ),
        ],
        const SizedBox(height: 16),
        if (warning != null)
          Text(
            warning,
            style: const TextStyle(
              color: Colors.redAccent,
              fontWeight: FontWeight.bold,
            ),
          )
        else
          ToolResultCard(
            title: _mode == 0
                ? 'إحداثيات UTM (WGS84)'
                : 'الإحداثيات الجغرافية (WGS84)',
            value: value ?? '—',
            sub: sub,
            copyText: copy,
            valueSize: _mode == 0 ? 22 : 18,
          ),
        const ToolHint(
          'مصر تقع في النطاقات 35 و 36 (شمال) غالباً. الدقة المقابلة لـ PROJ ≈ مليمتر.',
        ),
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

  @override
  Widget build(BuildContext context) {
    final v1 = parseNum(_a1.text);
    final v2 = parseNum(_a2.text);
    final v3 = parseNum(_b1.text);
    final v4 = parseNum(_b2.text);
    final ready = v1 != null && v2 != null && v3 != null && v4 != null;

    String title = 'النتيجة';
    String value = '—';
    String? sub;
    String? copy;
    String? warning;

    if (ready) {
      if (_mode == 0) {
        if (v1.abs() > 90 || v3.abs() > 90) {
          warning = 'خط العرض يجب أن يكون بين -90 و 90';
        } else {
          final p1 = LatLon(v1, v2);
          final p2 = LatLon(v3, v4);
          final d = haversineMeters(p1, p2);
          final az = initialBearingDeg(p1, p2);
          title = 'المسافة (دائرة عظمى)';
          value = d >= 1000
              ? '${fmtNum(d / 1000, decimals: 3)} كم'
              : '${fmtNum(d, decimals: 2)} م';
          sub =
              'السمت: ${formatDms(az)}  (${fmtNum(az, decimals: 4)}°)\n${quadrantBearing(az)}';
          copy = '$value | ${formatDms(az)}';
        }
      } else if (_mode == 1) {
        final d = planarDistance(v1, v2, v3, v4);
        final az = planarAzimuthDeg(v1, v2, v3, v4);
        title = 'المسافة الأفقية';
        value = '${fmtNum(d, decimals: 3)} م';
        sub =
            'السمت: ${formatDms(az)}  (${fmtNum(az, decimals: 4)}°)\n${quadrantBearing(az)}\nالسمت العكسي: ${formatDms(normalizeDeg(az + 180))}';
        copy = '$value | ${formatDms(az)}';
      } else {
        final r = planarForward(v1, v2, v3, v4);
        title = 'إحداثيات النقطة الجديدة';
        value = 'E ${r[0].toStringAsFixed(3)}\nN ${r[1].toStringAsFixed(3)}';
        copy = '${r[0].toStringAsFixed(3)} ${r[1].toStringAsFixed(3)}';
      }
    }

    return Column(
      children: [
        ToolModeSwitch(
          labels: const ['جغرافي', 'مستوي E,N', 'نقطة من سمت'],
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
          _pair(_a1, 'النقطة 1: Lat', _a2, 'النقطة 1: Lon'),
          const SizedBox(height: 10),
          _pair(_b1, 'النقطة 2: Lat', _b2, 'النقطة 2: Lon'),
        ] else if (_mode == 1) ...[
          _pair(_a1, 'النقطة 1: E', _a2, 'النقطة 1: N'),
          const SizedBox(height: 10),
          _pair(_b1, 'النقطة 2: E', _b2, 'النقطة 2: N'),
        ] else ...[
          _pair(_a1, 'نقطة البداية: E', _a2, 'نقطة البداية: N'),
          const SizedBox(height: 10),
          _pair(_b1, 'السمت (درجات عشرية)', _b2, 'المسافة (م)'),
        ],
        const SizedBox(height: 16),
        if (warning != null)
          Text(
            warning,
            style: const TextStyle(
              color: Colors.redAccent,
              fontWeight: FontWeight.bold,
            ),
          )
        else
          ToolResultCard(
            title: title,
            value: value,
            sub: sub,
            copyText: copy,
            valueSize: 22,
          ),
        const ToolHint('السمت يُقاس من الشمال مع عقارب الساعة (0–360°).'),
      ],
    );
  }
}

// =========================================================================
// 3. مساحة ومحيط قطعة أرض من الإحداثيات
// =========================================================================
class _PolygonBody extends StatefulWidget {
  const _PolygonBody();

  @override
  State<_PolygonBody> createState() => _PolygonBodyState();
}

class _PolygonBodyState extends State<_PolygonBody> {
  int _mode = 0; // 0: مستوي E N ، 1: جغرافي lat lon
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// يرجع (نقاط، رسالة خطأ).
  (List<List<double>>, String?) _parse() {
    final pts = <List<double>>[];
    final lines = _ctrl.text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      List<String> parts;
      if (line.contains(';')) {
        parts = line.split(';');
      } else if (!line.contains(RegExp(r'\s')) && line.contains(',')) {
        parts = line.split(',');
      } else {
        parts = line.split(RegExp(r'\s+'));
      }
      parts = parts.where((p) => p.trim().isNotEmpty).toList();
      final x = parts.isNotEmpty ? parseNum(parts[0]) : null;
      final y = parts.length >= 2 ? parseNum(parts[1]) : null;
      if (parts.length != 2 || x == null || y == null) {
        return (pts, 'السطر ${i + 1} غير صالح: اكتب رقمين في كل سطر');
      }
      pts.add([x, y]);
    }
    if (pts.length > 1 &&
        pts.first[0] == pts.last[0] &&
        pts.first[1] == pts.last[1]) {
      pts.removeLast();
    }
    return (pts, null);
  }

  @override
  Widget build(BuildContext context) {
    final (pts, err) = _parse();
    String? warning = err;
    PolygonStats? stats;

    if (warning == null && pts.length >= 3) {
      var planar = pts;
      if (_mode == 1) {
        if (pts.any((p) => p[0].abs() > 84 || p[1].abs() > 180)) {
          warning = 'في الوضع الجغرافي اكتب: Lat Lon لكل سطر';
        } else {
          final zone = utmZoneForLon(pts.first[1]);
          planar = pts.map((p) {
            final u = latLonToUtm(p[0], p[1], zone: zone);
            return [u.easting, u.northing];
          }).toList();
        }
      }
      if (warning == null) stats = polygonStats(planar);
    }

    return Column(
      children: [
        ToolModeSwitch(
          labels: const ['مستوي (E N بالمتر)', 'جغرافي (Lat Lon)'],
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
            'نقاط الحدود بالترتيب (نقطة في كل سطر)',
            hint: _mode == 0
                ? '314981.5 3216800.1\n315081.5 3216800.1\n...'
                : '29.0661 31.0994\n29.0670 31.1003\n...',
          ),
        ),
        const SizedBox(height: 14),
        if (warning != null)
          Text(
            warning,
            style: const TextStyle(
              color: Colors.redAccent,
              fontWeight: FontWeight.bold,
            ),
          )
        else if (stats == null)
          ToolHint(
            'أدخل ${3 - pts.length > 0 ? 3 - pts.length : 0} نقاط على الأقل لحساب المساحة (الآن: ${pts.length}).',
          )
        else ...[
          ToolResultCard(
            title: 'المساحة',
            value: '${fmtNum(stats.area, decimals: 2)} م²',
            sub:
                '${feddanBreakdown(stats.area)}\nهكتار: ${fmtNum(stats.area / 10000, decimals: 4)}  •  المحيط: ${fmtNum(stats.perimeter, decimals: 2)} م  •  ${pts.length} نقطة',
            copyText:
                '${fmtNum(stats.area, decimals: 2)} م² = ${feddanBreakdown(stats.area)}',
          ),
        ],
        ToolHint(
          _mode == 1
              ? 'تُحسب المساحة بعد الإسقاط إلى UTM تلقائياً (نطاق أول نقطة).'
              : 'لا تكرّر النقطة الأولى في النهاية؛ المضلع يُغلق تلقائياً.',
        ),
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
    _groundM.text =
        (v == null || _n <= 0) ? '' : fmtNum(v * _n / 100, decimals: 4);
    setState(() {});
  }

  void _fromGround() {
    final v = parseNum(_groundM.text);
    _mapCm.text =
        (v == null || _n <= 0) ? '' : fmtNum(v * 100 / _n, decimals: 4);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final n = _n;
    final mapArea = parseNum(_mapArea.text);
    final groundArea =
        (mapArea != null && n > 0) ? mapArea * n * n / 10000 : null;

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
                      ? Colors.white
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
          decoration: toolInput(context, 'مقام المقياس (1 : ؟)'),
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
                  'الطول على الخريطة',
                  suffix: 'سم',
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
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
                  'الطول على الطبيعة',
                  suffix: 'م',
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
          decoration: toolInput(context, 'مساحة على الخريطة', suffix: 'سم²'),
        ),
        const SizedBox(height: 14),
        ToolResultCard(
          title: 'المساحة على الطبيعة',
          value: groundArea == null
              ? '—'
              : '${fmtNum(groundArea, decimals: 2)} م²',
          sub: groundArea == null ? null : '${feddanBreakdown(groundArea)}',
          copyText: groundArea == null
              ? null
              : '${fmtNum(groundArea, decimals: 2)} م²',
        ),
        const ToolHint(
          'الطول: سم الخريطة × المقام ÷ 100 = متر. المساحة تتضاعف بمربع المقام.',
        ),
      ],
    );
  }
}

// =========================================================================
// 5. جدول الميزانية (طريقة ارتفاع الجهاز HI)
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
  final List<_LevelRow> _rows = [_LevelRow()..name.text = 'BM', _LevelRow()];

  @override
  void dispose() {
    _bmRl.dispose();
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
    final rl0 = parseNum(_bmRl.text);
    final bs0 = parseNum(_rows.first.bs.text);

    // الحساب بطريقة ارتفاع الجهاز
    final levels = List<double?>.filled(_rows.length, null);
    double sumBs = 0;
    double sumFs = 0;
    double? lastRl;
    double? hi;
    if (rl0 != null && bs0 != null) {
      levels[0] = rl0;
      hi = rl0 + bs0;
      sumBs += bs0;
      lastRl = rl0;
      for (var i = 1; i < _rows.length; i++) {
        final fs = parseNum(_rows[i].fs.text);
        final bs = parseNum(_rows[i].bs.text);
        if (fs == null || hi == null) continue;
        final rl = hi - fs;
        levels[i] = rl;
        sumFs += fs;
        lastRl = rl;
        if (bs != null) {
          hi = rl + bs;
          sumBs += bs;
        }
      }
    }

    String? check;
    if (rl0 != null && lastRl != null && _rows.length > 1) {
      final diff = (sumBs - sumFs) - (lastRl - rl0);
      check = diff.abs() < 1e-6
          ? 'التحقق ✓  ΣBS − ΣFS = آخر منسوب − أول منسوب'
          : 'خطأ حسابي: فرق ${fmtNum(diff, decimals: 4)} (راجع الأرصاد)';
    }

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
            'منسوب النقطة المعلومة BM (RL)',
            suffix: 'م',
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
                  child: _cell(_rows[i].name, 'النقطة', text: true),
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
                if (i == 0)
                  const SizedBox(width: 40)
                else
                  SizedBox(
                    width: 40,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.redAccent,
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
                label: const Text('إضافة نقطة'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ToolGradientCard(
          title: 'منسوب آخر نقطة',
          value: lastRl == null ? '—' : '${lastRl.toStringAsFixed(3)} م',
          sub: check ?? 'أدخل منسوب BM وقراءة BS ثم قراءات FS للنقاط',
        ),
        const ToolHint(
          'BS = قراءة خلفية، FS = قراءة أمامية. اكتب BS في صف نقطة التحويل (Change Point) لتغيير موضع الجهاز.',
        ),
      ],
    );
  }
}
