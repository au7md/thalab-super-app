#!/usr/bin/env bash
# يتحقق من APK الإصدار ويكتب تقريرًا في release-notes/<versionName>-apk-report.txt
# لا يتوقف عند أول فشل: يجمع كل النتائج ثم يخرج بـ1 لو أي فحص فشل،
# عشان التقرير المرفوع يوضّح سبب الفشل من غير الحاجة لسجلات الـCI.
set -uo pipefail

APK=${1:-build/app/outputs/flutter-apk/app-release.apk}
OUT=${2:-release-notes/1.1.1-apk-report.txt}
mkdir -p "$(dirname "$OUT")"

FAILED=0
LINES=()

say() { LINES+=("$1"); echo "$1"; }
fail() { FAILED=1; LINES+=("FAIL: $1"); echo "::error::$1"; }
pass() { LINES+=("OK:   $1"); echo "OK: $1"; }

say "الثعلب — تقرير APK الإصدار"
say "Built $(date -u +%Y-%m-%dT%H:%MZ) · run ${GITHUB_RUN_NUMBER:-local}"
say ""

if [ -s "$APK" ]; then
  pass "الملف موجود ($(stat -c%s "$APK") bytes)"
else
  fail "الملف غير موجود أو فارغ: $APK"
  printf '%s\n' "${LINES[@]}" > "$OUT"
  exit 1
fi

SIZE=$(stat -c%s "$APK")
SUM=$(sha256sum "$APK" | cut -d' ' -f1)
say "APK size           $SIZE bytes"
say "APK sha256         $SUM"
say ""

BT=$(find "${ANDROID_HOME:-/usr/local/lib/android/sdk}/build-tools" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -V | tail -1)
say "build-tools        ${BT:-not found}"
say ""

if [ -n "${BT:-}" ] && [ -x "$BT/aapt" ]; then
  "$BT/aapt" dump badging "$APK" > /tmp/badging.txt 2>&1 || true
  PKG=$(grep -oE "package: name='[^']+'" /tmp/badging.txt | head -1 | cut -d"'" -f2)
  NAME=$(grep -oE "versionName='[^']+'" /tmp/badging.txt | head -1 | cut -d"'" -f2)
  CODE=$(grep -oE "versionCode='[^']+'" /tmp/badging.txt | head -1 | cut -d"'" -f2)
  say "package            ${PKG:-?}"
  say "versionName        ${NAME:-?}"
  say "versionCode        ${CODE:-?}"
  if [ -n "${NAME:-}" ] && [ -n "${CODE:-}" ]; then
    pass "aapt قرأ اسم الإصدار ورقمه"
  else
    fail "aapt لم يقرأ versionName/versionCode"
  fi
  if grep -q 'application-debuggable' /tmp/badging.txt; then
    fail "الـAPK قابل للتصحيح (debuggable)"
  else
    pass "غير قابل للتصحيح (debuggable = لا)"
  fi
  say "--- badging (first 5 lines) ---"
  head -5 /tmp/badging.txt | while read -r l; do say "$l"; done
else
  NAME="1.1.1"
  fail "aapt غير موجود، لا يمكن قراءة badging"
fi

say ""
if [ -n "${BT:-}" ] && [ -x "$BT/apksigner" ]; then
  if "$BT/apksigner" verify --print-certs "$APK" > /tmp/certs.txt 2>&1; then
    CERT=$(grep -oE 'certificate SHA-256 digest: [0-9a-f]+' /tmp/certs.txt | head -1 | awk '{print $NF}')
    say "signing cert       ${CERT:-?}"
    if [ -n "${CERT:-}" ]; then
      pass "التوقيع سليم (apksigner verify)"
    else
      fail "apksigner لم يطبع بصمة الشهادة"
    fi
    grep -q 'Signer #1 certificate DN' /tmp/certs.txt && grep 'Signer #1 certificate DN' /tmp/certs.txt | while read -r l; do say "$l"; done
  else
    fail "apksigner verify فشل: $(tail -2 /tmp/certs.txt | tr '\n' ' ')"
  fi
else
  fail "apksigner غير موجود"
fi

say ""
ADHAN=$(unzip -Z1 "$APK" 2>/dev/null | grep -c '^res/raw/.*\.mp3$')
say "adhan mp3 in apk   ${ADHAN:-0}"
unzip -Z1 "$APK" 2>/dev/null | grep '^res/raw/' | head -20 | while read -r l; do say "  $l"; done
say "entries in apk: $(unzip -Z1 "$APK" 2>/dev/null | wc -l)"
say "res/ entries in apk: $(unzip -Z1 "$APK" 2>/dev/null | grep -c '^res/')"
say "any mp3 entry:"
unzip -Z1 "$APK" 2>/dev/null | grep -i "mp3" | head -12 | while read -r l; do say "  $l"; done
say "first 25 entries:"
unzip -Z1 "$APK" 2>/dev/null | head -25 | while read -r l; do say "  $l"; done
unzip -Z1 "$APK" 2>/dev/null | grep '^res/' | head -8 | while read -r l; do say "  $l"; done
if [ "${ADHAN:-0}" -ge 10 ]; then
  pass "أصوات الأذان موجودة داخل الـAPK ($ADHAN ملف)"
else
  fail "أصوات الأذان ناقصة داخل الـAPK (وجدت ${ADHAN:-0})"
fi

say ""
ABIS=$(unzip -Z1 "$APK" 2>/dev/null | grep '^lib/' | cut -d/ -f2 | sort -u | tr '\n' ' ')
say "ABIs               ${ABIS:-none}"
for ABI in arm64-v8a armeabi-v7a x86_64; do
  if unzip -Z1 "$APK" 2>/dev/null | grep -qx "lib/$ABI/libflutter.so"; then
    pass "lib/$ABI موجود"
  else
    fail "lib/$ABI/libflutter.so ناقص"
  fi
done

say ""
if [ "$FAILED" -eq 0 ]; then
  say "النتيجة: كل الفحوص نجحت. الـAPK غير منشور في أي مكان."
else
  say "النتيجة: فيه فحوص فشلت — شوف السطور اللي قبلها."
fi

printf '%s\n' "${LINES[@]}" > "$OUT"
echo "--- report written to $OUT ---"
exit "$FAILED"
