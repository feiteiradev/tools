#!/bin/zsh
# Builds tools and the MCP server in Release, installs them, and registers the server with Claude Code.
# Run it again to update. Usage: ./install.sh
set -euo pipefail

ROOT=${0:A:h}
BUILD="$ROOT/Tools/build"
APP_DIR=/Applications
BIN_DIR="$HOME/.local/bin"

command -v xcodegen >/dev/null || { echo "Needs XcodeGen: brew install xcodegen"; exit 1; }

echo "→ Building"
COMMIT=$(git -C "$ROOT" rev-parse --short HEAD)
cd "$ROOT/Tools"
xcodegen -q
for scheme in tools tools-mcp; do
  xcodebuild -scheme "$scheme" -configuration Release -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$BUILD" GIT_COMMIT="$COMMIT" build -quiet
done
PRODUCTS="$BUILD/Build/Products/Release"

# Once-off cleanup of the app's old name, MenuBoard. Its data is adopted by the new app on first launch.
osascript -e 'quit app id "dev.feiteira.MenuBoard"' 2>/dev/null || true
rm -rf "$APP_DIR/MenuBoard.app" "$BIN_DIR/menuboard-mcp"

echo "→ Installing tools.app to $APP_DIR"
# Quit the running app and wait (up to 10s) for it to exit before replacing it.
osascript -e 'quit app id "dev.feiteira.tools"' 2>/dev/null || true
for _ in {1..50}; do
  [[ $(osascript -e 'application id "dev.feiteira.tools" is running' 2>/dev/null) == true ]] || break
  sleep 0.2
done
[[ $(osascript -e 'application id "dev.feiteira.tools" is running' 2>/dev/null) != true ]] || { echo "tools is still running; quit it and run this again."; exit 1; }
rm -rf "$APP_DIR/tools.app"
cp -R "$PRODUCTS/tools.app" "$APP_DIR/"

echo "→ Installing tools-mcp to $BIN_DIR"
mkdir -p "$BIN_DIR"
cp "$PRODUCTS/tools-mcp" "$BIN_DIR/"

if command -v claude >/dev/null; then
  echo "→ Registering the MCP server with Claude Code"
  claude mcp remove --scope user menuboard >/dev/null 2>&1 || true
  claude mcp remove --scope user tools >/dev/null 2>&1 || true
  claude mcp add --scope user tools -- "$BIN_DIR/tools-mcp"
else
  echo "! claude not found; register later with: claude mcp add --scope user tools -- $BIN_DIR/tools-mcp"
fi

# The app's Update fast-forwards this checkout and reruns this script.
defaults write dev.feiteira.tools checkoutPath "$ROOT"

open "$APP_DIR/tools.app"
echo "✓ Installed. tools is in the menu bar; restart Claude Code sessions to pick up the MCP server."
echo "  If an old MenuBoard entry is left in System Settings > General > Login Items, remove it there."
