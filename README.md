# ClaudeManager

A native macOS app for managing [Claude Code](https://claude.com/claude-code) sessions across [tmux](https://github.com/tmux/tmux), with embedded terminals. Browse your recent Claude sessions, resume or start new ones, and run up to four live terminal panes side by side — all from a single keyboard-driven window.

Built with SwiftUI and [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm). No Xcode required to build.

## What it does

- **Recent Claude sessions** — scans `~/.claude/projects/*/*.jsonl` and lists the 15 most recently active sessions, showing each session's AI-generated title (falling back to the last prompt, first user message, or session id) and working directory.
- **tmux sessions** — lists the running tmux sessions, with window count and attached state.
- **Resume & attach** — opening a Claude session creates (or reuses) a detached tmux session running `claude --resume <id>` and attaches to it in an embedded terminal pane.
- **New sessions** — start a fresh named Claude session in a chosen directory, optionally in a new git worktree (`claude -n <name> --worktree <name>`).
- **Multi-pane grid** — up to four terminal panes run concurrently; opening more replaces the focused pane.
- **Kill sessions** — terminate a tmux session (and close its pane) with a confirmation prompt.
- **tmux bootstrapping** — detects whether tmux is installed and offers to install it via Homebrew if missing; applies sensible server options (`mouse on`, `history-limit 10000`).

Sessions persist in tmux, so closing the app (or a pane) leaves your Claude sessions running in the background to reattach later.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| `↑` / `↓` | Move selection in the sidebar list |
| `←` / `→` | Switch between the Claude / tmux tabs |
| `Return` | Open (attach to) the selected session |
| `Delete` | Kill the selected tmux session (tmux tab) |
| `⌘1`–`⌘4` | Focus terminal pane 1–4 |
| `` ⌘` `` | Focus / reveal the sidebar |
| `⇧⌘N` | Open a new window |

Inside a focused terminal pane, `⌘←` / `⌘→` jump to the start / end of the line, and holding `Option` while dragging makes a native text selection even when tmux mouse reporting is on.

## Requirements

- macOS 14 (Sonoma) or later
- [tmux](https://github.com/tmux/tmux) — the app can install it via Homebrew if it's missing
- [Claude Code](https://claude.com/claude-code) (`claude`) available on your `PATH`

## Building

The build downloads a JetBrains Mono Nerd Font on first run and assembles a launchable `.app` bundle — no Xcode needed.

```sh
make build      # build ClaudeManager.app (release)
make run        # build and launch
make install    # build and copy to /Applications
make uninstall  # remove from /Applications
make clean      # remove .build and the .app bundle
```

Or build directly with SwiftPM:

```sh
bash build.sh release   # or: swift build -c release
```

## Project layout

```
Sources/ClaudeManager/
  ClaudeManagerApp.swift    App entry point and menu commands
  State/AppState.swift      App state, keyboard handling, session orchestration
  Models/                   ClaudeSession, TmuxSession
  Services/                 ClaudeSessionLoader, TmuxController, TmuxDetector,
                            TmuxConfig, GitWorktree, FontRegistrar
  Views/                    Content, Sidebar, SessionList, PaneGrid,
                            TerminalPane, NewSessionSheet, TmuxInstall
```
