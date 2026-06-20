# Windows and Workspaces

Window/workspace lifecycle and ordering operations.

## Inspect

```bash
cmux list-windows
cmux current-window
cmux list-workspaces
cmux current-workspace
```

`cmux list-workspaces` returns a flat list — no folder/group information. For folder assignments, see § Workspace Folders below.

## Workspace Folders (Tab Groups)

cmux organises workspaces into **folders** (tab groups) within a window. The CLI does not expose folder membership directly — `cmux list-workspaces` and `cmux rpc workspace.list` omit it. To find which folder a workspace belongs to, read the persisted session state.

**Session file:** `~/Library/Application Support/cmux/session-com.cmuxterm.app.json`

**Structure:**

- `windows[N].tabManager.workspaceGroups` — array of folder definitions, each with `id`, `name`, `anchorMemberIndex`, `anchorWorkspaceId`, `isCollapsed`, `isPinned`.
- `windows[N].tabManager.workspaces[N].groupId` — FK to a workspace group's `id`. Workspaces without a `groupId` (or with an empty string) are in the default (unnamed) primary folder.

**Quick one-liner — list workspaces in a named folder (e.g. "Secondary"):**

```bash
# Parse the session JSON, print folder name + workspace title for every workspace
# that has a groupId matching a named group.
python3 -c "
import json, os
session = json.load(open(os.path.expanduser(
  '~/Library/Application Support/cmux/session-com.cmuxterm.app.json')))
w = session['windows'][0]
groups = {g['id']: g['name'] for g in w['tabManager']['workspaceGroups']}
for ws in w['tabManager']['workspaces']:
  gid = ws.get('groupId', '')
  if gid and gid in groups:
    print(f'{groups[gid]:>12}  {ws.get("customTitle") or ws.get("title","?")}')
"
```

**List ALL folders and their members:**

```bash
python3 -c "
import json, os
from collections import defaultdict
session = json.load(open(os.path.expanduser(
  '~/Library/Application Support/cmux/session-com.cmuxterm.app.json')))
w = session['windows'][0]
groups = {g['id']: g['name'] for g in w['tabManager']['workspaceGroups']}
by_group = defaultdict(list)
for ws in w['tabManager']['workspaces']:
  gid = ws.get('groupId', '')
  label = groups.get(gid, 'Primary')
  by_group[label].append(ws.get('customTitle') or ws.get('title', '?'))
for label in ['Primary'] + [g['name'] for g in w['tabManager']['workspaceGroups']]:
  members = by_group.get(label, [])
  if members:
    print(f'\n{label}:')
    for m in members:
      print(f'  - {m}')
"
```

Workspaces without a `groupId` are in the implicit **Primary** folder (the default, always-present tab bar section that has no explicit group object).

## Create/Focus/Close

```bash
cmux new-window
cmux focus-window --window window:2
cmux close-window --window window:2

cmux new-workspace
cmux select-workspace --workspace workspace:4
cmux close-workspace --workspace workspace:4
```

## Reorder and Move

```bash
cmux reorder-workspace --workspace workspace:4 --before workspace:2
cmux move-workspace-to-window --workspace workspace:4 --window window:1
```
