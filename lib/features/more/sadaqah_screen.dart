// ركن «صدقة جارية» الموحّد: لوحة الأركان الحية هيكلًا، وفيها
// استمرارية/إجمالي ونية قابلة للحفظ واقتراحات، وفكرة خير يومية
// (١٤ فكرة تدور بيوم السنة) بزر «فعلت خيرًا اليوم»، وبطاقة دعاء
// «آمين» بعدّاد محلي على هذا الجهاز فقط. لا جمع تبرعات ولا روابط
// دفع ولا ادعاءات: الركن يساعد على المداومة على عمل يختاره صاحبه.
//
// مفاتيح الحفظ واحدة فقط: more_sadaqah_* (نية/استمرارية/إجمالي/
// آخر يوم/تذكير) + sadaqah_dua_count لعدّاد آمين، وكلها في قائمة
// سماح النسخ الاحتياطي. التذكير اليومي واحد بمعرّف 508 تجدوله
// خدمة إشعارات رفيق (syncSadaqahReminder) وتعيد جدولته المزامنة
// الكاملة في نهايتها؛ الشاشة لا تجدول بنفسها أبدًا.
//
// آلية الافتراضي: التذكير مفعّل ٨ صباحًا لمن لم يغيّره قط — غياب
// مفتاح more_sadaqah_reminder_enabled يعني «لم يُلمس» فيُقرأ
// مفعّلًا، وغياب الساعة يعني ٨. أي تبديل صريح من المستخدم يكتب
// المفتاح (true/false) فيُحترم كما هو، وإطفاؤه الصريح لا يعود
// مفعّلًا أبدًا. أول فتح للشاشة بلا مفتاح يطلب مزامنة الجدولة
// فورًا، والمزامنة الكاملة عند إقلاع التطبيق تجدوله كذلك.
// material_ui migration is blocked: google_fonts (readexProTextTheme) and
// flutter_localizations still return package:flutter/material types, so the
// two TextTheme/localizations classes collide. Revisit when they migrate.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/thalab_design.dart';
import '../../core/haptics.dart';
import '../../core/rafiq_notifications_service.dart';
import '../../core/thalab_hub_service.dart';
import '../../home_widgets/widget_snapshot_service.dart';
import '../../l10n/app_localizations.dart';
import 'more_corner_design.dart';

/// مفاتيح الحفظ الموحّدة (SharedPreferences).
abstract final class SadaqahPrefs {
  static const intention = 'more_sadaqah_intention';
  static const streakDays = 'more_sadaqah_streak_days';
  static const totalDays = 'more_sadaqah_total_days';
  static const lastDoneDate = 'more_sadaqah_last_done_date';
  static const reminderEnabled = 'more_sadaqah_reminder_enabled';
  static const reminderHour = 'more_sadaqah_reminder_hour';
  static const reminderMinute = 'more_sadaqah_reminder_minute';

  /// عدّاد «آمين» المحلي؛ يملكه ThalabHubService ويقرأه الويدجت.
  static const duaCount = 'sadaqah_dua_count';
}

/// مفتاح يوم محلي بصيغة yyyy-MM-dd (بلا منطقة زمنية: يوم الجهاز).
String sadaqahDayKey(DateTime day) => '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime? _parseDayKey(String? key) {
  if (key == null) return null;
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// الاستمرارية الفعلية اليوم: تبقى إن كان آخر إتمام اليوم أو أمس،
/// وتنقطع (صفر) إن مرّ يوم كامل بلا إتمام. الإجمالي لا ينقطع أبدًا.
int sadaqahEffectiveStreak({
  required int storedStreak,
  required String? lastDoneDate,
  required DateTime now,
}) {
  final last = _parseDayKey(lastDoneDate);
  if (last == null || storedStreak <= 0) return 0;
  final today = DateTime(now.year, now.month, now.day);
  final gap = today.difference(last).inDays;
  return (gap == 0 || gap == 1) ? storedStreak : 0;
}

/// استمرارية جديدة عند إتمام اليوم: أمس متصل فيزيد، وغيره يبدأ من ١.
int sadaqahNextStreak({
  required int storedStreak,
  required String? lastDoneDate,
  required DateTime now,
}) {
  final last = _parseDayKey(lastDoneDate);
  final today = DateTime(now.year, now.month, now.day);
  if (last != null && today.difference(last).inDays == 1) {
    return storedStreak + 1;
  }
  return 1;
}

/// أفكار خير يومية متنوعة تدور بيوم السنة — أفعال صغيرة عامة،
/// بلا ادعاءات دينية وبلا أحاديث وبلا جمع تبرعات.
List<String> sadaqahIdeas(AppLocalizations l10n) => [
      l10n.moreSadaqahIdea1,
      l10n.moreSadaqahIdea2,
      l10n.moreSadaqahIdea3,
      l10n.moreSadaqahIdea4,
      l10n.moreSadaqahIdea5,
      l10n.moreSadaqahIdea6,
      l10n.moreSadaqahIdea7,
      l10n.moreSadaqahIdea8,
      l10n.moreSadaqahIdea9,
      l10n.moreSadaqahIdea10,
      l10n.moreSadaqahIdea11,
      l10n.moreSadaqahIdea12,
      l10n.moreSadaqahIdea13,
      l10n.moreSadaqahIdea14,
    ];

String sadaqahIdeaOfDay(AppLocalizations l10n, DateTime day) {
  final ideas = sadaqahIdeas(l10n);
  final dayOfYear = DateTime(day.year, day.month, day.day)
      .difference(DateTime(day.year))
      .inDays;
  return ideas[dayOfYear % ideas.length];
}

class SadaqahScreen extends StatefulWidget {
  const SadaqahScreen({super.key});

  @override
  State<SadaqahScreen> createState() => _SadaqahScreenState();
}

class _SadaqahScreenState extends State<SadaqahScreen> {
  static const _accent = MoreCornerColors.sadaqah;

  final _intentionController = TextEditingController();

  bool _loaded = false;
  String _savedIntention = '';
  int _streak = 0;
  int _total = 0;
  String? _lastDoneDate;
  bool _reminderEnabled = true;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 8, minute: 0);
  bool _busy = false;

  bool get _doneToday => _lastDoneDate == sadaqahDayKey(DateTime.now());
  int get _effectiveStreak => sadaqahEffectiveStreak(
        storedStreak: _streak,
        lastDoneDate: _lastDoneDate,
        now: DateTime.now(),
      );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _intentionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    // عدّاد آمين يعيش في الـ hub؛ تحميله قبل العرض حتى لا تزيد
    // أول ضغطة من صفر فوق عدّاد محفوظ.
    await ThalabHubService.instance.init();
    if (!mounted) return;
    setState(() {
      _savedIntention = prefs.getString(SadaqahPrefs.intention) ?? '';
      _intentionController.text = _savedIntention;
      _streak = prefs.getInt(SadaqahPrefs.streakDays) ?? 0;
      _total = prefs.getInt(SadaqahPrefs.totalDays) ?? 0;
      _lastDoneDate = prefs.getString(SadaqahPrefs.lastDoneDate);
      // غياب المفتاح = لم يغيّره المستخدم: مفعّل افتراضيًا ٨ صباحًا.
      // وجوده (ولو false) قرار صريح يُحترم حرفيًا.
      _reminderEnabled = prefs.getBool(SadaqahPrefs.reminderEnabled) ?? true;
      _reminderTime = TimeOfDay(
        hour: (prefs.getInt(SadaqahPrefs.reminderHour) ?? 8).clamp(0, 23),
        minute: (prefs.getInt(SadaqahPrefs.reminderMinute) ?? 0).clamp(0, 59),
      );
      _loaded = true;
    });
    // أول مرة بلا قرار محفوظ: جدولة فعلية الآن لا انتظار مزامنة
    // كاملة قد تتأخر. القرار الصريح (مفعّل/مطفأ) مجدول أصلًا
    // عند تبديله، فلا إعادة جدولة عند كل فتح.
    if (!prefs.containsKey(SadaqahPrefs.reminderEnabled)) {
      await RafiqNotificationsService.instance.syncSadaqahReminder();
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveIntention(String value) async {
    final trimmed = value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(SadaqahPrefs.intention, trimmed);
    if (!mounted) return;
    setState(() => _savedIntention = trimmed);
    _snack(AppLocalizations.of(context).moreSadaqahIntentionSaved);
  }

  Future<void> _toggleTodayDone() async {
    if (_busy) return;
    _busy = true;
    Haptics.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    if (_doneToday) {
      // تراجع: الاستمرارية تنقص وآخر إتمام يرجع لأمس (أو لا شيء
      // إن كانت سلسلة اليوم بداية جديدة)، والإجمالي ينقص يومًا.
      final streak = (_streak - 1).clamp(0, 1 << 30);
      final total = (_total - 1).clamp(0, 1 << 30);
      final last = streak > 0
          ? sadaqahDayKey(DateTime(now.year, now.month, now.day - 1))
          : null;
      await prefs.setInt(SadaqahPrefs.streakDays, streak);
      await prefs.setInt(SadaqahPrefs.totalDays, total);
      if (last == null) {
        await prefs.remove(SadaqahPrefs.lastDoneDate);
      } else {
        await prefs.setString(SadaqahPrefs.lastDoneDate, last);
      }
      if (mounted) {
        setState(() {
          _streak = streak;
          _total = total;
          _lastDoneDate = last;
        });
      }
    } else {
      final streak = sadaqahNextStreak(
        storedStreak: _streak,
        lastDoneDate: _lastDoneDate,
        now: now,
      );
      final total = _total + 1;
      final last = sadaqahDayKey(now);
      await prefs.setInt(SadaqahPrefs.streakDays, streak);
      await prefs.setInt(SadaqahPrefs.totalDays, total);
      await prefs.setString(SadaqahPrefs.lastDoneDate, last);
      if (mounted) {
        setState(() {
          _streak = streak;
          _total = total;
          _lastDoneDate = last;
        });
        _snack(AppLocalizations.of(context).moreSadaqahDoneSnack(_streak));
      }
    }
    _busy = false;
  }

  /// تبديل التذكير: الحفظ هنا والجدولة في خدمة الإشعارات وحدها
  /// (معرّف 508 وحمولة 'sadaqah')، فلا جدولة ذاتية في الشاشة.
  Future<void> _setReminderEnabled(bool enabled) async {
    if (_busy) return;
    _busy = true;
    final prefs = await SharedPreferences.getInstance();
    if (enabled) {
      // مفتاح إشعارات رفيق الرئيسي مقفول: المزامنة الكاملة تمسح كل
      // شيء، فلا نفعّل تذكيرًا سيموت بصمت — نقولها صراحة.
      if (!(prefs.getBool('notif_master_enabled') ?? true)) {
        _busy = false;
        if (mounted) {
          _snack(AppLocalizations.of(context).moreSadaqahReminderMasterOff);
        }
        return;
      }
      final service = RafiqNotificationsService.instance;
      final granted = await service.requestPermissionsFromUi();
      if (!granted && !await service.notificationsEnabled()) {
        _busy = false;
        if (mounted) {
          _snack(AppLocalizations.of(context).moreSadaqahReminderNoPermission);
        }
        return;
      }
    }
    await prefs.setBool(SadaqahPrefs.reminderEnabled, enabled);
    if (mounted) setState(() => _reminderEnabled = enabled);
    await RafiqNotificationsService.instance.syncSadaqahReminder();
    _busy = false;
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked == null || !mounted) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SadaqahPrefs.reminderHour, picked.hour);
    await prefs.setInt(SadaqahPrefs.reminderMinute, picked.minute);
    if (!mounted) return;
    setState(() => _reminderTime = picked);
    if (_reminderEnabled) {
      await RafiqNotificationsService.instance.syncSadaqahReminder();
    }
  }

  String _timeLabel() {
    final material = MaterialLocalizations.of(context);
    return material.formatTimeOfDay(_reminderTime);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MoreCornerScaffold(
      title: l10n.moreSadaqahTitle,
      subtitle: l10n.moreSadaqahSubtitle,
      children: [
        if (!_loaded)
          const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          _streakCard(l10n),
          moreCornerGap,
          _ideaCard(l10n),
          moreCornerGap,
          _intentionCard(l10n),
          moreCornerGap,
          _duaCard(l10n),
          moreCornerGap,
          _reminderCards(l10n),
        ],
      ],
    );
  }

  Widget _streakCard(AppLocalizations l10n) {
    final streak = _effectiveStreak;
    return Container(
      decoration: moreCornerCardDecoration(
        context,
        accent: _accent,
        emphasized: true,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 16),
      child: Row(
        children: [
          const MoreCornerIcon(
            icon: Icons.volunteer_activism_rounded,
            accent: _accent,
            size: 52,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.moreSadaqahStreakTitle,
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    fontWeight: ThalabType.medium,
                    color: ThalabPalette.muted(context),
                    height: ThalabType.captionLineHeight,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.moreSadaqahStreakDays(streak),
                  style: TextStyle(
                    fontSize: ThalabType.headline,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.moreSadaqahTotalDays(_total),
                  style: TextStyle(
                    fontSize: ThalabType.bodySm,
                    fontWeight: ThalabType.medium,
                    color: ThalabPalette.muted(context),
                    height: ThalabType.captionLineHeight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// فكرة خير اليوم وزر إتمامها (أو التراجع عنه) — زر الإتمام
  /// الوحيد في الشاشة حتى لا يتكرر مع بطاقة الاستمرارية.
  Widget _ideaCard(AppLocalizations l10n) {
    final done = _doneToday;
    return Container(
      decoration: moreCornerCardDecoration(context, accent: _accent),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.lightbulb_rounded,
                accent: _accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.moreSadaqahTodayIdea,
                  style: TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                    color: ThalabPalette.text(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            sadaqahIdeaOfDay(l10n, DateTime.now()),
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              fontWeight: ThalabType.medium,
              color: ThalabPalette.text(context),
              height: ThalabType.bodyLineHeight,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _toggleTodayDone,
              style: FilledButton.styleFrom(
                backgroundColor: ThalabPalette.readable(context, _accent),
                foregroundColor: ThalabPalette.isDark(context)
                    ? ThalabPalette.ink
                    : ThalabPalette.ivory,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                ),
                textStyle: const TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(done
                      ? Icons.check_circle_rounded
                      : Icons.favorite_rounded),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      done
                          ? l10n.moreSadaqahDoneUndo
                          : l10n.moreSadaqahDoneButton,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _intentionCard(AppLocalizations l10n) {
    final suggestions = [
      l10n.moreSadaqahSuggestion1,
      l10n.moreSadaqahSuggestion2,
      l10n.moreSadaqahSuggestion3,
      l10n.moreSadaqahSuggestion4,
      l10n.moreSadaqahSuggestion5,
      l10n.moreSadaqahSuggestion6,
    ];
    return Container(
      decoration: moreCornerCardDecoration(context, accent: _accent),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.edit_note_rounded,
                accent: _accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.moreSadaqahIntentionTitle,
                      style: TextStyle(
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.heavy,
                        color: ThalabPalette.text(context),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.moreSadaqahIntentionSubtitle,
                      style: TextStyle(
                        fontSize: ThalabType.bodySm,
                        fontWeight: ThalabType.medium,
                        color: ThalabPalette.muted(context),
                        height: ThalabType.captionLineHeight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _intentionController,
            maxLines: 2,
            maxLength: 280,
            textInputAction: TextInputAction.done,
            onSubmitted: _saveIntention,
            style: TextStyle(
              fontSize: ThalabType.bodyLg,
              color: ThalabPalette.text(context),
              height: ThalabType.bodyLineHeight,
            ),
            decoration: InputDecoration(
              hintText: l10n.moreSadaqahIntentionHint,
              hintStyle: TextStyle(color: ThalabPalette.muted(context)),
              filled: true,
              fillColor: ThalabPalette.background(context),
              counterText: '',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(color: ThalabPalette.border(context)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(ThalabRadius.md),
                borderSide: BorderSide(
                  color: ThalabPalette.readable(context, _accent),
                  width: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in suggestions)
                ActionChip(
                  label: Text(
                    s,
                    style: const TextStyle(height: 1.35),
                  ),
                  labelPadding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  onPressed: () {
                    Haptics.selectionClick();
                    _intentionController.text = s;
                    _saveIntention(s);
                  },
                  backgroundColor: _accent.withValues(
                    alpha: ThalabPalette.isDark(context) ? 0.22 : 0.12,
                  ),
                  side: BorderSide(color: ThalabPalette.border(context)),
                  labelStyle: TextStyle(
                    fontSize: ThalabType.bodySm,
                    fontWeight: ThalabType.semibold,
                    color: ThalabPalette.text(context),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _saveIntention(_intentionController.text),
              icon: const Icon(Icons.bookmark_added_rounded),
              label: Text(l10n.commonSave),
              style: OutlinedButton.styleFrom(
                foregroundColor: ThalabPalette.readable(context, _accent),
                side: BorderSide(
                  color: ThalabPalette.readable(context, _accent),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(ThalabRadius.md),
                ),
                textStyle: const TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// بطاقة دعاء «آمين»: عدّاد محلي على هذا الجهاز فقط، وهو نفسه
  /// عدّاد بطاقة «عن المطور» وويدجت صدقة — مصدر واحد لا نسخ.
  Widget _duaCard(AppLocalizations l10n) {
    final hub = ThalabHubService.instance;
    return Container(
      decoration: moreCornerCardDecoration(context, accent: _accent),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 16),
      child: AnimatedBuilder(
        animation: hub,
        builder: (ctx, _) {
          final l10n = AppLocalizations.of(ctx);
          return Column(
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.volunteer_activism_rounded,
                  color: ThalabPalette.readable(ctx, _accent),
                  size: 40,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.developerDuaTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: ThalabType.bodyLg,
                  fontWeight: ThalabType.heavy,
                  color: ThalabPalette.text(ctx),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.developerDuaBody,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ThalabPalette.muted(ctx),
                  fontSize: ThalabType.bodySm,
                  height: ThalabType.bodyLineHeight,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ThalabPalette.readable(ctx, _accent),
                  foregroundColor: ThalabPalette.isDark(ctx)
                      ? ThalabPalette.ink
                      : ThalabPalette.ivory,
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(ThalabRadius.md),
                  ),
                  textStyle: const TextStyle(
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.heavy,
                  ),
                ),
                onPressed: () async {
                  Haptics.lightImpact();
                  await hub.incrementDua();
                  // عدّاد الويدجت يلحق العدّاد الحقيقي فورًا.
                  await WidgetSnapshotService.push();
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.favorite_rounded, size: 18),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        l10n.developerDuaButton(hub.sadaqahDuaCount),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.sadaqahLocalNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ThalabPalette.muted(ctx),
                  fontSize: ThalabType.bodySm,
                  height: ThalabType.bodyLineHeight,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _reminderCards(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoreCornerSectionTitle(
          title: l10n.moreSadaqahReminderSection,
          icon: Icons.notifications_active_rounded,
        ),
        MoreCornerSettingRow(
          icon: Icons.alarm_rounded,
          accent: _accent,
          title: l10n.moreSadaqahReminderDaily,
          subtitle: _reminderEnabled
              ? l10n.moreSadaqahReminderAt(_timeLabel())
              : l10n.moreSadaqahReminderOptional,
          trailing: Switch(
            value: _reminderEnabled,
            onChanged: _setReminderEnabled,
            activeThumbColor: ThalabPalette.readable(context, _accent),
          ),
        ),
        moreCornerGap,
        MoreCornerSettingRow(
          icon: Icons.schedule_rounded,
          accent: _accent,
          title: l10n.moreSadaqahReminderTime,
          subtitle: _timeLabel(),
          onTap: _pickReminderTime,
        ),
        const SizedBox(height: 14),
        Text(
          l10n.moreSadaqahNote,
          style: TextStyle(
            fontSize: ThalabType.bodySm,
            fontWeight: ThalabType.medium,
            color: ThalabPalette.muted(context),
            height: ThalabType.bodyLineHeight,
          ),
        ),
      ],
    );
  }
}
