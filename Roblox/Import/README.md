# Importbestanden voor Roblox Studio

Deze bestanden bevatten alle scripts, in de juiste mappen, klaar om in Studio te laden.
Ze worden gemaakt met `python3 tools/build_import_files.py` en zijn altijd gelijk aan de `.lua`-bestanden in `Roblox/`.

## Scripts

| Bestand | In Studio invoegen in | Bevat |
| --- | --- | --- |
| `ReplicatedStorage.rbxmx` | ReplicatedStorage | Map `Modules` met map `Util` (`Signal`) en `WaveConfig` |
| `ServerScriptService.rbxmx` | ServerScriptService | Map `Services` met alle services, en het Script `WaveManager` |
| `StarterPlayerScripts.rbxmx` | StarterPlayer > StarterPlayerScripts | LocalScript `ClientMain` en map `Controllers` |

## Testopstelling (alleen om te testen)

| Bestand | In Studio invoegen in | Bevat |
| --- | --- | --- |
| `TestSetup/EnemyTemplates.rbxmx` | ReplicatedStorage | Map `EnemyTemplates` met drie tijdelijke blokvijanden: `CinderRunner` (oranje), `EmberFiend` (rood), `ObsidianBrute` (donkerpaars, groot) |
| `TestSetup/GuardianTemplates.rbxmx` | ReplicatedStorage | Map `GuardianTemplates` met tijdelijke blokmodellen: `Boogschutter`, `Kristalmagier`, `Lavahamer`, `GehoorndeRidder` |
| `TestSetup/Waypoints.rbxmx` | Workspace | Map `Waypoints` met groene punten `1` t/m `6`: een slingerpad van 360 studs over de standaard Baseplate |

De blokvijanden en de blok-Guardians worden later vervangen door de echte modellen. Gebruik dezelfde namen, dan werkt alles zonder codewijziging.

## Zo gebruik je ze

1. Verwijder in Studio eerst de oude versies van deze scripts en mappen, anders staan ze er dubbel.
2. Klik met de rechtermuisknop (Mac: met twee vingers klikken) op de map uit de tabel en kies **Insert from File…**
3. Kies het bestand. De inhoud verschijnt in die map.
