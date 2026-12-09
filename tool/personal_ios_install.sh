#!/usr/bin/env bash
# Builds this checkout and installs it on your own iPhone, signed with YOUR
# Apple team instead of the upstream one. Personal builds only: it rewrites
# the bundle ids, app group and signing in a temporary copy of the project
# settings and puts them back when it finishes.
#
# Usage (on a Mac with Xcode + Flutter, iPhone connected or paired):
#   tool/personal_ios_install.sh                # auto-detects your team
#   TEAM_ID=ABCDE12345 tool/personal_ios_install.sh
#   BUNDLE_PREFIX=de.thebartels.ont DEVICE=<udid> tool/personal_ios_install.sh
set -euo pipefail
cd "$(dirname "$0")/.."

FLUTTER="flutter"
if command -v fvm >/dev/null 2>&1; then FLUTTER="fvm flutter"; fi

TEAM="${TEAM_ID:-}"
if [ -z "$TEAM" ]; then
  CERT=$(security find-identity -v -p codesigning \
    | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -1)
  if [ -z "$CERT" ]; then
    echo "No 'Apple Development' certificate found. Sign in to Xcode (Settings > Accounts) or set TEAM_ID." >&2
    exit 1
  fi
  TEAM=$(security find-certificate -c "$CERT" -p \
    | openssl x509 -noout -subject -nameopt multiline \
    | sed -n 's/^ *organizationalUnitName *= *//p' | head -1)
fi
PREFIX="${BUNDLE_PREFIX:-de.thebartels.ont}"
echo "Team: $TEAM   Bundle prefix: $PREFIX"

PBX=ios/Runner.xcodeproj/project.pbxproj
SNAP=lib/core/utils/widget/calorie_widget_snapshot.dart
cp "$PBX" "$PBX.personal-bak"
cp "$SNAP" "$SNAP.personal-bak"
restore() {
  mv -f "$PBX.personal-bak" "$PBX"
  mv -f "$SNAP.personal-bak" "$SNAP"
}
trap restore EXIT

sed -i '' \
  -e "s/DEVELOPMENT_TEAM = [A-Z0-9]*;/DEVELOPMENT_TEAM = $TEAM;/g" \
  -e 's/CODE_SIGN_STYLE = Manual;/CODE_SIGN_STYLE = Automatic;/g' \
  -e 's/PROVISIONING_PROFILE_SPECIFIER = "[^"]*";/PROVISIONING_PROFILE_SPECIFIER = "";/g' \
  -e 's/CODE_SIGN_IDENTITY = "Apple Distribution";/CODE_SIGN_IDENTITY = "Apple Development";/g' \
  -e "s/com\.opennutritracker\.ont\.opennutritracker/$PREFIX/g" \
  "$PBX"
sed -i '' "s/group\.com\.opennutritracker\.ont\.opennutritracker/group.$PREFIX/g" "$SNAP"

if [ ! -f .env ]; then
  cp .env.example .env
  echo "NOTE: created .env from .env.example. The food-database search (Supabase) needs real keys there;"
  echo "      Open Food Facts search, barcode scan and everything else work without them."
fi

$FLUTTER pub get
dart run build_runner build --delete-conflicting-outputs
$FLUTTER gen-l10n

DEV_ARGS=()
if [ -n "${DEVICE:-}" ]; then DEV_ARGS=(-d "$DEVICE"); fi
# Release mode so it keeps running without the Mac; the 'full' flavor is the
# normal app (the 'develop' flavor installs side by side with a different id).
$FLUTTER run --release --flavor full ${DEV_ARGS[@]+"${DEV_ARGS[@]}"}
