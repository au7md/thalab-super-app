part of 'vault2_screen.dart';

/// صفوف عناصر الخزنة وفتحها وإنشاء الكبسولة — صف واحد بنفس
/// الشكل في الرئيسية (أحدث/بحث) وداخل الدرج، وفتح كل نوع
/// بنفس الأوراق: حساب مقنّع، ملاحظة للتحرير، صورة للعارض،
/// ملف للإجراءات، وكبسولة مقفولة بموعدها أو مفتوحة لقراءتها.
extension _Vault2ListsPart on _Vault2ScreenState {
  int _tabOf(Vault2Item item) => switch (item.kind) {
    Vault2Kind.account => 0,
    Vault2Kind.note => 1,
    Vault2Kind.file || Vault2Kind.photo => 2,
    Vault2Kind.capsule => 3,
  };

  String _itemSubtitle(AppLocalizations l10n, Vault2Item item) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return switch (item.kind) {
      Vault2Kind.account =>
        item.secretUser.trim().isEmpty
            ? l10n.vaultAccountDataTitle
            : item.secretUser,
      Vault2Kind.note =>
        item.text.trim().isEmpty
            ? vaultTagLabel(l10n, vaultTagCode(item.tag))
            : item.text.trim().split('\n').first,
      Vault2Kind.photo =>
        '${l10n.vaultKindPhoto} · ${_sizeLabel(l10n, item.size)}',
      Vault2Kind.file =>
        '${l10n.vaultKindFile} · ${_sizeLabel(l10n, item.size)}',
      Vault2Kind.capsule =>
        item.openAtMs > nowMs
            ? l10n.vaultCapsuleLockedUntil(vault2DayLabel(item.openAtMs))
            : l10n.vaultCapsuleOpen,
    };
  }

  String _sizeLabel(AppLocalizations l10n, int bytes) {
    if (bytes < 1024) return l10n.vaultSizeBytes('$bytes');
    if (bytes < 1024 * 1024) {
      return l10n.vaultSizeKb((bytes / 1024).toStringAsFixed(1));
    }
    return l10n.vaultSizeMb((bytes / (1024 * 1024)).toStringAsFixed(1));
  }

  /// شارة نوع العنصر، أو صورة مصغّرة حقيقية لو كان العنصر صورة.
  /// المصغّرة تُولَّد وتُشفَّر عند الإضافة (vault2_store_items)، وكانت
  /// مكتوبة بلا قارئ؛ هنا تُقرأ أخيرًا فتظهر الصور في القائمة بدل نص
  /// «صورة · الحجم» فقط.
  Widget _vaultLeading(BuildContext context, int tab, Vault2Item item) {
    final badge = _vaultBadge(context, tab);
    if (item.kind != Vault2Kind.photo) return badge;
    // مفتاح بهوية العنصر: صف مُعاد تدويره لصورة أخرى لا يرث حالة
    // (وبايتات) الصورة السابقة ولو لحظة.
    return _VaultThumb(
      key: ValueKey<String>('vault-thumb-${item.id}'),
      itemId: item.id,
      fallback: badge,
    );
  }

  Widget _itemRow(BuildContext context, Vault2Item item, {bool flat = false}) {
    final l10n = AppLocalizations.of(context);
    final tab = _tabOf(item);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final capsuleLocked =
        item.kind == Vault2Kind.capsule && item.openAtMs > nowMs;
    return Material(
      color: flat ? Colors.transparent : ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openItem(item),
        onLongPress: () => _itemActions(item),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: flat
              ? null
              : _vaultCardDecoration(context)
                    .copyWith(color: Colors.transparent),
          child: Row(
            children: [
              _vaultLeading(context, tab, item),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: ThalabPalette.text(context),
                            ),
                          ),
                        ),
                        if (item.pinned) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: _drawerTint(context, tab),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _itemSubtitle(l10n, item),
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
              if (capsuleLocked)
                Icon(
                  Icons.lock_outline_rounded,
                  size: 18,
                  color: _drawerTint(context, tab),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: ThalabPalette.muted(context),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openItem(Vault2Item item) {
    switch (item.kind) {
      case Vault2Kind.account:
        _openAccount(item);
      case Vault2Kind.note:
        _noteEditor(existing: item);
      case Vault2Kind.photo:
        _openPhoto(item);
      case Vault2Kind.file:
        _itemActions(item);
      case Vault2Kind.capsule:
        _openCapsule(item);
    }
  }

  /// كبسولة: مقفولة تعرض موعدها فقط (لا محتوى)، ومفتوحة تُقرأ
  /// في ورقة النظام مع مشاركة/حذف.
  void _openCapsule(Vault2Item item) {
    final l10n = AppLocalizations.of(context);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final open = vaultCapsuleIsOpen(item, nowMs);
    _vaultSheet<void>(
      context,
      title: item.name,
      drawerTab: 3,
      children: [
        if (!open) ...[
          _vaultNotice(
            context,
            icon: Icons.lock_outline_rounded,
            text: l10n.vaultCapsuleLockedBody(vault2DayLabel(item.openAtMs)),
            warning: true,
          ),
        ] else ...[
          _vaultPill(
            context,
            label: l10n.vaultCapsuleOpen,
            icon: Icons.lock_open_rounded,
            color: _drawerTint(context, 3),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _vaultCardDecoration(context),
            child: Text(
              item.text.trim().isEmpty ? l10n.vaultCapsuleEmpty : item.text,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.8,
                color: ThalabPalette.text(context),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _vaultGhostButton(
                  context,
                  label: l10n.vaultShareCopy,
                  icon: Icons.ios_share_rounded,
                  onPressed: () {
                    Navigator.pop(context);
                    _shareItem(item);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _vaultGhostButton(
                  context,
                  label: l10n.commonDelete,
                  icon: Icons.delete_outline_rounded,
                  danger: true,
                  onPressed: () {
                    Navigator.pop(context);
                    _confirmDelete(item);
                  },
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// إنشاء كبسولة: عنوان ورسالة وموعد فتح (تاريخ ووقت)، ثم
  /// حفظ ومزامنة تنبيه الموعد عبر خدمة الإشعارات الحالية.
  void _addCapsuleSheet() {
    final l10n = AppLocalizations.of(context);
    final title = TextEditingController();
    final body = TextEditingController();
    // اليوم بتاريخ فقط: initialDate قبل firstDate ولو بميلي
    // ثانية يُسقط showDatePicker بتأكيد.
    final today = DateTime.now();
    var openAt = DateTime(today.year, today.month, today.day);
    unawaited(
      _vaultSheet<void>(
        context,
        title: l10n.vaultKindCapsule,
        drawerTab: 3,
        children: [
          StatefulBuilder(
            builder: (ctx, setS) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: title,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultTitleLabel,
                    prefixIcon: Icons.hourglass_empty_rounded,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: body,
                  maxLines: 5,
                  decoration: _vaultFieldDecoration(
                    ctx,
                    label: l10n.vaultMessageLabel,
                  ),
                ),
                const SizedBox(height: 10),
                _vaultActionRow(
                  ctx,
                  icon: Icons.event_outlined,
                  title: l10n.vaultCapsuleOpensAtLabel,
                  subtitle:
                      '${openAt.day}/${openAt.month}/${openAt.year} · '
                      '${openAt.hour.toString().padLeft(2, '0')}:'
                      '${openAt.minute.toString().padLeft(2, '0')}',
                  drawerTab: 3,
                  onTap: () async {
                    final now = DateTime.now();
                    final first = DateTime(now.year, now.month, now.day);
                    final date = await showDatePicker(
                      context: ctx,
                      initialDate: openAt.isBefore(first) ? first : openAt,
                      firstDate: first,
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (date == null || !ctx.mounted) return;
                    final time = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(openAt),
                    );
                    if (!ctx.mounted) return;
                    setS(() {
                      openAt = DateTime(
                        date.year,
                        date.month,
                        date.day,
                        time?.hour ?? openAt.hour,
                        time?.minute ?? openAt.minute,
                      );
                    });
                  },
                ),
                const SizedBox(height: 14),
                _vaultPrimaryButton(
                  ctx,
                  label: l10n.vaultSaveCapsule,
                  icon: Icons.lock_clock_rounded,
                  onPressed: () async {
                    if (title.text.trim().isEmpty && body.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.pop(ctx);
                    final item = await _store.addCapsule(
                      title.text,
                      body.text,
                      openAtMs: openAt.millisecondsSinceEpoch,
                    );
                    if (item != null) {
                      await _syncCapsuleReminders().timeout(
                        const Duration(seconds: 10),
                        onTimeout: () {},
                      );
                    }
                    if (mounted) {
                      _toast(
                        item == null
                            ? l10n.vaultCapsuleSaveFailed
                            : l10n.vaultCapsuleSaved,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ).whenComplete(() {
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          title.dispose();
          body.dispose();
        });
      }),
    );
  }
}

/// مصغّرة صورة داخل صف الخزنة: تُقرأ مرة واحدة عند أول بناء للصف،
/// وترجع لشارة النوع لو المصغّرة غائبة أو تالفة أو الخزنة مقفولة
/// (readThumb يرجع null بلا مفتاح). الصف لا يسقط أبدًا بسبب صورة.
class _VaultThumb extends StatefulWidget {
  const _VaultThumb({super.key, required this.itemId, required this.fallback});

  final String itemId;
  final Widget fallback;

  @override
  State<_VaultThumb> createState() => _VaultThumbState();
}

class _VaultThumbState extends State<_VaultThumb> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_VaultThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemId == widget.itemId) return;
    // نفس الموضع لعنصر جديد: امسح القديم فورًا وحمّل الجديد.
    _bytes = null;
    _load();
  }

  Future<void> _load() async {
    final itemId = widget.itemId;
    final bytes = await Vault2Store.instance.readThumb(itemId);
    // نتيجة متأخرة لعنصر لم يعد معروضًا، أو خزنة قُفلت أثناء
    // القراءة: لا تُعرض ولا تُحتفظ بها في حالة الصف.
    if (!mounted ||
        widget.itemId != itemId ||
        !Vault2Store.instance.unlocked ||
        bytes == null ||
        bytes.isEmpty) {
      return;
    }
    setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) return widget.fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.memory(
        bytes,
        width: 40,
        height: 40,
        // فك ترميز بحجم العرض الفعلي (40 × كثافة الشاشة) لا بحجم
        // المصغّرة الكامل: ذاكرة أقل وصفوف أسرع بلا فرق مرئي.
        cacheWidth: (40 * MediaQuery.devicePixelRatioOf(context)).round(),
        cacheHeight: (40 * MediaQuery.devicePixelRatioOf(context)).round(),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => widget.fallback,
      ),
    );
  }
}
