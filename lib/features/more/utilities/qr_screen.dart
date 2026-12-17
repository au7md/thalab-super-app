import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import '../../media/media_events.dart';
import 'qr_payload.dart';
import 'tool_kit.dart';

/// ألوان رمز آمنة للمسح: كلها غامقة جدًا على الخلفية البيضاء الثابتة
/// (تباين عالٍ)، فلا يستطيع المستخدم صنع رمز جميل لا يُقرأ.
const List<Color> qrForegroundColors = [
  Color(0xFF191714), // أسود
  Color(0xFF1B2A4A), // كحلي
  Color(0xFF1E4634), // أخضر غامق
  Color(0xFF5C3317), // بني
  Color(0xFF3B1F5E), // بنفسجي غامق
];

/// منطقة الهدوء حول الرمز (بالوحدات) — المواصفة تطلب 4، وبدونها
/// تتعثر كاميرات كثيرة خصوصًا عند الطباعة.
const int qrQuietZoneModules = 4;

/// يرسم وحدات الرمز على [canvas] داخل مربع [size] مع منطقة الهدوء.
/// مشترك بين المعاينة وتصدير PNG حتى يتطابق ما يراه المستخدم مع
/// ما يُحفظ ويُشارك حرفيًا.
void paintQrModules(
  Canvas canvas,
  Size size,
  QrImage image, {
  required Color foreground,
  required bool rounded,
}) {
  canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
  final total = image.moduleCount + qrQuietZoneModules * 2;
  final module = size.width / total;
  final paint = Paint()..color = foreground;
  for (var row = 0; row < image.moduleCount; row++) {
    for (var col = 0; col < image.moduleCount; col++) {
      if (!image.isDark(row, col)) continue;
      final rect = Rect.fromLTWH(
        (col + qrQuietZoneModules) * module,
        (row + qrQuietZoneModules) * module,
        // تداخل بسيط يمنع خطوطًا بيضاء شعرية بين الوحدات عند التصغير.
        module + 0.5,
        module + 0.5,
      );
      if (rounded) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(module * 0.32)),
          paint,
        );
      } else {
        canvas.drawRect(rect, paint);
      }
    }
  }
}

class QrCodePainter extends CustomPainter {
  final QrImage image;
  final Color foreground;
  final bool rounded;

  const QrCodePainter({
    required this.image,
    required this.foreground,
    required this.rounded,
  });

  @override
  void paint(Canvas canvas, Size size) => paintQrModules(
        canvas,
        size,
        image,
        foreground: foreground,
        rounded: rounded,
      );

  @override
  bool shouldRepaint(QrCodePainter old) =>
      old.image != image ||
      old.foreground != foreground ||
      old.rounded != rounded;
}

/// يصدّر الرمز PNG مربعًا بحجم [sizePx] (للمشاركة والحفظ في المعرض).
Future<Uint8List?> renderQrPng({
  required String payload,
  required QrErrorLevel level,
  required Color foreground,
  required bool rounded,
  required int sizePx,
}) async {
  final image = tryBuildQrImage(payload, level);
  if (image == null) return null;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, sizePx.toDouble(), sizePx.toDouble()),
  );
  paintQrModules(
    canvas,
    Size(sizePx.toDouble(), sizePx.toDouble()),
    image,
    foreground: foreground,
    rounded: rounded,
  );
  final picture = recorder.endRecording();
  final rendered = await picture.toImage(sizePx, sizePx);
  picture.dispose();
  final data = await rendered.toByteData(format: ui.ImageByteFormat.png);
  rendered.dispose();
  if (data == null) return null;
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// كارت إجراء مستقل في ركن QR (مشاركة/حفظ/تحليل/لصق): أيقونة
/// موحدة وعنوان، بلغة اللوحة الحية، ويخفت وهو معطّل.
class QrCornerActionCard extends StatelessWidget {
  const QrCornerActionCard({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(ThalabRadius.card),
            onTap: onTap == null
                ? null
                : () {
                    Haptics.selectionClick();
                    onTap!();
                  },
            child: Container(
              decoration: moreCornerCardDecoration(
                context,
                accent: MoreCornerColors.qr,
                emphasized: emphasized,
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  MoreCornerIcon(
                    icon: icon,
                    accent: MoreCornerColors.qr,
                    size: 40,
                  ),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: ThalabType.body,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// كارت اختيار مستقل (نوع الرمز/تبويب الركن): المختار مميز
/// بإطار لون الركن، بلا شرائح مزدحمة.
class QrCornerSelectCard extends StatelessWidget {
  const QrCornerSelectCard({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(ThalabRadius.card),
          onTap: () {
            Haptics.selectionClick();
            onTap();
          },
          child: Container(
            decoration: moreCornerCardDecoration(
              context,
              accent: MoreCornerColors.qr,
              emphasized: selected,
            ),
            padding: const EdgeInsetsDirectional.fromSTEB(12, 11, 12, 11),
            child: Row(
              children: [
                MoreCornerIcon(
                  icon: icon,
                  accent: MoreCornerColors.qr,
                  size: 40,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ThalabType.body,
                      fontWeight:
                          selected ? ThalabType.heavy : ThalabType.semibold,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: 19,
                    color: moreCornerReadable(context, MoreCornerColors.qr),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// تبويب «إنشاء» في ركن QR (انظر qr_corner_screen.dart): قوالب
/// نص/رابط/واي فاي/جهة اتصال، ترميز QR حقيقي بحزمة qr، معاينة
/// حية، تخصيص آمن للمسح، مشاركة/حفظ PNG، وسجل ومفضلة على
/// الجهاز فقط. الإنشاء محلي بالكامل — لا شبكة.
class QrCreateTab extends StatefulWidget {
  const QrCreateTab({super.key});

  @override
  State<QrCreateTab> createState() => _QrCreateTabState();
}

class _QrCreateTabState extends State<QrCreateTab> {
  final _text = TextEditingController();
  final _url = TextEditingController();
  final _ssid = TextEditingController();
  final _wifiPassword = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _org = TextEditingController();
  final _contactUrl = TextEditingController();

  QrKind _kind = QrKind.text;
  QrWifiSecurity _security = QrWifiSecurity.wpa;
  bool _hidden = false;
  bool _showWifiPassword = false;
  QrErrorLevel _level = QrErrorLevel.medium;
  bool _rounded = false;
  int _colorIndex = 0;
  int _exportSize = 1024;
  bool _busy = false;
  List<QrHistoryEntry> _history = const [];

  List<TextEditingController> get _controllers => [
        _text,
        _url,
        _ssid,
        _wifiPassword,
        _name,
        _phone,
        _email,
        _org,
        _contactUrl,
      ];

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      c.addListener(_onInput);
    }
    _loadHistory();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.removeListener(_onInput);
      c.dispose();
    }
    super.dispose();
  }

  void _onInput() {
    if (mounted) setState(() {});
  }

  Future<void> _loadHistory() async {
    final entries = await QrHistoryStore.load();
    if (mounted) setState(() => _history = entries);
  }

  QrPayloadResult get _result => switch (_kind) {
        QrKind.text => buildTextPayload(_text.text),
        QrKind.url => buildUrlPayload(_url.text),
        QrKind.wifi => buildWifiPayload(
            ssid: _ssid.text,
            password: _wifiPassword.text,
            security: _security,
            hidden: _hidden,
          ),
        QrKind.contact => buildContactPayload(
            name: _name.text,
            phone: _phone.text,
            email: _email.text,
            org: _org.text,
            url: _contactUrl.text,
          ),
      };

  bool get _hasInput => switch (_kind) {
        QrKind.text => _text.text.trim().isNotEmpty,
        QrKind.url => _url.text.trim().isNotEmpty,
        QrKind.wifi =>
          _ssid.text.trim().isNotEmpty || _wifiPassword.text.isNotEmpty,
        QrKind.contact =>
          _controllers.skip(4).any((c) => c.text.trim().isNotEmpty),
      };

  String _errorText(AppLocalizations l10n, QrPayloadError error) =>
      switch (error) {
        QrPayloadError.empty => l10n.qrErrorEmpty,
        QrPayloadError.invalidUrl => l10n.qrErrorInvalidUrl,
        QrPayloadError.missingSsid => l10n.qrErrorMissingSsid,
        QrPayloadError.missingWifiPassword => l10n.qrErrorMissingWifiPassword,
        QrPayloadError.missingContactName => l10n.qrErrorMissingContactName,
        QrPayloadError.invalidEmail => l10n.qrErrorInvalidEmail,
        QrPayloadError.tooLong => l10n.qrErrorTooLong,
      };

  String _kindLabel(AppLocalizations l10n, QrKind kind) => switch (kind) {
        QrKind.text => l10n.qrKindText,
        QrKind.url => l10n.qrKindUrl,
        QrKind.wifi => l10n.qrKindWifi,
        QrKind.contact => l10n.qrKindContact,
      };

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  QrHistoryEntry? _currentEntry({bool favorite = false}) {
    final payload = _result.payload;
    if (payload == null) return null;
    return QrHistoryEntry(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      kind: _kind,
      title: qrDefaultTitle(_kind, payload),
      payload: payload,
      favorite: favorite,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool get _currentIsFavorite {
    final payload = _result.payload;
    if (payload == null) return false;
    return _history.any(
      (e) => e.kind == _kind && e.payload == payload && e.favorite,
    );
  }

  Future<void> _record({bool favorite = false}) async {
    final entry = _currentEntry(favorite: favorite);
    if (entry == null) return;
    final next = await QrHistoryStore.record(entry);
    if (mounted) setState(() => _history = next);
  }

  Future<Uint8List?> _png() {
    final payload = _result.payload;
    if (payload == null) return Future.value(null);
    return renderQrPng(
      payload: payload,
      level: _level,
      foreground: qrForegroundColors[_colorIndex],
      rounded: _rounded,
      sizePx: _exportSize,
    );
  }

  Future<void> _shareImage(AppLocalizations l10n) async {
    if (_busy) return;
    Haptics.lightImpact();
    setState(() => _busy = true);
    try {
      final bytes = await _png();
      if (bytes == null) throw StateError('qr render failed');
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/thalab_qr_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      await _record();
      // العنوان فقط كنص مرافق — لا الحمولة، فقد تحمل كلمة سر واي فاي.
      final entry = _currentEntry();
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: entry?.title,
      );
    } catch (e) {
      debugPrint('qr share failed: $e');
      _snack(l10n.qrShareFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveImage(AppLocalizations l10n) async {
    if (_busy) return;
    Haptics.lightImpact();
    setState(() => _busy = true);
    try {
      final permission = await PhotoManager.requestPermissionExtend();
      if (!permission.isAuth && !permission.hasAccess) {
        _snack(l10n.qrSaveFailed);
        return;
      }
      final bytes = await _png();
      if (bytes == null) throw StateError('qr render failed');
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final saved = await PhotoManager.editor.saveImage(
        bytes,
        filename: 'Thalab_QR_$stamp.png',
        title: 'Thalab_QR_$stamp.png',
        relativePath: 'Pictures/Thalab',
      );
      MediaEvents.savedAsset(saved);
      await _record();
      _snack(l10n.qrSavedToGallery);
    } catch (e) {
      debugPrint('qr save failed: $e');
      _snack(l10n.qrSaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyPayload(AppLocalizations l10n) async {
    final payload = _result.payload;
    if (payload == null) return;
    Haptics.selectionClick();
    await Clipboard.setData(ClipboardData(text: payload));
    _snack(l10n.qrCopied);
  }

  Future<void> _toggleFavorite() async {
    Haptics.selectionClick();
    final payload = _result.payload;
    if (payload == null) return;
    if (_currentIsFavorite) {
      final next = _history
          .map(
            (e) => e.kind == _kind && e.payload == payload
                ? e.copyWith(favorite: false)
                : e,
          )
          .toList();
      await QrHistoryStore.save(next);
      if (mounted) setState(() => _history = next);
    } else {
      await _record(favorite: true);
    }
  }

  void _reuse(QrHistoryEntry entry) {
    Haptics.selectionClick();
    setState(() {
      _kind = entry.kind;
      switch (entry.kind) {
        case QrKind.text:
          _text.text = entry.payload;
        case QrKind.url:
          _url.text = entry.payload;
        case QrKind.wifi:
          final parsed = parseWifiPayload(entry.payload);
          if (parsed != null) {
            _ssid.text = parsed.ssid;
            _wifiPassword.text = parsed.password;
            _security = parsed.security;
            _hidden = parsed.hidden;
          }
        case QrKind.contact:
          final parsed = parseContactPayload(entry.payload);
          if (parsed != null) {
            _name.text = parsed.name;
            _phone.text = parsed.phone;
            _email.text = parsed.email;
            _org.text = parsed.org;
            _contactUrl.text = parsed.url;
          }
      }
    });
  }

  Future<void> _deleteEntry(QrHistoryEntry entry) async {
    final next = _history.where((e) => e.id != entry.id).toList();
    await QrHistoryStore.save(next);
    if (mounted) setState(() => _history = next);
  }

  Future<void> _toggleEntryFavorite(QrHistoryEntry entry) async {
    final next = _history
        .map(
          (e) => e.id == entry.id ? e.copyWith(favorite: !e.favorite) : e,
        )
        .toList();
    await QrHistoryStore.save(next);
    if (mounted) setState(() => _history = next);
  }

  Future<void> _clearHistory(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.qrClearHistoryTitle),
        content: Text(l10n.qrClearHistoryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await QrHistoryStore.clear();
    if (mounted) setState(() => _history = const []);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = _result;
    final payload = result.payload;
    final image = payload == null ? null : tryBuildQrImage(payload, _level);
    final tooDense = payload != null && image == null;
    final canAct = image != null && !_busy;

    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 28),
      children: [
        FadeSlideIn(child: _kindSelector(l10n)),
        const SizedBox(height: ThalabSpacing.xxxl),
        FadeSlideIn(
          delay: ThalabMotion.stagger,
          child: _fields(l10n),
        ),
        const SizedBox(height: ThalabSpacing.xxxl),
        FadeSlideIn(
          delay: ThalabMotion.stagger * 2,
          child: _preview(l10n, image, payload),
        ),
        if (_hasInput && (result.error != null || tooDense)) ...[
          const SizedBox(height: ThalabSpacing.xl),
          Semantics(
            liveRegion: true,
            child: Text(
              _errorText(
                l10n,
                tooDense ? QrPayloadError.tooLong : result.error!,
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: ThalabType.body,
                fontWeight: ThalabType.medium,
              ),
            ),
          ),
        ],
        if (payload != null) ...[
          const SizedBox(height: ThalabSpacing.md),
          Text(
            l10n.qrCharsCount('${payload.length}'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.caption,
            ),
          ),
        ],
        const SizedBox(height: ThalabSpacing.xxxl),
        FadeSlideIn(
          delay: ThalabMotion.stagger * 3,
          child: _actions(l10n, canAct),
        ),
        const SizedBox(height: ThalabSpacing.xxxl),
        _styleSection(l10n),
        const SizedBox(height: ThalabSpacing.xxxl),
        _historySection(l10n),
        const SizedBox(height: ThalabSpacing.xxxl),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: ThalabIconSize.sm,
              color: ThalabPalette.muted(context),
            ),
            const SizedBox(width: ThalabSpacing.md),
            Expanded(
              child: Text(
                '${l10n.qrLocalNote}\n${l10n.qrHistoryPrivacy}',
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: ThalabType.captionLg,
                  height: 1.6,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _kindSelector(AppLocalizations l10n) {
    final kinds = <(QrKind, IconData)>[
      (QrKind.text, Icons.text_fields_rounded),
      (QrKind.url, Icons.link_rounded),
      (QrKind.wifi, Icons.wifi_rounded),
      (QrKind.contact, Icons.contact_page_rounded),
    ];
    return Column(
      children: [
        for (var row = 0; row < 2; row++) ...[
          if (row > 0) moreCornerGap,
          Row(
            children: [
              for (var col = 0; col < 2; col++) ...[
                if (col > 0) const SizedBox(width: 12),
                Expanded(
                  child: QrCornerSelectCard(
                    icon: kinds[row * 2 + col].$2,
                    label: _kindLabel(l10n, kinds[row * 2 + col].$1),
                    selected: _kind == kinds[row * 2 + col].$1,
                    onTap: () =>
                        setState(() => _kind = kinds[row * 2 + col].$1),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffixIcon,
    int maxLines = 1,
    TextDirection? textDirection,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpacing.xl),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        maxLines: obscure ? 1 : maxLines,
        textDirection: textDirection,
        decoration: toolInput(context, label, hint: hint).copyWith(
          suffixIcon: suffixIcon,
          filled: true,
          fillColor: ThalabPalette.card(context),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: ThalabPalette.border(context)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: ThalabPalette.border(context)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: moreCornerReadable(context, MoreCornerColors.qr),
              width: 1.6,
            ),
          ),
        ),
      ),
    );
  }

  Widget _fields(AppLocalizations l10n) {
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.qr,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
      child: switch (_kind) {
        QrKind.text => _field(
            _text,
            l10n.qrTextLabel,
            hint: l10n.qrTextHint,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
          ),
        QrKind.url => _field(
            _url,
            l10n.qrUrlLabel,
            hint: l10n.qrUrlHint,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
          ),
        QrKind.wifi => Column(
            children: [
              _field(_ssid, l10n.qrWifiSsid),
              if (_security != QrWifiSecurity.none)
                _field(
                  _wifiPassword,
                  l10n.qrWifiPassword,
                  obscure: !_showWifiPassword,
                  suffixIcon: IconButton(
                    tooltip: _showWifiPassword
                        ? l10n.commonClose
                        : l10n.qrWifiPassword,
                    icon: Icon(
                      _showWifiPassword
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                    ),
                    onPressed: () =>
                        setState(() => _showWifiPassword = !_showWifiPassword),
                  ),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l10n.qrWifiSecurity,
                  style: const TextStyle(
                    fontSize: ThalabType.body,
                    fontWeight: ThalabType.semibold,
                  ),
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.md,
                children: [
                  ChoiceChip(
                    label: Text(l10n.qrWifiWpa),
                    selected: _security == QrWifiSecurity.wpa,
                    onSelected: (_) =>
                        setState(() => _security = QrWifiSecurity.wpa),
                  ),
                  ChoiceChip(
                    label: Text(l10n.qrWifiWep),
                    selected: _security == QrWifiSecurity.wep,
                    onSelected: (_) =>
                        setState(() => _security = QrWifiSecurity.wep),
                  ),
                  ChoiceChip(
                    label: Text(l10n.qrWifiNone),
                    selected: _security == QrWifiSecurity.none,
                    onSelected: (_) =>
                        setState(() => _security = QrWifiSecurity.none),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: ThalabSpacing.xl),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.qrWifiHidden,
                            style: TextStyle(
                              fontSize: ThalabType.body,
                              fontWeight: ThalabType.semibold,
                              color: ThalabPalette.text(context),
                            ),
                          ),
                          Text(
                            l10n.qrWifiHiddenSub,
                            style: TextStyle(
                              fontSize: ThalabType.bodySm,
                              color: ThalabPalette.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _hidden,
                      activeThumbColor:
                          moreCornerReadable(context, MoreCornerColors.qr),
                      onChanged: (v) => setState(() => _hidden = v),
                    ),
                  ],
                ),
              ),
            ],
          ),
        QrKind.contact => Column(
            children: [
              _field(_name, l10n.qrContactName),
              _field(
                _phone,
                l10n.qrContactPhone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
              ),
              _field(
                _email,
                l10n.qrContactEmail,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
              ),
              _field(_org, l10n.qrContactOrg),
              _field(
                _contactUrl,
                l10n.qrContactUrl,
                hint: l10n.qrUrlHint,
                keyboardType: TextInputType.url,
                textDirection: TextDirection.ltr,
              ),
            ],
          ),
      },
    );
  }

  Widget _preview(AppLocalizations l10n, QrImage? image, String? payload) {
    final duration = ThalabMotion.effective(context, ThalabMotion.entrance);
    return Center(
      child: Container(
        width: 264,
        height: 264,
        padding: const EdgeInsets.all(ThalabSpacing.xl),
        decoration: moreCornerCardDecoration(
          context,
          accent: MoreCornerColors.qr,
          emphasized: image != null,
        ),
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: ThalabMotion.enter,
          switchOutCurve: ThalabMotion.exit,
          child: image == null
              ? Column(
                  key: const ValueKey('qr-empty'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.qr_code_2_rounded,
                      size: 72,
                      color: ThalabPalette.muted(context),
                    ),
                    const SizedBox(height: ThalabSpacing.xl),
                    Text(
                      l10n.qrPreviewEmpty,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ThalabPalette.muted(context),
                        fontSize: ThalabType.body,
                        height: 1.6,
                      ),
                    ),
                  ],
                )
              : Semantics(
                  key:
                      ValueKey('qr-${payload.hashCode}-$_colorIndex-$_rounded'),
                  label: l10n.qrPreviewSemantics(
                    qrDefaultTitle(_kind, payload!),
                  ),
                  image: true,
                  child: ClipRRect(
                    borderRadius: ThalabRadius.mdAll,
                    child: CustomPaint(
                      size: const Size.square(240),
                      painter: QrCodePainter(
                        image: image,
                        foreground: qrForegroundColors[_colorIndex],
                        rounded: _rounded,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _actions(AppLocalizations l10n, bool canAct) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: QrCornerActionCard(
                icon: Icons.share_rounded,
                label: l10n.qrShareImage,
                emphasized: true,
                onTap: canAct ? () => _shareImage(l10n) : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: QrCornerActionCard(
                icon: Icons.photo_library_rounded,
                label: l10n.qrSaveImage,
                onTap: canAct ? () => _saveImage(l10n) : null,
              ),
            ),
          ],
        ),
        moreCornerGap,
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.qr,
          ),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: l10n.qrCopyPayload,
                onPressed: canAct ? () => _copyPayload(l10n) : null,
                icon: const Icon(Icons.copy_rounded),
                color: moreCornerReadable(context, MoreCornerColors.qr),
              ),
              IconButton(
                tooltip: l10n.qrSaveToHistory,
                onPressed: canAct
                    ? () async {
                        Haptics.selectionClick();
                        await _record();
                        _snack(l10n.qrSavedToHistory);
                      }
                    : null,
                icon: const Icon(Icons.bookmark_add_rounded),
                color: moreCornerReadable(context, MoreCornerColors.qr),
              ),
              IconButton(
                tooltip:
                    _currentIsFavorite ? l10n.qrUnfavorite : l10n.qrFavorite,
                onPressed: canAct ? _toggleFavorite : null,
                icon: Icon(
                  _currentIsFavorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                ),
                color: moreCornerReadable(context, MoreCornerColors.qr),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title, {Widget? trailing}) {
    return Row(
      children: [
        Expanded(
          child: MoreCornerSectionTitle(title: title),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _styleSection(AppLocalizations l10n) {
    final colorNames = [
      l10n.qrColorBlack,
      l10n.qrColorNavy,
      l10n.qrColorGreen,
      l10n.qrColorBrown,
      l10n.qrColorPurple,
    ];
    final levelLabels = {
      QrErrorLevel.low: l10n.qrLevelLow,
      QrErrorLevel.medium: l10n.qrLevelMedium,
      QrErrorLevel.quartile: l10n.qrLevelQuartile,
      QrErrorLevel.high: l10n.qrLevelHigh,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(l10n.qrStyleTitle),
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.qr,
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.qrModuleSquare)),
                  ButtonSegment(value: true, label: Text(l10n.qrModuleRounded)),
                ],
                selected: {_rounded},
                onSelectionChanged: (s) => setState(() => _rounded = s.first),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              Text(
                l10n.qrColorLabel,
                style: const TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.semibold,
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.xl,
                children: [
                  for (var i = 0; i < qrForegroundColors.length; i++)
                    PressableScale(
                      semanticLabel: colorNames[i],
                      onTap: () {
                        Haptics.selectionClick();
                        setState(() => _colorIndex = i);
                      },
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: qrForegroundColors[i],
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _colorIndex == i
                                ? moreCornerReadable(
                                    context, MoreCornerColors.qr)
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: _colorIndex == i
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: ThalabIconSize.sm,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                l10n.qrStyleHint,
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: ThalabType.captionLg,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              Text(
                l10n.qrErrorLevelLabel,
                style: const TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.semibold,
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.md,
                children: [
                  for (final level in QrErrorLevel.values)
                    ChoiceChip(
                      label: Text(levelLabels[level]!),
                      selected: _level == level,
                      onSelected: (_) => setState(() => _level = level),
                    ),
                ],
              ),
              const SizedBox(height: ThalabSpacing.md),
              Text(
                l10n.qrLevelHint,
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: ThalabType.captionLg,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: ThalabSpacing.xxxl),
              Text(
                l10n.qrExportSize,
                style: const TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.semibold,
                ),
              ),
              const SizedBox(height: ThalabSpacing.md),
              Wrap(
                spacing: ThalabSpacing.md,
                children: [
                  for (final size in const [1024, 2048])
                    ChoiceChip(
                      label: Text('$size×$size'),
                      selected: _exportSize == size,
                      onSelected: (_) => setState(() => _exportSize = size),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _historySection(AppLocalizations l10n) {
    final favorites = _history.where((e) => e.favorite).toList();
    final rest = _history.where((e) => !e.favorite).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          l10n.qrHistoryTitle,
          trailing: _history.isEmpty
              ? null
              : TextButton.icon(
                  onPressed: () => _clearHistory(l10n),
                  icon: const Icon(Icons.delete_sweep_rounded),
                  label: Text(l10n.qrClearHistory),
                ),
        ),
        const SizedBox(height: ThalabSpacing.xl),
        if (_history.isEmpty)
          Text(
            l10n.qrHistoryEmpty,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.body,
              height: 1.6,
            ),
          ),
        if (favorites.isNotEmpty) ...[
          Text(
            l10n.qrFavoritesTitle,
            style: const TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.semibold,
            ),
          ),
          const SizedBox(height: ThalabSpacing.md),
          for (final entry in favorites) _historyTile(l10n, entry),
          const SizedBox(height: ThalabSpacing.xl),
        ],
        for (final entry in rest) _historyTile(l10n, entry),
      ],
    );
  }

  Widget _historyTile(AppLocalizations l10n, QrHistoryEntry entry) {
    final image = tryBuildQrImage(entry.payload, QrErrorLevel.medium);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        label: entry.title,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(ThalabRadius.card),
            onTap: () => _reuse(entry),
            child: Container(
              decoration: moreCornerCardDecoration(
                context,
                accent: MoreCornerColors.qr,
                emphasized: entry.favorite,
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ThalabPalette.border(context),
                      ),
                    ),
                    child: image == null
                        ? const Icon(
                            Icons.qr_code_2_rounded,
                            color: Colors.black54,
                          )
                        : CustomPaint(
                            painter: QrCodePainter(
                              image: image,
                              foreground: qrForegroundColors.first,
                              rounded: false,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: ThalabType.bodyLg,
                            fontWeight: ThalabType.heavy,
                            color: ThalabPalette.text(context),
                          ),
                        ),
                        Text(
                          _kindLabel(l10n, entry.kind),
                          style: TextStyle(
                            fontSize: ThalabType.bodySm,
                            color: ThalabPalette.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip:
                        entry.favorite ? l10n.qrUnfavorite : l10n.qrFavorite,
                    onPressed: () => _toggleEntryFavorite(entry),
                    icon: Icon(
                      entry.favorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                    ),
                    color: moreCornerReadable(context, MoreCornerColors.qr),
                  ),
                  IconButton(
                    tooltip: l10n.qrDeleteEntry,
                    onPressed: () => _deleteEntry(entry),
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: ThalabPalette.muted(context),
                  ),
                  const MoreCornerArrow(accent: MoreCornerColors.qr),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
