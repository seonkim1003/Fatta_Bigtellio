# Technical Rules

## Boundaries

- `src/server`: authoritative state, validation, rewards, persistence, purchases.
- `src/client`: input, camera, effects, UI, and prediction.
- `src/shared`: types, constants, and deterministic logic safe on both sides.
- The server never trusts client claims about currency, damage, inventory, position, or purchases.

## Defaults

- Every Luau file begins with `--!strict`.
- Prefer small modules with one responsibility.
- Add a dependency only when it removes more risk than it adds.
- Never commit secrets, API keys, cookies, or production datastore exports.
- Treat mobile and gamepad as first-class input targets.
- Profile before optimizing; test with realistic device and network conditions.

## Definition of done

A feature is done when it:

1. Works on server and client boundaries without trusting the client.
2. Handles respawn, disconnect, and repeated activation.
3. Has clear feedback and supports keyboard/mouse, touch, and gamepad where relevant.
4. Passes `scripts/check.ps1`.
5. Has been playtested by someone other than its author.

