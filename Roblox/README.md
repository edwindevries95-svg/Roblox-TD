# Roblox-scripts

Deze map is een kopie van de scripts in Roblox Studio, in dezelfde mappen als in de Explorer.

| Map hier | Plek in Studio |
| --- | --- |
| `ReplicatedStorage/` | ReplicatedStorage: gedeelde ModuleScripts en configuratie |
| `ServerScriptService/` | ServerScriptService: alle server-logica |
| `StarterPlayer/StarterPlayerScripts/` | StarterPlayer > StarterPlayerScripts: client-logica |
| `StarterGui/` | StarterGui: ScreenGuis (zonder logica) |

Bestandsnamen: `Naam.lua` is een ModuleScript, `Naam.server.lua` een Script, `Naam.client.lua` een LocalScript.

## Huidige objecten in Studio die geen script zijn

- `ReplicatedStorage > EnemyTemplates`: modellen `CinderRunner` en `ObsidianBrute` (met Humanoid en HumanoidRootPart).
- `Workspace > Waypoints`: Parts met de namen `1`, `2`, `3`, ...
