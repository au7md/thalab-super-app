import 'dart:async';
import 'dart:math' as math;

// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/design/thalab_design.dart';
import '../../core/fox_mascot.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/tab_back_guard.dart';
import '../../core/theme.dart';
import '../../l10n/app_localizations.dart';
import '../../core/ui_kit.dart';
import 'library_radio_view.dart';
import 'long_audio_shelf_view.dart';
import 'm3u_playlist_sheet.dart';
import 'music_controller.dart';
import 'music_models.dart';
import 'music_sheets.dart';
import 'music_stats_view.dart';
import 'practice_transcript_screens.dart';
import 'ringtone_maker_screen.dart';
import 'voice_recorder_screen.dart';

// نصدّر هذه الأنواع لأن ملفات أخرى (المزيد/المعرض) كانت تستوردها من هنا.
export 'music_models.dart' show ThalabAudioTrack, cleanAudioTitle;

part 'music_studio_widgets.dart';
part 'music_studio_data.dart';
part 'music_studio_build.dart';
part 'music_studio_lists.dart';
part 'music_studio_entries.dart';
part 'music_studio_player.dart';

class MusicStudioScreen extends StatefulWidget {
  /// 0 كل الصوتيات • 1 المجلدات • 2 المفضلة • 3 القوائم • 4 التسجيلات والمستخرج
  final int initialTabIndex;

  /// عرض فرعي داخل تبويب القوائم عند الفتح (مثل 'radio' لمحطة
  /// مكتبتي من المزيد)؛ null = قائمة القوائم نفسها.
  final String? initialSmart;
  const MusicStudioScreen(
      {super.key, this.initialTabIndex = 0, this.initialSmart});

  @override
  State<MusicStudioScreen> createState() => _MusicStudioScreenState();
}

class _MusicStudioScreenState extends State<MusicStudioScreen>
    with WidgetsBindingObserver {
  /// غلاف حول setState عشان أجزاء الملف (extension) تقدر تنادي إعادة البناء.
  void _refresh(VoidCallback fn) => setState(fn);
  final MusicController c = MusicController.instance;
  final TextEditingController _search = TextEditingController();
  StreamSubscription<String>? _msgSub;

  static const List<IconData> _tabIcons = <IconData>[
    Icons.library_music_rounded,
    Icons.folder_rounded,
    Icons.favorite_rounded,
    Icons.queue_music_rounded,
    Icons.mic_rounded,
  ];

  int _tab = 0;
  bool _searching = false;
  String _query = '';
  String _sort = 'newest';
  String? _folder;
  String? _playlist;
  String? _smart; // recent | top | added | stats | radio | shelf
  final Set<String> _selected = <String>{};

  bool get _selecting => _selected.isNotEmpty;
  AppLocalizations get l10n => AppLocalizations.of(context);
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _border => _isDark ? MusicSunny.borderDark : MusicSunny.borderLight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tab = widget.initialTabIndex.clamp(0, _tabIcons.length - 1);
    _smart = widget.initialSmart;
    c.init();
    _msgSub = c.messages.listen((m) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
    });
    SharedPreferences.getInstance().then((p) {
      final s = p.getString('audio_sort');
      const known = {
        'newest',
        'oldest',
        'name',
        'duration',
        'shortest',
        'artist',
        'album',
        'plays'
      };
      if (s != null && known.contains(s) && mounted) setState(() => _sort = s);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _msgSub?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) c.loadLibrary(silent: true);
  }

  // ------------------------------------------------------------------
  // القوائم المشتقة
  // ------------------------------------------------------------------
  bool get _inSubView =>
      (_tab == 1 && _folder != null) ||
      (_tab == 3 && (_playlist != null || _smart != null));

  bool get _showsTrackList => !((_tab == 1 && _folder == null) ||
      (_tab == 3 && _playlist == null && _smart == null) ||
      _smart == 'stats' ||
      _smart == 'radio' ||
      _smart == 'shelf');

  String get _title {
    if (_tab == 1 && _folder != null) return _folder!;
    if (_tab == 3 && _playlist != null) return _playlist!;
    final l = AppLocalizations.of(context);
    if (_tab == 3 && _smart == 'recent') return l.musicSmartRecent;
    if (_tab == 3 && _smart == 'top') return l.musicSmartTop;
    if (_tab == 3 && _smart == 'added') return l.musicSmartAdded;
    if (_tab == 3 && _smart == 'stats') return l.musicStatsTitle;
    if (_tab == 3 && _smart == 'radio') return l.musicRadioTitle;
    if (_tab == 3 && _smart == 'shelf') return l.musicShelfTitle;
    return l.musicAudioTitleCount(c.tracks.length);
  }

  void _startSearch() => _refresh(() => _searching = true);

  void _stopSearch() => _refresh(() {
        _searching = false;
        _query = '';
        _search.clear();
      });

  // ------------------------------------------------------------------
  // الاختيار المتعدد
  // ------------------------------------------------------------------

  // ------------------------------------------------------------------
  // البناء
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final tracks =
            _showsTrackList ? _visibleTracks() : <ThalabAudioTrack>[];
        final hasMini = c.current != null;
        TabBackGuard.mark(
          2,
          _selecting ||
              _searching ||
              (_inSubView && Navigator.canPop(context) == false),
        );
        return PopScope(
          canPop: !_selecting &&
              !_searching &&
              !(_inSubView && Navigator.canPop(context) == false),
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            if (_selecting) {
              setState(_selected.clear);
            } else if (_searching) {
              _stopSearch();
            } else if (_inSubView) {
              _backOut();
            }
          },
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: _selecting ? _buildSelectionBar() : _buildAppBar(),
            body: c.isLoading && c.tracks.isEmpty
                ? ThalabLoading(label: l10n.musicLoadingLibrary)
                : Column(
                    children: [
                      if (!_inSubView) _buildQuickCards(),
                      _buildTabsRow(),
                      const SizedBox(height: 6),
                      if (_showsTrackList && tracks.isNotEmpty)
                        _buildSummaryStrip(tracks),
                      Expanded(child: _buildBody(tracks, hasMini)),
                    ],
                  ),
            bottomSheet: hasMini ? _buildMiniPlayer() : null,
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------
  // المجلدات
  // ------------------------------------------------------------------

  // ------------------------------------------------------------------
  // قوائم التشغيل
  // ------------------------------------------------------------------

  /// مدخل إحصاء الاستماع من تبويب القوائم (بجانب القائمتين الذكيتين
  /// اللتين تعرضان نفس البيانات بلا أرقام).

  /// مدخل «محطة مكتبتي» من تبويب القوائم بجانب إحصاء الاستماع:
  /// طابور مولّد بقواعد معلنة من نفس بيانات الإحصاء والمفضلة.

  /// مدخل «رفّ الصوتيات الطويلة» من تبويب القوائم بجانب محطة
  /// مكتبتي: دروس وكتب صوتية تُستكمل، لا قوائم أغانٍ قصيرة.

  /// مدخل «صانع النغمات» (Mu3) من تبويب القوائم بجانب الرفّ:
  /// قصّ مقطع وتعيينه نغمة رنين/منبّه/إشعار.

  /// مدخل ركن موسيقى (Mu1/Mu5) من تبويب القوائم بجانب صانع
  /// النغمات: بطاقة محتوى معتمة، هدف لمس كامل، تسمية قارئ شاشة.

  // ------------------------------------------------------------------
  // المشغّل المصغّر
  // ------------------------------------------------------------------
}

// =====================================================================
// عناصر مساعدة
// =====================================================================
