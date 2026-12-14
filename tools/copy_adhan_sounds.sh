#!/usr/bin/env bash
# ينسخ أصوات الأذان المدمجة المرخّصة السبعة إلى res/raw قبل البناء.
# AdhanSystem.kt بيقرأها من res/raw بالمعرّف، ولا تنزيل من الشبكة:
# كل الأصوات داخل التطبيق وتعمل بدون إنترنت (رخصها في NOTICE.md).
# لازم يتشغّل قبل flutter build (أي وضع). الـworkflow بينده عليه تلقائيًا.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST=android/app/src/main/res/raw
mkdir -p "$DEST"
BUNDLED="aaqib_azeez beautiful_adhan prophet_mosque malmo_fajr makkah_haram galata_istanbul ternate_indonesia"
rm -f "$DEST"/*.mp3
for id in $BUNDLED; do
  test -s "assets/audio/adhan/$id.mp3"
  cp "assets/audio/adhan/$id.mp3" "$DEST/"
done
COUNT=$(ls "$DEST"/*.mp3 | wc -l)
echo "adhan sounds copied: $COUNT (bundled: $BUNDLED)"
test "$COUNT" -eq 7
