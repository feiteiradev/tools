#!/bin/zsh
# Builds MenuBoard and the MCP server in Release, installs them, and registers the server with Claude Code.
# Run it again to update. Usage: ./install.sh
set -euo pipefail

ROOT=${0:A:h}
BUILD="$ROOT/MenuBoard/build"
APP_DIR=/Applications
BIN_DIR="$HOME/.local/bin"

command -v xcodegen >/dev/null || { echo "Needs XcodeGen: brew install xcodegen"; exit 1; }

echo "→ Building"
cd "$ROOT/MenuBoard"
xcodegen -q
for scheme in MenuBoard menuboard-mcp; do
  xcodebuild -scheme "$scheme" -configuration Release -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$BUILD" build -quiet
done
PRODUCTS="$BUILD/Build/Products/Release"

echo "→ Installing MenuBoard.app to $APP_DIR"
osascript -e 'quit app id "dev.feiteira.MenuBoard"' 2>/dev/null || true
rm -rf "$APP_DIR/MenuBoard.app"
cp -R "$PRODUCTS/MenuBoard.app" "$APP_DIR/"

echo "→ Installing menuboard-mcp to $BIN_DIR"
mkdir -p "$BIN_DIR"
cp "$PRODUCTS/menuboard-mcp" "$BIN_DIR/"

if command -v claude >/dev/null; then
  echo "→ Registering the MCP server with Claude Code"
  claude mcp remove --scope user menuboard >/dev/null 2>&1 || true
  claude mcp add --scope user menuboard -- "$BIN_DIR/menuboard-mcp"
else
  echo "! claude not found; register later with: claude mcp add --scope user menuboard -- $BIN_DIR/menuboard-mcp"
fi

open "$APP_DIR/MenuBoard.app"
echo "✓ Installed. MenuBoard is in the menu bar; restart Claude Code sessions to pick up the MCP server."
