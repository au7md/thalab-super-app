part of 'notifications_hub_screen.dart';

// جزء من نفس مكتبة notifications_hub_screen.dart، فالدوال دي أعضاء في
// _NotificationsHubScreenState و`setState` عليها مش استخدام خارجي.
// ignore_for_file: invalid_use_of_protected_member

/// لبنات الواجهة المشتركة في مركز الإشعارات (بطاقات، سطور، منتقي وقت).
/// اتقصّت من notifications_hub_screen.dart زي ما هي، بلا أي تغيير.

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

  Widget _card({required Widget child, EdgeInsetsGeometry? padding}) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: padding ?? const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.dividerColor),
          ),
          child: child,
        ),
      ),
    );
  }

  /// مجموعة سطور في بطاقة واحدة هادئة: خط خفيف بين كل سطرين
  /// بدل بطاقة منفصلة لكل سطر، فتقرأ المجموعة كوحدة واحدة.
  Widget _groupedCard(List<Widget> rows) {
    return _card(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            rows[i],
          ],
        ],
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
    // العنوان فوق وصفه بهدوء، لا يتزاحمان على سطر واحد فيضيق
    // كلٌّ منهما ويُقصّ. وصف فارغ لا يترك فراغًا.
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15.5,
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
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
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

  Widget _choiceRow({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFB83A18),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Icon(thalabForwardChevron(context)),
        ],
      ),
      onTap: onTap,
    );
  }
}
