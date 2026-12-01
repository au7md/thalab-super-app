#!/usr/bin/env bash
set -e
echo "🚀 بدء تطبيق حزمة التطوير الشاملة لقسم رفيق (patch-rafeeq-pro)..."
TARGET_DIR="lib/rafeeq"
mkdir -p "$TARGET_DIR"
cp -r lib/rafeeq/* "$TARGET_DIR/"
echo "✅ تم نسخ جميع الوحدات البرمجية بنجاح إلى $TARGET_DIR"
echo "📌 الخطوة التالية: استدعِ RafeeqShellScreen() كواجهة رئيسية لقسم رفيق ثم نفّذ Build Thalab APK."
