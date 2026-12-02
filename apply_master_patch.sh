#!/usr/bin/env bash
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="${GITHUB_WORKSPACE:-$(pwd)}"

echo "🚀 بدء تطبيق باتش الربط الشامل من $SCRIPT_DIR إلى $REPO_ROOT..."
mkdir -p "$REPO_ROOT/lib/features/more"
cp -f "$SCRIPT_DIR/lib/main.dart" "$REPO_ROOT/lib/main.dart"
cp -f "$SCRIPT_DIR/lib/features/more/more_hub_screen.dart" "$REPO_ROOT/lib/features/more/more_hub_screen.dart"
echo "✅ تم استبدال lib/main.dart و lib/features/more/more_hub_screen.dart بنجاح!"
