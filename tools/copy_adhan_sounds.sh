#!/usr/bin/env bash
# ينسخ أصوات الأذان (10 ملفات، ~18 ميجا) إلى res/raw قبل البناء.
# الملفات مش في الريبو، وAdhanSystem.kt بيقرأها من res/raw.
# لازم يتشغّل قبل flutter build (أي وضع). الـworkflow بينده عليه تلقائيًا.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST=android/app/src/main/res/raw
mkdir -p "$DEST"
cp assets/audio/adhan/*.mp3 "$DEST"/
COUNT=$(ls "$DEST"/*.mp3 | wc -l)
echo "adhan sounds copied: $COUNT"
test "$COUNT" -ge 10
