// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/labelled_switch.dart';

import 'package:flutter/services.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_info.dart';
import '../../core/app_routes.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/haptics.dart';
import '../../core/transitions.dart';
import '../../core/update_checker.dart';
import '../../l10n/app_localizations.dart';
import 'developer_sheet.dart';
import 'licenses_screen.dart';
import 'more_corner_design.dart';
import 'sources_rights_screen.dart';
import 'system/report_problem.dart';
import 'system/update_banner.dart';

/// حول التطبيق المعتمد (2026-12-26): هوية خضراء واحدة، بطل
/// بالثعلب المحتفل والإصدار الحقيقي، وصفوف مجمّعة في بطاقات
/// لكل قسم من أقسامه — المطوّر والمشاركة والمصادر والتراخيص،
/// ثم الإبلاغ والسجل، ثم فحص التحديث. كل صف يفتح شاشته
/// الأصلية نفسها بلا نسخ حالة ولا وجهة مكررة.
const Color _aboutAccent = MoreCornerColors.developer;

/// رابط التحميل الرسمي الوحيد الذي تشاركه الشاشة ويرمّزه QR.
const String kThalabSiteUrl = 'https://au7md.github.io/thalab/';

/// سياسة الخصوصية الرسمية المنشورة.
const String kThalabPrivacyUrl = 'https://au7md.github.io/thalab/privacy/';

void showAboutApp(BuildContext context) {
  Navigator.of(context)
      .push(ThalabPageRoute<void>(builder: (_) => const AboutAppScreen()));
}

void showShareApp(BuildContext context) {
  Navigator.of(context)
      .push(ThalabPageRoute<void>(builder: (_) => const ShareAppScreen()));
}

void showUpdatePrivacy(BuildContext context) {
  Navigator.of(context)
      .push(ThalabPageRoute<void>(builder: (_) => const UpdatePrivacyScreen()));
}

class AboutAppScreen extends StatelessWidget {
  const AboutAppScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.moreHubAboutTitle,
      subtitle: l10n.moreHubAboutSub,
      accent: _aboutAccent,
      children: [
        _AboutHero(
          title: l10n.appTitle,
          body: l10n.aboutHeroBody,
          pill: l10n.aboutVersionPill(AppInfo.display),
        ),
        const SizedBox(height: 14),
        _AboutRowGroup(
          rows: [
            _AboutRow(
              key: const ValueKey('about-developer'),
              icon: Icons.eco_rounded,
              color: const Color(0xFF4A9A5C),
              title: l10n.settingsAboutDeveloperTitle,
              subtitle: l10n.aboutDeveloperSub,
              onTap: () => showDeveloperSheet(context),
            ),
            _AboutRow(
              key: const ValueKey('about-share'),
              icon: Icons.ios_share_rounded,
              color: const Color(0xFF4A90C4),
              title: l10n.settingsShareAppTitle,
              subtitle: l10n.aboutShareSub,
              onTap: () => showShareApp(context),
            ),
            _AboutRow(
              key: const ValueKey('about-sources'),
              icon: Icons.menu_book_rounded,
              color: const Color(0xFFC98A2D),
              title: l10n.settingsSourcesRightsTitle,
              subtitle: l10n.aboutSourcesSub,
              onTap: () => showSourcesRights(context),
            ),
            _AboutRow(
              key: const ValueKey('about-licenses'),
              icon: Icons.balance_rounded,
              color: const Color(0xFF7A5FA8),
              title: l10n.settingsLicensesTitle,
              subtitle: l10n.aboutLicensesSub,
              onTap: () => showThalabLicenses(context),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _AboutRowGroup(
          rows: [
            _AboutRow(
              key: const ValueKey('about-report'),
              icon: Icons.mail_outline_rounded,
              color: const Color(0xFFC45A4A),
              title: l10n.settingsReportTitle,
              subtitle: l10n.aboutReportSub,
              onTap: () => showReportProblemSheet(context),
            ),
            _AboutRow(
              key: const ValueKey('about-error-log'),
              icon: Icons.bug_report_rounded,
              color: const Color(0xFF5B8C4A),
              title: l10n.settingsErrorLogTitle,
              subtitle: l10n.aboutErrorLogSub,
              onTap: () => AppRoutes.push(context, AppRoute.errorLog),
            ),
            _AboutRow(
              key: const ValueKey('about-update'),
              icon: Icons.system_update_rounded,
              color: const Color(0xFF4A90C4),
              title: l10n.aboutUpdateTitle,
              subtitle: l10n.aboutUpdateSub,
              onTap: () => showUpdatePrivacy(context),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(
            l10n.aboutFooter,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ThalabType.captionLg,
              fontWeight: ThalabType.semibold,
              color: ThalabPalette.muted(context),
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

/// بطل أخضر بالثعلب المحتفل الشفاف وعنوان ونص وكبسولة إصدار.
class _AboutHero extends StatelessWidget {
  const _AboutHero({required this.title, required this.body, this.pill});

  final String title;
  final String body;
  final String? pill;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: moreCornerCardDecoration(
        context,
        accent: _aboutAccent,
        emphasized: true,
      ),
      child: Column(
        children: [
          ExcludeSemantics(
            child: MoreCalmFloat(
              pulse: true,
              child: Image.asset(
                'assets/images/onboarding/fox_celebrate.webp',
                width: 92,
                height: 92,
                fit: BoxFit.contain,
                cacheWidth: (92 * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 512),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: ThalabPalette.text(context),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ThalabType.body,
              color: ThalabPalette.muted(context),
              height: ThalabType.bodyLineHeight,
            ),
          ),
          if (pill != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: moreCornerReadable(context, _aboutAccent),
                borderRadius: ThalabRadius.pillAll,
              ),
              child: Text(
                pill!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: ThalabType.bodySm,
                  fontWeight: ThalabType.heavy,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// بطاقة واحدة تجمع صفوفًا بفواصل خفيفة كما في التصور.
class _AboutRowGroup extends StatelessWidget {
  const _AboutRowGroup({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: moreCornerCardDecoration(context, accent: _aboutAccent),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: ThalabPalette.border(context)),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          MoreCornerIcon(icon: icon, accent: color, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: ThalabType.bold,
                    color: ThalabPalette.text(context),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: ThalabType.captionLg,
                    fontWeight: ThalabType.medium,
                    color: ThalabPalette.muted(context),
                    height: ThalabType.captionLineHeight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          trailing ??
              (onTap == null
                  ? const SizedBox.shrink()
                  : Icon(
                      // chevron_right ينعكس تلقائيًا في RTL (matchTextDirection)؛
                      // التبديل اليدوي كان يقلبه مرتين فيشير للخلف في العربية.
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: ThalabPalette.muted(context),
                    )),
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: '$title · $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            Haptics.selectionClick();
            onTap!();
          },
          child: content,
        ),
      ),
    );
  }
}

/// شارك التطبيق: بطل أخضر، رمز QR حقيقي لرابط التحميل الرسمي
/// يُولَّد محليًا ويُمسح بالكاميرا، ومشاركة نظام أو نسخ الرابط —
/// لا إرسال تلقائي لأي مكان.
class ShareAppScreen extends StatelessWidget {
  const ShareAppScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.settingsShareAppTitle,
      subtitle: l10n.shareAppSubtitle,
      accent: _aboutAccent,
      children: [
        _AboutHero(title: l10n.appTitle, body: l10n.shareHeroBody),
        const SizedBox(height: 14),
        Container(
          decoration: moreCornerCardDecoration(context, accent: _aboutAccent),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            children: [
              Semantics(
                image: true,
                label: kThalabSiteUrl,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    // أبيض دائمًا: تباين المسح لا يتبع الوضع الليلي.
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: ThalabPalette.border(context)),
                  ),
                  child: CustomPaint(
                    size: const Size.square(168),
                    painter: _QrPainter(kThalabSiteUrl),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'au7md.github.io/thalab',
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: ThalabType.body,
                  fontWeight: ThalabType.heavy,
                  color: moreCornerReadable(context, _aboutAccent),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.shareQrCaption,
                style: TextStyle(
                  fontSize: ThalabType.captionLg,
                  color: ThalabPalette.muted(context),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const ValueKey('share-app-now'),
          style: FilledButton.styleFrom(
            backgroundColor: moreCornerReadable(context, _aboutAccent),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: () {
            Haptics.selectionClick();
            Share.share(
              l10n.moreHubShareText,
              subject: l10n.moreHubShareSubject,
            );
          },
          icon: const Icon(Icons.ios_share_rounded, size: 19),
          label: Text(l10n.shareNow),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const ValueKey('share-app-copy'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: () async {
            await Clipboard.setData(const ClipboardData(text: kThalabSiteUrl));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(l10n.commonCopied)));
          },
          icon: const Icon(Icons.link_rounded, size: 19),
          label: Text(l10n.shareCopyLink),
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(
            l10n.shareFooter,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: ThalabType.captionLg,
              fontWeight: ThalabType.semibold,
              color: ThalabPalette.muted(context),
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

/// رسم وحدات QR الحقيقية من حزمة qr مع منطقة هدوء حولها.
class _QrPainter extends CustomPainter {
  _QrPainter(String data)
    : _image = QrImage(
        QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
      );

  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    const quiet = 2;
    final modules = _image.moduleCount + quiet * 2;
    final cell = size.width / modules;
    final paint = Paint()..color = const Color(0xFF123524);
    for (var row = 0; row < _image.moduleCount; row++) {
      for (var col = 0; col < _image.moduleCount; col++) {
        if (!_image.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            (col + quiet) * cell,
            (row + quiet) * cell,
            cell + 0.5,
            cell + 0.5,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) => false;
}

/// التحديث والخصوصية: حالة الفحص الحقيقية بلا ادعاء، فحص يدوي،
/// ومفتاح الفحص التلقائي الشهري (نفس تفضيل الإعدادات)، ثم
/// الخصوصية: السياسة الرسمية وحقائق بلا حساب/بلا إعلانات
/// وبيانات على الجهاز.
class UpdatePrivacyScreen extends StatefulWidget {
  const UpdatePrivacyScreen({super.key});

  @override
  State<UpdatePrivacyScreen> createState() => _UpdatePrivacyScreenState();
}

class _UpdatePrivacyScreenState extends State<UpdatePrivacyScreen> {
  bool _enabled = true;
  UpdateCheckResult? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final enabled = await UpdateChecker.isEnabled();
    if (!mounted) return;
    setState(() => _enabled = enabled);
    // فحص غير قسري: يحترم الإيقاف واستحقاق الشهر، فيعرض
    // الحالة المحفوظة بصدق بلا طلب شبكة زائد.
    final result = await UpdateChecker.check();
    if (mounted) setState(() => _result = result);
  }

  Future<void> _checkNow() async {
    setState(
      () => _result = const UpdateCheckResult(UpdateCheckState.checking),
    );
    final result = await UpdateChecker.check(force: true);
    if (mounted) setState(() => _result = result);
  }

  Future<void> _setEnabled(bool v) async {
    await UpdateChecker.setEnabled(v);
    if (!mounted) return;
    setState(() => _enabled = v);
    if (v) {
      final result = await UpdateChecker.check();
      if (mounted) setState(() => _result = result);
    } else {
      setState(
        () => _result = const UpdateCheckResult(UpdateCheckState.disabled),
      );
    }
  }

  String _heroTitle(AppLocalizations l10n) => switch (_result?.state) {
    UpdateCheckState.available => l10n.updateAvailableTitle(
      _result!.version ?? '',
    ),
    UpdateCheckState.error => l10n.updateError,
    UpdateCheckState.disabled => l10n.updateDisabled,
    UpdateCheckState.checking => l10n.updateChecking,
    UpdateCheckState.upToDate => l10n.updateUpToDate(AppInfo.version),
    null => l10n.updateChecking,
  };

  Future<void> _openPrivacy() async {
    final l10n = AppLocalizations.of(context);
    var opened = false;
    try {
      const channel = MethodChannel('com.au7md.thalab_app/audio_studio');
      opened =
          await channel.invokeMethod('openUserConfirmedUrl', {
            'url': kThalabPrivacyUrl,
          }) ==
          true;
    } catch (e) {
      ErrorLog.instance.record(
        'about: open privacy policy failed',
        StackTrace.current,
        kind: 'tools',
        where: 'about:open-privacy',
        errorType: '${e.runtimeType}',
      );
      opened = false;
    }
    if (opened || !mounted) return;
    await Clipboard.setData(const ClipboardData(text: kThalabPrivacyUrl));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.sourcesLinkCopied)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final checking = _result?.state == UpdateCheckState.checking;
    return MoreCornerScaffold(
      title: l10n.updatePrivacyTitle,
      subtitle: l10n.updatePrivacySubtitle,
      accent: _aboutAccent,
      children: [
        _AboutHero(
          title: _heroTitle(l10n),
          body: l10n.updateHeroSub(AppInfo.display),
        ),
        if (_result != null &&
            _result!.state == UpdateCheckState.available) ...[
          const SizedBox(height: 12),
          UpdateBanner.status(
            state: _result!.state,
            version: _result!.version,
            onRetry: _checkNow,
            onDismiss: () async {
              final version = _result!.version;
              if (version != null) await UpdateChecker.dismiss(version);
              if (mounted) setState(() => _result = null);
            },
          ),
        ],
        const SizedBox(height: 14),
        _AboutRowGroup(
          rows: [
            _AboutRow(
              key: const ValueKey('update-check-now'),
              icon: Icons.system_update_rounded,
              color: const Color(0xFF4A90C4),
              title: l10n.updateCheckNow,
              subtitle: l10n.updateManualSub,
              onTap: checking ? null : _checkNow,
              trailing: checking
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    )
                  : null,
            ),
            _AboutRow(
              icon: Icons.schedule_rounded,
              color: const Color(0xFF4A90C4),
              title: l10n.updateAutoTitle,
              subtitle: l10n.updateAutoSub,
              trailing: LabelledSwitch(
                key: const ValueKey('update-auto-switch'),
                label: l10n.updateAutoTitle,
                value: _enabled,
                onChanged: (v) {
                  Haptics.selectionClick();
                  _setEnabled(v);
                },
              ),
            ),
          ],
        ),
        MoreCornerSectionTitle(
          title: l10n.aboutPrivacySection,
          icon: Icons.shield_rounded,
        ),
        _AboutRowGroup(
          rows: [
            _AboutRow(
              key: const ValueKey('about-privacy-policy'),
              icon: Icons.lock_outline_rounded,
              color: const Color(0xFF4A9A5C),
              title: l10n.privacyPolicyTitle,
              subtitle: l10n.privacyPolicySub,
              onTap: _openPrivacy,
            ),
            _AboutRow(
              icon: Icons.block_rounded,
              color: const Color(0xFFC45A4A),
              title: l10n.privacyNoAccountTitle,
              subtitle: l10n.privacyNoAccountSub,
            ),
            _AboutRow(
              icon: Icons.inventory_2_rounded,
              color: const Color(0xFF7A5FA8),
              title: l10n.privacyOnDeviceTitle,
              subtitle: l10n.privacyOnDeviceSub,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(
            'au7md.github.io/thalab',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: ThalabType.captionLg,
              fontWeight: ThalabType.semibold,
              color: ThalabPalette.muted(context),
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
