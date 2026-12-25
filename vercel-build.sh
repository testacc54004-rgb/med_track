#!/usr/bin/env bash
set -e

echo "=== Installing Flutter ==="
git clone https://github.com/flutter/flutter.git -b stable --depth 1
export PATH="$PATH:$(pwd)/flutter/bin"

echo "=== Flutter version ==="
flutter --version

echo "=== Getting packages ==="
flutter pub get

echo "=== Setting up SQLite Web files ==="
dart run sqflite_common_ffi_web:setup

echo "=== Building Flutter Web ==="
flutter build web --release --no-wasm-dry-run --pwa-strategy=none

echo "=== Build complete ==="
ls -la build/web | head