part of 'vault2_screen.dart';

/// داخل الخزنة المعتمد (محاكاة 2026-12-19): بحث، شريط حالة،
/// خزانة واحدة بأدراج أربعة ٢×٢ لكل درج مقبض ولون وعدد،
/// بطاقة الكبسولة القادمة، إضافة وقفل فوري. فتح أي درج يذهب
/// لقوائم الدرج الحالية كما هي بلا حذف أي وظيفة.
extension _Vault2HomePart on _Vault2ScreenState {
  Widget _buildVaultHome(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final accent = ThalabPalette.accent(context);
    final items = _store.items;
    int countOf(Set<Vault2Kind> kinds) =>
        items.where((i) => kinds.contains(i.kind)).length;
    final drawers =
        <(int, IconData, String, String, int, Color, Color)>[
          (
            0,
            Icons.key_outlined,
            l10n.vaultTabAccounts,
            l10n.vaultDrawerAccountsDesc,
            countOf({Vault2Kind.account}),
            const Color(0xFF3D6391),
            const Color(0xFFE3ECF6),
          ),
          (
            1,
            Icons.description_outlined,
            l10n.vaultTabNotes,
            l10n.vaultDrawerNotesDesc,
            countOf({Vault2Kind.note}),
            const Color(0xFF3F7A52),
            const Color(0xFFE2F0E4),
          ),
          (
            2,
            Icons.folder_outlined,
            l10n.vaultTabFiles,
            l10n.vaultDrawerFilesDesc,
            countOf({Vault2Kind.file, Vault2Kind.photo}),
            const Color(0xFF9A6A1C),
            const Color(0xFFF7EAD0),
          ),
          (
            3,
            Icons.hourglass_empty,
            l10n.vaultTabCapsulesFull,
            l10n.vaultDrawerCapsulesDesc,
            countOf({Vault2Kind.capsule}),
            const Color(0xFF6A4D8F),
            const Color(0xFFECE4F6),
          ),
        ];
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final upcoming =
        items
            .where(
              (i) => i.kind == Vault2Kind.capsule && i.openAtMs > nowMs,
            )
            .toList()
          ..sort((a, b) => a.openAtMs.compareTo(b.openAtMs));
    final nextCapsule = upcoming.isEmpty ? null : upcoming.first;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: ThalabPalette.background(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            children: [
              Row(
                children: [
                  const FoxMascot(size: 42, showBadge: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.vaultTitle,
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: ThalabPalette.text(context),
                          ),
                        ),
                        Text(
                          l10n.vaultOpenSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: ThalabPalette.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    // إعدادات/إجراءات الخزنة الحالية داخل عرض الأدراج.
                    onPressed: () => _setState(() => _drawerOpen = true),
                    style: IconButton.styleFrom(
                      backgroundColor: ThalabPalette.card(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                        side: BorderSide(
                          color: ThalabPalette.border(context),
                        ),
                      ),
                    ),
                    icon: Icon(
                      Icons.settings_outlined,
                      size: 19,
                      color: accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Material(
                color: ThalabPalette.card(context),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  // البحث الحقيقي داخل عرض الأدراج بعد الفتح فقط.
                  onTap: () => _setState(() => _drawerOpen = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: ThalabPalette.border(context),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search, size: 18, color: accent),
                        const SizedBox(width: 9),
                        Text(
                          l10n.vaultSearchInsideHint,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: ThalabPalette.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 13,
                          color: accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          l10n.vaultEncryptedOnDevice,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.vaultItemsInDrawers(items.length),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    l10n.vaultYourDrawers,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    l10n.vaultEachDrawerPlace,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: ThalabPalette.muted(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: dark ? 0.08 : 0.07),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: ThalabPalette.border(context),
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: _drawerCard(context, drawers[0])),
                            const SizedBox(width: 10),
                            Expanded(child: _drawerCard(context, drawers[1])),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: _drawerCard(context, drawers[2])),
                            const SizedBox(width: 10),
                            Expanded(child: _drawerCard(context, drawers[3])),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (nextCapsule != null) ...[
                const SizedBox(height: 11),
                _nextCapsuleCard(context, nextCapsule, nowMs),
              ],
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _showAddSheet,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      icon: const Icon(Icons.add, size: 19),
                      label: Text(
                        l10n.vaultAddToVault,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 54,
                    child: OutlinedButton(
                      onPressed: _lockNow,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        backgroundColor: ThalabPalette.card(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: Icon(
                        Icons.lock_outlined,
                        size: 22,
                        color: accent,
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

  Widget _drawerCard(
    BuildContext context,
    (int, IconData, String, String, int, Color, Color) d,
  ) {
    final accent = ThalabPalette.accent(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _setState(() {
          _tab = d.$1;
          _drawerOpen = true;
        }),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 22, 13, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ThalabPalette.border(context)),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -12,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    width: 44,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: ThalabPalette.border(context),
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 37,
                    height: 37,
                    decoration: BoxDecoration(
                      color: d.$7.withValues(alpha: dark ? 0.22 : 1),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      d.$2,
                      size: 20,
                      color: dark
                          ? Color.lerp(d.$6, Colors.white, 0.45)
                          : d.$6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    d.$3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.text(context),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Expanded(
                    child: Text(
                      d.$4,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.55,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        '${d.$5}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.12),
                        ),
                        child: Icon(
                          Icons.chevron_left,
                          size: 14,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _nextCapsuleCard(
    BuildContext context,
    Vault2Item capsule,
    int nowMs,
  ) {
    final l10n = AppLocalizations.of(context);
    final accent = ThalabPalette.accent(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final openAt = DateTime.fromMillisecondsSinceEpoch(capsule.openAtMs);
    final days = (capsule.openAtMs - nowMs) / Duration.millisecondsPerDay;
    final when = days < 1
        ? l10n.vaultCapsuleOpensTomorrow
        : l10n.vaultCapsuleOpensInDays(days.ceil());
    final date =
        '${openAt.day}/${openAt.month}/${openAt.year}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      decoration: BoxDecoration(
        color: ThalabPalette.card(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ThalabPalette.border(context)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(
                    0xFFECE4F6,
                  ).withValues(alpha: dark ? 0.22 : 1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.hourglass_empty,
                  size: 19,
                  color: dark
                      ? Color.lerp(
                          const Color(0xFF6A4D8F),
                          Colors.white,
                          0.45,
                        )
                      : const Color(0xFF6A4D8F),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.vaultNextCapsule,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.text(context),
                      ),
                    ),
                    Text(
                      '${capsule.name} — $date',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: ThalabPalette.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(
                    0xFFECE4F6,
                  ).withValues(alpha: dark ? 0.22 : 1),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  when,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: dark
                        ? Color.lerp(
                            const Color(0xFF6A4D8F),
                            Colors.white,
                            0.45,
                          )
                        : const Color(0xFF6A4D8F),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              // لا تاريخ إنشاء محفوظ في العنصر: شريط حضور هادئ
              // لا يدّعي نسبة تقدّم غير معروفة.
              value: 0.64,
              minHeight: 7,
              backgroundColor: accent.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation(accent),
            ),
          ),
        ],
      ),
    );
  }
}
