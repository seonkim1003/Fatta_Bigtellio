# Studio workflow

## First-time setup

```powershell
powershell -ExecutionPolicy Bypass -File scripts/setup.ps1
```

Install recommended Cursor extensions from `.vscode/extensions.json` when prompted.

## Live sync

1. Open Roblox Studio (Baseplate or your place).
2. `rojo serve`
3. Rojo plugin → Connect.
4. Edit scripts in Cursor; Play Solo to test.

## Build

```powershell
powershell -ExecutionPolicy Bypass -File scripts/build.ps1
```

## Validate

```powershell
powershell -ExecutionPolicy Bypass -File scripts/check.ps1
```
