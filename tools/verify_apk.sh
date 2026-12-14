#!/usr/bin/env bash
# يتحقق من APK الإصدار ويكتب تقريرًا في release-notes/<versionName>-apk-report.txt
# لا يتوقف عند أول فشل: يجمع كل النتائج ثم يخرج بـ1 لو أي فحص فشل،
# عشان التقرير المرفوع يوضّح سبب الفشل من غير الحاجة لسجلات الـCI.
set -uo pipefail

APK=${1:-build/app/outputs/flutter-apk/app-release.apk}
OUT=${2:-release-notes/apk-report.txt}
# قائمة المعماريات المتوقعة في هذا الـAPK (للنسخ المقسومة: معمارية واحدة)
EXPECT_ABIS=${3:-"arm64-v8a armeabi-v7a x86_64"}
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
  NAME=""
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
# ملاحظة: بناء الإصدار بيقصّر مسارات الموارد (res/raw/aaqib_azeez.mp3 -> res/-0.mp3)،
# فالملفات مش هتظهر بالاسم الأصلي في الـzip. الفحص الصحيح: عدد ملفات mp3 في الـAPK،
# وأسماء الموارد في جدول الموارد نفسه (اللي الكود بيوصلها بيه وقت التشغيل).
MP3FILES=$(unzip -Z1 "$APK" 2>/dev/null | grep -c '\.mp3$')
say "mp3 files in apk  ${MP3FILES:-0}"
# سبعة أصوات أذان مرخّصة مدمجة (NOTICE.md) — لا تنزيل عند الطلب.
if [ "${MP3FILES:-0}" -eq 7 ]; then
  pass "سبعة أصوات أذان مرخّصة مدمجة داخل الـAPK"
elif [ "${MP3FILES:-0}" -gt 7 ]; then
  fail "الـAPK فيه ${MP3FILES} ملفات أذان — المفروض سبعة مدمجة بس"
else
  fail "أصوات أذان مدمجة ناقصة داخل الـAPK (${MP3FILES:-0}/7)"
fi

EXPECTED="aaqib_azeez beautiful_adhan prophet_mosque malmo_fajr makkah_haram galata_istanbul ternate_indonesia"
if [ -n "${BT:-}" ] && [ -x "$BT/aapt" ]; then
  "$BT/aapt" dump resources "$APK" > /tmp/res.txt 2>&1 || true
  MISSING=""
  for NAME in $EXPECTED; do
    grep -q "raw/$NAME" /tmp/res.txt || MISSING="$MISSING $NAME"
  done
  if [ -z "$MISSING" ]; then
    pass "كل أسماء موارد الأذان موجودة في جدول الموارد (raw/<name>)"
  else
    fail "أسماء موارد ناقصة:$MISSING"
  fi
  say "raw resource names in table: $(grep -c 'raw/' /tmp/res.txt)"
fi

say ""
ABIS=$(unzip -Z1 "$APK" 2>/dev/null | grep '^lib/' | cut -d/ -f2 | sort -u | tr '\n' ' ')
say "ABIs               ${ABIS:-none}"
for ABI in $EXPECT_ABIS; do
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
