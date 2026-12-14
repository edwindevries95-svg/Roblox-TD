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
| `ReplicatedStorage/Modules/GuardianConfig.lua` | ReplicatedStorage > Modules > GuardianConfig | ModuleScript |
| `ReplicatedStorage/Modules/MapConfig.lua` | ReplicatedStorage > Modules > MapConfig | ModuleScript |
| `ServerScriptService/Services/BaseService.lua` | ServerScriptService > Services > BaseService | ModuleScript |
| `ServerScriptService/Services/CombatService.lua` | ServerScriptService > Services > CombatService | ModuleScript |
| `ServerScriptService/Services/GuardianService.lua` | ServerScriptService > Services > GuardianService | ModuleScript |
| `ServerScriptService/Services/EnemyService.lua` | ServerScriptService > Services > EnemyService | ModuleScript |
| `ServerScriptService/Services/EssenceService.lua` | ServerScriptService > Services > EssenceService | ModuleScript |
| `ServerScriptService/Services/MapService.lua` | ServerScriptService > Services > MapService | ModuleScript |
| `ServerScriptService/Services/MatchService.lua` | ServerScriptService > Services > MatchService | ModuleScript |
| `ServerScriptService/Services/WaveService.lua` | ServerScriptService > Services > WaveService | ModuleScript |
| `ServerScriptService/WaveManager.server.lua` | ServerScriptService > WaveManager | Script |
| `StarterPlayer/StarterPlayerScripts/ClientMain.client.lua` | StarterPlayer > StarterPlayerScripts > ClientMain | LocalScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/HUDController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > HUDController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/PlacementController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > PlacementController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/SelectionController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > SelectionController | ModuleScript |
| `StarterPlayer/StarterPlayerScripts/Controllers/VFXController.lua` | StarterPlayer > StarterPlayerScripts > Controllers > VFXController | ModuleScript |

Alles in één keer in Studio laden: zie [Import/README.md](Import/README.md).

Bestandsnamen: `Naam.lua` is een ModuleScript, `Naam.server.lua` een Script, `Naam.client.lua` een LocalScript.

## Huidige objecten in Studio die geen script zijn

- `ReplicatedStorage > EnemyTemplates`: modellen `CinderRunner`, `EmberFiend` en `ObsidianBrute` (met Humanoid en HumanoidRootPart). Voor nu tijdelijke blokken uit `Import/TestSetup/`.
- `ReplicatedStorage > GuardianTemplates`: modellen `Boogschutter`, `Kristalmagier`, `Lavahamer` en `GehoorndeRidder` (tijdelijk, van blokken; uit `Import/TestSetup/`). Moet een PrimaryPart hebben; een onzichtbaar part `Muzzle` geeft aan waar pijlen vandaan komen.
- Door de server gemaakt tijdens het spelen: `ReplicatedStorage > Remotes` (`PlaceGuardian`, `GuardianAction`, `GuardianFired`, `RequestEarlyStart`), `Workspace > Lobby` (Prism Haven), `Workspace > Map` (versiering van de arena), het terrain, `Workspace > Waypoints` (het pad van de map), `Workspace > ActiveEnemies`, `Workspace > ActiveGuardians`.
- Alleen in de testmodus (`WaveConfig.Match.AutoStart = true`): `Workspace > Waypoints` uit `Import/TestSetup/`, met Parts `1`, `2`, `3`, ...
- Optioneel: `Workspace > PlacementZones` met Parts. Bestaat die map, dan mag je alleen daarop Guardians plaatsen.
