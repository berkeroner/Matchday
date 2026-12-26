#!/usr/bin/env zsh
set -euo pipefail

APP_NAME="Matchday"
BUNDLE_ID="com.matchday.widget"
INSTALL_APP="$HOME/Applications/${APP_NAME}.app"
LAUNCH_AGENT_PLIST="$HOME/Library/LaunchAgents/${BUNDLE_ID}.plist"

echo "==> Stopping ${APP_NAME}..."
launchctl unload "$LAUNCH_AGENT_PLIST" >/dev/null 2>&1 || true
pkill -x "${APP_NAME}" >/dev/null 2>&1 || true

echo "==> Removing LaunchAgent and application bundle..."
rm -f "$LAUNCH_AGENT_PLIST"
rm -rf "$INSTALL_APP"

if [[ "${1:-}" == "--reset-settings" ]]; then
    echo "==> Resetting saved preferences..."
    defaults delete "$BUNDLE_ID" >/dev/null 2>&1 || true
fi

echo "==> ${APP_NAME} uninstalled cleanly."
