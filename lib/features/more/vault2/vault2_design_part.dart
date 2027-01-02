part of 'vault2_screen.dart';

/// نظام الخزنة البصري الواحد — تصور «خزنة الثعلب السرية»
/// المعتمد من أحمد 2026-12-26: بطاقة بنفسجية بالثعلب بالمفتاح
/// في الإعداد والرئيسية والإضافة، أدراج ملوّنة (حسابات بنفسجي،
/// ملاحظات ليلكي، ملفات أزرق، كبسولات وردي)، صفوف في بطاقة
/// واحدة، وزر ＋ عائم في الرئيسية.
///
/// قبل هذا كانت الخزنة ثلاث لغات فوق بعضها: إعداد/رئيسية جديدة
/// (بطاقات ملونة ٢×٢)، وقفل/أدراج/قوائم قديمة بلغة «أركان المزيد»
/// (MoreCorner*)، وحوارات Material خام. أحمد قالها صريحة: القديمة
/// مع الجديدة ولا ترابط. هذا الملف هو المصدر الوحيد لشكل الخزنة:
///
///  * هيكل واحد ([_vaultShell]): شريط علوي واحد (رجوع/عنوان/حالة/
///    إجراءات) + جسم + شريط إجراء سفلي اختياري، في كل الحالات:
///    إعداد، قفل، رئيسية، درج، بحث.
///  * بطاقات أدراج ملوّنة في الرئيسية هي التنقّل، وكل درج
///    عنوانه وفلاتره وزر إضافته كما في التصور.
///  * بطاقة/صف/زر/حقل/شريحة/حالة فارغة/خطأ/تحميل واحدة للجميع،
///    وأوراق وحوارات بنفس الزاوية والحشوة والأزرار.
///  * ألوان: بنفسجي هوية الخزنة ([MoreCornerColors.vault]،
///    نفس لون بطاقتها في «المزيد») في الترويسة والأزرار
///    والشرائح والحقول، والثعلب بالمفتاح في الترويسة؛
///    وشارات الأدراج الأربعة بألوانها المدروسة للتباين.
///
/// لا شيء هنا يمس التشفير أو التخزين: عرض فقط فوق نفس المتجر.
extension _Vault2DesignPart on _Vault2ScreenState {
  // ---------------------------------------------------------- توكنز
  static const double _pagePad = 18;
  static const double _cardRadius = 20;
  static const double _sheetRadius = 28;

  /// لون شارة كل درج (أيقونة فوق صبغة خفيفة من اللون نفسه).
  Color _drawerTint(BuildContext context, int tab) {
    final dark = ThalabPalette.isDark(context);
    final base = switch (tab) {
      0 => const Color(0xFF5B4396), // حسابات: بنفسجي الخزنة
      1 => const Color(0xFF8E5FB8), // ملاحظات: ليلكي
      2 => const Color(0xFF3D6391), // ملفات: أزرق هادئ
      _ => const Color(0xFFB45A7D), // كبسولات: وردي هادئ
    };
    return dark ? Color.lerp(base, Colors.white, 0.42)! : base;
  }

  /// لون بطاقة الدرج الممتلئة في الرئيسية (التصور المعتمد).
  Color _drawerCardColor(BuildContext context, int tab) {
    final dark = ThalabPalette.isDark(context);
    return switch (tab) {
      0 => dark ? const Color(0xFF4A3578) : const Color(0xFF5B4396),
      1 => dark ? const Color(0xFF7A4FA3) : const Color(0xFF9B6BC7),
      2 => dark ? const Color(0xFF33567E) : const Color(0xFF3D6391),
      _ => dark ? const Color(0xFF9C4E6E) : const Color(0xFFB45A7D),
    };
  }

  IconData _drawerIcon(int tab) => switch (tab) {
    0 => Icons.key_rounded,
    1 => Icons.sticky_note_2_rounded,
    2 => Icons.folder_rounded,
    _ => Icons.hourglass_empty_rounded,
  };

  String _drawerName(AppLocalizations l10n, int tab) => switch (tab) {
    0 => l10n.vaultTabAccounts,
    1 => l10n.vaultTabNotes,
    2 => l10n.vaultTabFiles,
    _ => l10n.vaultTabCapsulesFull,
  };

  String _drawerDesc(AppLocalizations l10n, int tab) => switch (tab) {
    0 => l10n.vaultDrawerAccountsDesc,
    1 => l10n.vaultDrawerNotesDesc,
    2 => l10n.vaultDrawerFilesDesc,
    _ => l10n.vaultDrawerCapsulesDesc,
  };

  Set<Vault2Kind> _drawerKinds(int tab) => switch (tab) {
    0 => const {Vault2Kind.account},
    1 => const {Vault2Kind.note},
    2 => const {Vault2Kind.file, Vault2Kind.photo},
    _ => const {Vault2Kind.capsule},
  };

  int _drawerCount(int tab) =>
      _store.items.where((i) => _drawerKinds(tab).contains(i.kind)).length;

  // ---------------------------------------------------------- الهيكل
  /// هيكل كل شاشات الخزنة: نفس الشريط العلوي ونفس الحشوة ونفس
  /// شريط الإجراء السفلي، فالانتقال بين القفل والرئيسية والدرج
  /// حركة داخل مكان واحد لا قفز بين تطبيقات.
  Widget _vaultShell(
    BuildContext context, {
    required String subtitle,
    required Widget body,
    Widget? bottomBar,
    VoidCallback? onBack,
    List<Widget> actions = const [],
    bool scrollBody = false,
    String? title,
    IconData leadingIcon = Icons.shield_outlined,
    Widget? floatingButton,
  }) {
    final l10n = AppLocalizations.of(context);
    final content = scrollBody
        ? SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(_pagePad, 4, _pagePad, 16),
            child: body,
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(_pagePad, 4, _pagePad, 12),
            child: body,
          );
    return Scaffold(
      backgroundColor: Colors.transparent, // خلفية التطبيق الموحّدة
      floatingActionButton: floatingButton,
      body: SafeArea(
        child: Column(
          children: [
            // شريط علوي بسيط كما في التصور: رجوع/درع في بطاقة
            // صغيرة، العنوان وحالته، والإجراءات في الطرف.
            Padding(
              padding: const EdgeInsets.fromLTRB(_pagePad, 12, _pagePad, 10),
              child: Row(
                children: [
                  if (onBack != null)
                    _vaultIconButton(
                      context,
                      icon: Icons.arrow_back_rounded,
                      tooltip: l10n.commonBack,
                      onPressed: onBack,
                    )
                  else
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: ThalabPalette.card(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: ThalabPalette.border(context),
                        ),
                      ),
                      child: Icon(
                        leadingIcon,
                        size: 21,
                        color: moreCornerReadable(
                          context,
                          MoreCornerColors.vault,
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title ?? l10n.vaultTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: ThalabPalette.text(context),
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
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
                  for (final a in actions) ...[const SizedBox(width: 8), a],
                ],
              ),
            ),
            Expanded(child: content),
            if (bottomBar != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(_pagePad, 6, _pagePad, 16),
                child: bottomBar,
              ),
          ],
        ),
      ),
    );
  }

  /// البطاقة البنفسجية بالثعلب بالمفتاح — توقيع التصور المعتمد
  /// في الإعداد والرئيسية وورقة الإضافة.
  Widget _vaultHero(
    BuildContext context, {
    required String title,
    required String subtitle,
    String? pill,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: dark
              ? const [Color(0xFF4A3578), Color(0xFF3A2A63)]
              : const [Color(0xFF6A4FA8), Color(0xFF533D8C)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: MoreCalmFloat(
              pulse: true,
              child: Image.asset(
                'assets/images/onboarding/fox_key.webp',
                width: 58,
                height: 58,
                fit: BoxFit.contain,
                cacheWidth: (58 * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 256),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.55,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
                if (pill != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      pill,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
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

  /// زر ＋ العائم البنفسجي في رئيسية الخزنة (التصور المعتمد).
  Widget _vaultFab(BuildContext context, {required VoidCallback? onPressed}) {
    final l10n = AppLocalizations.of(context);
    return FloatingActionButton(
      tooltip: l10n.vaultAddToVault,
      onPressed: onPressed,
      backgroundColor: MoreCornerColors.vault,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: const Icon(Icons.add_rounded, size: 28),
    );
  }

  Widget _vaultIconButton(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    bool danger = false,
  }) {
    final color = danger
        ? ThalabPalette.readable(context, ThalabPalette.accentReadable(context))
        : moreCornerReadable(context, MoreCornerColors.vault);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Color.alphaBlend(
          MoreCornerColors.vault.withValues(
            alpha: ThalabPalette.isDark(context) ? 0.30 : 0.14,
          ),
          ThalabPalette.card(context),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: MoreCornerColors.vault.withValues(
              alpha: ThalabPalette.isDark(context) ? 0.45 : 0.32,
            ),
          ),
        ),
        minimumSize: const Size(48, 48),
      ),
      icon: Icon(icon, size: 20, color: onPressed == null ? null : color),
    );
  }

  /// زر الإجراء الرئيسي الواحد في الخزنة كلها.
  Widget _vaultPrimaryButton(
    BuildContext context, {
    required String label,
    IconData? icon,
    required VoidCallback? onPressed,
  }) {
    final style = FilledButton.styleFrom(
      backgroundColor: MoreCornerColors.vault,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_cardRadius),
      ),
      textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
    );
    return SizedBox(
      width: double.infinity,
      child: icon == null
          ? FilledButton(onPressed: onPressed, style: style, child: Text(label))
          : FilledButton.icon(
              onPressed: onPressed,
              style: style,
              icon: Icon(icon, size: 19),
              label: Text(label),
            ),
    );
  }

  Widget _vaultGhostButton(
    BuildContext context, {
    required String label,
    IconData? icon,
    required VoidCallback? onPressed,
    bool danger = false,
  }) {
    final style = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
      backgroundColor: ThalabPalette.card(context),
      foregroundColor: danger
          ? ThalabPalette.readable(
              context,
              ThalabPalette.accentReadable(context),
            )
          : ThalabPalette.text(context),
      side: BorderSide(color: ThalabPalette.border(context)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_cardRadius),
      ),
      textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
    );
    if (label.isEmpty && icon != null) {
      return OutlinedButton(
        onPressed: onPressed,
        style: style,
        child: Icon(icon, size: 21),
      );
    }
    return icon == null
        ? OutlinedButton(onPressed: onPressed, style: style, child: Text(label))
        : OutlinedButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: 18),
            label: Text(label),
          );
  }

  /// بطاقة الخزنة الواحدة: سطح الثيم + حد هادئ + زاوية واحدة.
  BoxDecoration _vaultCardDecoration(BuildContext context, {Color? tint}) {
    return BoxDecoration(
      color: tint ?? ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(_cardRadius),
      border: Border.all(color: ThalabPalette.border(context)),
    );
  }

  /// شارة أيقونة درج/عنصر: صبغة خفيفة + أيقونة بلون الدرج.
  Widget _vaultBadge(BuildContext context, int tab, {double size = 40}) {
    final tint = _drawerTint(context, tab);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(
          alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
        ),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(_drawerIcon(tab), size: size * 0.52, color: tint),
    );
  }

  /// شارة حالة صغيرة (مشفّرة/عدد/قوة/موعد) بنفس الشكل دائمًا.
  Widget _vaultPill(
    BuildContext context, {
    required String label,
    IconData? icon,
    Color? color,
  }) {
    final c = color ?? moreCornerReadable(context, MoreCornerColors.vault);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: c,
            ),
          ),
        ],
      ),
    );
  }

  /// حقل الخزنة الواحد (بحث/عنوان/سر/محتوى) في كل الأوراق.
  InputDecoration _vaultFieldDecoration(
    BuildContext context, {
    String? label,
    String? hint,
    IconData? prefixIcon,
    Widget? suffixIcon,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: ThalabPalette.border(context)),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon == null
          ? null
          : Icon(
              prefixIcon,
              size: 19,
              color: moreCornerReadable(context, MoreCornerColors.vault),
            ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: ThalabPalette.card(context),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: moreCornerReadable(context, MoreCornerColors.vault),
          width: 1.6,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    );
  }

  /// شريحة فلتر/اختيار واحدة (فلاتر الدرج، وسوم، انتهاء ذاتي).
  Widget _vaultChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    const accent = MoreCornerColors.vault;
    return Material(
      color: selected ? accent : ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? accent : ThalabPalette.border(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? Colors.white : ThalabPalette.muted(context),
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : ThalabPalette.text(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// فتح درج من أي مكان (رفّ/بطاقة/بحث): نفس الانتقال ونفس
  /// تصفير الفلتر، والبحث يبقى كما هو إن كان جاريًا.
  void _openDrawer(int tab) {
    Haptics.selectionClick();
    _setState(() {
      _tab = tab;
      _drawerOpen = true;
      _vaultFilter = 0;
    });
  }

  // ---------------------------------------------------------- الحالات
  /// حالة فارغة/لا نتائج/خطأ واحدة: أيقونة هادئة + عنوان + شرح
  /// + إجراء واحد واضح، بدل فراغ صامت أو نص يتيم.
  Widget _vaultEmptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // الثعلب بالمفتاح في الحالة الفارغة كما في التصور،
            // والأيقونة شارة صغيرة بجانبه لا بديل عنه.
            Stack(
              alignment: AlignmentDirectional.bottomEnd,
              children: [
                ExcludeSemantics(
                  child: MoreCalmFloat(
                    pulse: true,
                    child: Image.asset(
                      'assets/images/onboarding/fox_key.webp',
                      width: 92,
                      height: 92,
                      fit: BoxFit.contain,
                      cacheWidth: (92 * MediaQuery.devicePixelRatioOf(context))
                          .ceil()
                          .clamp(1, 320),
                    ),
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: ThalabPalette.card(context),
                    shape: BoxShape.circle,
                    border: Border.all(color: ThalabPalette.border(context)),
                  ),
                  child: Icon(
                    icon,
                    size: 17,
                    color: moreCornerReadable(context, MoreCornerColors.vault),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: ThalabPalette.text(context),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: ThalabPalette.muted(context),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              _vaultPrimaryButton(
                context,
                label: actionLabel,
                icon: Icons.add_rounded,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// تحميل واحد: مؤشر + نص مفهوم، لا دوران صامت.
  Widget _vaultLoading(BuildContext context, String label) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 14),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ThalabPalette.muted(context),
            ),
          ),
        ],
      ),
    );
  }

  /// تنبيه داخل الشاشة (تحذير/معلومة) بنفس بطاقة الخزنة.
  Widget _vaultNotice(
    BuildContext context, {
    required IconData icon,
    required String text,
    bool warning = false,
  }) {
    final color = warning
        ? ThalabPalette.readable(context, ThalabPalette.gold)
        : ThalabPalette.accentIcon(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: ThalabPalette.isDark(context) ? 0.14 : 0.10,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                height: 1.65,
                fontWeight: FontWeight.w600,
                color: ThalabPalette.text(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- الأوراق والحوارات
  /// ورقة سفلية واحدة لكل الخزنة: مقبض + عنوان + محتوى، بنفس
  /// الزاوية والحشوة، وتُغلق بنفس الطريقة.
  Future<T?> _vaultSheet<T>(
    BuildContext context, {
    required String title,
    IconData? icon,
    int? drawerTab,
    required List<Widget> children,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ThalabPalette.background(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(_sheetRadius)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(_pagePad, 10, _pagePad, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: ThalabPalette.border(ctx),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (drawerTab != null) ...[
                    _vaultBadge(ctx, drawerTab),
                    const SizedBox(width: 11),
                  ] else if (icon != null) ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: ThalabPalette.accent(ctx).withValues(
                          alpha: ThalabPalette.isDark(ctx) ? 0.18 : 0.12,
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        icon,
                        size: 21,
                        color: ThalabPalette.accentIcon(ctx),
                      ),
                    ),
                    const SizedBox(width: 11),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ThalabPalette.text(ctx),
                      ),
                    ),
                  ),
                  _vaultIconButton(
                    ctx,
                    icon: Icons.close_rounded,
                    tooltip: AppLocalizations.of(ctx).commonCancel,
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  /// صف إجراء داخل ورقة (إضافة/عنصر/إعدادات): أيقونة + عنوان +
  /// شرح + سهم، بنفس شكل صفوف القوائم.
  Widget _vaultActionRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    bool danger = false,
    int? drawerTab,
  }) {
    final color = danger
        ? ThalabPalette.readable(context, ThalabPalette.accentReadable(context))
        : (drawerTab != null
              ? _drawerTint(context, drawerTab)
              : ThalabPalette.accentIcon(context));
    return Material(
      color: ThalabPalette.card(context),
      borderRadius: BorderRadius.circular(_cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(_cardRadius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: _vaultCardDecoration(context)
              .copyWith(color: Colors.transparent),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(
                    alpha: ThalabPalette.isDark(context) ? 0.18 : 0.12,
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: danger ? color : ThalabPalette.text(context),
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.45,
                          color: ThalabPalette.muted(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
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

  /// حوار تأكيد واحد لكل الخزنة (حذف/مسح/نسيان/يتيم): أيقونة
  /// + عنوان + شرح + إلغاء/تأكيد بنفس الأزرار، والخطر بلونه.
  Future<bool> _vaultConfirmDialog(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
    required String confirmLabel,
    bool danger = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    final color = danger
        ? ThalabPalette.readable(context, ThalabPalette.accentReadable(context))
        : ThalabPalette.accentIcon(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ThalabPalette.card(ctx),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: ThalabPalette.border(ctx)),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(
                  alpha: ThalabPalette.isDark(ctx) ? 0.18 : 0.12,
                ),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 21, color: color),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: ThalabPalette.text(ctx),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          body,
          style: TextStyle(
            fontSize: 13,
            height: 1.7,
            color: ThalabPalette.muted(ctx),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: _vaultGhostButton(
                  ctx,
                  label: l10n.commonCancel,
                  onPressed: () => Navigator.pop(ctx, false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: danger
                        ? ThalabPalette.accentReadable(context)
                        : ThalabPalette.accent(ctx),
                    foregroundColor: danger
                        ? ThalabPalette.ivory
                        : ThalabPalette.onAccent(ctx),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(_cardRadius),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Text(confirmLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return ok ?? false;
  }
}
