# Roblox-scripts

Deze map is een kopie van de scripts in Roblox Studio, in dezelfde mappen als in de Explorer.

| Map hier | Plek in Studio |
| --- | --- |
| `ReplicatedStorage/` | ReplicatedStorage: gedeelde ModuleScripts en configuratie |
| `ServerScriptService/` | ServerScriptService: alle server-logica |
| `StarterPlayer/StarterPlayerScripts/` | StarterPlayer > StarterPlayerScripts: client-logica |
| `StarterGui/` | StarterGui: ScreenGuis (zonder logica) |

Huidige scripts:

| Bestand | Plek in Studio | Soort |
| --- | --- | --- |
| `ReplicatedStorage/Modules/WaveConfig.lua` | ReplicatedStorage > Modules > WaveConfig | ModuleScript |
| `ReplicatedStorage/Modules/Util/Signal.lua` | ReplicatedStorage > Modules > Util > Signal | ModuleScript |
| `ReplicatedStorage/Modules/Util/PathMath.lua` | ReplicatedStorage > Modules > Util > PathMath | ModuleScript |
| `ReplicatedStorage/Modules/EconomyConfig.lua` | ReplicatedStorage > Modules > EconomyConfig | ModuleScript |
| `ReplicatedStorage/Modules/GuardianConfig.lua` | ReplicatedStorage > Modules > GuardianConfig | ModuleScript |
| `ReplicatedStorage/Modules/MapConfig.lua` | ReplicatedStorage > Modules > MapConfig | ModuleScript |
| `ReplicatedStorage/Modules/ProfileConfig.lua` | ReplicatedStorage > Modules > ProfileConfig | ModuleScript |
| `ReplicatedStorage/Modules/ShopConfig.lua` | ReplicatedStorage > Modules > ShopConfig | ModuleScript |
| `ReplicatedStorage/Modules/SoundConfig.lua` | ReplicatedStorage > Modules > SoundConfig | ModuleScript |
| `ServerScriptService/Services/BaseService.lua` | ServerScriptService > Services > BaseService | ModuleScript |
| `ServerScriptService/Services/CombatService.lua` | ServerScriptService > Services > CombatService | ModuleScript |
| `ServerScriptService/Services/BossService.lua` | ServerScriptService > Services > BossService | ModuleScript |
| `ServerScriptService/Services/DataService.lua` | ServerScriptService > Services > DataService | ModuleScript |
| `ServerScriptService/Services/LeaderboardService.lua` | ServerScriptService > Services > LeaderboardService | ModuleScript |
| `ServerScriptService/Services/ProfileMigrations.lua` | ServerScriptService > Services > ProfileMigrations | ModuleScript |
| `ServerScriptService/Services/LobbyKit.lua` | ServerScriptService > Services > LobbyKit | ModuleScript |
| `ServerScriptService/Services/GuardianService.lua` | ServerScriptService > Services > GuardianService | ModuleScript |
| `ServerScriptService/Services/EnemyService.lua` | ServerScriptService > Services > EnemyService | ModuleScript |
| `ServerScriptService/Services/EssenceService.lua` | ServerScriptService > Services > EssenceService | ModuleScript |
| `ServerScriptService/Services/MapService.lua` | ServerScriptService > Services > MapService | ModuleScript |
| `ServerScriptService/Services/MatchService.lua` | ServerScriptService > Services > MatchService | ModuleScript |
| `ServerScriptService/Services/ShopService.lua` | ServerScriptService > Services > ShopService | ModuleScript |
| `ServerScriptService/Services/WaveService.lua` | ServerScriptService > Services > WaveService | ModuleScript |
| `ServerScriptService/WaveManager.server.lua` | ServerScriptService > WaveManager | Script |
| `StarterPlayer/StarterPlayerScripts/ClientMain.client.lua` | StarterPlayer > StarterPlayerScripts > ClientMain | LocalScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/HUDController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > HUDController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/LoadoutController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > LoadoutController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/LobbyController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > LobbyController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/PlacementController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > PlacementController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/ProfileController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > ProfileController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/SelectionController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > SelectionController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/ShopController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > ShopController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/SoundController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > SoundController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/VFXController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > VFXController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/UI/UITheme.lua` | StarterPlayer > StarterPlayerScripts > UI > UITheme | ModuleScript |

Alles in één keer in Studio laden: zie [Import/README.md](Import/README.md).

Bestandsnamen: `Naam.lua` is een ModuleScript, `Naam.server.lua` een Script, `Naam.client.lua` een LocalScript.

## Huidige objecten in Studio die geen script zijn

- `ReplicatedStorage > EnemyTemplates`: modellen `CinderRunner`, `EmberFiend`, `ObsidianBrute`, `PrismSentinel`, `Mossmender`, `VoidHatcher`, `Voidling` en `RuneboundColossus` (met Humanoid en HumanoidRootPart). Voor nu tijdelijke blokken uit `Import/TestSetup/`.
- `ReplicatedStorage > GuardianTemplates`: modellen van alle 14 Guardians: `Boogschutter`, `Kristalmagier`, `Lavahamer`, `GehoorndeRidder`, `Sparkwright`, `MossbackTender`, `Brakka`, `Lyra`, `Hexa`, `Seraphine`, `Ignar`, `Vesper`, `Sylvaran`, `Kael` (tijdelijk, van blokken; uit `Import/TestSetup/`). Moet een PrimaryPart hebben; een onzichtbaar part `Muzzle` geeft aan waar pijlen vandaan komen.
- Door de server gemaakt tijdens het spelen: `ReplicatedStorage > Remotes` (`PlaceGuardian`, `GuardianAction`, `GuardianFired`, `RequestEarlyStart`, `ProfileRequest`, `ProfileChanged`, `ShopRequest`, `BoxOpened`, `EnemyEffect`), `Workspace > Lobby` (Prism Haven, met Kistenhoek en Teamzuil), `Workspace > Map` (versiering van de arena), het terrain, `Workspace > Waypoints` (het pad van de map), `Workspace > ActiveEnemies`, `Workspace > ActiveGuardians`.
- Alleen in de testmodus (`WaveConfig.Match.AutoStart = true`): `Workspace > Waypoints` uit `Import/TestSetup/`, met Parts `1`, `2`, `3`, ...
- Optioneel: `Workspace > PlacementZones` met Parts. Bestaat die map, dan mag je alleen daarop Guardians plaatsen.
- Spelersdata: DataStore `SR_PlayerData_v1` (Coins, Guardians, team, gratis kisten, aankopen). Werkt in Studio alleen met **Game Settings > Security > Enable Studio Access to API Services** in een gepubliceerde game.
- Profielversie 2 (Fase A stap 1): sessie-lock in het profiel, valuta's en logboek. Oude profielen worden bij het laden omgezet; de oude versie staat als backup in DataStore `SR_PlayerData_Backup_v1`.
- Ranglijsten: OrderedDataStores `SR_Victories_v1`, `SR_HighestWave_v1` en `SR_Guardians_v1` (`ProfileConfig.Leaderboards`). Zonder API-toegang tonen de borden alleen de spelers in de server; er komt dan één waarschuwing in de Output.
- Robux: een Developer Product voor de Prismakist. Het nummer staat in `ShopConfig.Boxes.Prismakist.ProductId` (0 = nog niet ingesteld).
