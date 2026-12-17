// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/design/thalab_design.dart';
import '../../../core/haptics.dart';
import '../../../core/motion.dart';
import '../../../core/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../more_corner_design.dart';
import 'qr_payload.dart' show QrWifiSecurity;
import 'qr_screen.dart';
import 'qr_reader_payload.dart';

/// ركن QR المدمج: شاشة واحدة بتبويبين — «إنشاء» (ترميز حقيقي
/// بحزمة qr) و«تحليل محتوى» (لصق محتوى رمز وتصنيفه بأمان).
///
/// حدّ الكاميرا صريح: لا حزمة كاميرا/ماسح باركود في المشروع
/// (لا mobile_scanner ولا camera ولا image_picker، وحزمة qr
/// ترميز فقط)، فتبويب التحليل لصقٌ بتسمية صادقة «تحليل محتوى»
/// لا ادعاء مسح. إضافة ماسح قرار منفصل (أذونات + حجم + جهاز).
class QrCornerScreen extends StatefulWidget {
  /// 0 = إنشاء، 1 = تحليل محتوى (لروابط عميقة من السجل).
  final int initialTab;
  const QrCornerScreen({super.key, this.initialTab = 0});

  @override
  State<QrCornerScreen> createState() => _QrCornerScreenState();
}

class _QrCornerScreenState extends State<QrCornerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 1),
  );

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      body: SafeArea(
        child: Column(
          children: [
            MoreCornerHeader(title: l10n.qrCornerTitle),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 4),
              child: AnimatedBuilder(
                animation: _tabs,
                builder: (context, _) => Row(
                  children: [
                    Expanded(
                      child: QrCornerSelectCard(
                        icon: Icons.qr_code_2_rounded,
                        label: l10n.qrTabCreate,
                        selected: _tabs.index == 0,
                        onTap: () => _tabs.animateTo(0),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: QrCornerSelectCard(
                        icon: Icons.search_rounded,
                        label: l10n.qrReaderAnalyze,
                        selected: _tabs.index == 1,
                        onTap: () => _tabs.animateTo(1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: const [QrCreateTab(), QrAnalyzeTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تبويب «تحليل محتوى»: لصق محتوى رمز وتحليله وتصنيفه بأمان.
/// قواعد الأمان: لا فتح تلقائي أبدًا (زر صريح + حوار تأكيد يعرض
/// العنوان كاملًا)، كلمة سر الواي فاي مخفية افتراضيًا (حتى في
/// عرض الخام) ولا تدخل أي مشاركة، والمخططات المحظورة وUSSD
/// بلا أزرار فتح/مشاركة/نسخ.
class QrAnalyzeTab extends StatefulWidget {
  const QrAnalyzeTab({super.key});

  @override
  State<QrAnalyzeTab> createState() => _QrAnalyzeTabState();
}

class _QrAnalyzeTabState extends State<QrAnalyzeTab> {
  final _input = TextEditingController();
  QrReadResult? _result;
  bool _showPassword = false;
  bool _showRaw = false;
  List<QrReaderHistoryEntry> _history = const [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final entries = await QrReaderHistoryStore.load();
    if (mounted) setState(() => _history = entries);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _paste(AppLocalizations l10n) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      _snack(l10n.qrReaderEmptyClipboard);
      return;
    }
    _input.text = text;
    await _analyze(l10n);
  }

  Future<void> _analyze(AppLocalizations l10n) async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    if (text.length > qrReaderMaxChars) {
      _snack(l10n.qrReaderTooLong);
      return;
    }
    final result = classifyQrContent(text);
    if (result == null) return;
    Haptics.selectionClick();
    setState(() {
      _result = result;
      _showPassword = false;
      _showRaw = false;
    });
    // المحظور لا يدخل السجل: قد يحمل سرًا (otpauth مثلًا) لا نريد
    // تخزينه لمجرد أن المستخدم لصقه للاطّلاع.
    if (result.kind != QrReadKind.blocked) {
      final entries = await QrReaderHistoryStore.record(
        QrReaderHistoryEntry.fromResult(
          result,
          DateTime.now().millisecondsSinceEpoch,
        ),
      );
      if (mounted) setState(() => _history = entries);
    }
  }

  /// فتح خارجي فقط بعد حوار يعرض العنوان كاملًا حرفيًا.
  Future<void> _confirmOpen(AppLocalizations l10n, String uri) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.qrReaderOpenConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.qrReaderOpenConfirmBody),
            const SizedBox(height: ThalabSpacing.xl),
            SelectableText(
              uri,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: ThalabType.body,
                fontWeight: ThalabType.semibold,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.qrReaderOpenConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _openConfirmed(uri);
    }
  }

  /// فتح رابط صنّفه المحلّل آمنًا وأكّده المستخدم صراحةً في الحوار.
  /// (شاشة المطوّر أغلقت مدخل الروابط الحرة بقائمة سماح؛ هذا المسار
  /// خاص بمحتوى QR الذي راجعه المستخدم بنفسه.)
  Future<void> _openConfirmed(String url) async {
    const channel = MethodChannel('com.au7md.thalab_app/audio_studio');
    var ok = false;
    try {
      ok = await channel.invokeMethod('openUserConfirmedUrl', {'url': url}) ==
          true;
    } catch (_) {
      ok = false;
    }
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) _snack(AppLocalizations.of(context).developerLinkCopied);
    }
  }

  Future<void> _copy(AppLocalizations l10n, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    Haptics.lightImpact();
    if (mounted) _snack(l10n.qrReaderCopied);
  }

  String _kindLabel(AppLocalizations l10n, QrReadKind kind) => switch (kind) {
        QrReadKind.url => l10n.qrReaderKindUrl,
        QrReadKind.wifi => l10n.qrReaderKindWifi,
        QrReadKind.contact => l10n.qrReaderKindContact,
        QrReadKind.email => l10n.qrReaderKindEmail,
        QrReadKind.phone => l10n.qrReaderKindPhone,
        QrReadKind.sms => l10n.qrReaderKindSms,
        QrReadKind.geo => l10n.qrReaderKindGeo,
        QrReadKind.text => l10n.qrReaderKindText,
        QrReadKind.blocked => l10n.qrReaderKindBlocked,
      };

  IconData _kindIcon(QrReadKind kind) => switch (kind) {
        QrReadKind.url => Icons.link_rounded,
        QrReadKind.wifi => Icons.wifi_rounded,
        QrReadKind.contact => Icons.contact_page_rounded,
        QrReadKind.email => Icons.mail_outline_rounded,
        QrReadKind.phone => Icons.call_rounded,
        QrReadKind.sms => Icons.sms_rounded,
        QrReadKind.geo => Icons.place_rounded,
        QrReadKind.text => Icons.text_fields_rounded,
        QrReadKind.blocked => Icons.block_rounded,
      };

  String _warningText(AppLocalizations l10n, QrReadWarning warning) =>
      switch (warning) {
        QrReadWarning.insecureHttp => l10n.qrReaderWarnInsecureHttp,
        QrReadWarning.ipHost => l10n.qrReaderWarnIpHost,
        QrReadWarning.punycodeHost => l10n.qrReaderWarnPunycode,
        QrReadWarning.urlCredentials => l10n.qrReaderWarnCredentials,
        QrReadWarning.urlShortener => l10n.qrReaderWarnShortener,
        QrReadWarning.wifiOpen => l10n.qrReaderWarnWifiOpen,
        QrReadWarning.wifiWep => l10n.qrReaderWarnWifiWep,
        QrReadWarning.assumedHttps => l10n.qrReaderWarnAssumedHttps,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 28),
      children: [
        FadeSlideIn(child: _intro(l10n)),
        const SizedBox(height: ThalabSpacing.xxxl),
        FadeSlideIn(
          delay: ThalabMotion.stagger,
          child: _inputSection(l10n),
        ),
        const SizedBox(height: ThalabSpacing.xxxl),
        AnimatedSwitcher(
          duration: ThalabMotion.effective(context, ThalabMotion.entrance),
          switchInCurve: ThalabMotion.enter,
          switchOutCurve: ThalabMotion.exit,
          child: _result == null
              ? const SizedBox.shrink(key: ValueKey('qr-reader-empty'))
              : _resultCard(l10n, _result!),
        ),
        const SizedBox(height: ThalabSpacing.xxxl),
        FadeSlideIn(
          delay: ThalabMotion.stagger * 2,
          child: _historySection(l10n),
        ),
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
                l10n.qrReaderHistoryPrivacy,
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

  Widget _intro(AppLocalizations l10n) {
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.qr,
        emphasized: true,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MoreCornerIcon(
            icon: Icons.qr_code_scanner_rounded,
            accent: MoreCornerColors.qr,
            size: 48,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.qrReaderIntro,
              style: TextStyle(
                fontSize: ThalabType.body,
                height: 1.6,
                color: ThalabPalette.text(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputSection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.qr,
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
          child: TextField(
            controller: _input,
            minLines: 3,
            maxLines: 6,
            style: TextStyle(
              fontSize: ThalabType.body,
              color: ThalabPalette.text(context),
            ),
            decoration: InputDecoration(
              labelText: l10n.qrReaderInputLabel,
              hintText: l10n.qrReaderInputHint,
              labelStyle: TextStyle(color: ThalabPalette.muted(context)),
              hintStyle: TextStyle(color: ThalabPalette.muted(context)),
              border: InputBorder.none,
              suffixIcon: IconButton(
                tooltip: l10n.qrReaderClearInput,
                onPressed: () => setState(() {
                  _input.clear();
                  _result = null;
                }),
                icon: const Icon(Icons.clear_rounded),
                color: ThalabPalette.muted(context),
              ),
            ),
          ),
        ),
        moreCornerGap,
        Row(
          children: [
            Expanded(
              child: QrCornerActionCard(
                icon: Icons.search_rounded,
                label: l10n.qrReaderAnalyze,
                emphasized: true,
                onTap: () => _analyze(l10n),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: QrCornerActionCard(
                icon: Icons.content_paste_rounded,
                label: l10n.qrReaderPaste,
                onTap: () => _paste(l10n),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _fieldRow(String label, String value, {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: ThalabSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.caption,
            ),
          ),
          SelectableText(
            value,
            textDirection: ltr ? TextDirection.ltr : null,
            style: const TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.medium,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(AppLocalizations l10n, QrReadResult result) {
    final blocked = result.kind == QrReadKind.blocked;
    return Container(
      key: ValueKey('qr-reader-${result.raw.hashCode}'),
      padding: const EdgeInsets.all(ThalabSpacing.xxxl),
      decoration: moreCornerCardDecoration(
        context,
        accent:
            blocked ? Theme.of(context).colorScheme.error : MoreCornerColors.qr,
        emphasized: true,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            label: l10n.qrReaderResultSemantics(
              _kindLabel(l10n, result.kind),
              result.safeTitle,
            ),
            child: Row(
              children: [
                MoreCornerIcon(
                  icon: _kindIcon(result.kind),
                  accent: blocked
                      ? Theme.of(context).colorScheme.error
                      : MoreCornerColors.qr,
                  size: 42,
                ),
                const SizedBox(width: 10),
                Text(
                  _kindLabel(l10n, result.kind),
                  style: const TextStyle(
                    fontSize: ThalabType.title,
                    fontWeight: ThalabType.bold,
                  ),
                ),
              ],
            ),
          ),
          ..._resultFields(l10n, result),
          for (final warning in result.warnings)
            Padding(
              padding: const EdgeInsets.only(top: ThalabSpacing.xl),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: ThalabIconSize.sm,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(width: ThalabSpacing.md),
                  Expanded(
                    child: Text(
                      _warningText(l10n, warning),
                      style: const TextStyle(
                        fontSize: ThalabType.body,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (blocked)
            Padding(
              padding: const EdgeInsets.only(top: ThalabSpacing.xl),
              child: Text(
                l10n.qrReaderBlockedNote(result.blockedScheme ?? ''),
                style: const TextStyle(fontSize: ThalabType.body, height: 1.6),
              ),
            ),
          const SizedBox(height: ThalabSpacing.xxl),
          _resultActions(l10n, result),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => _showRaw = !_showRaw),
              icon: Icon(
                _showRaw
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
              ),
              label: Text(
                _showRaw ? l10n.qrReaderHideRaw : l10n.qrReaderShowRaw,
              ),
            ),
          ),
          if (_showRaw)
            _fieldRow(
              l10n.qrReaderRawLabel,
              _displayRaw(result),
              ltr: true,
            ),
        ],
      ),
    );
  }

  /// الخام للعرض: كلمة سر الواي فاي مقنّعة ما لم يُظهرها
  /// المستخدم صراحة بزر العين.
  String _displayRaw(QrReadResult r) {
    final password = r.wifiPassword;
    if (r.kind != QrReadKind.wifi ||
        _showPassword ||
        password == null ||
        password.isEmpty) {
      return r.raw;
    }
    return r.raw.replaceAll(password, '••••••');
  }

  List<Widget> _resultFields(AppLocalizations l10n, QrReadResult r) {
    return switch (r.kind) {
      QrReadKind.url => [
          _fieldRow(l10n.qrReaderKindUrl, r.url ?? r.raw, ltr: true),
          if (r.host != null)
            Padding(
              padding: const EdgeInsets.only(top: ThalabSpacing.md),
              child: Text(
                l10n.qrReaderHost(r.host!),
                style: TextStyle(
                  color: ThalabPalette.muted(context),
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.semibold,
                ),
              ),
            ),
        ],
      QrReadKind.wifi => [
          _fieldRow(l10n.qrWifiSsid, r.ssid ?? ''),
          _fieldRow(
            l10n.qrWifiSecurity,
            switch (r.wifiSecurity) {
              QrWifiSecurity.wep => l10n.qrWifiWep,
              QrWifiSecurity.none => l10n.qrWifiNone,
              _ => l10n.qrWifiWpa,
            },
          ),
          if (r.wifiHidden) _fieldRow(l10n.qrWifiHidden, '✓'),
          if ((r.wifiPassword ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: ThalabSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.qrWifiPassword,
                          style: TextStyle(
                            color: ThalabPalette.muted(context),
                            fontSize: ThalabType.caption,
                          ),
                        ),
                        SelectableText(
                          _showPassword
                              ? r.wifiPassword!
                              : l10n.qrReaderWifiPasswordHidden,
                          textDirection:
                              _showPassword ? TextDirection.ltr : null,
                          style: const TextStyle(
                            fontSize: ThalabType.bodyLg,
                            fontWeight: ThalabType.medium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _showPassword
                        ? l10n.qrReaderHidePassword
                        : l10n.qrReaderShowPassword,
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: ThalabSpacing.xl),
            child: Text(
              l10n.qrReaderWifiNoAutoJoin,
              style: TextStyle(
                color: ThalabPalette.muted(context),
                fontSize: ThalabType.captionLg,
                height: 1.6,
              ),
            ),
          ),
        ],
      QrReadKind.contact => [
          _fieldRow(l10n.qrContactName, r.name ?? ''),
          if (r.org != null) _fieldRow(l10n.qrContactOrg, r.org!),
          if (r.phone != null)
            _fieldRow(l10n.qrContactPhone, r.phone!, ltr: true),
          if (r.email != null)
            _fieldRow(l10n.qrContactEmail, r.email!, ltr: true),
          if (r.url != null) _fieldRow(l10n.qrContactUrl, r.url!, ltr: true),
        ],
      QrReadKind.email => [
          _fieldRow(l10n.qrContactEmail, r.email ?? '', ltr: true),
          if (r.subject != null) _fieldRow(l10n.qrReaderSubject, r.subject!),
          if (r.body != null) _fieldRow(l10n.qrReaderBody, r.body!),
        ],
      QrReadKind.phone => [
          _fieldRow(l10n.qrContactPhone, r.phone ?? '', ltr: true),
        ],
      QrReadKind.sms => [
          _fieldRow(l10n.qrContactPhone, r.phone ?? '', ltr: true),
          if (r.body != null) _fieldRow(l10n.qrReaderBody, r.body!),
        ],
      QrReadKind.geo => [
          if (r.geoLabel != null) _fieldRow(l10n.qrReaderKindGeo, r.geoLabel!),
          _fieldRow(
            l10n.qrReaderCoordinates,
            '${r.latitude}, ${r.longitude}',
            ltr: true,
          ),
        ],
      QrReadKind.text || QrReadKind.blocked => [
          _fieldRow(l10n.qrReaderKindText, r.raw),
        ],
    };
  }

  /// نص المشاركة: كلمة سر الواي فاي لا تدخله أبدًا، والمحظور لا يُشارك.
  String? _shareText(AppLocalizations l10n, QrReadResult r) => switch (r.kind) {
        QrReadKind.wifi => l10n.qrReaderWifiShareNote(r.ssid ?? ''),
        QrReadKind.blocked => null,
        QrReadKind.url => r.url,
        QrReadKind.contact => [
            r.name,
            if (r.org != null) r.org,
            if (r.phone != null) r.phone,
            if (r.email != null) r.email,
            if (r.url != null) r.url,
          ].whereType<String>().join('\n'),
        QrReadKind.email => r.email,
        QrReadKind.phone => r.phone,
        QrReadKind.sms => r.body == null ? r.phone : '${r.phone}\n${r.body}',
        QrReadKind.geo =>
          r.geoLabel == null ? r.openUri : '${r.geoLabel}\n${r.openUri}',
        QrReadKind.text => r.raw,
      };

  Widget _resultActions(AppLocalizations l10n, QrReadResult r) {
    final openLabel = switch (r.kind) {
      QrReadKind.phone => l10n.qrReaderCall,
      QrReadKind.email => l10n.qrReaderMail,
      QrReadKind.sms => l10n.qrReaderMessage,
      QrReadKind.geo => l10n.qrReaderOpenMap,
      _ => l10n.qrReaderOpen,
    };
    final shareText = _shareText(l10n, r);
    // نسخ الخام ممنوع للواي فاي (كلمة السر) والمحظور؛ للواي فاي
    // أزرار نسخ منفصلة صريحة للاسم وكلمة السر.
    final copyText = switch (r.kind) {
      QrReadKind.wifi || QrReadKind.blocked => null,
      QrReadKind.url => r.url,
      QrReadKind.contact => shareText,
      QrReadKind.email => r.email,
      QrReadKind.phone => r.phone,
      QrReadKind.sms => shareText,
      QrReadKind.geo => '${r.latitude}, ${r.longitude}',
      QrReadKind.text => r.raw,
    };
    return Wrap(
      spacing: ThalabSpacing.xl,
      runSpacing: ThalabSpacing.xl,
      children: [
        if (r.openUri != null)
          FilledButton.icon(
            onPressed: () => _confirmOpen(l10n, r.openUri!),
            icon: const Icon(Icons.open_in_new_rounded),
            label: Text(openLabel),
          ),
        if (r.kind == QrReadKind.contact && r.phone != null)
          FilledButton.icon(
            onPressed: () => _confirmOpen(l10n, 'tel:${r.phone}'),
            icon: const Icon(Icons.call_rounded),
            label: Text(l10n.qrReaderCall),
          ),
        if (r.kind == QrReadKind.contact && r.email != null)
          OutlinedButton.icon(
            onPressed: () => _confirmOpen(l10n, 'mailto:${r.email}'),
            icon: const Icon(Icons.mail_outline_rounded),
            label: Text(l10n.qrReaderMail),
          ),
        if (r.kind == QrReadKind.wifi) ...[
          OutlinedButton.icon(
            onPressed: () => _copy(l10n, r.ssid ?? ''),
            icon: const Icon(Icons.wifi_rounded),
            label: Text(l10n.qrReaderCopySsid),
          ),
          if ((r.wifiPassword ?? '').isNotEmpty)
            OutlinedButton.icon(
              onPressed: () => _copy(l10n, r.wifiPassword!),
              icon: const Icon(Icons.key_rounded),
              label: Text(l10n.qrReaderCopyPassword),
            ),
        ],
        if (copyText != null)
          OutlinedButton.icon(
            onPressed: () => _copy(l10n, copyText),
            icon: const Icon(Icons.copy_rounded),
            label: Text(l10n.qrReaderCopy),
          ),
        if (shareText != null)
          OutlinedButton.icon(
            onPressed: () => Share.share(shareText),
            icon: const Icon(Icons.share_rounded),
            label: Text(l10n.qrReaderShare),
          ),
      ],
    );
  }

  Future<void> _clearHistory(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.qrReaderClearHistoryTitle),
        content: Text(l10n.qrReaderClearHistoryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final entries = await QrReaderHistoryStore.clear();
    if (mounted) setState(() => _history = entries);
  }

  Widget _historySection(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: MoreCornerSectionTitle(
                title: l10n.qrReaderHistoryTitle,
                icon: Icons.history_rounded,
              ),
            ),
            if (_history.isNotEmpty)
              IconButton(
                tooltip: l10n.qrReaderClearHistory,
                onPressed: () => _clearHistory(l10n),
                icon: const Icon(Icons.delete_sweep_rounded),
                color: ThalabPalette.muted(context),
              ),
          ],
        ),
        if (_history.isEmpty)
          Text(
            l10n.qrReaderHistoryEmpty,
            style: TextStyle(
              color: ThalabPalette.muted(context),
              fontSize: ThalabType.body,
              height: 1.6,
            ),
          )
        else
          for (final entry in _history)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                button: true,
                label: entry.title,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(ThalabRadius.card),
                    onTap: () {
                      _input.text = entry.raw;
                      _analyze(l10n);
                    },
                    child: Container(
                      decoration: moreCornerCardDecoration(
                        context,
                        accent: MoreCornerColors.qr,
                      ),
                      padding:
                          const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
                      child: Row(
                        children: [
                          MoreCornerIcon(
                            icon: _kindIcon(entry.kind),
                            accent: MoreCornerColors.qr,
                            size: 42,
                          ),
                          const SizedBox(width: 11),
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
                            tooltip: l10n.qrReaderDeleteEntry,
                            onPressed: () async {
                              final next = _history
                                  .where((e) => e.id != entry.id)
                                  .toList();
                              await QrReaderHistoryStore.save(next);
                              if (mounted) setState(() => _history = next);
                            },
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
            ),
      ],
    );
  }
}
