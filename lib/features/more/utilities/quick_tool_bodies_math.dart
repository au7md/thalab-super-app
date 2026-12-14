part of 'quick_utilities.dart';

/// أدوات الحساب: النسبة وتاريخ الفرق — اتقصّت من quick_tool_bodies.dart زي ما هي.

class _PercentCalculatorBody extends StatefulWidget {
  const _PercentCalculatorBody();

  @override
  State<_PercentCalculatorBody> createState() => _PercentCalculatorBodyState();
}
class _PercentCalculatorBodyState extends State<_PercentCalculatorBody> {
  int _mode = 0;
  final _aCtrl = TextEditingController();
  final _bCtrl = TextEditingController();

  @override
  void dispose() {
    _aCtrl.dispose();
    _bCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final a = parseNum(_aCtrl.text);
    final b = parseNum(_bCtrl.text);
    double? result;
    var divZero = false;
    if (a != null && b != null) {
      result = switch (_mode) {
        0 => percentOf(a, b),
        1 => percentRatio(a, b),
        _ => percentChange(a, b),
      };
      divZero = result == null;
    }
    final formatted = result == null
        ? '—'
        : _mode == 0
            ? fmtNum(result, decimals: 4)
            : l10n.percentValue(fmtNum(result, decimals: 4));
    final labels = switch (_mode) {
      0 => (l10n.percentLabel, l10n.percentValueLabel),
      1 => (l10n.percentPartLabel, l10n.percentWholeLabel),
      _ => (l10n.percentFromLabel, l10n.percentToLabel),
    };

    Widget field(TextEditingController c, String label) => TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(context, label),
        );

    return Column(
      children: [
        ToolModeSwitch(
          labels: [
            l10n.percentModeOf,
            l10n.percentModeRatio,
            l10n.percentModeChange,
          ],
          selected: _mode,
          onChanged: (i) => setState(() => _mode = i),
        ),
        const SizedBox(height: 14),
        field(_aCtrl, labels.$1),
        const SizedBox(height: 10),
        field(_bCtrl, labels.$2),
        const SizedBox(height: 16),
        ToolResultCard(
          title: l10n.percentResult,
          value: formatted,
          valueSize: 28,
          sub: divZero ? l10n.percentDivZero : null,
          copyText: result == null ? null : formatted,
        ),
        ToolHint(l10n.percentHint),
      ],
    );
  }
}
class _DateDiffBody extends StatefulWidget {
  const _DateDiffBody();

  @override
  State<_DateDiffBody> createState() => _DateDiffBodyState();
}
class _DateDiffBodyState extends State<_DateDiffBody> {
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  final _addCtrl = TextEditingController();

  @override
  void dispose() {
    _addCtrl.dispose();
    super.dispose();
  }

  String _fmt(DateTime d) => '${d.year}/${d.month}/${d.day}';

  Future<void> _pick(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _start : _end,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
      } else {
        _end = picked;
      }
    });
  }

  Widget _dateTile(String label, DateTime value, bool isStart) {
    return ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: ThalabTheme.foxOrange),
      ),
      title: Text(label, style: const TextStyle(fontSize: 12)),
      subtitle: Text(
        _fmt(value),
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
      trailing: Icon(
        Icons.calendar_month_rounded,
        color: ThalabTheme.foxOrange,
      ),
      onTap: () => _pick(isStart),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final diff = calendarDaysBetween(_start, _end);
    final weeks = diff.abs() ~/ 7;
    final restDays = diff.abs() % 7;
    final add = parseNum(_addCtrl.text);
    final added = (add == null || add != add.truncateToDouble())
        ? null
        : addCalendarDays(_start, add.toInt());

    return Column(
      children: [
        _dateTile(l10n.dateStartLabel, _start, true),
        const SizedBox(height: 10),
        _dateTile(l10n.dateEndLabel, _end, false),
        const SizedBox(height: 16),
        ToolResultCard(
          title: l10n.dateDiffResult,
          value: '$diff ${l10n.dateDays}',
          valueSize: 28,
          sub: '$weeks ${l10n.dateWeeks} + $restDays ${l10n.dateDays}',
          copyText: '${_fmt(_start)} ← ${_fmt(_end)}: $diff ${l10n.dateDays}',
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _addCtrl,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          onChanged: (_) => setState(() {}),
          decoration: toolInput(context, l10n.dateAddLabel),
        ),
        if (added != null) ...[
          const SizedBox(height: 12),
          ToolGradientCard(
            title: l10n.dateAddResult,
            value: _fmt(added),
            copyText: _fmt(added),
          ),
        ],
        ToolHint(l10n.dateDiffHint),
      ],
    );
  }
}
