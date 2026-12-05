#!/usr/bin/env python3
"""Switch the mushaf page images to the project-hosted WebP set (GitHub Pages).

Idempotent: refuses to run twice because every replacement asserts its source
text is present exactly once.
"""
import sys

PATH = 'lib/features/rafiq/quran_screen.dart'
src = open(PATH, encoding='utf-8').read()
orig = src

CONSTS = '''
/// صور صفحات المصحف تُستضاف على GitHub Pages لمستودع thalab-legal.
/// حقوق الرسم لمجمع الملك فهد، ورخصة مساهمة quran.ws هي CC BY 4.0
/// (راجع mushaf/NOTICE.md في ذلك المستودع).
const String kMushafPagesBaseUrl =
    'https://au7md.github.io/thalab-legal/mushaf/v1.1.1';
const String kMushafPagesDirName = 'mushaf_pages_v2';

String _mushafPageUrl(int page) =>
    '$kMushafPagesBaseUrl/page_${page.toString().padLeft(3, '0')}.webp';
'''


def sub(old, new, count=1):
    global src
    n = src.count(old)
    if n != count:
        print('FAIL: expected %d occurrence(s), found %d for: %r' % (count, n, old[:70]))
        sys.exit(1)
    src = src.replace(old, new)


# 1) Top-level constant + URL helper, inserted after the last import.
lines = src.split('\n')
last_import = max(i for i, l in enumerate(lines) if l.startswith('import '))
lines.insert(last_import + 1, CONSTS.rstrip('\n'))
src = '\n'.join(lines)

# 2) Download-all: new folder, WebP extension, project URL.
sub("final quranDir = Directory('${dir.path}/mushaf_pages');",
    "final quranDir = Directory('${dir.path}/$kMushafPagesDirName');")
sub("final file = File('${quranDir.path}/page_$p.png');",
    "final file = File('${quranDir.path}/page_$p.webp');")
sub("""        final padded = p.toString().padLeft(3, '0');
        final url = Uri.parse('https://android.quran.com/data/width_1024/page$padded.png');""",
    """        final url = Uri.parse(_mushafPageUrl(p));""")
sub("final f = File('${quranDir.path}/page_$p.png');",
    "final f = File('${quranDir.path}/page_$p.webp');")
# A WebP page is never smaller than ~5 KB, so treat tiny files as broken.
sub("if (await file.exists() && await file.length() > 1024) {",
    "if (await file.exists() && await file.length() > 4096) {")
sub("if (!await f.exists() || await f.length() <= 1024) missing++;",
    "if (!await f.exists() || await f.length() <= 4096) missing++;")

# 3) Reader: project URL + local WebP path.
sub("""    final padded = pageNum.toString().padLeft(3, '0');
    final imageUrl = 'https://android.quran.com/data/width_1024/page$padded.png';
    final localFile = _docsPath.isNotEmpty ? File('$_docsPath/mushaf_pages/page_$pageNum.png') : null;""",
    """    final imageUrl = _mushafPageUrl(pageNum);
    final localFile = _docsPath.isNotEmpty
        ? File('$_docsPath/$kMushafPagesDirName/page_$pageNum.webp')
        : null;""")

# 4) One-time cleanup of the old Quran.com PNG folder after the update.
sub("""    if (!askedOffline && !alreadyDownloaded && mounted) {""",
    """    // بعد تحديث مصدر الصور: احذف مجلد PNG القديم (كان من Quran.com) مرة واحدة.
    if (!(prefs.getBool('mushaf_legacy_png_cleared') ?? false)) {
      final legacy = Directory('${dir.path}/mushaf_pages');
      try {
        if (await legacy.exists()) {
          await legacy.delete(recursive: true);
        }
      } catch (e) {
        debugPrint('mushaf legacy cleanup: $e');
      }
      await prefs.setBool('mushaf_legacy_png_cleared', true);
      await prefs.setBool('mushaf_offline_downloaded', false);
    }

    if (!askedOffline && !alreadyDownloaded && mounted) {""")

if src == orig:
    print('FAIL: nothing changed')
    sys.exit(1)
if 'android.quran.com' in src:
    print('FAIL: an android.quran.com reference survived')
    sys.exit(1)

open(PATH, 'w', encoding='utf-8').write(src)
print('patched %s: %d -> %d chars' % (PATH, len(orig), len(src)))
