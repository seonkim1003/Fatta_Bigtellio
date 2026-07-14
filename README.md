# Fattie Bigetellio — try 3

Clean-slate Roblox environment built to maximize the odds of a **great, playable game**: pinned toolchain, strict Luau, quality gates, and product discipline (vertical slice before systems).

## Quick start

```powershell
powershell -ExecutionPolicy Bypass -File scripts/setup.ps1
rojo serve
```

Connect the Rojo plugin in Roblox Studio. Full flow: `docs/STUDIO_WORKFLOW.md`.

## Before building features

1. Fill **`docs/GAME_DESIGN.md`** (pitch, fantasy, core loop).
2. Stay on the active milestone in **`docs/MILESTONES.md`** (finish M0 → ship M1 slice).

## Day-to-day commands

| Command | Purpose |
| --- | --- |
| `rojo serve` | Live sync into Studio |
| `scripts/check.ps1` | Format + lint + types + tests + build |
| `scripts/format.ps1` | Auto-format Luau |
| `scripts/build.ps1` | Write `build/FattieBigetellio.rbxlx` |

## Layout

| Path | Maps to |
| --- | --- |
| `src/client` | `StarterPlayerScripts.Client` |
| `src/server` | `ServerScriptService.Server` |
| `src/shared` | `ReplicatedStorage.Shared` |
| `src/workspace/Scenes` | `Workspace.Scenes` |
| `docs/` | Design + technical guardrails |
| `tests/` | Lune smoke tests |

## Rules

See `AGENTS.md` and `.cursor/rules/`. Short version: server-authoritative, remotes only via `Remotes.luau`, `--!strict`, `check.ps1` green before done, no scope creep until the first fun minute exists.

## Try 3 vs try 2

This is **not** a port of Bella & Rambo. Lessons kept; systems not.
