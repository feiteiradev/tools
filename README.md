# tools
Claude Code tools for MacOS

## MenuBoard MCP server

Build the `menuboard-mcp` tool, then register it once for every Claude Code project:

```sh
cd MenuBoard && xcodegen
xcodebuild -scheme menuboard-mcp -configuration Release -derivedDataPath build build
claude mcp add --scope user menuboard -- "$PWD/build/Build/Products/Release/menuboard-mcp"
```

Tools: `list_sessions` (optional `query`), `save_session` (optional `context`, optional `id`, defaulting to the current session), `edit_session_context` (`id`, `context`), `delete_session` (`id`).
Set `MENUBOARD_DATA_FILE` to use a data file other than `~/Library/Application Support/MenuBoard/data.json`.
