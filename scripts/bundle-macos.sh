#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="${BLOODMARK_BIN:-${ROOT_DIR}/bloodmark}"
OUTPUT_APP="${BLOODMARK_APP:-${HOME}/Applications/Bloodmark.app}"
ICON="${BLOODMARK_ICON:-${ROOT_DIR}/assets/Bloodmark.icns}"
SIGN_ID="${CODESIGN_IDENTITY:--}"
DO_BUILD=0
WITH_QUICKLOOK=1

usage() {
  cat <<'EOF'
Usage: ./scripts/bundle-macos.sh [options]

Package a compiled Bloodmark binary, Bloodmark.icns, and the sandboxed
BloodmarkQuickLook.appex Markdown Quick Look extension into a macOS .app bundle
(defaults to ~/Applications/Bloodmark.app, ad-hoc signed unless
CODESIGN_IDENTITY is set).

Options:
  --binary <path>   Path to compiled bloodmark binary (env: BLOODMARK_BIN)
  --output <path>   Destination .app bundle path (env: BLOODMARK_APP)
  --icon <path>     Path to .icns icon file (env: BLOODMARK_ICON)
  --build           Run 'blood build bm.app.main -o <binary>' before bundling
  --no-quicklook    Skip building and embedding BloodmarkQuickLook.appex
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
    --no-quicklook)
      WITH_QUICKLOOK=0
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

# The extension plist holds the one version, so the app and the extension stay equal.
APPEX_SRC="${ROOT_DIR}/macos/BloodmarkQuickLook"
VERSION="$(plutil -extract CFBundleShortVersionString raw -o - "${APPEX_SRC}/Info.plist")"

mkdir -p "${OUTPUT_APP}/Contents/MacOS" "${OUTPUT_APP}/Contents/Resources"

cp -f "$BINARY" "${OUTPUT_APP}/Contents/MacOS/bloodmark"
chmod +x "${OUTPUT_APP}/Contents/MacOS/bloodmark"
cp -f "$ICON" "${OUTPUT_APP}/Contents/Resources/Bloodmark.icns"

cat > "${OUTPUT_APP}/Contents/Info.plist" <<PLIST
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
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
  <key>CFBundleDocumentTypes</key>
  <array>
    <dict>
      <key>CFBundleTypeName</key>
      <string>Markdown Document</string>
      <key>CFBundleTypeRole</key>
      <string>Editor</string>
      <key>LSHandlerRank</key>
      <string>Alternate</string>
      <key>LSItemContentTypes</key>
      <array>
        <string>net.daringfireball.markdown</string>
        <string>public.markdown</string>
      </array>
    </dict>
    <dict>
      <key>CFBundleTypeName</key>
      <string>Folder</string>
      <key>CFBundleTypeRole</key>
      <string>Viewer</string>
      <key>LSHandlerRank</key>
      <string>Alternate</string>
      <key>LSItemContentTypes</key>
      <array>
        <string>public.folder</string>
      </array>
    </dict>
  </array>
  <key>UTImportedTypeDeclarations</key>
  <array>
    <dict>
      <key>UTTypeIdentifier</key>
      <string>net.daringfireball.markdown</string>
      <key>UTTypeDescription</key>
      <string>Markdown Document</string>
      <key>UTTypeConformsTo</key>
      <array>
        <string>public.plain-text</string>
      </array>
      <key>UTTypeTagSpecification</key>
      <dict>
        <key>public.filename-extension</key>
        <array>
          <string>md</string>
          <string>markdown</string>
          <string>mdown</string>
          <string>mkd</string>
          <string>mkdn</string>
        </array>
        <key>public.mime-type</key>
        <array>
          <string>text/markdown</string>
        </array>
      </dict>
    </dict>
    <dict>
      <key>UTTypeIdentifier</key>
      <string>public.markdown</string>
      <key>UTTypeDescription</key>
      <string>Markdown Document</string>
      <key>UTTypeConformsTo</key>
      <array>
        <string>public.plain-text</string>
      </array>
      <key>UTTypeTagSpecification</key>
      <dict>
        <key>public.filename-extension</key>
        <array>
          <string>md</string>
          <string>markdown</string>
        </array>
        <key>public.mime-type</key>
        <array>
          <string>text/markdown</string>
        </array>
      </dict>
    </dict>
  </array>
</dict>
</plist>
PLIST

APPEX_DIR="${OUTPUT_APP}/Contents/PlugIns/BloodmarkQuickLook.appex"
TMP_QL_DIR=""

cleanup() {
  if [ -n "$TMP_QL_DIR" ] && [ -d "$TMP_QL_DIR" ]; then
    rm -rf "$TMP_QL_DIR"
  fi
}
trap cleanup EXIT

if [ "$WITH_QUICKLOOK" -eq 1 ]; then
  if ! command -v swiftc >/dev/null 2>&1; then
    echo "error: swiftc not found; install Xcode Command Line Tools or pass --no-quicklook" >&2
    exit 1
  fi
  SDK_PATH="$(xcrun --show-sdk-path)"
  TMP_QL_DIR="$(mktemp -d "${TMPDIR:-/tmp}/bloodmark-ql.XXXXXX")"
  QL_HEADER="${TMP_QL_DIR}/bloodmark_ql.h"
  QL_LIB="${TMP_QL_DIR}/libbloodmark_ql.a"

  (cd "$ROOT_DIR" && blood build bm.quicklook --emit staticlib --emit-header "$QL_HEADER" -o "$QL_LIB")

  rm -rf "$APPEX_DIR"
  mkdir -p "${APPEX_DIR}/Contents/MacOS"
  cp -f "${APPEX_SRC}/Info.plist" "${APPEX_DIR}/Contents/Info.plist"

  swiftc \
    -O \
    -parse-as-library \
    -application-extension \
    -target arm64-apple-macosx15.0 \
    -sdk "$SDK_PATH" \
    -module-name BloodmarkQuickLook \
    -import-objc-header "$QL_HEADER" \
    "${APPEX_SRC}/PreviewProvider.swift" \
    "$QL_LIB" \
    -framework Foundation \
    -framework QuickLookUI \
    -framework UniformTypeIdentifiers \
    -Xlinker -application_extension \
    -Xlinker -e -Xlinker _NSExtensionMain \
    -o "${APPEX_DIR}/Contents/MacOS/BloodmarkQuickLook"
fi

if command -v plutil >/dev/null 2>&1; then
  plutil -lint "${OUTPUT_APP}/Contents/Info.plist" >/dev/null
  if [ "$WITH_QUICKLOOK" -eq 1 ]; then
    plutil -lint "${APPEX_DIR}/Contents/Info.plist" "${APPEX_SRC}/BloodmarkQuickLook.entitlements" >/dev/null
  fi
fi

if command -v codesign >/dev/null 2>&1; then
  RUNTIME_FLAGS=()
  if [ "$SIGN_ID" != "-" ]; then
    RUNTIME_FLAGS=(--options runtime)
  fi
  if [ "$WITH_QUICKLOOK" -eq 1 ]; then
    codesign --force --sign "$SIGN_ID" ${RUNTIME_FLAGS[@]+"${RUNTIME_FLAGS[@]}"} \
      --entitlements "${APPEX_SRC}/BloodmarkQuickLook.entitlements" \
      "$APPEX_DIR"
  fi
  codesign --force --sign "$SIGN_ID" ${RUNTIME_FLAGS[@]+"${RUNTIME_FLAGS[@]}"} "$OUTPUT_APP"
  codesign --verify --deep --strict "$OUTPUT_APP"
fi

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [ -x "$LSREGISTER" ]; then
  "$LSREGISTER" -f "${OUTPUT_APP}" >/dev/null 2>&1 || true
fi
if [ "$WITH_QUICKLOOK" -eq 1 ] && command -v pluginkit >/dev/null 2>&1; then
  pluginkit -a "$APPEX_DIR" >/dev/null 2>&1 || true
fi
touch "${OUTPUT_APP}"

echo "Installed bundle: ${OUTPUT_APP}"
echo "Launch with: open -a \"${OUTPUT_APP}\""
if [ "$WITH_QUICKLOOK" -eq 1 ]; then
  echo "Quick Look: enable 'Bloodmark Quick Look' in System Settings -> General -> Login Items & Extensions -> Quick Look."
fi
