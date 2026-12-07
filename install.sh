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
cd "$ROOT/Tools"
xcodegen -q
for scheme in tools tools-mcp; do
  xcodebuild -scheme "$scheme" -configuration Release -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$BUILD" build -quiet
done
PRODUCTS="$BUILD/Build/Products/Release"

# Once-off cleanup of the app's old name, MenuBoard. Its data is adopted by the new app on first launch.
osascript -e 'quit app id "dev.feiteira.MenuBoard"' 2>/dev/null || true
rm -rf "$APP_DIR/MenuBoard.app" "$BIN_DIR/menuboard-mcp"

echo "→ Installing tools.app to $APP_DIR"
osascript -e 'quit app id "dev.feiteira.tools"' 2>/dev/null || true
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

open "$APP_DIR/tools.app"
echo "✓ Installed. tools is in the menu bar; restart Claude Code sessions to pick up the MCP server."
echo "  If an old MenuBoard entry is left in System Settings > General > Login Items, remove it there."
