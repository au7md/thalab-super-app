// تبويبا «بثوث هادئة» و«المزيد» في قسم التلاوات، ولوحة
// القسم ودائرة صورة الشيخ وصف السورة الموحد. ترتيب
// التبويبات: القرآن، بثوث هادئة، المزيد (المفضلة
// والتنزيلات والمصادر). النوادر لم تعد تبويبًا: تلاوات كل
// شيخ داخل فهرسه في تبويب القرآن.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:quran/quran.dart' as quran;

import 'recitations_catalog.dart';
import 'recitations_controller.dart';

typedef CatalogPlayCallback = void Function(AudioCatalogItem item);
typedef RecitationPlayCallback = void Function(RecitationItem item);

/// لوحة قسم التلاوات المعتمدة: زمردي عميق وذهبي خافت،
/// فوق خلفية التطبيق نفسها فاتحًا وليليًا (شفافة)،
/// وبطاقات بيضاء/ليلية هادئة منهما.
abstract final class RecitationsPalette {
  static const emerald = Color(0xFF1F5E5B);
  static const emeraldSoft = Color(0xFFE6F0EF);
  static const gold = Color(0xFFC5A059);
  static const goldSoft = Color(0xFFF8F3E8);
  static const ink = Color(0xFF1E2A2A);
  static const inkMuted = Color(0xFF647474);

  /// خلفية القسم هي خلفية التطبيق (تدرّج MaterialApp.builder)
  /// في الفاتح والليلي معًا، فلا لون خاص يفصله عن بقية التطبيق.
  static Color bg(BuildContext context) => Colors.transparent;

  static Color card(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF1B2422)
      : Colors.white;

  static Color soft(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF22302D)
      : emeraldSoft;

  static Color goldSoftOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF2E2A1E)
      : goldSoft;

  static Color text(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFEAF1EF)
      : ink;

  static Color muted(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF9FB3AE)
      : inkMuted;

  static Color border(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.05);

  /// الزمردي كمقدمة (نص/أيقونة/مؤشر) فوق أسطح القسم: الخام
  /// فوق البطاقة الداكنة 2.13:1 فقط، فليلًا درجته الفاتحة
  /// المستعملة أصلًا في بطاقة البث (9.05:1 فوق البطاقة).
  /// الملءات تبقى [emerald] لأن الأبيض فوقه 7.47:1.
  static Color emeraldOn(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF8FD0C2)
      : emerald;

  /// الذهبي كمقدمة فوق الذهبي الخفيف: الخام فاتحًا 2.22:1،
  /// ففاتحًا درجة أغمق (5.49:1) وليلًا الخام كما هو (5.83:1).
  static Color goldOn(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? gold
      : const Color(0xFF7A5E24);
}

bool recitationsIsArabic(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'ar';

String catalogTitle(BuildContext context, AudioCatalogItem item) {
  if (item.surah != null) {
    return recitationsIsArabic(context)
        ? quran.getSurahNameArabic(item.surah!)
        : quran.getSurahName(item.surah!);
  }
  return recitationsIsArabic(context) ? item.title : item.titleEn ?? item.title;
}

/// صورة الشيخ دائرة مظبوطة داخلها كما في المحاكاة:
/// قصّ دائري كامل، إطار أبيض وحلقة ذهبية، وبديل حرفي
/// متدرج إن لم توجد صورة موثقة.
class CircleArtwork extends StatelessWidget {
  final String title;
  final String? asset;
  final double size;
  final Color? color;

  const CircleArtwork({
    super.key,
    required this.title,
    this.asset,
    this.size = 46,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final base = color ?? RecitationsPalette.emerald;
    Widget letter() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [base, Color.lerp(base, Colors.black, 0.35)!],
        ),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        title.characters.first,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: size * 0.4,
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size >= 90 ? 3 : 2),
        boxShadow: [
          BoxShadow(
            color: RecitationsPalette.gold.withValues(alpha: 0.55),
            blurRadius: 0,
            spreadRadius: size >= 90 ? 2 : 1.5,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: size * 0.14,
            offset: Offset(0, size * 0.05),
          ),
        ],
      ),
      child: ClipOval(
        child: asset == null
            ? letter()
            : Image.asset(
                asset!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                // الأصل ٣٨٤×٣٨٤ ويُعرض أصغر غالبًا: فكّ بحجم العرض.
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 384),
                errorBuilder: (_, _, _) => letter(),
              ),
      ),
    );
  }
}

/// توافق خلفي لمواقع الاستعمال القديمة داخل القسم.
class CatalogArtwork extends StatelessWidget {
  final String title;
  final String? asset;
  final double size;

  const CatalogArtwork({
    super.key,
    required this.title,
    this.asset,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) =>
      CircleArtwork(title: title, asset: asset, size: size);
}

Widget recitationsSectionHead(
  BuildContext context,
  String title, {
  String? trailing,
}) => Padding(
  padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
  child: Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
            color: RecitationsPalette.text(context),
          ),
        ),
      ),
      if (trailing != null)
        Text(
          trailing,
          style: TextStyle(
            fontSize: 11.5,
            color: RecitationsPalette.muted(context),
          ),
        ),
    ],
  ),
);

Widget _surahBadge(BuildContext context, int number) => Container(
  width: 44,
  height: 44,
  decoration: BoxDecoration(
    color: RecitationsPalette.goldSoftOf(context),
    shape: BoxShape.circle,
  ),
  alignment: Alignment.center,
  child: Text(
    '$number',
    style: const TextStyle(
      fontWeight: FontWeight.w900,
      color: Color(0xFFA8842F),
      fontSize: 15,
    ),
  ),
);

/// صف سورة/عنصر موحد في الفهرس والمزيد.
class RecitationRow extends StatelessWidget {
  final int? surah;
  final String title;
  final String subtitle;
  final String? badge;
  final bool active;
  final bool favorite;
  final bool downloaded;
  final bool showDownload;
  final VoidCallback onTap;
  final VoidCallback? onFavorite;
  final VoidCallback? onDownload;

  const RecitationRow({
    super.key,
    this.surah,
    required this.title,
    required this.subtitle,
    this.badge,
    this.active = false,
    this.favorite = false,
    this.downloaded = false,
    this.showDownload = true,
    required this.onTap,
    this.onFavorite,
    this.onDownload,
  });

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: active
            ? RecitationsPalette.soft(context).withValues(alpha: 0.65)
            : RecitationsPalette.card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active
              ? RecitationsPalette.emerald.withValues(alpha: 0.4)
              : RecitationsPalette.border(context),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              if (surah != null)
                _surahBadge(context, surah!)
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: RecitationsPalette.goldSoftOf(context),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.album_rounded,
                    color: RecitationsPalette.goldOn(context),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: RecitationsPalette.text(context),
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: RecitationsPalette.goldSoftOf(context),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '★ $badge',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: RecitationsPalette.goldOn(context),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: RecitationsPalette.muted(context),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (onFavorite != null)
                IconButton(
                  tooltip: arabic ? 'المفضلة' : 'Favorite',
                  onPressed: onFavorite,
                  icon: Icon(
                    favorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
                    color: favorite
                        ? const Color(0xFFE11D48)
                        : RecitationsPalette.muted(context),
                  ),
                ),
              if (showDownload && onDownload != null)
                IconButton(
                  tooltip: arabic ? 'تحميل' : 'Download',
                  onPressed: onDownload,
                  icon: Icon(
                    downloaded
                        ? Icons.download_done_rounded
                        : Icons.cloud_download_outlined,
                    size: 20,
                    color: downloaded
                        ? RecitationsPalette.emeraldOn(context)
                        : RecitationsPalette.muted(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تبويب بثوث هادئة (فكرة أحمد المعتمدة 1): بطاقة إذاعة
/// كبيرة خضراء لإذاعة القرآن الكريم من القاهرة، وباقي
/// البثوث شبكة مربعات بأيقونة لكل بث. الألوان من لوحة
/// القسم وتتكيف مع الفاتح والليلي فوق خلفية التطبيق.
class RecitationsStreamsTab extends StatelessWidget {
  final CatalogPlayCallback onPlayCatalog;

  const RecitationsStreamsTab({super.key, required this.onPlayCatalog});

  static IconData _iconFor(String id) => switch (id) {
    'radio-athkar-sabah' => Icons.wb_sunny_rounded,
    'radio-athkar-masa' => Icons.nightlight_round,
    'radio-roqiah' => Icons.spa_rounded,
    'radio-eid' => Icons.celebration_rounded,
    'radio-mix' => Icons.radio_rounded,
    _ => Icons.graphic_eq_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final c = RecitationsController.instance;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final hero = kTawashihRadios.first;
        final rest = kTawashihRadios.skip(1).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          children: [
            recitationsSectionHead(
              context,
              arabic ? 'بثوث هادئة' : 'Calm live streams',
              trailing: arabic ? 'بث مباشر موثق' : 'Verified live',
            ),
            _StreamHero(
              item: hero,
              active: c.radioCurrent?.id == hero.id,
              playing: c.radioCurrent?.id == hero.id && c.isPlaying,
              favorite: c.catalogFavorites.contains(hero.id),
              onOpen: () => onPlayCatalog(hero),
              onPlayPause: () => c.radioCurrent?.id == hero.id
                  ? c.togglePlay()
                  : c.playRadio(hero),
              onFavorite: () => c.toggleCatalogFavorite(hero.id),
            ),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: rest.length + 1,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 11,
                mainAxisSpacing: 11,
                mainAxisExtent: 128,
              ),
              itemBuilder: (context, i) {
                if (i == rest.length) return const _StreamsSourceTile();
                final item = rest[i];
                return _StreamTile(
                  item: item,
                  icon: _iconFor(item.id),
                  active: c.radioCurrent?.id == item.id,
                  playing: c.radioCurrent?.id == item.id && c.isPlaying,
                  favorite: c.catalogFavorites.contains(item.id),
                  onOpen: () => onPlayCatalog(item),
                  onFavorite: () => c.toggleCatalogFavorite(item.id),
                );
              },
            ),
            const SizedBox(height: 14),
            Text(
              arabic
                  ? 'إذاعة القرآن الكريم من القاهرة بثها الرسمي المباشر، وبقية البثوث أذكار وإذاعات موضوعية مباشرة من QuranGo وليست منسوبة لمنشد بعينه؛ لا تُعرض تسجيلات تواشيح منفردة بأسماء منشدين قبل توثيق مصدرها وحقوقها.'
                  : 'Quran Radio from Cairo is its official live broadcast; the other streams are live QuranGo athkar/thematic radio not attributed to a specific performer. No individual tawashih tracks are shown under performer names before source and rights verification.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.8,
                color: RecitationsPalette.muted(context),
              ),
            ),
          ],
        );
      },
    );
  }
}

Widget _liveDot(Color color) => Container(
  width: 8,
  height: 8,
  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
);

/// بطاقة الإذاعة الكبيرة: تدرّج زمردي يعمق في الليلي،
/// دوائر زخرفية هادئة، شارة بث، اسم كامل بلا قص، وزر
/// تشغيل ذهبي دائري وقلب مفضلة — كلها تعمل فعلًا.
class _StreamHero extends StatelessWidget {
  final AudioCatalogItem item;
  final bool active;
  final bool playing;
  final bool favorite;
  final VoidCallback onOpen;
  final VoidCallback onPlayPause;
  final VoidCallback onFavorite;

  const _StreamHero({
    required this.item,
    required this.active,
    required this.playing,
    required this.favorite,
    required this.onOpen,
    required this.onPlayPause,
    required this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('recitations_stream_hero'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: dark
              ? const [Color(0xFF14322F), RecitationsPalette.emerald]
              : const [RecitationsPalette.emerald, Color(0xFF2A7A72)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: active
              ? RecitationsPalette.gold.withValues(alpha: 0.65)
              : Colors.white.withValues(alpha: dark ? 0.08 : 0.0),
          width: active ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: RecitationsPalette.emerald.withValues(
              alpha: dark ? 0.25 : 0.22,
            ),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -46,
              bottom: -72,
              child: Container(
                width: 176,
                height: 176,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: RecitationsPalette.gold.withValues(alpha: 0.4),
                    width: 2,
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: -14,
              bottom: -104,
              child: Container(
                width: 176,
                height: 176,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 2,
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _liveDot(const Color(0xFFFFB35C)),
                              const SizedBox(width: 6),
                              Text(
                                playing
                                    ? (arabic ? 'يُبث الآن' : 'Now playing')
                                    : (arabic ? 'بث مباشر الآن' : 'Live now'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          key: const Key('recitations_stream_hero_favorite'),
                          tooltip: arabic ? 'المفضلة' : 'Favorite',
                          onPressed: onFavorite,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          icon: Icon(
                            favorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 22,
                            color: favorite
                                ? const Color(0xFFFFB3C2)
                                : Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      catalogTitle(context, item),
                      style: const TextStyle(
                        fontSize: 21,
                        height: 1.45,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      arabic
                          ? 'صوت الإذاعة العريق على مدار الساعة'
                          : 'The timeless radio voice, around the clock',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.6,
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        IconButton.filled(
                          key: const Key('recitations_stream_hero_play'),
                          tooltip: playing
                              ? (arabic ? 'إيقاف' : 'Pause')
                              : (arabic ? 'تشغيل' : 'Play'),
                          onPressed: onPlayPause,
                          style: IconButton.styleFrom(
                            backgroundColor: RecitationsPalette.gold,
                            // أيقونة حبر فوق الذهبي: الأبيض
                            // فوقه دون AA والحبر فوقه بوضوح.
                            foregroundColor: RecitationsPalette.ink,
                            minimumSize: const Size(54, 54),
                            shape: const CircleBorder(),
                          ),
                          icon: Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            arabic
                                ? 'اضغط البطاقة لفتح شاشة البث'
                                : 'Tap the card to open the stream',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// مربع بث في الشبكة: أيقونة في مربع زمردي ناعم، اسم
/// كامل، «بث حي هادئ» أو «يُبث الآن» للشغال فقط، وقلب.
class _StreamTile extends StatelessWidget {
  final AudioCatalogItem item;
  final IconData icon;
  final bool active;
  final bool playing;
  final bool favorite;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;

  const _StreamTile({
    required this.item,
    required this.icon,
    required this.active,
    required this.playing,
    required this.favorite,
    required this.onOpen,
    required this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: Key('recitations_stream_tile_${item.id}'),
      decoration: BoxDecoration(
        color: active
            ? RecitationsPalette.soft(context).withValues(alpha: 0.75)
            : RecitationsPalette.card(context)
                  .withValues(alpha: dark ? 1 : 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active
              ? RecitationsPalette.emerald.withValues(alpha: 0.5)
              : RecitationsPalette.border(context),
          width: active ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: RecitationsPalette.soft(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      playing ? Icons.graphic_eq_rounded : icon,
                      size: 20,
                      color: dark
                          ? const Color(0xFF8FD0C2)
                          : RecitationsPalette.emerald,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: Key('recitations_stream_favorite_${item.id}'),
                    tooltip: arabic ? 'المفضلة' : 'Favorite',
                    onPressed: onFavorite,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      favorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 20,
                      color: favorite
                          ? const Color(0xFFE11D48)
                          : RecitationsPalette.muted(context),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                catalogTitle(context, item),
                maxLines: 2,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  fontWeight: FontWeight.w900,
                  color: RecitationsPalette.text(context),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  _liveDot(
                    playing
                        ? RecitationsPalette.gold
                        : RecitationsPalette.muted(context)
                              .withValues(alpha: 0.55),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      playing
                          ? (arabic ? 'يُبث الآن' : 'Now playing')
                          : (arabic ? 'بث حي هادئ' : 'Calm live stream'),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: playing ? FontWeight.w800 : FontWeight.w600,
                        color: playing
                            ? (dark
                                  ? const Color(0xFFD9B978)
                                  : const Color(0xFFA8842F))
                            : RecitationsPalette.muted(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// خلية أخيرة توازن الشبكة (خمسة بثوث + خلية مصدر).
class _StreamsSourceTile extends StatelessWidget {
  const _StreamsSourceTile();

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: RecitationsPalette.goldSoftOf(context)
            .withValues(alpha: dark ? 1 : 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: RecitationsPalette.border(context)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.verified_rounded,
            size: 22,
            color: dark ? const Color(0xFFD9B978) : const Color(0xFFA8842F),
          ),
          const Spacer(),
          Text(
            arabic ? 'مصادر موثقة' : 'Verified sources',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: RecitationsPalette.text(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            arabic ? 'كل بث شغال ومُتحقق منه' : 'Every stream checked live',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: RecitationsPalette.muted(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// تبويب المزيد: المفضلة والتنزيلات، وإدارة الكاش
/// والمصادر بهدوء أسفلها.
class RecitationsLibraryTab extends StatefulWidget {
  final RecitationPlayCallback onPlayRecitation;
  final CatalogPlayCallback onPlayCatalog;

  const RecitationsLibraryTab({
    super.key,
    required this.onPlayRecitation,
    required this.onPlayCatalog,
  });

  @override
  State<RecitationsLibraryTab> createState() => _RecitationsLibraryTabState();
}

class _RecitationsLibraryTabState extends State<RecitationsLibraryTab> {
  final RecitationsController _controller = RecitationsController.instance;
  late Future<List<RecitationItem>> _downloadedItems;
  late Future<int> _totalDownloadBytes;
  late int _downloadRevision;
  bool _showDownloads = false;

  @override
  void initState() {
    super.initState();
    _downloadedItems = _controller.downloadedItems();
    _totalDownloadBytes = _controller.totalDownloadBytes();
    _downloadRevision = _controller.downloadRevision;
    _controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (_downloadRevision == _controller.downloadRevision) return;
    _downloadRevision = _controller.downloadRevision;
    setState(() {
      _downloadedItems = _controller.downloadedItems();
      _totalDownloadBytes = _controller.totalDownloadBytes();
    });
  }

  @override
  Widget build(BuildContext context) {
    final arabic = recitationsIsArabic(context);
    final c = _controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final favorites = c.favItems
            .map(RecitationItem.fromKey)
            .whereType<RecitationItem>()
            .toList();
        final savedCatalog = c.catalogFavorites
            .map(catalogItemById)
            .whereType<AudioCatalogItem>()
            .toList();
        final favCount = favorites.length + savedCatalog.length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: RecitationsPalette.card(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RecitationsPalette.border(context)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _moreSegment(
                      context,
                      label: arabic
                          ? '♥ المفضلة ($favCount)'
                          : '♥ Favorites ($favCount)',
                      selected: !_showDownloads,
                      onTap: () => setState(() => _showDownloads = false),
                    ),
                  ),
                  Expanded(
                    child: _moreSegment(
                      context,
                      label: arabic ? '⬇ التنزيلات' : '⬇ Downloads',
                      selected: _showDownloads,
                      onTap: () => setState(() => _showDownloads = true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!_showDownloads) ...[
              if (favCount == 0)
                _LibraryEmpty(
                  text: arabic
                      ? 'لا مفضلة بعد — اضغط قلب أي تلاوة لتظهر هنا.'
                      : 'No favorites yet — tap the heart on any recitation.',
                )
              else ...[
                for (final item in favorites)
                  _recitationTile(context, item, widget.onPlayRecitation),
                for (final item in savedCatalog)
                  _catalogTile(context, item, widget.onPlayCatalog),
              ],
            ] else
              FutureBuilder<List<RecitationItem>>(
                future: _downloadedItems,
                builder: (context, snapshot) {
                  final items = snapshot.data ?? const <RecitationItem>[];
                  if (items.isEmpty) {
                    return _LibraryEmpty(
                      text: arabic
                          ? 'لا تنزيلات بعد — حمّل تلاوة لتسمعها دون إنترنت.'
                          : 'No downloads yet — download a recitation to listen offline.',
                    );
                  }
                  return Column(
                    children: [
                      for (final item in items)
                        _recitationTile(
                          context,
                          item,
                          widget.onPlayRecitation,
                          downloaded: true,
                        ),
                    ],
                  );
                },
              ),
            recitationsSectionHead(
              context,
              arabic ? 'إدارة الكاش' : 'Cache management',
            ),
            FutureBuilder<int>(
              future: _totalDownloadBytes,
              builder: (context, snapshot) {
                final bytes = snapshot.data ?? 0;
                final mb = bytes / (1024 * 1024);
                return Container(
                  decoration: BoxDecoration(
                    color: RecitationsPalette.card(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: RecitationsPalette.border(context),
                    ),
                  ),
                  child: ListTile(
                    leading: Icon(
                      Icons.storage_rounded,
                      color: RecitationsPalette.emeraldOn(context),
                    ),
                    title: Text('${mb.toStringAsFixed(1)} / 200 MB'),
                    subtitle: Text(
                      arabic
                          ? 'حد كاش الصوتيات الحالي'
                          : 'Current audio cache limit',
                    ),
                    trailing: IconButton(
                      tooltip: arabic
                          ? 'حذف التنزيلات والكاش'
                          : 'Delete downloads and cache',
                      onPressed: bytes == 0
                          ? null
                          : () async {
                              final delete = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text(
                                    arabic
                                        ? 'حذف التنزيلات والكاش؟'
                                        : 'Delete downloads and cache?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: Text(arabic ? 'إلغاء' : 'Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: Text(arabic ? 'حذف' : 'Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (delete == true) {
                                await c.deleteAllDownloads();
                              }
                            },
                      icon: const Icon(Icons.delete_sweep_rounded),
                    ),
                  ),
                );
              },
            ),
            recitationsSectionHead(
              context,
              arabic ? 'المصادر والحقوق' : 'Sources and rights',
            ),
            Container(
              decoration: BoxDecoration(
                color: RecitationsPalette.card(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: RecitationsPalette.border(context)),
              ),
              child: ListTile(
                leading: Icon(
                  Icons.info_outline_rounded,
                  color: RecitationsPalette.emeraldOn(context),
                ),
                title: Text(
                  arabic
                      ? 'MP3Quran · كتالوج التلاوات v3'
                      : 'MP3Quran · recitations catalog v3',
                ),
                subtitle: Text(
                  arabic
                      ? 'التلاوات تُبث من روابط الكتالوج الموثقة، وإذاعة القرآن الكريم من القاهرة ببثها المباشر، وبقية البثوث الحية من QuranGo؛ لا صوت محزّم في التطبيق، والتسجيلات ملك قرّائها.'
                      : 'Recitations stream from verified catalog URLs, Quran Radio from Cairo from its live broadcast, and other live radio from QuranGo; no audio is bundled, and recordings belong to their reciters.',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _moreSegment(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: selected ? RecitationsPalette.emerald : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: selected ? Colors.white : RecitationsPalette.muted(context),
        ),
      ),
    ),
  );

  Widget _recitationTile(
    BuildContext context,
    RecitationItem item,
    RecitationPlayCallback onPlay, {
    bool downloaded = false,
  }) {
    final arabic = recitationsIsArabic(context);
    final c = _controller;
    return RecitationRow(
      surah: item.surah,
      title: arabic
          ? quran.getSurahNameArabic(item.surah)
          : quran.getSurahName(item.surah),
      subtitle: arabic
          ? '${item.reciter.nameAr} · ${recitationLabelAr(item.edition)}'
          : '${item.reciter.nameEn} · ${recitationLabelEn(item.edition)}',
      active: c.current == item,
      favorite: c.favItems.contains(item.key),
      downloaded: downloaded,
      onTap: () => onPlay(item),
      onFavorite: () => c.toggleFavItem(item),
      onDownload: downloaded
          ? () => c.deleteDownload(item)
          : () => c.download(item),
    );
  }

  Widget _catalogTile(
    BuildContext context,
    AudioCatalogItem item,
    CatalogPlayCallback onPlay,
  ) {
    final arabic = recitationsIsArabic(context);
    final c = _controller;
    return RecitationRow(
      surah: item.surah,
      title: catalogTitle(context, item),
      subtitle: arabic
          ? (item.edition == null
                ? item.performer
                : '${item.performer} · ${recitationLabelAr(item.edition!)}')
          : (item.edition == null
                ? item.titleEn ?? item.performer
                : '${item.performerEn ?? item.performer} · ${recitationLabelEn(item.edition!)}'),
      badge: item.live ? (arabic ? 'بث حي' : 'Live') : null,
      active: c.radioCurrent?.id == item.id,
      favorite: c.catalogFavorites.contains(item.id),
      showDownload: item.surah != null,
      onTap: () => onPlay(item),
      onFavorite: () => c.toggleCatalogFavorite(item.id),
      onDownload: item.surah == null
          ? null
          : () => c.download(RecitationItem(item.edition!, item.surah!)),
    );
  }
}

class _LibraryEmpty extends StatelessWidget {
  final String text;

  const _LibraryEmpty({required this.text});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: RecitationsPalette.card(context),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: RecitationsPalette.border(context)),
    ),
    child: Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: RecitationsPalette.soft(context),
            borderRadius: BorderRadius.circular(24),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.favorite_border_rounded,
            color: RecitationsPalette.emeraldOn(context),
            size: 27,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.8,
            color: RecitationsPalette.muted(context),
          ),
        ),
      ],
    ),
  );
}
