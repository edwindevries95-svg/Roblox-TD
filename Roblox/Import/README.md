# Importbestanden voor Roblox Studio

Deze bestanden bevatten alle scripts, in de juiste mappen, klaar om in Studio te laden.
Ze worden gemaakt met `python3 tools/build_import_files.py` en zijn altijd gelijk aan de `.lua`-bestanden in `Roblox/`.

| Bestand | In Studio invoegen in | Bevat |
| --- | --- | --- |
| `ReplicatedStorage_Modules.rbxmx` | ReplicatedStorage > Modules | Map `Util` met `Signal`, en `WaveConfig` |
| `ServerScriptService.rbxmx` | ServerScriptService | Map `Services` met `BaseService`, `EnemyService`, `WaveService`, en het Script `WaveManager` |

## Zo gebruik je ze

1. Verwijder in Studio eerst de oude versies van deze scripts en mappen, anders staan ze er dubbel.
2. Klik met de rechtermuisknop op de map uit de tabel en kies **Insert from File…**
3. Kies het bestand. De inhoud verschijnt in die map.
