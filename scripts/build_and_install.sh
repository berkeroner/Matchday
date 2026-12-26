#!/usr/bin/env zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Matchday"
BUNDLE_ID="com.matchday.widget"
BUILD_APP="$PROJECT_DIR/build/${APP_NAME}.app"
INSTALL_DIR="$HOME/Applications"
INSTALL_APP="$INSTALL_DIR/${APP_NAME}.app"
LAUNCH_AGENT_DIR="$HOME/Library/LaunchAgents"
LAUNCH_AGENT_PLIST="$LAUNCH_AGENT_DIR/${BUNDLE_ID}.plist"

echo "==> Building ${APP_NAME} (release)..."
cd "$PROJECT_DIR"
swift build -c release

BIN_PATH="$PROJECT_DIR/.build/release/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
    echo "ERROR: Compiled binary not found at $BIN_PATH"
    exit 1
fi

echo "==> Packaging ${APP_NAME}.app bundle..."
rm -rf "$BUILD_APP"
mkdir -p "$BUILD_APP/Contents/MacOS" "$BUILD_APP/Contents/Resources"
cp "$BIN_PATH" "$BUILD_APP/Contents/MacOS/${APP_NAME}"
chmod +x "$BUILD_APP/Contents/MacOS/${APP_NAME}"

cat > "$BUILD_APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>tr</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS runs smoothly without signature complaints
codesign --force --deep --sign - "$BUILD_APP" >/dev/null 2>&1 || true

echo "==> Installing to ${INSTALL_APP}..."
mkdir -p "$INSTALL_DIR"
pkill -x "${APP_NAME}" >/dev/null 2>&1 || true
sleep 0.3
rm -rf "$INSTALL_APP"
cp -R "$BUILD_APP" "$INSTALL_APP"

echo "==> Configuring LaunchAgent for auto-start at login..."
mkdir -p "$LAUNCH_AGENT_DIR"
launchctl unload "$LAUNCH_AGENT_PLIST" >/dev/null 2>&1 || true

cat > "$LAUNCH_AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${BUNDLE_ID}</string>
    <key>ProgramArguments</key>
    <array>
        <string>${INSTALL_APP}/Contents/MacOS/${APP_NAME}</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
    <key>ProcessType</key>
    <string>Interactive</string>
</dict>
</plist>
EOF

launchctl load "$LAUNCH_AGENT_PLIST" >/dev/null 2>&1 || open "$INSTALL_APP"

sleep 1.2
if pgrep -x "${APP_NAME}" >/dev/null 2>&1; then
    echo "==> SUCCESS: ${APP_NAME} is installed, LaunchAgent is active, and widget is running!"
else
    open "$INSTALL_APP"
    sleep 1
    pgrep -x "${APP_NAME}" >/dev/null 2>&1 && echo "==> SUCCESS: ${APP_NAME} started!"
fi
