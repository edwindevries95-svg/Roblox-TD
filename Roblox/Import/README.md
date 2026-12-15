# Importbestanden voor Roblox Studio

Deze bestanden bevatten alle scripts, in de juiste mappen, klaar om in Studio te laden.
Ze worden gemaakt met `python3 tools/build_import_files.py` en zijn altijd gelijk aan de `.lua`-bestanden in `Roblox/`.

## Scripts

| Bestand | In Studio invoegen in | Bevat |
| --- | --- | --- |
| `ReplicatedStorage.rbxmx` | ReplicatedStorage | Map `Modules` met map `Util` (`Signal`, `PathMath`), `WaveConfig`, `GuardianConfig`, `GuardianModels`, `MapConfig`, `ProfileConfig`, `ShopConfig`, `EconomyConfig` en `SoundConfig` |
| `ServerScriptService.rbxmx` | ServerScriptService | Map `Services` met alle services, en het Script `WaveManager` |
| `StarterPlayerScripts.rbxmx` | StarterPlayer > StarterPlayerScripts | LocalScript `ClientMain`, map `Controllers` en map `UI` (met `UITheme`) |

## Testopstelling (alleen om te testen)

| Bestand | In Studio invoegen in | Bevat |
| --- | --- | --- |
| `TestSetup/EnemyTemplates.rbxmx` | ReplicatedStorage | Map `EnemyTemplates` met acht tijdelijke blokvijanden: `CinderRunner` (oranje), `EmberFiend` (rood), `ObsidianBrute` (donkerpaars, groot), `PrismSentinel` (lichtblauw), `Mossmender` (mosgroen), `VoidHatcher` (paars), `Voidling` (klein, donkerpaars), `RuneboundColossus` (zeer groot) en de boss `Thornmaw` (zwarte doornen met een paars hart, van meerdere blokken). **Altijd nodig**: zonder model spawnt een vijand niet. |
| `TestSetup/GuardianTemplates.rbxmx` | ReplicatedStorage | Map `GuardianTemplates` met tijdelijke blokmodellen van alle 15 Guardians: `Boogschutter`, `Kristalmagier`, `Lavahamer`, `GehoorndeRidder`, `Sparkwright`, `MossbackTender`, `Brakka`, `Lyra`, `Hexa`, `Seraphine`, `Ignar`, `Grimspore`, `Vesper`, `Sylvaran`, `Kael`. **Altijd nodig**: zonder model kun je een Guardian niet plaatsen. |
| `TestSetup/Waypoints.rbxmx` | Workspace | Map `Waypoints` met groene punten `1` t/m `6`: een slingerpad van 360 studs over de standaard Baseplate. **Alleen nodig als `WaveConfig.Match.AutoStart = true`.** Normaal bouwt de MapService het pad zelf; een oude map `Waypoints` wordt dan vervangen. |

De blokvijanden en de blok-Guardians worden later vervangen door de echte modellen. Gebruik dezelfde namen, dan werkt alles zonder codewijziging.

## Zo gebruik je ze

1. Verwijder in Studio eerst de oude versies van deze scripts en mappen, anders staan ze er dubbel.
2. Klik met de rechtermuisknop (Mac: met twee vingers klikken) op de map uit de tabel en kies **Insert from File…**
3. Kies het bestand. De inhoud verschijnt in die map.

## Lukt "Insert from File…" niet?

1. Staat het spel nog op Play? Klik eerst op **Stop**.
2. Zit de optie een niveau dieper? Kijk onder **Insert** of **Insert Object** naar **From File…**.
3. Is het bestand grijs in het kiesvenster? Dan eindigt de naam niet precies op `.rbxmx` (bijvoorbeeld `.rbxmx.txt` of `.rbxmx.download`). Pas de naam aan in Finder.
4. Laatste redmiddel: sleep het bestand vanuit Finder naar het 3D-scherm van Studio. Het komt dan in Workspace terecht. Sleep de onderdelen daarna in de Explorer naar de juiste plek uit de tabellen hierboven.
