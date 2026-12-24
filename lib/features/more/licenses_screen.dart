// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/app_info.dart';
import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/locale_controller.dart';
import '../../l10n/app_localizations.dart';
import 'more_corner_design.dart';
import '../../core/transitions.dart';

bool _registered = false;

/// يسجّل إسناد المحتوى غير الحزمي (التطبيق نفسه، رسوم الثعلب،
/// خطوط، نص قرآن، صور مصحف، تسجيلات، أذكار) مرة واحدة، عشان
/// يظهر جنب تراخيص الحزم اللي Flutter بيجمعها تلقائيًا من
/// الحزم نفسها. كل إدخال هنا موثّق في تدقيق الاعتماديات
/// والتراخيص أو في الكود نفسه؛ ما فيش إسناد أو رخصة مخترعة.
void registerThalabLicenses() {
  if (_registered) return;
  _registered = true;
  // LicenseRegistry يسجّل مرة واحدة في عمر العملية، فالنصوص بلغة
  // الواجهة وقت أول فتح؛ تغيير اللغة بعدها لا يعيد التسجيل.
  final l10n = lookupAppLocalizations(LocaleController.instance.locale.value);

  // الخطوط المحزومة: نص OFL الكامل من الملفات المرافقة للخطوط نفسها.
  final fonts = <String, String>{
    l10n.licensesFontAmiri: 'assets/google_fonts/OFL-Amiri.txt',
    l10n.licensesFontAmiriQuran: 'assets/google_fonts/OFL-AmiriQuran.txt',
    l10n.licensesFontReadex: 'assets/google_fonts/OFL-ReadexPro.txt',
    // Cairo وAlexandria خطان محزومان في التطبيق نفسه، ونص OFL المرافق
    // لهما في assets/fonts؛ إغفالهما كان نقصًا في الإسناد.
    l10n.licensesFontCairo: 'assets/fonts/OFL-Cairo.txt',
    l10n.licensesFontAlexandria: 'assets/fonts/OFL-Alexandria.txt',
  };
  LicenseRegistry.addLicense(() async* {
    for (final font in fonts.entries) {
      yield LicenseEntryWithLineBreaks([
        font.key,
      ], await rootBundle.loadString(font.value));
    }
  });

  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      l10n.licensesAppTitle,
    ], l10n.licensesAppBody);
    yield LicenseEntryWithLineBreaks([
      l10n.licensesFoxTitle,
    ], l10n.licensesFoxBody);
    // نص الآيات وبيانات السور/الصفحات/الأجزاء: محزومة داخل التطبيق عبر
    // حزمة quran 1.3.3 (رخصتها MIT وتظهر تلقائيًا ضمن تراخيص الحزم).
    // الحزمة نفسها لا توثّق مصدر النص الأصلي، فلا ننسبه لطبعة بعينها؛
    // التفاصيل والتحقق في docs/QURAN_SOURCE.md.
    yield LicenseEntryWithLineBreaks([
      l10n.licensesQuranTextTitle,
    ], l10n.licensesQuranTextBody);
    yield LicenseEntryWithLineBreaks([
      l10n.licensesMushafImagesTitle,
    ], l10n.licensesMushafImagesBody);
    yield LicenseEntryWithLineBreaks([
      l10n.licensesAdhanTitle,
    ], l10n.licensesAdhanBody);
    yield LicenseEntryWithLineBreaks([
      l10n.licensesAdhkarTitle,
    ], l10n.licensesAdhkarBody);
  });
}

/// أسماء إدخالات المحتوى والأصول اليدوية بترتيب عرضها، بلغة
/// الواجهة الحالية (تطابق أسماء التسجيل وقت أول فتح).
List<String> _manualEntryNames(AppLocalizations l10n) => [
  l10n.licensesAppTitle,
  l10n.licensesFoxTitle,
  l10n.licensesQuranTextTitle,
  l10n.licensesMushafImagesTitle,
  l10n.licensesAdhanTitle,
  l10n.licensesAdhkarTitle,
  l10n.licensesFontAmiri,
  l10n.licensesFontAmiriQuran,
  l10n.licensesFontReadex,
  l10n.licensesFontCairo,
  l10n.licensesFontAlexandria,
];

/// شاشة «التراخيص والإسناد» المنظمة: مقدمة صادقة، ثم المحتوى
/// والأصول، ثم كل مكتبة مفتوحة المصدر بنص رخصتها كما نشرته
/// الحزمة نفسها (من LicenseRegistry) مرتبة أبجديًا — لا نقص
/// ولا ادعاء، وكل إدخال يفتح نصه الكامل.
void showThalabLicenses(BuildContext context) {
  registerThalabLicenses();
  Navigator.of(
    context,
  ).push(ThalabPageRoute<void>(builder: (_) => const ThalabLicensesScreen()));
}

class ThalabLicensesScreen extends StatefulWidget {
  const ThalabLicensesScreen({super.key});

  @override
  State<ThalabLicensesScreen> createState() => _ThalabLicensesScreenState();
}

class _ThalabLicensesScreenState extends State<ThalabLicensesScreen> {
  late final Future<List<LicenseEntry>> _entries = LicenseRegistry.licenses
      .toList();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.developerLicenses,
      subtitle: l10n.licensesLegalese,
      children: [
        Container(
          decoration: moreCornerCardDecoration(
            context,
            accent: MoreCornerColors.settings,
            emphasized: true,
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Image.asset(
                  foxTransparentAsset,
                  width: 44,
                  height: 44,
                  cacheWidth: (44 * MediaQuery.devicePixelRatioOf(context))
                      .ceil()
                      .clamp(1, 512),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${l10n.appTitle} · ${AppInfo.display}',
                      style: TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.licensesIntro,
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        color: ThalabPalette.muted(context),
                        height: ThalabType.bodyLineHeight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        MoreCornerSectionTitle(
          title: l10n.licensesManualSection,
          icon: Icons.inventory_2_rounded,
        ),
        FutureBuilder<List<LicenseEntry>>(
          future: _entries,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final entries = snapshot.data!;
            final manualNames = _manualEntryNames(l10n);
            LicenseEntry? entryFor(String name) {
              for (final e in entries) {
                if (e.packages.contains(name)) return e;
              }
              return null;
            }

            final manual = [
              for (final name in manualNames)
                if (entryFor(name) != null) (name, entryFor(name)!),
            ];
            final manualSet = manualNames.toSet();
            // حزمة قد تحمل أكثر من نص ترخيص: تُجمع كلها تحت
            // اسمها فلا ينقص أي نص.
            final packages = <String, List<LicenseEntry>>{};
            for (final e in entries) {
              for (final name in e.packages) {
                if (!manualSet.contains(name)) {
                  packages.putIfAbsent(name, () => []).add(e);
                }
              }
            }
            final packageNames = packages.keys.toList()..sort();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (name, entry) in manual) ...[
                  _LicenseTile(name: name, entries: [entry]),
                  moreCornerGap,
                ],
                MoreCornerSectionTitle(
                  title: l10n.licensesPackagesSection,
                  icon: Icons.code_rounded,
                ),
                for (final name in packageNames) ...[
                  _LicenseTile(name: name, entries: packages[name]!),
                  moreCornerGap,
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// إدخال ترخيص واحد: الاسم ظاهرًا ونصه الكامل عند الفتح،
/// فقراته كما سجّلتها الحزمة/الإسناد حرفيًا.
class _LicenseTile extends StatelessWidget {
  const _LicenseTile({required this.name, required this.entries});

  final String name;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.settings,
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsetsDirectional.fromSTEB(16, 4, 12, 4),
          childrenPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
          iconColor: ThalabPalette.readable(context, MoreCornerColors.settings),
          title: Text(
            name,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.heavy,
              color: ThalabPalette.text(context),
              height: 1.4,
            ),
          ),
          children: [
            for (final paragraph in entries.expand((e) => e.paragraphs))
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: paragraph.indent * 12.0,
                  bottom: 8,
                ),
                child: SelectableText(
                  paragraph.text,
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    color: ThalabPalette.muted(context),
                    height: ThalabType.bodyLineHeight,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
