#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="${BLOODMARK_BIN:-${ROOT_DIR}/bloodmark}"
OUTPUT_APP="${BLOODMARK_APP:-${HOME}/Applications/Bloodmark.app}"
ICON="${BLOODMARK_ICON:-${ROOT_DIR}/assets/Bloodmark.icns}"
DO_BUILD=0

usage() {
  cat <<'EOF'
Usage: ./scripts/bundle-macos.sh [options]

Package a compiled Bloodmark binary and Bloodmark.icns into a local unsigned
macOS .app bundle (defaults to ~/Applications/Bloodmark.app).

Options:
  --binary <path>   Path to compiled bloodmark binary (env: BLOODMARK_BIN)
  --output <path>   Destination .app bundle path (env: BLOODMARK_APP)
  --icon <path>     Path to .icns icon file (env: BLOODMARK_ICON)
  --build           Run 'blood build bm.app.main -o <binary>' before bundling
  -h, --help        Show this help message and exit
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --binary)
      if [ $# -lt 2 ]; then
        echo "error: --binary requires a path" >&2
        exit 1
      fi
      BINARY="$2"
      shift 2
      ;;
    --output)
      if [ $# -lt 2 ]; then
        echo "error: --output requires a .app path" >&2
        exit 1
      fi
      OUTPUT_APP="$2"
      shift 2
      ;;
    --icon)
      if [ $# -lt 2 ]; then
        echo "error: --icon requires a path" >&2
        exit 1
      fi
      ICON="$2"
      shift 2
      ;;
    --build)
      DO_BUILD=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

case "$OUTPUT_APP" in
  *.app) ;;
  *)
    echo "error: --output must end with .app (got: ${OUTPUT_APP})" >&2
    exit 1
    ;;
esac

if [ "$DO_BUILD" -eq 1 ]; then
  (cd "$ROOT_DIR" && blood build bm.app.main -o "$BINARY")
fi

if [ ! -f "$BINARY" ] || [ ! -x "$BINARY" ]; then
  echo "error: executable binary not found at ${BINARY}" >&2
  echo "Run 'blood build bm.app.main -o bloodmark' first, or pass --build or --binary <path>." >&2
  exit 1
fi

if [ ! -f "$ICON" ]; then
  echo "error: icon file not found at ${ICON}" >&2
  exit 1
fi

mkdir -p "${OUTPUT_APP}/Contents/MacOS" "${OUTPUT_APP}/Contents/Resources"

cp -f "$BINARY" "${OUTPUT_APP}/Contents/MacOS/bloodmark"
chmod +x "${OUTPUT_APP}/Contents/MacOS/bloodmark"
cp -f "$ICON" "${OUTPUT_APP}/Contents/Resources/Bloodmark.icns"

cat > "${OUTPUT_APP}/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>Bloodmark</string>
  <key>CFBundleDisplayName</key>
  <string>Bloodmark</string>
  <key>CFBundleIdentifier</key>
  <string>com.bloodmark.app</string>
  <key>CFBundleExecutable</key>
  <string>bloodmark</string>
  <key>CFBundleIconFile</key>
  <string>Bloodmark</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
</dict>
</plist>
PLIST

if command -v plutil >/dev/null 2>&1; then
  plutil -lint "${OUTPUT_APP}/Contents/Info.plist" >/dev/null
fi

if command -v codesign >/dev/null 2>&1; then
  codesign --force --sign - "${OUTPUT_APP}" >/dev/null 2>&1 || true
fi

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "$LSREGISTER" ]; then
  "$LSREGISTER" -f "${OUTPUT_APP}" >/dev/null 2>&1 || true
fi
touch "${OUTPUT_APP}"

echo "Installed local unsigned bundle: ${OUTPUT_APP}"
echo "Launch with: open -a \"${OUTPUT_APP}\""
