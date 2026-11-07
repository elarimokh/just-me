# PET SHOP EMPIRE - Source Snapshot (Phase 1A) - Manifest

- Exported: 2026-11-07 05:18 UTC - read-only, from the live Roblox Studio place (Edit data model) via MCP
- Place ID: 74116618464950
- Scripts: **34** = 27 live scripts + 7 backup copies in `ServerStorage._Backups`
- Verification: every file checked twice - against the checksum sent with its export batch, and against a separate inventory pass taken before the export. Result: **ALL PASSED**
- Unreadable scripts: **none** - Missing from export: **none**
- PetService Loaded fix (Phase 1A): line 118: `data = DataService:Get(player) or data -- Loaded passes a copy; use the real profile`

File extensions: `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript.

## Live scripts

| Roblox path | Class | Enabled | Bytes | Adler-32 | File | Verified | Phase 1 / 1A |
|---|---|---|---|---|---|---|---|
| `ReplicatedStorage.Shared.Config.EconomyConfig` | ModuleScript | - | 2000 | 398233339 | `src/ReplicatedStorage/Shared/Config/EconomyConfig.luau` | yes |  |
| `ReplicatedStorage.Shared.Config.EggConfig` | ModuleScript | - | 1567 | 1195164359 | `src/ReplicatedStorage/Shared/Config/EggConfig.luau` | yes |  |
| `ReplicatedStorage.Shared.Config.GroomingConfig` | ModuleScript | - | 698 | 3315589298 | `src/ReplicatedStorage/Shared/Config/GroomingConfig.luau` | yes |  |
| `ReplicatedStorage.Shared.Config.ItemConfig` | ModuleScript | - | 1346 | 2633006401 | `src/ReplicatedStorage/Shared/Config/ItemConfig.luau` | yes |  |
| `ReplicatedStorage.Shared.Config.PetConfig` | ModuleScript | - | 989 | 1253781434 | `src/ReplicatedStorage/Shared/Config/PetConfig.luau` | yes |  |
| `ServerScriptService.Bootstrap` | Script | True | 2599 | 2374921303 | `src/ServerScriptService/Bootstrap.server.luau` | yes | Phase 1 item 1: startup failure reporting |
| `ServerScriptService.Services.BayService` | ModuleScript | - | 16674 | 3619515175 | `src/ServerScriptService/Services/BayService.luau` | yes |  |
| `ServerScriptService.Services.CurrencyService` | ModuleScript | - | 3416 | 2036834131 | `src/ServerScriptService/Services/CurrencyService.luau` | yes | Phase 1 item 2: EconomyTracker:Record protected |
| `ServerScriptService.Services.CustomerService` | ModuleScript | - | 11274 | 4128815719 | `src/ServerScriptService/Services/CustomerService.luau` | yes |  |
| `ServerScriptService.Services.DataService` | ModuleScript | - | 9689 | 682914410 | `src/ServerScriptService/Services/DataService.luau` | yes | Phase 1 item 2b: Accrue / OnLeave protected |
| `ServerScriptService.Services.EconomyTracker` | ModuleScript | - | 5729 | 1949989775 | `src/ServerScriptService/Services/EconomyTracker.luau` | yes |  |
| `ServerScriptService.Services.EggService` | ModuleScript | - | 6929 | 2260530224 | `src/ServerScriptService/Services/EggService.luau` | yes |  |
| `ServerScriptService.Services.GroomingService` | ModuleScript | - | 8414 | 3817099417 | `src/ServerScriptService/Services/GroomingService.luau` | yes |  |
| `ServerScriptService.Services.InventoryService` | ModuleScript | - | 1684 | 1125012243 | `src/ServerScriptService/Services/InventoryService.luau` | yes |  |
| `ServerScriptService.Services.MonetizationService` | ModuleScript | - | 1736 | 3530971411 | `src/ServerScriptService/Services/MonetizationService.luau` | yes |  |
| `ServerScriptService.Services.PetAIService` | ModuleScript | - | 11494 | 363175835 | `src/ServerScriptService/Services/PetAIService.luau` | yes | Phase 1 item 3: SpawnCompanion returns success, cleans up |
| `ServerScriptService.Services.PetService` | ModuleScript | - | 7593 | 2748517825 | `src/ServerScriptService/Services/PetService.luau` | yes | Phase 1 item 3 + Unfeature rollback + Phase 1A Loaded fix |
| `ServerScriptService.Services.ShopService` | ModuleScript | - | 2120 | 3689602487 | `src/ServerScriptService/Services/ShopService.luau` | yes |  |
| `ServerScriptService.Services.ShowcaseService` | ModuleScript | - | 8223 | 4192906551 | `src/ServerScriptService/Services/ShowcaseService.luau` | yes |  |
| `ServerScriptService.Services.TaskService` | ModuleScript | - | 7109 | 1585338207 | `src/ServerScriptService/Services/TaskService.luau` | yes | Phase 1 item 2: PetAIService:Cheer protected |
| `StarterPlayer.StarterPlayerScripts.CameraController` | LocalScript | True | 580 | 218350472 | `src/StarterPlayer/StarterPlayerScripts/CameraController.client.luau` | yes |  |
| `StarterPlayer.StarterPlayerScripts.ClientController` | LocalScript | True | 13476 | 2187581961 | `src/StarterPlayer/StarterPlayerScripts/ClientController.client.luau` | yes |  |
| `StarterPlayer.StarterPlayerScripts.GroomingController` | LocalScript | True | 15152 | 3517579081 | `src/StarterPlayer/StarterPlayerScripts/GroomingController.client.luau` | yes |  |
| `StarterPlayer.StarterPlayerScripts.HudScaler` | LocalScript | True | 2738 | 2291499947 | `src/StarterPlayer/StarterPlayerScripts/HudScaler.client.luau` | yes |  |
| `StarterPlayer.StarterPlayerScripts.InteractionController` | LocalScript | True | 2021 | 4075988827 | `src/StarterPlayer/StarterPlayerScripts/InteractionController.client.luau` | yes |  |
| `StarterPlayer.StarterPlayerScripts.PetAnimationController` | LocalScript | True | 11004 | 2527812540 | `src/StarterPlayer/StarterPlayerScripts/PetAnimationController.client.luau` | yes |  |
| `StarterPlayer.StarterPlayerScripts.PetVisualController` | LocalScript | True | 1607 | 816975435 | `src/StarterPlayer/StarterPlayerScripts/PetVisualController.client.luau` | yes |  |

## Backup copies (ServerStorage._Backups - not used by the game)

`Phase1_2026-11-07` = the 6 scripts before Phase 1. `Phase1A_2026-11-07` = PetService before the Phase 1A fix. The Bootstrap backup is a disabled Script.

| Roblox path | Class | Enabled | Bytes | Adler-32 | File | Verified |
|---|---|---|---|---|---|---|
| `ServerStorage._Backups.Phase1A_2026-11-07.PetService` | ModuleScript | - | 7506 | 219213941 | `src/ServerStorage/_Backups/Phase1A_2026-11-07/PetService.luau` | yes |
| `ServerStorage._Backups.Phase1_2026-11-07.Bootstrap` | Script | False | 1010 | 3144700811 | `src/ServerStorage/_Backups/Phase1_2026-11-07/Bootstrap.server.luau` | yes |
| `ServerStorage._Backups.Phase1_2026-11-07.CurrencyService` | ModuleScript | - | 3051 | 2827755946 | `src/ServerStorage/_Backups/Phase1_2026-11-07/CurrencyService.luau` | yes |
| `ServerStorage._Backups.Phase1_2026-11-07.DataService` | ModuleScript | - | 9271 | 3605980211 | `src/ServerStorage/_Backups/Phase1_2026-11-07/DataService.luau` | yes |
| `ServerStorage._Backups.Phase1_2026-11-07.PetAIService` | ModuleScript | - | 10632 | 3480452087 | `src/ServerStorage/_Backups/Phase1_2026-11-07/PetAIService.luau` | yes |
| `ServerStorage._Backups.Phase1_2026-11-07.PetService` | ModuleScript | - | 6158 | 1883716776 | `src/ServerStorage/_Backups/Phase1_2026-11-07/PetService.luau` | yes |
| `ServerStorage._Backups.Phase1_2026-11-07.TaskService` | ModuleScript | - | 6915 | 170530448 | `src/ServerStorage/_Backups/Phase1_2026-11-07/TaskService.luau` | yes |

## Remotes (ReplicatedStorage)

| Roblox path | Class |
|---|---|
| `ReplicatedStorage.Remotes.PetAction` | RemoteEvent |
| `ReplicatedStorage.Remotes.ShopAction` | RemoteEvent |
| `ReplicatedStorage.Remotes.EggAction` | RemoteEvent |
| `ReplicatedStorage.Remotes.DataUpdate` | RemoteEvent |
| `ReplicatedStorage.Remotes.Notify` | RemoteEvent |
| `ReplicatedStorage.Remotes.OpenPersonalShop` | RemoteEvent |
| `ReplicatedStorage.Remotes.BayAction` | RemoteEvent |
| `ReplicatedStorage.Remotes.GroomAction` | RemoteEvent |

## Containers

- ServerScriptService: Bootstrap + 14 services
- ReplicatedStorage: 5 config modules, 8 RemoteEvents
- StarterPlayer: 7 LocalScripts in StarterPlayerScripts
- StarterGui: **no scripts** (UI only; its logic lives in `StarterPlayerScripts/ClientController`)
- ServerStorage: pet models (not exported) + 7 backup script copies
- A whole-place scan found no scripts in any other service (e.g. Workspace).

## Not exported (by design)

- Models, parts, meshes, textures, UI layouts and other non-script instances.
- Instances created at runtime (e.g. GroomingGui, customer NPCs, ActivePets models).
