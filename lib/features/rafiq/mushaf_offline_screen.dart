// تحميل صفحات المصحف للعمل بدون إنترنت.
// ignore_for_file: deprecated_member_use
//
// الصور مش محزومة جوه التطبيق (604 صفحة = حوالي 85 ميجا). الشاشة دي بتخلي
// المستخدم ينزّلها مرة واحدة، ويكمّلها لو النت قطع، أو ينزّل جزء جزء.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:quran/quran.dart' as quran;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/components.dart';
import '../../core/design/tokens.dart';
import '../../core/thalab_background.dart';
import 'quran_screen.dart' show kMushafPagesDirName, kMushafPagesBaseUrl;

const int kMushafPageCount = 604;

/// متوسط حجم الصفحة بالكيلوبايت (مقاس من الملفات المنشورة).
const double kMushafPageKb = 144;

String mushafPageUrl(int page) =>
    '$kMushafPagesBaseUrl/page_${page.toString().padLeft(3, '0')}.webp';

/// أول وآخر صفحة في الجزء، من بيانات حزمة القرآن نفسها (مش أرقام مكتوبة بالإيد).
({int from, int to}) juzPageRange(int juzNumber) {
  final verses = quran.getSurahAndVersesFromJuz(juzNumber);
  final firstSurah = verses.keys.first;
  final lastSurah = verses.keys.last;
  final from = quran.getPageNumber(firstSurah, verses[firstSurah]!.first);
  final to = quran.getPageNumber(lastSurah, verses[lastSurah]!.last);
  return (from: from, to: to);
}

/// الحجم التقديري لعدد صفحات بالميجا. فوق 10 ميجا بنقرّب لرقم صحيح عشان
/// الرقم يبقى مفهوم ("85 ميجا") بدل كسر مش مفيد.
String pagesSizeLabel(int pages) {
  final mb = pages * kMushafPageKb / 1024;
  return mb >= 10 ? mb.round().toString() : mb.toStringAsFixed(1);
}

class MushafOfflineScreen extends StatefulWidget {
  /// صفحات جاهزة تُحقن في الاختبارات/اللقطات بدل قراءة القرص.
  final Set<int>? debugPages;

  const MushafOfflineScreen({super.key, this.debugPages});

  @override
  State<MushafOfflineScreen> createState() => _MushafOfflineScreenState();
}

class _MushafOfflineScreenState extends State<MushafOfflineScreen> {
  final Set<int> _have = <int>{};
  Directory? _dir;
  bool _loading = true;
  bool _working = false;
  bool _cancel = false;
  int _jobDone = 0;
  int _jobTotal = 0;
  String _jobLabel = '';

  @override
  void initState() {
    super.initState();
    final seeded = widget.debugPages;
    if (seeded != null) {
      _have.addAll(seeded);
      _loading = false;
      return;
    }
    _scan();
  }

  Future<Directory> _pagesDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/$kMushafPagesDirName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _scan() async {
    try {
      final dir = await _pagesDir();
      final have = <int>{};
      // التنزيل بيكتب ملف مؤقت وينقلّه بعد ما يكمل، فأي ملف بالاسم النهائي
      // يعتبر صفحة كاملة. قراءة الدليل مرة واحدة أسرع من 604 استعلام.
      final pattern = RegExp(r'^page_(\d+)\.webp$');
      await for (final entity in dir.list(followLinks: false)) {
        final name = entity.path.split(Platform.pathSeparator).last;
        final match = pattern.firstMatch(name);
        if (match != null) have.add(int.parse(match.group(1)!));
      }
      if (!mounted) return;
      setState(() {
        _dir = dir;
        _have
          ..clear()
          ..addAll(have);
        _loading = false;
      });
      await _syncFlag();
    } catch (e) {
      debugPrint('mushaf offline scan: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  /// العلم اللي باقي التطبيق بيقراه.
  Future<void> _syncFlag() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(
        'mushaf_offline_downloaded', _have.length == kMushafPageCount);
  }

  Future<void> _download(List<int> pages, String label) async {
    if (_working || pages.isEmpty) return;
    final dir = _dir ?? await _pagesDir();
    setState(() {
      _working = true;
      _cancel = false;
      _jobDone = 0;
      _jobTotal = pages.length;
      _jobLabel = label;
    });

    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      for (final page in pages) {
        if (_cancel) break;
        final file = File('${dir.path}/page_$page.webp');
        if (await file.exists() && await file.length() > 4096) {
          if (mounted) setState(() => _jobDone++);
          continue;
        }
        var ok = false;
        for (var attempt = 0; attempt < 3 && !ok; attempt++) {
          try {
            final req = await client.getUrl(Uri.parse(mushafPageUrl(page)));
            final res = await req.close().timeout(const Duration(seconds: 30));
            if (res.statusCode == 200) {
              final tmp = File('${file.path}.part');
              final sink = tmp.openWrite();
              await sink.addStream(res);
              await sink.close();
              if (await tmp.length() > 1024) {
                await tmp.rename(file.path);
                ok = true;
              } else {
                await tmp.delete();
              }
            } else {
              await res.drain<void>();
            }
          } catch (e) {
            debugPrint('mushaf page $page: $e');
          }
          if (!ok) {
            await Future<void>.delayed(const Duration(milliseconds: 600));
          }
        }
        if (ok) {
          _have.add(page);
        }
        if (mounted) setState(() => _jobDone++);
      }
    } finally {
      client.close(force: true);
    }

    await _syncFlag();
    if (mounted) {
      setState(() {
        _working = false;
        _jobLabel = '';
      });
    }
  }

  List<int> _missing(List<int> pages) =>
      pages.where((p) => !_have.contains(p)).toList();

  void _downloadAll() {
    final pages = List<int>.generate(kMushafPageCount, (i) => i + 1);
    _download(_missing(pages), 'كل المصحف');
  }

  void _downloadJuz(int juzNumber) {
    final range = juzPageRange(juzNumber);
    final pages = <int>[for (var p = range.from; p <= range.to; p++) p];
    _download(_missing(pages), 'الجزء $juzNumber');
  }

  int _haveInRange(int from, int to) {
    var n = 0;
    for (var p = from; p <= to; p++) {
      if (_have.contains(p)) n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final ready = _have.length == kMushafPageCount;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ThalabBackground(
        child: SafeArea(
          child: Column(
            children: [
              const ThalabScreenHeader(title: 'المصحف بدون إنترنت'),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                          ThalabSpace.x4,
                          0,
                          ThalabSpace.x4,
                          ThalabSpace.x8,
                        ),
                        children: [
                          _summaryCard(ready),
                          const SizedBox(height: ThalabSpace.x4),
                          const ThalabSectionHeader('نزّل جزء جزء',
                              padding: EdgeInsets.only(bottom: ThalabSpace.x2)),
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: ThalabSpace.x2),
                            child: Text(
                              'الجزء اللي بيبدأ في نص صفحة بيشترك في صفحة واحدة مع اللي قبله، والصفحة بتتحسب مرة واحدة في الحجم الكلي.',
                              style: ThalabType.caption.copyWith(
                                color: ThalabPalette.inkTertiary(context),
                              ),
                            ),
                          ),
                          for (var j = 1; j <= 30; j++) _juzRow(j),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(bool ready) {
    final progress = _have.length / kMushafPageCount;
    return ThalabCard(
      kind: CardKind.quran,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ThalabIconChip(
                icon: ready
                    ? Icons.offline_pin_rounded
                    : Icons.cloud_download_rounded,
                color: DomainHue.quran.of(context),
                size: 40,
              ),
              const SizedBox(width: ThalabSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ready
                          ? 'المصحف متاح بدون نت'
                          : 'المصحف للعمل بدون إنترنت',
                      style: ThalabType.h2.copyWith(
                        fontSize: 16,
                        color: ThalabPalette.ink(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ready
                          ? 'الـ604 صفحة كلها على جهازك'
                          : '604 صفحة • ${pagesSizeLabel(kMushafPageCount)} ميجا كاملة',
                      style: ThalabType.caption
                          .copyWith(color: ThalabPalette.inkSecondary(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ThalabSpace.x3),
          ThalabProgressBar(
            value: progress,
            color: DomainHue.quran.of(context),
          ),
          const SizedBox(height: ThalabSpace.x2),
          Text(
            _working
                ? 'بننزّل $_jobLabel: $_jobDone من $_jobTotal'
                : 'محمّل ${_have.length} من $kMushafPageCount صفحة • '
                    '${pagesSizeLabel(_have.length)} ميجا',
            style: ThalabType.caption.copyWith(
              color: ThalabPalette.inkSecondary(context),
            ),
          ),
          const SizedBox(height: ThalabSpace.x3),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: ready || _working ? null : _downloadAll,
                  child: Text(ready
                      ? 'محمّل بالكامل'
                      : 'نزّل الكل (${pagesSizeLabel(kMushafPageCount)} ميجا)'),
                ),
              ),
              if (_working) ...[
                const SizedBox(width: ThalabSpace.x2),
                OutlinedButton(
                  onPressed: () => setState(() => _cancel = true),
                  child: const Text('إيقاف'),
                ),
              ],
            ],
          ),
          if (!ready && !_working) ...[
            const SizedBox(height: ThalabSpace.x2),
            Text(
              'التنزيل بيكمّل نفسه لو النت قطع: بيسيب اللي اتحمّل ويرجع يكمل من عنده.',
              style: ThalabType.caption.copyWith(
                color: ThalabPalette.inkTertiary(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _juzRow(int juzNumber) {
    final range = juzPageRange(juzNumber);
    // الجزء ممكن يبدأ في نص صفحة، فالصفحة دي بتتحسب مع الجزء اللي قبله
    // عشان مجموع الأجزاء يفضل 604 صفحة بالظبط.
    final previousEnd = juzNumber > 1 ? juzPageRange(juzNumber - 1).to : 0;
    final sharedStart = juzNumber > 1 && previousEnd == range.from;
    final total = range.to - range.from + 1 - (sharedStart ? 1 : 0);
    final have = _haveInRange(range.from, range.to);
    final full = have == total;
    final accent = DomainHue.quran.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ThalabSpace.x2),
      child: ThalabCard(
        kind: CardKind.quran,
        padding: const EdgeInsets.symmetric(
          horizontal: ThalabSpace.x3,
          vertical: ThalabSpace.x3,
        ),
        onTap: full || _working ? null : () => _downloadJuz(juzNumber),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ThalabPalette.domainChip(DomainHue.quran, context),
                borderRadius: BorderRadius.circular(ThalabRadius.inner),
              ),
              child: Text(
                '$juzNumber',
                style: ThalabType.label.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: ThalabSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الجزء $juzNumber',
                    style: ThalabType.body.copyWith(
                      fontWeight: FontWeight.w800,
                      color: ThalabPalette.ink(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sharedStart
                        ? 'يبدأ في صفحة ${range.from} • ${pagesSizeLabel(total)} ميجا'
                        : 'صفحة ${range.from} إلى ${range.to} • ${pagesSizeLabel(total)} ميجا',
                    style: ThalabType.caption.copyWith(
                      color: ThalabPalette.inkSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (full)
              Icon(Icons.check_circle_rounded, color: accent, size: 22)
            else if (have > 0)
              ThalabPill(text: '$have/$total', color: accent)
            else
              Icon(
                Icons.download_rounded,
                color: ThalabPalette.inkTertiary(context),
                size: 22,
              ),
          ],
        ),
      ),
    );
  }
}
