#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APP_DIR="$ROOT_DIR/app"

cd "$ROOT_DIR"

latest_tag=""
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  latest_tag="$(git describe --tags --abbrev=0 2>/dev/null || true)"
fi

pubspec_version="$(grep -E '^version:' "$APP_DIR/pubspec.yaml" | awk '{print $2}' || true)"
pubspec_name="${pubspec_version%%+*}"

if [[ -n "$latest_tag" ]]; then
  build_name="${latest_tag#v}"
else
  build_name="$pubspec_name"
fi

build_number="1"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  build_number="$(git rev-list --count HEAD)"
fi

cd "$APP_DIR"

flutter pub get
flutter build apk --release \
  --build-name "$build_name" \
  --build-number "$build_number"

echo "APK: $APP_DIR/build/app/outputs/flutter-apk/app-release.apk"
echo "Version: $build_name+$build_number"
