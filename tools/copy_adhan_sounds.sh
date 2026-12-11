#!/usr/bin/env bash
# ينسخ صوت الأذان المدمج (ملف واحد) إلى res/raw قبل البناء.
# AdhanSystem.kt بيقرأه من res/raw، وباقي الأصوات بتتنزّل عند الطلب.
# لازم يتشغّل قبل flutter build (أي وضع). الـworkflow بينده عليه تلقائيًا.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST=android/app/src/main/res/raw
mkdir -p "$DEST"
# البند 9: صوت واحد مدمج فقط (أذان الحرم المكي ~472 كيلوبايت).
# التسعة الباقية في adhan_remote/ وبتتنزّل من داخل التطبيق عند الطلب.
BUNDLED=haram
rm -f "$DEST"/*.mp3
cp "assets/audio/adhan/$BUNDLED.mp3" "$DEST"/
COUNT=$(ls "$DEST"/*.mp3 | wc -l)
echo "adhan sounds copied: $COUNT (bundled: $BUNDLED)"
test "$COUNT" -eq 1
test -s "$DEST/$BUNDLED.mp3" 
