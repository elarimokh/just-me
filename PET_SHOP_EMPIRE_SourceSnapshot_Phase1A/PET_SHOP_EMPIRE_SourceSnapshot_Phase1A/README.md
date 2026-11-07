# PET SHOP EMPIRE - source snapshot (Phase 1A)

Read-only export of every Luau script (Script, LocalScript, ModuleScript) in the live Roblox Studio place, exported 2026-11-07 05:18 UTC.
The Roblox hierarchy is kept as folders under `src/`, and file names are the exact instance names plus an extension
(`.server.luau` Script, `.client.luau` LocalScript, `.luau` ModuleScript).

## What this snapshot contains
- All Phase 1 changes (Bootstrap, CurrencyService, TaskService, DataService, PetAIService, PetService)
  and the Phase 1A PetService fix:
  `data = DataService:Get(player) or data` - first line of the `DataService.Loaded` handler.
- The backup copies kept in `ServerStorage._Backups` (pre-Phase-1 and pre-Phase-1A versions), so the snapshot matches Studio exactly.

## Files
- `MANIFEST.md` - human-readable list of every script with Roblox path, size, Adler-32 checksum and verification result.
- `manifest.json` - the same data, machine-readable (also SHA-256 per file and the RemoteEvent list).
- `src/` - the source files.

## Notes
- This is a static snapshot for review and code analysis (e.g. Graphify). It is not a Rojo project: editing these files does not change the game.
- It does not supersede the earlier snapshot `PetShopEmpire_SourceSnapshot.zip`, which is kept unchanged.
