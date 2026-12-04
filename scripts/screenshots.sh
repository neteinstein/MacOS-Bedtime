#!/bin/bash
# Renders the README's screenshots into docs/screenshots: the menu during the night and before
# bedtime, the menu bar item, the reminder card, the sleep countdown and the Settings panes, in
# light and dark, as WebP.
#
# The app draws them itself with sample rules and a fixed clock, changes nothing on the Mac
# (no volume, no screen, no apps) and can run next to your running copy. Needs cwebp
# (`brew install webp`).
set -euo pipefail
cd "$(dirname "$0")/.."

command -v cwebp >/dev/null || { echo "cwebp not found: brew install webp" >&2; exit 1; }
scripts/build-app.sh >/dev/null
png="$(mktemp -d)"
out="$PWD/docs/screenshots"
mkdir -p "$out"

# A new instance even while another copy runs; -g keeps it in the background, so the run
# doesn't take the keyboard from the app in front; -W waits for it to finish and quit.
open -n -g -W --env WINDDOWN_SNAPSHOTS="$png" "build/Wind-down.app"

for file in "$png"/*.png; do
    cwebp -quiet -q 86 "$file" -o "$out/$(basename "${file%.png}").webp"
done
rm -rf "$png"
ls "$out"
