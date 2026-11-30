# MenuBoard

**Your Claude Code sessions, your board and your notes, one click away in the menu bar.**

`exit` prints `claude --resume <id>`. A day later that ID means nothing. MenuBoard keeps it, with the folder it ran in and a few words about what you were doing, so you can close the lid and pick up exactly where you left off.

It is also a tiny Notion and Jira for one person: a three-column board and a list of Markdown docs. Claude Code can drive all of it through MCP.

![MenuBoard window showing the Board](docs/images/window-board.png)

## What's inside

| | |
|---|---|
| **Saved Sessions** | Paste `claude --resume <id>` (or just the ID). The project folder is found for you. Add some Context, then **Copy** gives you `cd <folder> && claude --resume <id>`, ready for any terminal. |
| **Board** | To do / Doing / Done. Drag cards between columns, double-click to rename, open one for a Markdown description, **Clear Done** when you're finished. |
| **Docs** | A flat list of Markdown pages. Write in Edit, read nicely formatted in Read. Saves as you type. |
| **MCP server** | Claude Code can do everything the app does, including saving the session you're in. |

Every section has search. The menu bar popover shows the same views as the window, and both are fully editable.

<p align="center">
  <img src="docs/images/window-sessions.png" width="48%" alt="Saved Sessions with one Expired">
  <img src="docs/images/window-docs.png" width="48%" alt="A Doc in the formatted reading view">
</p>

## The trick: "save this session"

With the MCP server registered, say this to Claude before you leave:

> save this session

Claude saves the session you're in (it already knows the ID and folder) with a short summary as its Context. No copying, no pasting. Later, open MenuBoard, find it, hit **Copy**, paste into a terminal and you're back.

## Get it running

You need macOS 26 or later, Xcode, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

**1. Build and run the app**

```sh
cd MenuBoard
xcodegen
open MenuBoard.xcodeproj   # run the MenuBoard scheme
```

It shows up in the Dock and the menu bar, and launches at login (untick **Launch at login** to turn that off).

**2. Connect Claude Code**

```sh
cd MenuBoard
xcodebuild -scheme menuboard-mcp -configuration Release -derivedDataPath build build
claude mcp add --scope user menuboard -- "$PWD/build/Build/Products/Release/menuboard-mcp"
```

`--scope user` makes it available in every project.

**3. Keep sessions around longer (recommended)**

Claude Code deletes old session transcripts after 30 days, and a Saved Session can't be resumed once its transcript is gone (MenuBoard marks it **Expired** but keeps your Context). To keep them longer, add this to `~/.claude/settings.json`:

```json
{ "cleanupPeriodDays": 365 }
```

## MCP tools

| Area | Tools |
|---|---|
| Saved Sessions | `list_sessions` · `save_session` · `edit_session_context` · `delete_session` |
| Cards | `list_cards` · `add_card` · `move_card` · `rename_card` · `set_card_description` · `delete_card` |
| Docs | `list_docs` · `read_doc` · `create_doc` · `update_doc` · `delete_doc` |

<details>
<summary>Arguments</summary>

- `list_*`: optional `query` to search.
- `save_session`: optional `context` and optional `id` (a bare ID or a `claude --resume <id>` line). With no `id` it saves the current session. With no `context` it keeps the Context you already wrote, or uses the folder name for a new session.
- `edit_session_context`: `id`, `context`. `delete_session`: `id`.
- `add_card`: `title`, optional `column` (`todo` / `doing` / `done`, default `todo`), optional `description`.
- `move_card`: `id`, `column`. `rename_card`: `id`, `title`. `set_card_description`: `id`, `description` (empty removes it). `delete_card`: `id`.
- `read_doc`: `id`. `create_doc`: `title`, `body`. `update_doc`: `id`, optional `title`, optional `body`. `delete_doc`: `id`.

An unknown `id` comes back as an error result, so Claude knows nothing changed.

</details>

## How it fits together

```
 Claude Code ──stdio──▶ menuboard-mcp ─┐
                                       ├──▶ MenuBoardCore ──▶ data.json
 You ──▶ MenuBoard (window + popover) ─┘
```

- **MenuBoardCore** is a Swift package with every rule in it: parsing a pasted session, finding its folder, Expired, the Resume Command, the Board and Docs. It's the part with tests.
- **MenuBoard** is the SwiftUI app. It watches the data file, so changes Claude makes show up straight away.
- **menuboard-mcp** is a small stdio MCP server over the same core, launched by Claude Code.
- Everything lives in one JSON file at `~/Library/Application Support/MenuBoard/data.json`. No account, no sync, no cloud. Both programs coordinate their writes so neither overwrites the other.

Set `MENUBOARD_DATA_FILE` (for the MCP server) or launch the app with `-dataFile <path>` to use a different file, handy for trying things out.

## Development

```sh
cd MenuBoard/MenuBoardCore && swift test
```

The domain words (Board, Card, Doc, Saved Session, Context, Expired, Resume Command) are defined in [GLOSSARY.md](GLOSSARY.md). The Xcode project is generated from `MenuBoard/project.yml`, so edit that, not the `.xcodeproj`.

## Deliberately left out

Multiple boards, custom columns, due dates, priorities, nested pages, rich text, links between items, sync and an App Store build. It's a personal tool and it stays small.

## License

See [LICENSE](LICENSE).
