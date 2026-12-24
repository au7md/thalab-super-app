import 'dart:io';
import 'dart:math' as math;

// material_ui migration is blocked: see the note in lib/main.dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    hide RepeatMode; // <--- تم إضافة hide RepeatMode هنا
import 'package:share_plus/share_plus.dart';

import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import 'audio_trimmer_screen.dart';
import 'music_controller.dart';
import 'music_lyrics_eq_sheet.dart';
import 'music_models.dart';
import 'music_stats_view.dart';
import '../../core/design/thalab_design.dart';
import '../../core/error_log.dart';
import '../../core/transitions.dart';
part 'music_sheets_track_menu.dart';
part 'music_sheets_trimmer.dart';
part 'music_sheets_rename.dart';
part 'music_sheets_track_info.dart';
part 'music_sheets_playlist.dart';
part 'music_sheets_sleep_relax.dart';
part 'music_sheets_queue.dart';
part 'music_sheets_player.dart';

RoundedRectangleBorder _sheetShape([double r = 28]) => RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(r)),
);

Widget _handle(BuildContext context) => Center(
  child: Container(
    width: 42,
    height: 4,
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark
          ? MusicSunny.borderDark
          : MusicSunny.borderLight,
      borderRadius: BorderRadius.circular(4),
    ),
  ),
);

// =====================================================================
// قائمة خيارات المقطع
// =====================================================================
Future<void> showFullPlayer(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _FullPlayer(),
  );
}
