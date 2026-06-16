# Read Back & Send

How to read a surface's terminal contents and type into it — focus-safe, and without losing output.

## Commands

```bash
cmux read-screen  [--workspace W] [--surface S] [--scrollback] [--lines N]
cmux capture-pane [--workspace W] [--surface S] [--scrollback] [--lines N]   # tmux-compatible alias, identical behaviour
cmux send     [--workspace W] [--surface S] <text>
cmux send-key [--workspace W] [--surface S] <key>
```

All four default `--surface`/`--workspace` to `$CMUX_SURFACE_ID`/`$CMUX_WORKSPACE_ID`, and all four operate on a **backgrounded** target — you never have to make a surface visible to read it or type into it.

## The read-back size trap

`read-screen` with no flags captures **only the surface's visible viewport** — roughly `pane.rows` lines. Everything that has scrolled off is silently dropped, with no error and no truncation marker. The smaller the on-screen pane, the less you get.

Measured (500 uniquely-numbered lines emitted, then read back; tested in-place with no focus change):

| Surface visible size | `read-screen` (default) | `--scrollback` | `--lines 1000` |
|---|---|---|---|
| 136 × 22 rows | 18 data lines | **500** | 500 |
| 136 × 47 rows | 43 data lines | **500** | 500 |
| never rendered (`null` dims) | 18 data lines | **500** | 500 |

Takeaways:

- **Default capture ≈ visible rows, every time.** It tracks `pane.rows` 1:1 (minus the prompt/command lines).
- **An unrendered or backgrounded surface is the worst case.** A surface that has never been the selected tab reports `null` dimensions (`cmux list-panes --json`) and falls back to a tiny ~24-row default grid — so the default read returns almost nothing.
- **`--scrollback` returns the full buffer** regardless of pane size or whether the surface ever rendered.
- **`--lines N` implies `--scrollback`** and returns the last `N` lines of the full buffer — use it to cap output volume while still reading history.

### Golden rule

> Pass `--scrollback` (or `--lines <n>`) on **every** `read-screen`/`capture-pane` unless you specifically want only what is currently on screen.

Reading only the viewport is almost never what you want when polling a background pane for command output — the result depends on how the user happens to have sized the pane.

## The cross-workspace resolution trap

A bare `--surface surface:N` resolves the surface number **against the current (caller's) workspace**. When the surface lives in a *different* workspace, that lookup can land on the wrong surface — or none — and the command fails with a **misleading error that names the wrong cause**:

```bash
# WRONG — surface:32 lives in another workspace; bare --surface resolves it in the caller's:
cmux read-screen --surface surface:32 --scrollback
#   Error: invalid_params: Surface is not a terminal      ← NOT actually about terminal-ness

# RIGHT — name the owning workspace and the same surface reads fine:
cmux read-screen --workspace workspace:11 --surface surface:32 --scrollback
```

The `"Surface is not a terminal"` message is a false lead — it tempts you to conclude the surface is a browser panel or a hibernated agent. It usually means only that the surface number didn't resolve in the workspace you implicitly targeted. (Verified 2026-06-16: a Claude-Code agent surface in a background workspace read as "not a terminal" with bare `--surface`, and perfectly with `--workspace` added.)

### Golden rule (cross-workspace)

> When the surface is **not** in your own workspace, **always pass `--workspace W` alongside `--surface S`.** Find the owning workspace with `cmux list-panes --workspace W --json` (iterate `cmux workspace list` refs) and match the surface ref. The same applies to `send` / `send-key`.

A bare `surface-health` reports only the **currently visible** workspace (pass `--workspace W` to target another), so the default call can't confirm a cross-workspace surface's type — don't rely on a bare `surface-health` to decide whether a background surface "is a terminal."

## Focus is never stolen by reading or sending

Verified focus-neutral (focused pane unchanged before/after, selected workspace unchanged):

- `read-screen` / `capture-pane` — any flags
- `send` / `send-key`
- `new-surface`, `new-split`, `new-workspace`, `move-surface`, `split-off` — all default to `--focus false`

The **only** commands that move the user's view are the explicit navigation ones: `select-workspace`, `focus-pane`, `focus-panel` (and any command you call with `--focus true`). Do not reach for those just to read or write a surface — target it directly with `--surface`. See the Focus Discipline section in [../SKILL.md](../SKILL.md).

## Worked examples

```bash
# Poll a background build pane for its full output, without disturbing the user's view:
cmux send     --surface surface:7 'npm run build'
cmux send-key --surface surface:7 Enter
# … later …
cmux read-screen --surface surface:7 --scrollback        # full output, even if it scrolled

# Tail just the last 50 lines of a long-running log pane:
cmux read-screen --surface surface:9 --lines 50

# Read a pane in another (non-visible) workspace — no select-workspace needed.
# The --workspace flag is REQUIRED here, not optional: a bare --surface would
# resolve surface:12 in the caller's workspace (see "cross-workspace resolution trap").
cmux read-screen --workspace workspace:5 --surface surface:12 --scrollback
```

## Inspecting surface size

If you need to know how big a surface's grid is (e.g. to predict default-read truncation), `list-panes --json` exposes it:

```bash
cmux list-panes --json | jq -r '.panes[] | "\(.ref) \(.columns)x\(.rows) sel=\(.selected_surface_ref)"'
```

`rows`/`columns` are `null` until the surface has been rendered at least once; a `null`-dim surface will default-read at the fallback grid size, so always use `--scrollback` for those.
