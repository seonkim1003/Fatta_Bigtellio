# Agent rules — Fattie Bigetellio try 3

## Stack

- Roblox Studio = engine
- Rojo = filesystem <-> Studio bridge
- Luau = language
- Edit Rojo-managed scripts **on disk**, never in Studio

## Layout

| Path | Maps to |
| --- | --- |
| `src/client` | `StarterPlayerScripts.Client` |
| `src/server` | `ServerScriptService.Server` |
| `src/shared` | `ReplicatedStorage.Shared` |
| `src/workspace/Scenes` | `Workspace.Scenes` |
| `docs/GAME_DESIGN.md` | product filter for every feature |
| `docs/MILESTONES.md` | active milestone only |
| `tests` | Lune `*.spec.luau` |

## Hard rules

1. New Luau modules use `--!strict`.
2. Server owns currency, inventory, progression, damage, rewards, purchases, saved data.
3. Validate and rate-limit every client->server action.
4. Remotes only via `src/shared/Remotes.luau`.
5. Prefer small modules; do not add frameworks or Wally packages without a concrete consumer.
6. Never hand-edit `Packages/`, `ServerPackages/`, `build/`, or `work/`.
7. Preserve keyboard/mouse, touch, and controller for player-facing features.
8. Ship a vertical slice before expanding scope — see `docs/MILESTONES.md`.
9. Work is incomplete until `scripts/check.ps1` passes.
