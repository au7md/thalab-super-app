part of 'academic_hub.dart';

/// تبويب حاسبة GPA بلغة «لوحة حية»: بطل معدل متدرج بنص حبر
/// (فصل + تراكمي متوقع)، وكارتا المعدل السابق وهدف تراكمي
/// مستقلان — الهدف يحسب معدل الفصل المطلوب بصدق
/// (محقق/ممكن/مستحيل) — وكل مادة كارت مخصص بسطرين (الاسم
/// وأفعاله ثم الساعات والتقدير) بلا تزاحم ولا قص، مع تكرار
/// مادة ومسح الكل بتراجع. التخزين كما هو (`thalab_gpa_courses_v2`
/// و`thalab_gpa_prev_v1`، والهدف حقل إضافي داخل الثاني يقرأه
/// الإصدار القديم بتجاهله).

class _GpaCalculatorTab extends StatefulWidget {
  const _GpaCalculatorTab();

  @override
  State<_GpaCalculatorTab> createState() => _GpaCalculatorTabState();
}

class _GpaCalculatorTabState extends State<_GpaCalculatorTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const _kCourses = 'thalab_gpa_courses_v2';
  static const _kPrev = 'thalab_gpa_prev_v1';

  List<Map<String, dynamic>> _courses = [
    {'name': '', 'credits': 3, 'grade': 4.0},
    {'name': '', 'credits': 3, 'grade': 3.7},
  ];
  final _prevCreditsCtrl = TextEditingController();
  final _prevGpaCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _prevCreditsCtrl.dispose();
    _prevGpaCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  static String _trimNum(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kCourses);
    if (raw != null && raw.isNotEmpty) {
      // محصّن: قيمة مشوّهة لا توقّع التبويب، وساعات خارج 1..6
      // لا تكسر قائمة الاختيار.
      _courses = parseGpaCourses(raw);
    }
    final prev = parsePrevGpa(prefs.getString(_kPrev));
    if (prev != null) {
      _prevCreditsCtrl.text = _trimNum(prev.credits);
      _prevGpaCtrl.text = _trimNum(prev.gpa);
    }
    // الهدف حقل إضافي في نفس JSON السابق؛ تلفه لا يوقع شيئًا.
    try {
      final decoded = jsonDecode(prefs.getString(_kPrev) ?? '');
      if (decoded is Map && decoded['target'] is num) {
        final t = (decoded['target'] as num).toDouble();
        if (t > 0 && t <= 4) _targetCtrl.text = _trimNum(t);
      }
    } catch (e) {
      ErrorLog.instance.record(
        'study: GPA target JSON unreadable',
        StackTrace.current,
        kind: 'study',
        where: 'study:gpa-target-decode',
        errorType: '${e.runtimeType}',
      );
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCourses, jsonEncode(_courses));
    await prefs.setString(
      _kPrev,
      jsonEncode({
        'credits': parseLocalizedNumber(_prevCreditsCtrl.text) ?? 0,
        'gpa': parseLocalizedNumber(_prevGpaCtrl.text) ?? 0,
        'target': parseLocalizedNumber(_targetCtrl.text) ?? 0,
      }),
    );
  }

  void _change(VoidCallback fn) {
    setState(fn);
    _save();
  }

  void _snackUndo(String message, VoidCallback onUndo) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(label: l10n.studentsUndo, onPressed: onUndo),
        ),
      );
  }

  Widget _targetCard(
    BuildContext context, {
    required double? prevCredits,
    required double? prevGpa,
    required int semesterCredits,
    required double? expectedCumulative,
  }) {
    final l10n = AppLocalizations.of(context);
    final target = parseLocalizedNumber(_targetCtrl.text);
    final needed = requiredSemesterGpa(
      prevCredits: prevCredits,
      prevGpa: prevGpa,
      semesterCredits: semesterCredits,
      target: target,
    );
    String? verdict;
    Color? verdictColor;
    if (_targetCtrl.text.trim().isNotEmpty) {
      if (needed == null) {
        verdict = l10n.studentsGpaTargetInvalid;
        verdictColor = ThalabPalette.readable(
          context,
          ThalabPalette.accentReadable(context),
        );
      } else if (needed <= 0 ||
          (expectedCumulative != null &&
              target != null &&
              expectedCumulative >= target)) {
        verdict = l10n.studentsGpaTargetReached;
        verdictColor = ThalabPalette.readable(context, ThalabPalette.sage);
      } else if (needed > 4) {
        verdict = l10n.studentsGpaTargetImpossible;
        verdictColor = ThalabPalette.readable(
          context,
          ThalabPalette.accentReadable(context),
        );
      } else {
        verdict = l10n.studentsGpaNeeded(
          needed.toStringAsFixed(2),
          target!.toStringAsFixed(2),
        );
        verdictColor = ThalabPalette.readable(
          context,
          ThalabPalette.accentClay(context),
        );
      }
    }
    return _cornerPanel(
      context,
      accent: ThalabPalette.sage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const MoreCornerIcon(
                icon: Icons.flag_rounded,
                accent: ThalabPalette.sage,
                size: 40,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  l10n.studentsGpaTargetTitle,
                  style: TextStyle(
                    color: ThalabPalette.text(context),
                    fontSize: ThalabType.bodyLg,
                    fontWeight: ThalabType.bold,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _targetCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _change(() {}),
            decoration: _cornerFieldDecoration(
              context,
              accent: ThalabPalette.sage,
              labelText: l10n.studentsGpaTargetHint,
            ),
          ),
          if (verdict != null) ...[
            const SizedBox(height: 10),
            Text(
              verdict,
              style: TextStyle(
                color: verdictColor,
                fontSize: ThalabType.bodySm,
                fontWeight: ThalabType.heavy,
                height: ThalabType.captionLineHeight,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    if (!_loaded) {
      return Center(
        child: CircularProgressIndicator(
          color: ThalabPalette.accentClay(context),
        ),
      );
    }
    final s = semesterGpa(_courses);
    final prevCredits = parseLocalizedNumber(_prevCreditsCtrl.text);
    final prevGpa = parseLocalizedNumber(_prevGpaCtrl.text);
    final cum = cumulativeGpa(
      prevCredits: prevCredits,
      prevGpa: prevGpa,
      semesterCredits: s.credits,
      semesterGpaValue: s.gpa,
    );
    // تنبيه صادق بدل رقم مستحيل: كتب شيئًا في السابق ولا يصلح للحساب.
    final prevInvalid =
        (_prevCreditsCtrl.text.trim().isNotEmpty ||
            _prevGpaCtrl.text.trim().isNotEmpty) &&
        cum == null;
    final shown = cum ?? s.gpa;

    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: BoxDecoration(
            gradient: ThalabPalette.heroGradient(context),
            borderRadius: BorderRadius.circular(ThalabRadius.card),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.school_rounded,
                    size: 19,
                    color: ThalabPalette.onHero(context),
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      cum == null
                          ? l10n.studentsGpaSemester
                          : l10n.studentsGpaCumulative,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: ThalabPalette.onHero(context)
                            .withValues(alpha: 0.85),
                        fontSize: ThalabType.body,
                        fontWeight: ThalabType.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                shown == null ? '—' : shown.toStringAsFixed(2),
                style: TextStyle(
                  color: ThalabPalette.onHero(context),
                  fontSize: 46,
                  fontWeight: ThalabType.heavy,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.studentsGpaSemesterCredits('${s.credits}') +
                    (cum == null || s.gpa == null
                        ? ''
                        : '  •  ${l10n.studentsGpaSemesterPart(s.gpa!.toStringAsFixed(2))}'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: ThalabPalette.onHero(context).withValues(alpha: 0.85),
                  fontSize: ThalabType.bodySm,
                  fontWeight: ThalabType.semibold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.studentsGpaPoints(
                  gpaTotalPoints(_courses).toStringAsFixed(1),
                ),
                style: TextStyle(
                  color: ThalabPalette.onHero(context).withValues(alpha: 0.85),
                  fontSize: ThalabType.bodySm,
                  fontWeight: ThalabType.semibold,
                ),
              ),
            ],
          ),
        ),
        moreCornerGap,
        _cornerPanel(
          context,
          accent: ThalabPalette.accentClay(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MoreCornerIcon(
                    icon: Icons.history_rounded,
                    accent: ThalabPalette.accentClay(context),
                    size: 40,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      l10n.studentsGpaPrevTitle,
                      style: TextStyle(
                        color: ThalabPalette.text(context),
                        fontSize: ThalabType.bodyLg,
                        fontWeight: ThalabType.bold,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _prevCreditsCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _change(() {}),
                      decoration: _cornerFieldDecoration(
                        context,
                        accent: ThalabPalette.accentClay(context),
                        labelText: l10n.studentsGpaPrevCredits,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _prevGpaCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _change(() {}),
                      decoration: _cornerFieldDecoration(
                        context,
                        accent: ThalabPalette.accentClay(context),
                        labelText: l10n.studentsGpaPrevValue,
                      ),
                    ),
                  ),
                ],
              ),
              if (prevInvalid) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 17,
                      color: ThalabPalette.readable(
                        context,
                        ThalabPalette.accentReadable(context),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        l10n.studentsGpaPrevInvalid,
                        style: TextStyle(
                          color: ThalabPalette.readable(
                            context,
                            ThalabPalette.accentReadable(context),
                          ),
                          fontSize: ThalabType.bodySm,
                          fontWeight: ThalabType.semibold,
                          height: ThalabType.captionLineHeight,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        moreCornerGap,
        _targetCard(
          context,
          prevCredits: prevCredits,
          prevGpa: prevGpa,
          semesterCredits: s.credits,
          expectedCumulative: cum,
        ),
        MoreCornerSectionTitle(
          title: l10n.studentsTabGpa,
          icon: Icons.calculate_rounded,
        ),
        if (_courses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              l10n.studentsGpaNoCourses,
              textAlign: TextAlign.center,
              style: TextStyle(color: ThalabPalette.muted(context)),
            ),
          ),
        for (var i = 0; i < _courses.length; i++) ...[
          _courseRow(context, i),
          moreCornerGap,
        ],
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: ThalabPalette.readable(
              context,
              ThalabPalette.accentClay(context),
            ),
            backgroundColor: ThalabPalette.accentClay(context)
                .withValues(alpha: ThalabPalette.isDark(context) ? 0.16 : 0.08),
            side: BorderSide(
              color: ThalabPalette.accentClay(context).withValues(alpha: 0.5),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ThalabRadius.lg),
            ),
            textStyle: const TextStyle(
              fontWeight: ThalabType.heavy,
              fontSize: ThalabType.bodyLg,
            ),
          ),
          onPressed: () => _change(
            () => _courses.add({'name': '', 'credits': 3, 'grade': 4.0}),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.studentsGpaAddCourse),
        ),
        if (_courses.isNotEmpty) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: ThalabPalette.readable(
                context,
                ThalabPalette.accentReadable(context),
              ),
            ),
            onPressed: () {
              final removed = List<Map<String, dynamic>>.from(_courses);
              _change(() => _courses = []);
              _snackUndo(l10n.studentsGpaCleared, () {
                _change(() => _courses = removed);
              });
            },
            icon: const Icon(Icons.delete_sweep_outlined, size: 18),
            label: Text(l10n.studentsGpaClearAll),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          l10n.studentsGpaNote,
          style: TextStyle(
            color: ThalabPalette.muted(context),
            fontSize: ThalabType.captionLg,
            height: ThalabType.captionLineHeight,
          ),
        ),
      ],
    );
  }

  Widget _courseRow(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    final course = _courses[i];
    final grade = (course['grade'] as num).toDouble();
    // تقدير محفوظ خارج السلّم (استيراد) يظهر كخيار إضافي بدل كسر القائمة.
    final gradeItems = [
      ..._gradeScale,
      if (!_gradeScale.any((e) => e.value == grade))
        MapEntry(grade.toStringAsFixed(2), grade),
    ];
    final accent = _subjectAccents[i % _subjectAccents.length];
    return _cornerPanel(
      context,
      accent: accent,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 14),
      child: Column(
        children: [
          Row(
            children: [
              MoreCornerIcon(
                icon: Icons.menu_book_rounded,
                accent: accent,
                size: 42,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: TextFormField(
                  // مفتاح بهوية المادة: الحذف/التكرار لا يخلط النصوص.
                  key: ObjectKey(course),
                  initialValue: '${course['name'] ?? ''}',
                  decoration: InputDecoration(
                    labelText: l10n.studentsGpaCourseName,
                    hintText: l10n.studentsGpaCourseFallback('${i + 1}'),
                    isDense: true,
                    border: InputBorder.none,
                    labelStyle: TextStyle(
                      color: ThalabPalette.muted(context),
                      fontSize: ThalabType.bodySm,
                    ),
                  ),
                  style: TextStyle(
                    fontWeight: ThalabType.bold,
                    fontSize: ThalabType.bodyLg,
                    color: ThalabPalette.text(context),
                  ),
                  onChanged: (v) {
                    // بلا setState: إعادة البناء أثناء الكتابة تفقد التركيز.
                    course['name'] = v.trim();
                    _save();
                  },
                ),
              ),
              _cornerIconButton(
                context,
                icon: Icons.copy_outlined,
                accent: accent,
                tooltip: l10n.studentsGpaDuplicateCourse,
                onPressed: () => _change(
                  () =>
                      _courses.insert(i + 1, Map<String, dynamic>.from(course)),
                ),
              ),
              const SizedBox(width: 6),
              _cornerIconButton(
                context,
                icon: Icons.delete_outline_rounded,
                accent: ThalabPalette.accentReadable(context),
                tooltip: l10n.studentsDeleteSubject,
                onPressed: () => _change(() => _courses.removeAt(i)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _dropdownPill<int>(
                  context,
                  accent: accent,
                  semanticsLabel: l10n.studentsGpaCreditsLabel,
                  value: (course['credits'] as num).toInt().clamp(1, 6),
                  items: [1, 2, 3, 4, 5, 6]
                      .map(
                        (cr) => DropdownMenuItem(
                          value: cr,
                          child: Text(l10n.studentsGpaCreditsUnit('$cr')),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _change(() => course['credits'] = v);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _dropdownPill<double>(
                  context,
                  accent: accent,
                  semanticsLabel: l10n.studentsGpaGradeLabel,
                  value: grade,
                  items: gradeItems
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.value,
                          child: Text(e.key),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _change(() => course['grade'] = v);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// قائمة اختيار داخل رقعة مظللة بلون المادة، بعرض كامل لعمودها
  /// فلا تُقص القيم ولا تتزاحم مع اسم المادة.
  Widget _dropdownPill<T>(
    BuildContext context, {
    required Color accent,
    required String semanticsLabel,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    final dark = ThalabPalette.isDark(context);
    return Container(
      padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: dark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(ThalabRadius.md),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Semantics(
        label: semanticsLabel,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            icon: Icon(
              Icons.expand_more_rounded,
              color: ThalabPalette.readable(context, accent),
            ),
            style: TextStyle(
              fontWeight: ThalabType.bold,
              fontSize: ThalabType.body,
              color: ThalabPalette.text(context),
            ),
            dropdownColor: ThalabPalette.card(context),
            borderRadius: BorderRadius.circular(ThalabRadius.md),
            items: items,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}
