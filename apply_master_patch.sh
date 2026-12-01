#!/usr/bin/env bash
set -e
echo "🚀 بدء تطبيق باتش الربط الشامل (patch-master-wiring)..."
cp -f lib/main.dart lib/main.dart
mkdir -p lib/features/more
cp -f lib/features/more/more_hub_screen.dart lib/features/more/more_hub_screen.dart
echo "✅ تم تحديث lib/main.dart و lib/features/more/more_hub_screen.dart بنجاح!"
echo "📌 الآن قم بعمل Build Thalab APK وستظهر جميع التحديثات فوراً."
