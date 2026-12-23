// صف مجلد صوتيات بهدوء رفيق: سطح كارت فاتح (أو ليلي هادئ)
// بلمسة لون خفيفة خاصة بالمجلد — تدرّج شاحب وحدّ وشريط بداية
// وأيقونة — لا بطاقة داكنة ثقيلة. الاسم كامل يلفّ بلا قصّ مهما
// طال وعند أكبر خط، والعدد والمدة منفصلان بأيقونتين ويلفّان
// بدل الانضغاط أو الانكسار داخل كبسولة.

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/design/thalab_design.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'music_models.dart';

/// ألوان مجلدات هادئة متمايزة: طيني ومريمية وذهبي مطفي من لوحة
/// رفيق، وثلاثة مطفية تكمل التمييز بلا صراخ لوني.
const List<Color> audioFolderHuesPalette = <Color>[
  ThalabPalette.clay,
  ThalabPalette.sageDeep,
  ThalabPalette.goldDeep,
  Color(0xFF3F6B6B), // أخضر مزرقّ مطفي
  Color(0xFF6B4E71), // برقوقي هادئ
  Color(0xFF4A5D7E), // أزرق رمادي
  ThalabPalette.ember,
  Color(0xFF5C6B3C), // زيتوني
];

/// لون ثابت لكل مجلد من اسمه (FNV لا مجموع الحروف المتكتل الذي
/// كان يجعل أغلب البطاقات بنية متشابهة)، مع إزاحة عند تساوي
/// الجارين حتى لا يتشابه مجلدان متتاليان أبدًا.
List<Color> audioFolderHues(List<String> names) {
  final hues = <Color>[];
  var prev = -1;
  for (final name in names) {
    var hash = 0x811c9dc5;
    for (final unit in name.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    var idx = hash % audioFolderHuesPalette.length;
    if (idx == prev) idx = (idx + 1) % audioFolderHuesPalette.length;
    prev = idx;
    hues.add(audioFolderHuesPalette[idx]);
  }
  return hues;
}

class AudioFolderRow extends StatelessWidget {
  final String name;
  final int trackCount;
  final int totalSeconds;
  final Color hue;
  final VoidCallback onTap;
  final VoidCallback onPlay;

  const AudioFolderRow({
    super.key,
    required this.name,
    required this.trackCount,
    required this.totalSeconds,
    required this.hue,
    required this.onTap,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = ThalabPalette.isDark(context);
    final card = ThalabPalette.card(context);
    final readable = ThalabPalette.readable(context, hue);
    final countText = tracksCountLocalized(l10n, trackCount);
    // أقل من دقيقة يُعرض ساعةً (00:45) لا «0 د» المضللة،
    // والصفر التام مدة غير معروفة فلا تُخترع.
    final durationText = totalSeconds <= 0
        ? null
        : totalSeconds < 60
        ? fmtClockSeconds(totalSeconds)
        : fmtTotalLocalized(l10n, totalSeconds);
    Widget meta(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: readable),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            color: ThalabPalette.muted(context),
            fontSize: ThalabType.bodySm,
            fontWeight: FontWeight.w700,
            height: 1.4,
          ),
        ),
      ],
    );
    // بلا semanticLabel على الصف: تسمية صريحة كانت ستستبعد
    // زر التشغيل المتداخل من قارئ الشاشة (ExcludeSemantics في
    // PressableScale)، ونصوص الاسم والعدد والمدة تُقرأ كما هي.
    return PressableScale(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topEnd,
            end: AlignmentDirectional.bottomStart,
            colors: [
              Color.alphaBlend(hue.withValues(alpha: dark ? 0.17 : 0.10), card),
              card,
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: hue.withValues(alpha: dark ? 0.42 : 0.30)),
          boxShadow: ThalabElevation.card(hue, dark: dark),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 4,
                color: hue.withValues(alpha: dark ? 0.65 : 0.50),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 13, 14, 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: hue.withValues(alpha: dark ? 0.22 : 0.15),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          Icons.folder_rounded,
                          color: readable,
                          size: 25,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // الاسم كاملًا بلا maxLines أو قصّ:
                            // يلفّ مهما طال وعند أكبر خط.
                            Text(
                              name,
                              style: TextStyle(
                                color: ThalabPalette.text(context),
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 14,
                              runSpacing: 3,
                              children: [
                                meta(Icons.library_music_rounded, countText),
                                if (durationText != null)
                                  meta(Icons.schedule_rounded, durationText),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      PressableScale(
                        semanticLabel: '${l10n.musicPlaylistPlay}: $name',
                        onTap: onPlay,
                        child: Container(
                          width: ThalabTouch.min,
                          height: ThalabTouch.min,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: hue.withValues(alpha: dark ? 0.22 : 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: hue.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: readable,
                            size: 24,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
