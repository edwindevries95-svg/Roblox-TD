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
| `ServerScriptService/Services/BaseService.lua` | ServerScriptService > Services > BaseService | ModuleScript |
| `ServerScriptService/Services/EnemyService.lua` | ServerScriptService > Services > EnemyService | ModuleScript |
| `ServerScriptService/Services/EssenceService.lua` | ServerScriptService > Services > EssenceService | ModuleScript |
| `ServerScriptService/Services/WaveService.lua` | ServerScriptService > Services > WaveService | ModuleScript |
| `ServerScriptService/WaveManager.server.lua` | ServerScriptService > WaveManager | Script |

Alles in één keer in Studio laden: zie [Import/README.md](Import/README.md).

Bestandsnamen: `Naam.lua` is een ModuleScript, `Naam.server.lua` een Script, `Naam.client.lua` een LocalScript.

## Huidige objecten in Studio die geen script zijn

- `ReplicatedStorage > EnemyTemplates`: modellen `CinderRunner`, `EmberFiend` en `ObsidianBrute` (met Humanoid en HumanoidRootPart). Voor nu tijdelijke blokken uit `Import/TestSetup/`.
- `Workspace > Waypoints`: Parts met de namen `1`, `2`, `3`, ...
