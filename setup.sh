#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo "Flutter SDK belum ada di PATH."; exit 1; }
if [[ ! -d android || ! -d ios ]]; then
  flutter create --platforms=android,ios --project-name lapor_pak --org id.laporpak --no-pub .
fi
python3 scripts/configure_platforms.py
flutter pub get
echo "Setup selesai. Jalankan flutter run atau flutter run --dart-define-from-file=config/supabase.json"
