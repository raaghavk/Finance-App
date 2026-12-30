#!/bin/bash
# Unsigned Simulator build + launch. No Apple Developer account.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ ! -f Zenith.xcodeproj/project.pbxproj ]]; then
  xcodegen generate
fi

UDID="$(xcrun simctl list devices booted -j | python3 -c 'import json,sys; d=json.load(sys.stdin); print(next(iter(next(iter(d["devices"].values()))),{}).get("udid",""))' 2>/dev/null || true)"
if [[ -z "${UDID}" ]]; then
  UDID="$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/{print $(NF-1); exit}')"
  xcrun simctl boot "$UDID" 2>/dev/null || true
fi

DEST="platform=iOS Simulator,id=${UDID}"
echo "Building for ${DEST}"

xcodebuild \
  -project Zenith.xcodeproj \
  -scheme Zenith \
  -configuration Debug \
  -destination "$DEST" \
  -derivedDataPath DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build

APP="$(find DerivedData/Build/Products -name 'Zenith.app' | head -1)"
xcrun simctl install "$UDID" "$APP"
xcrun simctl launch "$UDID" app.zenith.native
echo "Launched app.zenith.native on $UDID"
