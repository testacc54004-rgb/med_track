#!/usr/bin/env bash
set -e

echo "=== Install Flutter ==="
if [ ! -d "flutter" ]; then
  git clone https://github.com/flutter/flutter.git -b stable --depth 1
fi
export PATH="$PATH:$(pwd)/flutter/bin"

flutter --version
flutter pub get
dart run sqflite_common_ffi_web:setup
flutter build web --release --no-wasm-dry-run --pwa-strategy=none

cp -f web/sqlite3.wasm build/web/sqlite3.wasm
cp -f web/sqflite_sw.js build/web/sqflite_sw.js