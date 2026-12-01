#!/usr/bin/env bash
set -e
echo "🚀 بدء تطبيق حزمة التطوير الشاملة لقسم المعرض الذكي (patch-gallery-pro)..."
TARGET_DIR="lib/gallery"
mkdir -p "$TARGET_DIR"
cp -r lib/gallery/* "$TARGET_DIR/"
echo "✅ تم نسخ جميع ملفات المعرض والاستوديو بنجاح إلى $TARGET_DIR"
echo "📌 الخطوة التالية: استدعِ SmartGalleryHomeScreen() في تبويب المعرض ثم نفّذ Build Thalab APK."
