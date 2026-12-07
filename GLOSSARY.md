# Tools

A personal macOS app for tracking current work: a board, a notes page, and the Claude Code sessions worth coming back to. It lives in a normal window, with a small panel in the menu bar for quick actions.

## Language

**Window**:
The full app: Board, Docs and Saved Sessions in one resizable window that sits beside other apps.
_Avoid_: Main view, app view

**Quick Panel**:
The small panel opened from the menu bar icon, for quick actions without opening the Window.
_Avoid_: Popover, menu, MenuBoard

**Version**:
The release number of the app, in the form major.minor.patch.
_Avoid_: Build, release (alone)

**Update**:
Replacing the installed app with the newest Version.
_Avoid_: Upgrade, sync

**Board**:
The single kanban board of current work, with three fixed columns: To do, Doing, Done.
_Avoid_: Project, workspace

**Card**:
One piece of work on the Board: a title, the column it sits in, and an optional description.
_Avoid_: Task, ticket, issue, item

**Doc**:
A titled page of free text; the app holds a flat list of them, none nested inside another.
_Avoid_: Note, page, document

**Saved Session**:
A Claude Code session the user chose to keep, recorded as its session ID, the project folder it ran in, and its Context. Not tied to any Card.
_Avoid_: Session (alone), bookmark, history

**Context**:
The free text the user writes about a Saved Session; its first line is the session's title.
_Avoid_: Label, description

**Expired**:
A Saved Session whose Claude Code transcript no longer exists, so it can be read but not resumed.
_Avoid_: Dead, broken, stale

**Resume Command**:
The shell command that reopens a Saved Session: `cd <folder> && claude --resume <id>`.
