# Technische audit – december 2026

Audit van de scripts in `Roblox/`, vergeleken met het Game Design Document (GDD) v1.0, hoofdstuk 9 (vijanden) en hoofdstuk 16 (technische architectuur).

## Wat er bestaat

| Bestand | Plek in Studio | Soort | Regels |
| --- | --- | --- | --- |
| `Roblox/ReplicatedStorage/Modules/WaveConfig.lua` | ReplicatedStorage > Modules > WaveConfig | ModuleScript | 64 |
| `Roblox/ServerScriptService/WaveManager.server.lua` | ServerScriptService > WaveManager | Script | 120 |

Objecten die de scripts verwachten, maar die niet in de repository staan:

- `ReplicatedStorage > EnemyTemplates` met de modellen `CinderRunner` en `ObsidianBrute`. Het model `EmberFiend` ontbreekt nog; de WaveManager geeft dan een waarschuwing en slaat die vijand over.
- `Workspace > Waypoints` met Parts genaamd `1`, `2`, `3`, ...

**Torenscripts staan niet in de repository.** Als er in Studio al scripts zijn voor de twee torens, moeten die erbij. Zij lezen waarschijnlijk vijanden uit `Workspace.ActiveEnemies` en doen schade via de Humanoid. De oplossingen hieronder houden dat werkend: de map, de Humanoid, de HumanoidRootPart en de attributen blijven hetzelfde.

## Bevindingen

### WaveConfig.lua

Goed opgezet: data staat los van logica, de HP-scaling staat in één functie en het groepenformaat (Type, Count, Interval, DelayAfter) is uitbreidbaar. Syntax gecontroleerd met `luau-compile`: in orde.

| # | Bevinding | Ernst |
| --- | --- | --- |
| C1 | Geen instellingen voor het verloop van een potje (aantal waves, pauzes, levens). Die staan hard in de WaveManager. Hoort bij BUG-004. | Laag |
| C2 | Het veld heet `RewardCash`. In het GDD heet de valuta tijdens het potje Essence. Hernoemen doen we pas als het economie-systeem gebouwd wordt, om niets te breken. | Info |

### WaveManager.server.lua

| # | Bevinding | Ernst | Bug |
| --- | --- | --- | --- |
| W1 | Vijanden zijn gewone Humanoid-modellen die met physics lopen. Roblox geeft de netwerk-eigendom van zo'n model automatisch aan de dichtstbijzijnde speler. Die client bepaalt dan de positie en de server neemt die over. Een exploiter kan vijanden zo terugduwen, vastzetten of laten verdwijnen. | Hoog | BUG-002 |
| W2 | `Humanoid:MoveTo` heeft een time-out van 8 seconden. Daarna vuurt `MoveToFinished` met `false`. De code controleert dat niet en gaat door naar het volgende waypoint. Een vijand met snelheid 8 die meer dan 64 studs moet lopen, snijdt dan een bocht af of blijft hangen. | Middel | BUG-001 |
| W3 | Een vijand die het laatste waypoint haalt, wordt verwijderd zonder schade te doen. `BaseDamage` wordt wel opgeslagen, maar nergens gebruikt. Er is ook nog geen basis met levens. | Middel | BUG-003 |
| W4 | Waves 1-5 starten vast vanuit een lus onderaan het script. Aantal waves, pauzes en start zijn niet in te stellen en het potje heeft geen einde (winst of verlies). | Laag | BUG-004 |
| W5 | Iedere vijand heeft een eigen `task.spawn`-lus en eigen physics. Bij 100+ vijanden wordt dat zwaar voor de server (GDD-doel: 120 vijanden). Wordt opgelost met W1 en W2. | Middel | Via BUG-001/002 |
| W6 | Vijanden botsen met elkaar en met spelers. Dat veroorzaakt opstoppingen en spelers kunnen vijanden blokkeren. Wordt opgelost met W1. | Middel | Via BUG-002 |
| W7 | Bij minder dan 2 waypoints spawnt de vijand op een ongeldige plek zonder duidelijke foutmelding. | Laag | Via BUG-001 |
| W8 | Het script leest de waypoints één keer bij de start. Waypoints die later worden toegevoegd, tellen niet mee. Dat is prima zolang een map niet tijdens het spel verandert (Realm Shifts komen in Fase 7). | Info | – |

### Vergelijking met het GDD

| Onderwerp | GDD | Code | Oordeel |
| --- | --- | --- | --- |
| Vijandtypes | 10 types (hoofdstuk 9) | 3 types | Verwacht voor deze fase |
| Stats Ember Fiend, Cinder Runner, Obsidian Brute | Gelijk aan WaveConfig | Gelijk | Klopt |
| HP-scaling | +22% per wave | `1 + (w - 1) * 0.22` | Klopt |
| Server-authoritative vijanden | Verplicht (hoofdstuk 16) | Nee (W1) | Afwijking: BUG-002 |
| Levens van de basis: 100, schade = BaseDamage | Hoofdstuk 3 | Ontbreekt (W3) | Afwijking: BUG-003 |
| 30 waves per map, instelbaar | Hoofdstuk 3 | 5 waves, vast in het script (W4) | Afwijking: BUG-004 |
| Services in `ServerScriptService > Services` | Hoofdstuk 16 | Alles in één script | Wordt stap voor stap opgebouwd |

## Plan

De vier bugs hebben drie oorzaken. Daarom lossen we ze op in drie stappen. Na iedere stap test je in Studio. Pas als die test slaagt, beginnen we aan de volgende.

| Stap | Bugs | Oplossing | Bestanden |
| --- | --- | --- | --- |
| 1 | BUG-002 (Hoog), BUG-001 (Middel) | Nieuwe `EnemyService`: de server beweegt vijanden zelf langs het pad. Het HumanoidRootPart is anchored, dus er zijn geen physics en geen client-eigendom meer. Eén Heartbeat-lus voor alle vijanden, met afstand langs het pad in plaats van `MoveTo`. | Nieuw: `ServerScriptService/Services/EnemyService.lua`. Gewijzigd: `WaveManager.server.lua`. |
| 2 | BUG-003 (Middel) | Nieuwe `BaseService` met levens (100). Bij het signaal `EnemyReachedEnd` van de EnemyService gaat `BaseDamage` eraf. Bij 0 levens: game over. | Nieuw: `ServerScriptService/Services/BaseService.lua`, `ReplicatedStorage/Modules/Util/Signal.lua`. Gewijzigd: `EnemyService.lua`, `WaveManager.server.lua`. |
| 3 | BUG-004 (Laag) | Instellingen voor het potje (`WaveConfig.Match`) en een `WaveService` met Start en Stop. `WaveManager` wordt een kort opstartscript. De koppeling vijand-basis verhuist naar de WaveService. | Gewijzigd: `WaveConfig.lua`, `EnemyService.lua`, `WaveManager.server.lua`. Nieuw: `ServerScriptService/Services/WaveService.lua`. |

Regels tijdens het oplossen:

- Geen nieuwe gameplay. Alleen de vier bugs.
- Bestaande namen blijven: `ActiveEnemies`, `EnemyTemplates`, `Waypoints`, de Humanoid en de attributen `EnemyType`, `RewardCash` en `BaseDamage`.
- Iedere stap wordt in `BugTracker.md` en `Changelog.md` bijgewerkt.

## Status

| Stap | Status |
| --- | --- |
| 1 | BUG-001 getest in Studio; BUG-002 nog controleren |
| 2 | Getest in Studio (14-12-2026) |
| 3 | Wave 1 getest in Studio; volledig potje nog testen |

Alle drie de stappen zijn getest in een nagebootste Roblox-omgeving (Luau met gesimuleerde Roblox-objecten en tijd). Op 14-12-2026 is in Roblox Studio wave 1 getest op een testpad van 360 studs (zie de BugTracker).
