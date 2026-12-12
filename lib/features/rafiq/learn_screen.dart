// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/adhkar_data.dart';
import '../../core/design/components.dart';
import '../../core/design/tokens.dart';

/// تعلّم: اسم من أسماء الله كل يوم، مع معناه، وتحته القائمة الكاملة للتصفح.
/// المحتوى كله من adhkar_data الموجود في التطبيق — مفيش نص ديني مكتوب هنا.
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  static const String _indexKey = 'learn_allah_name_index';
  int _index = 0;
  bool _loading = true;

  List<AllahNameItem> get _names => AdhkarRepository.namesOfAllah;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _index = (prefs.getInt(_indexKey) ?? 0).clamp(0, _names.length - 1);
      _loading = false;
    });
  }

  Future<void> _next() async {
    final prefs = await SharedPreferences.getInstance();
    final next = (_index + 1) % _names.length;
    await prefs.setInt(_indexKey, next);
    if (!mounted) return;
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final ink = ThalabPalette.ink(context);
    // لون تعلّم الخاص، مش لون حصن المسلم.
    final hue = const Color(0xFF9C3D63);
    final current = _names[_index];

    return Scaffold(
      backgroundColor: ThalabPalette.bgBottom(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text('تعلّم', style: ThalabType.h2.copyWith(color: ink)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                ThalabEntrance(
                  index: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                    decoration: BoxDecoration(
                      color: hue.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(ThalabRadius.hero),
                      border: Border.all(color: hue.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text('اسم اليوم',
                                style: ThalabType.caption.copyWith(
                                    fontWeight: FontWeight.w800, color: hue)),
                            const Spacer(),
                            Text('${_index + 1} من ${_names.length}',
                                style: ThalabType.caption.copyWith(
                                    color: ThalabPalette.inkTertiary(context))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          current.name,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: ThalabType.display.copyWith(
                            fontSize: 34,
                            height: 1.4,
                            color: ThalabPalette.gold(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          current.meaning,
                          textAlign: TextAlign.center,
                          style: ThalabType.body.copyWith(
                              color: ThalabPalette.inkSecondary(context)),
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: _next,
                            // التالي في RTL بيشاور لليسار. بنثبّت الاتجاه
                            // صريح بدل ما نعتمد على قلب الأيقونة.
                            icon: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Icon(Icons.arrow_back_rounded,
                                  size: 16, color: hue),
                            ),
                            label: Text('الاسم اللي بعده',
                                style: ThalabType.label.copyWith(
                                    fontWeight: FontWeight.w800, color: hue)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: ThalabSpace.x5),
                const ThalabSectionHeader('كل الأسماء',
                    padding: EdgeInsets.only(bottom: ThalabSpace.x2)),
                for (var i = 0; i < _names.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: ThalabSpace.x2),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: i == _index
                            ? hue.withValues(alpha: 0.10)
                            : ThalabPalette.surface(context),
                        borderRadius: BorderRadius.circular(ThalabRadius.inner),
                        border: Border.all(
                            color: i == _index
                                ? hue.withValues(alpha: 0.45)
                                : ThalabPalette.line(context)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 26,
                            child: Text('${i + 1}',
                                style: ThalabType.caption.copyWith(
                                    color: ThalabPalette.inkTertiary(context),
                                    fontWeight: FontWeight.w800)),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_names[i].name,
                                    textDirection: TextDirection.rtl,
                                    style: ThalabType.bodySm.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: ink)),
                                Text(_names[i].meaning,
                                    style: ThalabType.caption.copyWith(
                                        color: ThalabPalette.inkSecondary(
                                            context))),
                              ],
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
}
