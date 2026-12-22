part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// لبنات الواجهة المشتركة في مركز الإشعارات (بطاقات، سطور، منتقي وقت).
/// لغة بصرية واحدة هادئة للتبويبات الثلاثة: بطاقة مستقلة لكل صلاة
/// وذكر، وبطاقات مجمّعة لأقسام «المزيد»، وقلم تخصيص بجوار المفتاح،
/// وشرائح معلومات صغيرة بدل سطر نصّي مزدحم. المنطق والمفاتيح كما هي.

extension _NotificationsHubWidgets on _NotificationsHubScreenState {
  Future<bool> _pickTime(
    String hKey,
    String mKey,
    int h,
    int m,
    void Function(int, int) apply,
  ) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: h, minute: m),
      helpText: l10n.notifPickTimeHelp,
      cancelText: l10n.commonCancel,
      confirmText: l10n.commonSave,
    );
    if (picked == null || !mounted) return false;
    setState(() => apply(picked.hour, picked.minute));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(hKey, picked.hour);
    await prefs.setInt(mKey, picked.minute);
    RafiqNotificationsService.instance.requestResyncFromSavedLocation();
    _diagStale = true;
    return true;
  }

  // ---------------------------------------------------------------- UI

  /// بطاقة المركز الأساسية: سطح هادئ بحدّ خفيف وظلّ خفيف جدًا
  /// في الفاتح فقط. [borderColor] يلوّن حدّ بطاقة مميزة (الصلاة
  /// القادمة) دون تغيير سطحها، و[bottomMargin] يضبط إيقاع القائمة.
  Widget _card({
    required Widget child,
    EdgeInsetsGeometry? padding,
    Color? borderColor,
    double bottomMargin = 12,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      margin: EdgeInsets.only(bottom: bottomMargin),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor ?? theme.dividerColor),
        boxShadow: isDark
            ? const []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(14),
          child: child,
        ),
      ),
    );
  }

  /// مجموعة سطور في بطاقة واحدة هادئة (أقسام «المزيد» وتخصيص
  /// الصلاة): فاصل خفيف مبدوء من تحت النص لا من تحت الأيقونة،
  /// فتقرأ المجموعة كوحدة واحدة منظمة.
  Widget _groupedCard(List<Widget> rows) {
    return _card(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, indent: 52, endIndent: 2),
            rows[i],
          ],
        ],
      ),
    );
  }

  /// شريحة معلومة صغيرة (مؤذن/قبل/بعد/حالة): أيقونة ونص قصير
  /// على تدرّج خفيف من لونها. [muted] للحالة الموقوفة أو «بدون».
  Widget _infoChip({
    required IconData icon,
    required String label,
    Color? color,
    bool muted = false,
  }) {
    final base = color ?? ThalabPalette.accent(context);
    final fg = muted
        ? thalabMuted(context)
        : ThalabPalette.readable(context, base);
    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: base.withValues(alpha: muted ? 0.05 : 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          // حدّ عرض صريح لا Flexible: الأخير داخل Row مصغّرة
          // يمدّ الشريحة لعرضها الأقصى دائمًا.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// قلم التخصيص بجوار مفتاح التفعيل مباشرة: هدف لمس كامل
  /// وسطح خفيف يميّزه عن المفتاح دون أن يزاحمه بصريًا.
  Widget _pencilButton({
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    final base = color ?? ThalabPalette.accent(context);
    return SizedBox(
      width: 44,
      height: 48,
      child: Center(
        child: IconButton(
          tooltip: label,
          onPressed: onTap,
          style: IconButton.styleFrom(
            backgroundColor: base.withValues(alpha: 0.10),
            foregroundColor: ThalabPalette.readable(context, base),
            fixedSize: const Size(38, 38),
            minimumSize: const Size(38, 38),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          icon: const Icon(Icons.edit_outlined, size: 18),
        ),
      ),
    );
  }

  /// [notification]: مفتاح إشعار فعلي — قيمته الظاهرة هي
  /// التفضيل وإذن أندرويد معًا، وتفعيله والإذن مقفول يطلب
  /// الإذن/يوجّه للإعدادات ولا يُحفظ مفعَّلًا قبل المنح.
  /// مفاتيح غير الإشعارات (قناة الوسائط مثلًا) بلا بوابة.
  Widget _labelledSwitch({
    required String label,
    required bool value,
    required ValueChanged<bool>? onChanged,
    bool notification = false,
  }) {
    // container: حدّ دلالي مستقل، وإلا اندمج المفتاح وتسميته في عقدة
    // البطاقة كلها (نصوصها ومفتاحها عقدة واحدة لقارئ الشاشة).
    return Semantics(
      container: true,
      label: label,
      child: Switch(
        value: notification ? _effectiveNotifValue(value) : value,
        // null = معطَّل فعلًا (سطر تابع لقناة الوسائط وهي مقفولة).
        onChanged: onChanged == null
            ? null
            : (v) {
                Haptics.selectionClick();
                if (!notification || !v || (_permChecked && _permOk)) {
                  onChanged(v);
                  return;
                }
                // تفعيل وإذن النظام غير ممنوح (أو غير مقروء بعد):
                // يُطلب/يُوجَّه أولًا، ولا يُطبَّق التفعيل إلا بالمنح.
                unawaited(() async {
                  if (await _ensureNotificationPermission() && mounted) {
                    onChanged(true);
                  }
                }());
              },
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    // شريط لون قصير يعلّم بداية القسم، والعنوان فوق وصفه بهدوء
    // لا يتزاحمان على سطر واحد فيضيق كلٌّ منهما ويُقصّ. وصف
    // فارغ لا يترك فراغًا. الشكل نفسه في التبويبات الثلاثة.
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: subtitle.isEmpty ? 20 : 34,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: ThalabPalette.accent(context),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15.5,
                      height: 1.35,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.5,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- بطاقة الحالة

  String _alarmLabel(AppLocalizations l10n, DateTime t) =>
      '${t.day}/${t.month} ${_timeLabel(l10n, t.hour, t.minute)}';

  // ------------------------------------------------------------- الصلوات

  /// كارت منبثق في منتصف الشاشة لاختيار واحد، بعنوان وإغلاق
  /// وعلامة على المختار — القوائم باينة دائمًا كما طلب أحمد.
  Future<T?> _popupChoice<T>({
    required String title,
    required String subtitle,
    required List<(T, String, String)> options,
    required T selected,
    bool searchable = false,
    String? searchHint,
    Widget Function(T value)? trailingFor,
    List<(String, List<(T, String, String)>)>? groups,
  }) async {
    final l10n = AppLocalizations.of(context);
    var query = '';
    return showDialog<T>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          bool matches((T, String, String) o) =>
              query.isEmpty || o.$2.contains(query) || o.$3.contains(query);
          Widget optionTile((T, String, String) o) {
            final isSel = o.$1 == selected;
            return ListTile(
              selected: isSel,
              selectedTileColor: ThalabPalette.accent(
                context,
              ).withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              leading: Icon(
                isSel ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: isSel
                    ? ThalabPalette.readable(
                        context,
                        ThalabPalette.accent(context),
                      )
                    : thalabMuted(context),
              ),
              title: Text(
                o.$2,
                style: TextStyle(
                  fontWeight: isSel ? FontWeight.w900 : FontWeight.w700,
                ),
              ),
              subtitle: o.$3.isEmpty ? null : Text(o.$3),
              trailing: trailingFor?.call(o.$1),
              onTap: () => Navigator.pop(ctx, o.$1),
            );
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
            contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            title: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: thalabMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: l10n.commonCancel,
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (searchable) ...[
                    TextField(
                      decoration: InputDecoration(
                        hintText: searchHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onChanged: (v) => setDlg(() => query = v.trim()),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        if (groups != null)
                          for (final g in groups) ...[
                            if (g.$2.any(matches))
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
                                child: Text(
                                  g.$1,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            for (final o in g.$2)
                              if (matches(o)) optionTile(o),
                          ]
                        else
                          for (final o in options)
                            if (matches(o)) optionTile(o),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(l10n.commonCancel),
              ),
            ],
          );
        },
      ),
    );
  }

  /// سطر اختيار داخل تخصيص الصلاة: أيقونة هادئة، العنوان،
  /// والقيمة الحالية في حبة واضحة وسهم يدلّ أنها تُفتح. القيمة
  /// بلون الثيم المقروء لا بلون ثابت يصطدم بالداكن أو الثيمات.
  Widget _choiceRow({
    required String label,
    required String value,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    final accent = ThalabPalette.accent(context);
    final readable = ThalabPalette.readable(context, accent);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: readable),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: FontWeight.w900,
                      color: readable,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                thalabForwardChevron(context),
                size: 20,
                color: thalabMuted(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
