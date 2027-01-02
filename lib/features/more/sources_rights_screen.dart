// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/arabic_text.dart';
import '../../core/content_sources.dart';
import '../../core/design/thalab_design.dart';
import '../../core/fajr_pre_alarm.dart';
import '../../core/muezzin_catalog.dart';
import '../../l10n/app_localizations.dart';
import 'licenses_screen.dart';
import 'more_corner_design.dart';
import '../../core/transitions.dart';

/// شاشة «المصادر والحقوق»: تسمّي المؤذنين المدمجين ومقاطع منبّه
/// قبل الفجر الثلاثة، وتوضح إن التطبيق مجاني وغير ربحي، وتذكر
/// المؤذن الاحتياطي برخصة CC0 ونص التفسير ومصدره، ثم تفتح شاشة
/// التراخيص الكاملة للمكتبات. ويُفصح عن جلب صفحات المصحف
/// والتلاوة من خوادم خارجية عند الطلب وما يعنيه ذلك للخصوصية.
void showSourcesRights(BuildContext context) {
  Navigator.of(context)
      .push(ThalabPageRoute<void>(builder: (_) => const SourcesRightsScreen()));
}

class SourcesRightsScreen extends StatelessWidget {
  const SourcesRightsScreen({super.key});

  Future<void> _openLink(BuildContext context, String url) async {
    final l10n = AppLocalizations.of(context);
    var opened = false;
    try {
      const channel = MethodChannel('com.au7md.thalab_app/audio_studio');
      opened =
          await channel.invokeMethod('openUserConfirmedUrl', {'url': url}) ==
          true;
    } catch (e) {
      debugPrint('sources link: $e');
      opened = false;
    }
    if (opened || !context.mounted) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.sourcesLinkCopied)));
  }

  Widget _card(BuildContext context, List<Widget> children) {
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: MoreCornerColors.developer,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _body(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      fontSize: ThalabType.bodySm,
      color: ThalabPalette.muted(context),
      height: ThalabType.bodyLineHeight,
    ),
  );

  Widget _link(
    BuildContext context, {
    required String label,
    required String url,
  }) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => _openLink(context, url),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          minimumSize: const Size(0, 48),
          foregroundColor: ThalabPalette.readable(
            context,
            MoreCornerColors.developer,
          ),
        ),
        icon: const Icon(Icons.open_in_new_rounded, size: 15),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: ThalabType.bodySm,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bundled = MuezzinCatalog.bundled;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return MoreCornerScaffold(
      title: l10n.settingsSourcesRightsTitle,
      subtitle: l10n.sourcesSubtitle,
      accent: MoreCornerColors.developer,
      children: [
        MoreCornerSectionTitle(
          title: l10n.sourcesAdhanSection,
          icon: Icons.volume_up_rounded,
        ),
        _card(context, [
          _body(context, l10n.sourcesAdhanNote),
          const SizedBox(height: 10),
          _body(
            context,
            l10n.sourcesAdhanCount(_countText(context, bundled.length)),
          ),
          const SizedBox(height: 6),
          for (final entry in bundled)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 4),
              child: Text(
                '• ${entry.nameFor(arabic)} — ${entry.countryFor(arabic)}',
                style: TextStyle(
                  fontSize: ThalabType.bodySm,
                  color: ThalabPalette.text(context),
                  height: ThalabType.bodyLineHeight,
                ),
              ),
            ),
        ]),
        MoreCornerSectionTitle(
          title: l10n.notifFajrPreTitle,
          icon: Icons.alarm_rounded,
        ),
        _card(context, [
          _body(context, l10n.sourcesFajrPreNote),
          const SizedBox(height: 10),
          for (final sound in FajrPreAlarmSettings.catalog)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 4),
              child: Text(
                '• ${sound.nameFor(arabic)}',
                style: TextStyle(
                  fontSize: ThalabType.bodySm,
                  color: ThalabPalette.text(context),
                  height: ThalabType.bodyLineHeight,
                ),
              ),
            ),
        ]),
        MoreCornerSectionTitle(
          title: l10n.sourcesFallbackSection,
          icon: Icons.verified_rounded,
        ),
        _card(context, [
          _body(context, l10n.sourcesFallbackNote(kFallbackAdhanAuthor)),
          _link(
            context,
            label: l10n.sourcesFallbackLink,
            url: kFallbackAdhanSourceUrl,
          ),
        ]),
        MoreCornerSectionTitle(
          title: l10n.alarmTitle,
          icon: Icons.alarm_rounded,
        ),
        _card(context, [
          _body(context, l10n.alarmSourceNote),
          _link(
            context,
            label: l10n.sourcesFallbackLink,
            url: 'https://clipabay.com/free-ringtones',
          ),
        ]),
        MoreCornerSectionTitle(
          title: l10n.sourcesTafsirSection,
          icon: Icons.menu_book_rounded,
        ),
        _card(context, [
          _body(context, l10n.sourcesTafsirNote),
          _link(
            context,
            label: l10n.sourcesTafsirLink,
            url: kQuranComplexRightsUrl,
          ),
          _link(
            context,
            label: l10n.sourcesTafsirSourceLink,
            url: kTafsirSourcePageUrl,
          ),
        ]),
        MoreCornerSectionTitle(
          title: l10n.sourcesAudioSection,
          icon: Icons.graphic_eq_rounded,
        ),
        _card(context, [
          _body(context, l10n.sourcesAudioNote),
          const SizedBox(height: 8),
          _body(
            context,
            l10n.sourcesAudioReciter(
              arabic ? kQuranAudioReciterAr : kQuranAudioReciterEn,
            ),
          ),
          _link(
            context,
            label: l10n.sourcesAudioSourceLink,
            url: kQuranAudioSourceUrl,
          ),
          _link(
            context,
            label: l10n.sourcesAudioTermsLink,
            url: kQuranAudioTermsUrl,
          ),
          _link(
            context,
            label: '${l10n.sourcesAudioSourceLink} · MP3Quran',
            url: kMp3QuranSourceUrl,
          ),
          _link(
            context,
            label: '${l10n.sourcesAudioTermsLink} · MP3Quran',
            url: kMp3QuranRightsUrl,
          ),
          _body(
            context,
            arabic
                ? 'المجالس: 10 تسجيلات/كتالوجات (المنشاوي مرتل ومجوّد وتسجيل 1387هـ، الحصري، عبد الباسط، مصطفى إسماعيل، البنا، الطبلاوي، رفعت، الصياد). كل جلسة تعرض السور المتاحة فقط حسب API، ومصدر كل عنصر MP3Quran. شعيشع والبهتيمي والشحات أنور مستبعدون لعدم ظهورهم في الكتالوج المتحقق.'
                : 'Majlis: ten verified catalogs (Minshawi murattal, mujawwad and 1387 AH, Husary, Abdul Basit, Mustafa Ismail, Banna, Tablawi, Refaat, and Sayyad). Each session exposes only the API-listed surahs; MP3Quran is shown per item. Shusha, Bahteemi, and El-Shahat Anwar are excluded because they were absent from the verified catalog.',
          ),
          _link(
            context,
            label: '${l10n.sourcesAudioSourceLink} · MP3Quran reciter API v3',
            url: kMp3QuranRecitersApiUrl,
          ),
          _body(
            context,
            arabic
                ? 'بثوث هادئة ستة بثوث حيّة: إذاعة القرآن الكريم من القاهرة ببثها المباشر عبر RadioJar أولًا، ثم خمسة بثوث موضوعية من QuranGo (أذكار الصباح والمساء، الرقية الشرعية، تكبيرات العيد، إذاعة متنوعة)، لا تسجيلات فردية منسوبة لمنشد. لا تُعرض كلمات غير موثقة ولا يُتاح تنزيل لبث حي، ولا جداول برامج منشورة موثقة فتُعرض «بث متواصل».'
                : 'Calm streams are six live broadcasts: Quran Radio from Cairo via RadioJar first, then five thematic QuranGo streams (morning/evening athkar, ruqyah, Eid takbeers, and a Quran radio mix), not tracks attributed to individual performers. No unverified lyrics or live-stream downloads are offered, and no verified programme schedules exist, so broadcasts are shown as continuous.',
          ),
          _link(
            context,
            label: '${l10n.sourcesAudioSourceLink} · MP3Quran radios API v3',
            url: kMp3QuranRadiosApiUrl,
          ),
          _link(
            context,
            label: '${l10n.sourcesAudioSourceLink} · QuranGo Radio',
            url: kQuranGoRadioSourceUrl,
          ),
          _link(
            context,
            label: arabic
                ? 'إذاعة القرآن الكريم من القاهرة · RadioJar'
                : 'Quran Radio from Cairo · RadioJar',
            url: kCairoQuranRadioStreamUrl,
          ),
          _body(
            context,
            arabic
                ? 'صور القرّاء الثمانية الموثقة: Wikimedia Commons وفق جدول المؤلف والترخيص في docs/sources/RECITER_PHOTOS.md؛ الشاطري وبقية الأسماء الجديدة يستخدمون زخرفة/حرفًا مولّدًا داخل التطبيق.'
                : 'Eight existing reciter photos are credited and licensed in docs/sources/RECITER_PHOTOS.md. Shatri and new performers use in-app generated ornament/initial artwork.',
          ),
        ]),
        MoreCornerSectionTitle(
          title: l10n.sourcesMushafSection,
          icon: Icons.cloud_download_rounded,
        ),
        _card(context, [
          _body(context, l10n.sourcesMushafNote),
          const SizedBox(height: 8),
          _body(context, l10n.sourcesNetworkNote),
          _link(
            context,
            label: l10n.sourcesMushafLink,
            url: kMushafPagesHostUrl,
          ),
        ]),
        const SizedBox(height: 14),
        Center(
          child: OutlinedButton.icon(
            onPressed: () => showThalabLicenses(context),
            icon: const Icon(Icons.description_rounded, size: 18),
            label: Text(l10n.sourcesOpenLicenses),
          ),
        ),
      ],
    );
  }
}

/// عدد التسجيلات بأرقام عربية-هندية لما الواجهة عربية.
String _countText(BuildContext context, int value) =>
    Localizations.localeOf(context).languageCode == 'ar'
    ? easternDigits('$value')
    : '$value';
