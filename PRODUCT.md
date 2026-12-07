# Product

<!-- impeccable:product-schema 1 -->

## Platform

macOS (native SwiftUI app, macOS 26). Not one of web/ios/android; treat as a desktop native platform.

## Users

One user: the developer who owns the repo, working all day in Claude Code across several projects. The app sits in a normal window beside the editor and terminal, with a menu bar Quick Panel for quick actions without switching away.

## Product Purpose

A personal tool for tracking current work: a Board of Cards (To do, Doing, Done), a flat list of Docs (Markdown pages), and the Claude Code sessions worth coming back to (Saved Sessions). Success: glance at what's in flight, capture a Card or a note in seconds, and get back into a past Claude Code session with one copied command.

## Positioning

It is shared with Claude Code itself: an MCP server reads and writes the same data, so agents add Cards, write Docs and save sessions alongside the user. One small local file, no account, no sync.

## Operating Context

Kept side by side with an editor, terminal and browser on a laptop or external display, all day, in both light and dark system appearance. Quick Panel opened dozens of times a day from the menu bar. Resume Commands are pasted into a terminal.

## Capabilities and Constraints

- Surfaces: the Window (Board, Docs, Sessions tabs; ⌘1/2/3) and the Quick Panel (add Card, Doing Cards, Doc search, 5 recent Saved Sessions, Open / Update available / Quit).
- Docs are stored as Markdown and edited in one styled view (Markdown symbols visible but dimmed); a copy button copies the body.
- An About screen shows the Version and update status.
- Vocabulary is fixed by GLOSSARY.md (Board, Card, Doc, Saved Session, Context, Expired, Resume Command, Window, Quick Panel, Version, Update).
- Built in SwiftUI: designs must be buildable with native controls, SF Symbols and system or bundled fonts.

## Brand Commitments

- Name: "tools", lowercase.
- The previous dark violet Raycast-style look is discarded on purpose; nothing from it must be kept (user's words: "We don't need to keep nothing in the design perspective").
- The app follows the system light/dark setting.

## Evidence on Hand

Real data shapes only: Cards with short titles and optional descriptions, Docs with Markdown bodies, Saved Sessions with a project folder path, a session ID and a free-text Context. No users, metrics or testimonials exist; mockup content is illustrative.

## Product Principles

- The task beats the look: state (which column, which session is Expired) must read at a glance.
- Fast capture: the Quick Panel does its jobs in one click or one Return.
- Sits well beside other apps: native window behaviour, calm surfaces.
- Agents are first-class writers of the same data.

<!-- Inferred from the grilling session and spec #10 (no separate init interview; the user asked to be pinged only at the end). -->
