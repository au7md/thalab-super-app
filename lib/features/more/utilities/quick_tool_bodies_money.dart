part of 'quick_utilities.dart';

/// أداة الزكاة — اتقصّت من quick_tool_bodies.dart زي ما هي.

class _ZakatCalculatorBody extends StatefulWidget {
  /// رصيد مقترح من «مصروفاتي» بتأكيد صريح؛ قابل للتعديل كأي إدخال.
  final String? initialCashText;
  const _ZakatCalculatorBody({this.initialCashText});

  @override
  State<_ZakatCalculatorBody> createState() => _ZakatCalculatorBodyState();
}
class _ZakatCalculatorBodyState extends State<_ZakatCalculatorBody> {
  final _cashCtrl = TextEditingController();
  final _goldGramsCtrl = TextEditingController();
  final _silverGramsCtrl = TextEditingController();
  final _tradeCtrl = TextEditingController();
  final _otherCtrl = TextEditingController();
  final _debtCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _silverPriceCtrl = TextEditingController();
  int _karat = 21;
  bool _deductDebts = true; // كما كان قبل إضافة الخيار.
  NisabBasis _basis = NisabBasis.gold; // كما كان قبل إضافة الخيار.
  List<ZakatHistoryEntry> _history = const [];

  @override
  void initState() {
    super.initState();
    if (widget.initialCashText != null) {
      _cashCtrl.text = widget.initialCashText!;
    }
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _priceCtrl.text = prefs.getString('zakat_gold_price_24') ?? '';
      _silverPriceCtrl.text = prefs.getString('zakat_silver_price') ?? '';
      _history = decodeZakatHistory(prefs.getString(ZakatMath.historyKey));
    });
  }

  Future<void> _savePrice(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value.trim());
  }

  Future<void> _saveToHistory(ZakatResult result) async {
    final nisab = result.nisab;
    final zakat = result.zakat;
    if (nisab == null || zakat == null) return;
    final entry = ZakatHistoryEntry(
      atMs: DateTime.now().millisecondsSinceEpoch,
      net: result.net,
      nisab: nisab,
      zakat: zakat,
      basis: _basis,
      deductDebts: _deductDebts,
    );
    final next = prependZakatHistory(_history, entry);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ZakatMath.historyKey, encodeZakatHistory(next));
    if (!mounted) return;
    setState(() => _history = next);
    Haptics.lightImpact();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).zakatSaved),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ZakatMath.historyKey);
    if (!mounted) return;
    setState(() => _history = const []);
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _goldGramsCtrl.dispose();
    _silverGramsCtrl.dispose();
    _tradeCtrl.dispose();
    _otherCtrl.dispose();
    _debtCtrl.dispose();
    _priceCtrl.dispose();
    _silverPriceCtrl.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? suffix,
    String? saveKey,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) {
          setState(() {});
          if (saveKey != null) _savePrice(saveKey, c.text);
        },
        decoration: toolInput(context, label, suffix: suffix),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    double v(TextEditingController c) => parseNum(c.text) ?? 0;
    final cash = v(_cashCtrl);
    final trade = v(_tradeCtrl);
    final other = v(_otherCtrl);
    final result = computeZakat(
      ZakatInputs(
        cash: cash,
        goldGrams: v(_goldGramsCtrl),
        goldKarat: _karat,
        goldPricePerGram24: v(_priceCtrl),
        silverGrams: v(_silverGramsCtrl),
        silverPricePerGram: v(_silverPriceCtrl),
        tradeGoods: trade,
        otherAssets: other,
        debts: v(_debtCtrl),
        deductDebts: _deductDebts,
        basis: _basis,
      ),
    );
    final zakat = result.zakat;
    final String status;
    if (zakat == null) {
      status = _basis == NisabBasis.gold
          ? l10n.zakatNeedGoldPrice
          : l10n.zakatNeedSilverPrice;
    } else if (result.reachesNisab!) {
      status = l10n.zakatReached;
    } else {
      status = l10n.zakatBelow(fmtNum(result.shortfall!, decimals: 2));
    }
    final zakatText = zakat == null ? '—' : fmtNum(zakat, decimals: 2);

    String money(double x) => fmtNum(x, decimals: 2);
    final breakdown = <(String, double)>[
      (l10n.zakatRowCash, cash),
      (l10n.zakatRowGold, result.goldValue),
      (l10n.zakatRowSilver, result.silverValue),
      (l10n.zakatRowTrade, trade),
      (l10n.zakatRowOther, other),
      (l10n.zakatRowGross, result.gross),
      if (result.debtDeducted > 0) (l10n.zakatRowDebt, -result.debtDeducted),
      (l10n.zakatRowNet, result.net),
      if (result.nisab != null) (l10n.zakatRowNisab, result.nisab!),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          _priceCtrl,
          l10n.zakatGoldPrice,
          suffix: l10n.zakatCurrency,
          saveKey: 'zakat_gold_price_24',
        ),
        _field(
          _silverPriceCtrl,
          l10n.zakatSilverPrice,
          suffix: l10n.zakatCurrency,
          saveKey: 'zakat_silver_price',
        ),
        _field(_cashCtrl, l10n.zakatCash),
        Row(
          children: [
            Expanded(child: _field(_goldGramsCtrl, l10n.zakatGoldGrams)),
            const SizedBox(width: 8),
            SizedBox(
              width: 130,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _karat,
                  decoration: InputDecoration(labelText: l10n.zakatKarat),
                  items: const [24, 21, 18]
                      .map(
                        (k) => DropdownMenuItem(
                          value: k,
                          child: Text(l10n.zakatKaratValue('$k')),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _karat = value ?? 21),
                ),
              ),
            ),
          ],
        ),
        _field(_silverGramsCtrl, l10n.zakatSilverGrams),
        _field(_tradeCtrl, l10n.zakatTradeGoods),
        _field(_otherCtrl, l10n.zakatOtherAssets),
        _field(_debtCtrl, l10n.zakatDebts),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.zakatDeductDebts),
          subtitle: Text(l10n.zakatDeductDebtsSub),
          value: _deductDebts,
          onChanged: (value) => setState(() => _deductDebts = value),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.zakatNisabBasis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        const SizedBox(height: 6),
        ToolModeSwitch(
          labels: [l10n.zakatBasisGold, l10n.zakatBasisSilver],
          selected: _basis == NisabBasis.gold ? 0 : 1,
          onChanged: (i) => setState(
            () => _basis = i == 0 ? NisabBasis.gold : NisabBasis.silver,
          ),
        ),
        ToolHint(l10n.zakatBasisNote),
        const SizedBox(height: 10),
        // النتيجة تُعلن لقارئ الشاشة عند تغيّرها، وحركتها تحترم
        // تقليل الحركة عبر ThalabMotion.
        Semantics(
          liveRegion: true,
          label: '${l10n.zakatDueTitle}: $zakatText. $status',
          child: AnimatedSwitcher(
            duration: ThalabMotion.effective(context, ThalabMotion.navItem),
            child: ToolGradientCard(
              key: ValueKey(zakatText),
              title: l10n.zakatDueTitle,
              value: zakatText,
              sub: status,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.zakatBreakdown,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        const SizedBox(height: 4),
        for (final (label, amount) in breakdown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(label)),
                Text(
                  money(amount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: zakat == null ? null : () => _saveToHistory(result),
                icon: const Icon(Icons.bookmark_add_rounded, size: 18),
                label: Text(l10n.zakatSaveHistory),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: zakat == null
                    ? null
                    : () => copyWithToast(
                          context,
                          '${l10n.zakatDueTitle}: $zakatText\n'
                          '${l10n.zakatRowNet}: ${money(result.net)}\n'
                          '${l10n.zakatRowNisab}: ${money(result.nisab!)}',
                          message: l10n.zakatCopied,
                        ),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(l10n.zakatCopyResult),
              ),
            ),
          ],
        ),
        ToolHint(l10n.zakatHawlNote),
        ToolHint(l10n.zakatSources),
        ToolHint(l10n.zakatDisclaimer),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.zakatHistory,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    l10n.zakatHistoryNote,
                    style: TextStyle(
                      fontSize: 11,
                      color: thalabMuted(context),
                    ),
                  ),
                ],
              ),
            ),
            if (_history.isNotEmpty)
              IconButton(
                tooltip: l10n.zakatClearHistory,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: _clearHistory,
              ),
          ],
        ),
        if (_history.isEmpty)
          ToolHint(l10n.zakatHistoryEmpty)
        else
          for (final entry in _history)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(_historyDate(entry.atMs))),
                  Expanded(
                    child: Text(
                      '${l10n.zakatRowNet}: ${money(entry.net)}',
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: thalabMuted(context)),
                    ),
                  ),
                  Text(
                    money(entry.zakat),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  String _historyDate(int atMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(atMs);
    String two(int x) => x.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }
}
