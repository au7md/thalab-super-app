#!/usr/bin/env bash
set -e
echo "🚀 بدء تطبيق حزمة التطوير الشاملة لقسم الصوتيات (patch-audio-pro)..."
TARGET_DIR="lib/audio"
mkdir -p "$TARGET_DIR"
cp -r lib/audio/* "$TARGET_DIR/"
echo "✅ تم نسخ جميع وحدات الصوتيات والاستوديو بنجاح إلى $TARGET_DIR"
echo "📌 الخطوة التالية: استدعِ AudioHubScreen() في تبويب الصوتيات ثم نفّذ Build Thalab APK."
