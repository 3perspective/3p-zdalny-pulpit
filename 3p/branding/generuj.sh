#!/usr/bin/env bash
# Generuje ikony 3P Pomoc zdalna z logo-zrodlo.svg (monogram 3P ze strony 3perspective.com).
# Wymaga: inkscape, ImageMagick (convert), font Open Sans. Uruchom z katalogu repo: bash 3p/branding/generuj.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
B=3p/branding
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

# tekst → ścieżki, żeby ikona nie zależała od fontu na maszynie budującej
inkscape "$B/logo-zrodlo.svg" --export-text-to-path --export-plain-svg --export-filename="$B/logo.svg" 2>/dev/null

for s in 16 20 24 32 40 48 64 96 128 256 512 1024; do
  inkscape "$B/logo.svg" -w "$s" -h "$s" --export-filename="$T/$s.png" 2>/dev/null
done

convert "$T/16.png" "$T/20.png" "$T/24.png" "$T/32.png" "$T/40.png" "$T/48.png" "$T/64.png" "$T/96.png" "$T/128.png" "$T/256.png" res/icon.ico
cp res/icon.ico flutter/windows/runner/resources/app_icon.ico
convert "$T/32.png" res/tray-icon.ico
cp "$T/32.png" res/32x32.png
cp "$T/64.png" res/64x64.png
cp "$T/128.png" res/128x128.png
cp "$T/256.png" "res/128x128@2x.png"
cp "$T/1024.png" res/icon.png
cp "$T/1024.png" res/mac-icon.png
cp "$B/logo.svg" flutter/assets/icon.svg
cp "$B/logo.svg" res/logo.svg
cp "$B/logo.svg" res/scalable.svg
echo "Ikony wygenerowane."
