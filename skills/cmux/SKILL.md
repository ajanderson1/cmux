---
name: cmux
description: End-user control of cmux topology and routing (windows, workspaces, panes/surfaces, focus, moves, reorder, identify, trigger flash). Use when automation needs deterministic placement and navigation in a multi-pane cmux layout.
---

# cmux Core Control

Use this skill to control non-browser cmux topology and routing.

## Core Concepts

- Window: top-level macOS cmux window.
- Workspace: tab-like group within a window.
- Pane: split container in a workspace.
- Surface: a tab within a pane (terminal or browser panel).

## Focus Discipline (do not steal focus)

**Never change what the user is looking at unless they explicitly asked you to.** Reading, sending, and laying out can all be done on background surfaces without selecting them — so do that.

- **Do NOT run `select-workspace`, `focus-pane`, or `focus-panel` to "get at" a surface.** These are the *only* commands that move the user's view — `select-workspace` swaps the visible workspace, `focus-pane`/`focus-panel` moves the cursor. Run them only when the user asked to *navigate* there. To act on a surface, target it directly with `--surface`/`--workspace` instead.
- **Everything else is focus-neutral by default.** `read-screen`, `capture-pane`, `send`, `send-key`, and the create/move/split commands (`new-split`, `new-surface`, `new-workspace`, `move-surface`, `split-off`) all default to `--focus false` and leave the user's view untouched. Passing `--focus true` opts INTO stealing focus — only do that when the user wants the result selected.
- If you must temporarily focus something, capture the current selection first (`cmux current-workspace`; `cmux list-panes --json | jq '.panes[]|select(.focused)'`) and restore it afterwards.

## Read Back & Send

Read a surface's contents with `read-screen` (alias `capture-pane`); type into it with `send`/`send-key`. All four target backgrounded surfaces and never steal focus.

```bash
# WRONG — default read is clamped to the surface's VISIBLE rows; off-screen output is silently dropped.
cmux read-screen --surface surface:7            # a 22-row pane returns ~18 lines, no error

# RIGHT — always read the full buffer:
cmux read-screen --surface surface:7 --scrollback        # entire scrollback
cmux read-screen --surface surface:7 --lines 200         # last 200 lines (implies --scrollback)

# send input to a background surface (focus-neutral):
cmux send    --surface surface:7 'pytest -q'
cmux send-key --surface surface:7 Enter
```

**Golden rule: pass `--scrollback` (or `--lines <n>`) on every `read-screen`/`capture-pane` unless you specifically want only the visible viewport.** The default returns roughly `pane.rows` lines — and an unrendered/backgrounded surface falls back to a tiny ~24-row grid, so the default can drop almost everything with no warning. See [references/read-and-send.md](references/read-and-send.md).

**Second golden rule: for a surface in another workspace, always pass `--workspace W` with `--surface S`.** A bare `--surface` resolves the number in the caller's workspace and can fail with the *misleading* `Error: invalid_params: Surface is not a terminal` — which is NOT about terminal-ness. Add `--workspace` and it reads fine. See [references/read-and-send.md](references/read-and-send.md) § The cross-workspace resolution trap.

## Workspace Folders (Tab Groups)

Workspaces are organised into folders (tab groups) within each window. The default folder is Primary (no explicit group); named folders like "Secondary" appear in the session state. The CLI does not expose folder membership — use the session JSON:

```bash
# Which workspaces are in the 'Secondary' folder?
python3 -c "
import json, os
session = json.load(open(os.path.expanduser(
  '~/Library/Application Support/cmux/session-com.cmuxterm.app.json')))
w = session['windows'][0]
groups = {g['id']: g['name'] for g in w['tabManager']['workspaceGroups']}
for ws in w['tabManager']['workspaces']:
  gid = ws.get('groupId', '')
  if gid and groups.get(gid) == 'Secondary':
    print(ws.get('customTitle') or ws.get('title', '?'))
"
```

Full details in [references/windows-workspaces.md](references/windows-workspaces.md) § Workspace Folders.

## Fast Start

```bash
# identify current caller context
cmux identify --json

# list topology
cmux list-windows
cmux list-workspaces
cmux list-panes
cmux list-pane-surfaces --pane pane:1

# create/focus/move
cmux new-workspace
cmux new-split right --panel pane:1
cmux move-surface --surface surface:7 --pane pane:2 --focus true
cmux split-off --surface surface:7 right
cmux reorder-surface --surface surface:7 --before surface:3

# attention cue
cmux trigger-flash --surface surface:7

# label every surface in current workspace with its surface number (pins titles)
cmux list-panes --workspace "$(cmux identify --json | jq -r '.caller.workspace_ref')" --json \
  | jq -r '.panes[].ref' \
  | while read -r pane; do
      cmux list-pane-surfaces --pane "$pane" --json \
        | jq -r '.surfaces[] | "\(.ref)\t\(.title)"' \
        | while IFS=$'\t' read -r ref title; do
            bare="$title"; while [[ "$bare" == \[*\]\ * ]]; do bare="${bare#\[*\] }"; done
            cmux rename-tab --surface "$ref" "[${ref##*:}] $bare"
          done
    done
# or use the shell function: label-surfaces  (available after sourcing .zshrc)
```

## Settings and Docs

Use `cmux docs settings` before changing cmux-owned settings. It prints the docs URL, schema URL, raw GitHub resources, cmux.json paths, and reload command.

```bash
cmux docs settings
cmux settings path
```

cmux-owned settings live in `~/.config/cmux/cmux.json`. Legacy `~/.config/cmux/settings.json` and `~/Library/Application Support/com.cmuxterm.app/settings.json` files are read only as fallback for missing keys. Before editing, copy any existing `cmux.json` file to a timestamped `.bak` next to it so the user can revert. Edit the user file, then reload:

```bash
cmux reload-config
```

`cmux reload-config` reloads BOTH `cmux.json` and Ghostty config (`~/.config/ghostty/config`) and refreshes terminals in place. No app restart needed.

Use cmux settings for app behavior, sidebar, notifications, browser behavior, automation, workspace colors, and cmux-owned shortcuts. Terminal rendering settings such as font, cursor style, theme, scrollback, background transparency (`background-opacity`), and blur (`background-blur`) belong in Ghostty config at `~/.config/ghostty/config`.

Open the UI when useful:

```bash
cmux settings
cmux settings cmux-json
cmux settings shortcuts
```

## Handle Model

- Default output uses short refs: `window:N`, `workspace:N`, `pane:N`, `surface:N`.
- UUIDs are still accepted as inputs.
- Request UUID output only when needed: `--id-format uuids|both`.

## Deep-Dive References

| Reference | When to Use |
|-----------|-------------|
| [references/handles-and-identify.md](references/handles-and-identify.md) | Handle syntax, self-identify, caller targeting |
| [references/windows-workspaces.md](references/windows-workspaces.md) | Window/workspace lifecycle, reorder/move, and **folder (tab group) queries** |
| [references/panes-surfaces.md](references/panes-surfaces.md) | Splits, surfaces, move/reorder, focus routing |
| [references/read-and-send.md](references/read-and-send.md) | Read back a surface (full buffer vs viewport trap) and send input, focus-safe |
| [references/trigger-flash-and-health.md](references/trigger-flash-and-health.md) | Flash cue and surface health checks |
| [../cmux-workspace/SKILL.md](../cmux-workspace/SKILL.md) | Current caller workspace rules and non-disruptive automation |
| [../cmux-settings/SKILL.md](../cmux-settings/SKILL.md) | Safe cmux.json settings edits and validation |
| [../cmux-browser/SKILL.md](../cmux-browser/SKILL.md) | Browser automation on surface-backed webviews |
| [../cmux-markdown/SKILL.md](../cmux-markdown/SKILL.md) | Markdown viewer panel with live file watching |
