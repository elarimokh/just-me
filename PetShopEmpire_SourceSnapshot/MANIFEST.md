# PET SHOP EMPIRE — Source Snapshot Manifest

- Exported: 2026-11-07 03:55 UTC (read-only, from Roblox Studio via MCP)
- Place ID: 74116618464950
- Scripts exported: 27  ·  Integrity check (length + checksum vs Studio): all passed
- Scripts that could not be read: none

File extensions: `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript (Rojo-style naming, but this is a static snapshot, not a sync project).

## Scripts

| Roblox path | Class | Enabled | RunContext | Bytes | File | Verified |
|---|---|---|---|---|---|---|
| `ServerScriptService.Bootstrap` | Script | True | Legacy | 1010 | `src/ServerScriptService/Bootstrap.server.luau` | yes |
| `ServerScriptService.Services.DataService` | ModuleScript | - | - | 9271 | `src/ServerScriptService/Services/DataService.luau` | yes |
| `ServerScriptService.Services.CurrencyService` | ModuleScript | - | - | 3051 | `src/ServerScriptService/Services/CurrencyService.luau` | yes |
| `ServerScriptService.Services.PetService` | ModuleScript | - | - | 6158 | `src/ServerScriptService/Services/PetService.luau` | yes |
| `ServerScriptService.Services.PetAIService` | ModuleScript | - | - | 10632 | `src/ServerScriptService/Services/PetAIService.luau` | yes |
| `ServerScriptService.Services.EggService` | ModuleScript | - | - | 6929 | `src/ServerScriptService/Services/EggService.luau` | yes |
| `ServerScriptService.Services.InventoryService` | ModuleScript | - | - | 1684 | `src/ServerScriptService/Services/InventoryService.luau` | yes |
| `ServerScriptService.Services.ShopService` | ModuleScript | - | - | 2120 | `src/ServerScriptService/Services/ShopService.luau` | yes |
| `ServerScriptService.Services.TaskService` | ModuleScript | - | - | 6915 | `src/ServerScriptService/Services/TaskService.luau` | yes |
| `ServerScriptService.Services.CustomerService` | ModuleScript | - | - | 11274 | `src/ServerScriptService/Services/CustomerService.luau` | yes |
| `ServerScriptService.Services.MonetizationService` | ModuleScript | - | - | 1736 | `src/ServerScriptService/Services/MonetizationService.luau` | yes |
| `ServerScriptService.Services.ShowcaseService` | ModuleScript | - | - | 8223 | `src/ServerScriptService/Services/ShowcaseService.luau` | yes |
| `ServerScriptService.Services.EconomyTracker` | ModuleScript | - | - | 5729 | `src/ServerScriptService/Services/EconomyTracker.luau` | yes |
| `ServerScriptService.Services.BayService` | ModuleScript | - | - | 16674 | `src/ServerScriptService/Services/BayService.luau` | yes |
| `ServerScriptService.Services.GroomingService` | ModuleScript | - | - | 8414 | `src/ServerScriptService/Services/GroomingService.luau` | yes |
| `ReplicatedStorage.Shared.Config.PetConfig` | ModuleScript | - | - | 989 | `src/ReplicatedStorage/Shared/Config/PetConfig.luau` | yes |
| `ReplicatedStorage.Shared.Config.EggConfig` | ModuleScript | - | - | 1567 | `src/ReplicatedStorage/Shared/Config/EggConfig.luau` | yes |
| `ReplicatedStorage.Shared.Config.ItemConfig` | ModuleScript | - | - | 1346 | `src/ReplicatedStorage/Shared/Config/ItemConfig.luau` | yes |
| `ReplicatedStorage.Shared.Config.EconomyConfig` | ModuleScript | - | - | 2000 | `src/ReplicatedStorage/Shared/Config/EconomyConfig.luau` | yes |
| `ReplicatedStorage.Shared.Config.GroomingConfig` | ModuleScript | - | - | 698 | `src/ReplicatedStorage/Shared/Config/GroomingConfig.luau` | yes |
| `StarterPlayer.StarterPlayerScripts.ClientController` | LocalScript | True | Legacy | 13476 | `src/StarterPlayer/StarterPlayerScripts/ClientController.client.luau` | yes |
| `StarterPlayer.StarterPlayerScripts.CameraController` | LocalScript | True | Legacy | 580 | `src/StarterPlayer/StarterPlayerScripts/CameraController.client.luau` | yes |
| `StarterPlayer.StarterPlayerScripts.InteractionController` | LocalScript | True | Legacy | 2021 | `src/StarterPlayer/StarterPlayerScripts/InteractionController.client.luau` | yes |
| `StarterPlayer.StarterPlayerScripts.PetVisualController` | LocalScript | True | Legacy | 1607 | `src/StarterPlayer/StarterPlayerScripts/PetVisualController.client.luau` | yes |
| `StarterPlayer.StarterPlayerScripts.HudScaler` | LocalScript | True | Legacy | 2738 | `src/StarterPlayer/StarterPlayerScripts/HudScaler.client.luau` | yes |
| `StarterPlayer.StarterPlayerScripts.PetAnimationController` | LocalScript | True | Legacy | 11004 | `src/StarterPlayer/StarterPlayerScripts/PetAnimationController.client.luau` | yes |
| `StarterPlayer.StarterPlayerScripts.GroomingController` | LocalScript | True | Legacy | 15152 | `src/StarterPlayer/StarterPlayerScripts/GroomingController.client.luau` | yes |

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

## Scanned containers

- ServerScriptService (Bootstrap + Services)
- ReplicatedStorage (Shared/Config, Remotes)
- StarterPlayer (StarterPlayerScripts, StarterCharacterScripts)
- StarterGui (MainHUD and descendants)
- ServerStorage (all descendants)

Containers with **no scripts**: StarterGui (MainHUD is UI only; its logic is in `StarterPlayerScripts/ClientController`), StarterPlayer.StarterCharacterScripts, ServerStorage (holds pet models only), Workspace.

## Not exported (by design)

- 3D models, parts, meshes, textures, UI layouts and other non-script instances.
- Runtime-created instances (e.g. `GroomingGui` built by GroomingController, customer NPCs, `Customers` folder).
