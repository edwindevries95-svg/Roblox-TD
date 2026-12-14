# Changelog

## [Unreleased]

### Getest in Roblox Studio
- 14-12-2026: stap F getest door de eigenaar: lobby, wereld kiezen, map met pad, potje tot Defeat in wave 5 en terug naar de lobby. Geen foutmeldingen in de Output. Guardians schieten (BUG-005).
- 14-12-2026: BUG-001 en BUG-003 getest en goedgekeurd (testpad 360 studs, wave 1).
- 14-12-2026: BUG-002 getest en goedgekeurd (`Anchored` staat aan op vijanden tijdens Play).
- 14-12-2026: BUG-004 getest en goedgekeurd (volledig potje, Defeat in wave 5). Alle vier de bugs uit de audit zijn nu opgelost en getest.

### Opgelost
- **BUG-004 (Laag):** het verloop van een potje is nu in te stellen in `WaveConfig.Match` en wordt gestart door de nieuwe WaveService. Een potje eindigt nu ook: Victory, Defeat of Stopped.
- **BUG-003 (Middel):** vijanden die het einde van het pad halen, doen nu hun `BaseDamage` als schade aan de basis (100 levens). Bij 0 levens is het potje verloren (Defeat) en worden alle vijanden verwijderd.
- **BUG-002 (Hoog):** vijanden worden nu volledig door de server bewogen. Het HumanoidRootPart is anchored, dus spelers kunnen nooit eigenaar worden van de beweging van een vijand.
- **BUG-001 (Middel):** vijanden volgen het pad nu exact, ook bij lange stukken en scherpe bochten. Er is geen time-out van 8 seconden meer.

### Gewijzigd
- `EnemyService`: nieuwe functie `FindTargets()` met doelkeuze en meerdere doelen. `FindFirstInRange()` gebruikt die nu.
- `CombatService` gebruikt de doelkeuze en het aantal doelen van iedere Guardian.
- `GuardianConfig`: upgrades, paden, verkoopwaarde, doelkeuzes en de rekenfuncties `GetStats`, `GetUpgradeCost`, `GetSellValue`.
- `EnemyService`: nieuwe functies `GetDistanceToPath()` en `FindFirstInRange()`.
- `WaveService`: nieuw signaal `MatchStarted` en functie `IsMatchActive()`. Bij een nieuw potje wordt het veld leeggemaakt.
- `WaveManager` start nu ook de GuardianService en de CombatService.
- GDD v1.1 (`GameDesign/GameDesignDocument.md` en `GameDesign/Economy.md`): Gems zijn nu te koop met Robux (besluit eigenaar). Met PolicyService-controle per speler en zichtbare kansen. Guardians zijn personages.
- `Art/Guardians/`: vier concept-tekeningen van Guardians toegevoegd.
- Nieuw: `ServerScriptService > Services > WaveService` met `Start()` en `Stop()`. Zet de attributen `MatchState` en `CurrentWave` op Workspace.
- `WaveConfig` heeft een nieuw blok `WaveConfig.Match`: AutoStart, StartDelay (3), TotalWaves (5), Intermission (5), BaseMaxHealth (100). De standaardwaarden geven hetzelfde verloop als eerst.
- `WaveManager` is nu een kort opstartscript. De wave-lus staat in de WaveService.
- `EnemyService` heeft een nieuwe functie `ClearAll()` om alle vijanden te verwijderen als een potje stopt of verloren is.
- `CLAUDE.md` toegevoegd met de ontwikkelregels van het project.
- Nieuw: `ServerScriptService > Services > BaseService` voor de levens van de basis. De levens staan als attributen `BaseHealth` en `BaseMaxHealth` op Workspace.
- Nieuw: `ReplicatedStorage > Modules > Util > Signal`, een gedeeld signaal-object. De EnemyService gebruikt dit nu in plaats van een eigen kopie; de werking is gelijk.
- Nieuw: `ServerScriptService > Services > EnemyService` voor spawnen en beweging van vijanden.
- `WaveManager` gebruikt nu de EnemyService. De wave-lus zelf is niet veranderd.
- Vijanden botsen niet meer met elkaar of met spelers (`CanCollide` uit). Torens kunnen ze nog steeds vinden: `CanQuery` en `CanTouch` staan aan.
- Vijanden staan met hun voeten op de grond onder de waypoints, ook als een waypoint een beetje zweeft.

### Toegevoegd
- **Lobby: tegels en sfeer** (verzoek eigenaar na de Studio-test):
  - Wereld kiezen gaat nu met een **tegel** voor ieder portaal in plaats van E indrukken. Sta je erop, dan telt hij 5 seconden af (`MapConfig.Lobby.QueueSeconds`). Iedereen die na de aftelling op de tegel staat, gaat samen naar de map. Stap eraf om te stoppen. Boven de tegel staat de aftelling, in beeld "Naar Verdant Isles over 3 s".
  - Wie in de lobby blijft, gaat niet meer mee naar de arena. Na het potje gaan alleen de spelers uit de arena terug naar de lobby.
  - De uitleg in de lobby verdwijnt na 8 seconden.
  - Meer sfeer in Prism Haven: grasveld met witte stenen paden, een plein met gouden rand, lantaarnpalen, Lanternroot-bomen, struiken met bloemen, fonkelingen en licht rond de Heartshard, hangende kristallen onder het eiland, zwevende kristallen en eilandjes eromheen. Bovenaanzicht: `Art/Maps/Preview_PrismHaven_bovenaanzicht.png`.
  - Licht en lucht (`Lighting`): warm middaglicht, een zachte waas (Atmosphere), bloom, kleurcorrectie, zonnestralen en wolken. Alleen wat nog niet bestaat wordt gemaakt (namen beginnen met `SR_`).
  - Nog niet getest in Studio.
- **BUG-006 balans eerste waves** (playtest eigenaar 14-12-2026: "te weinig damage of te veel health"). Doorgerekend met een simulatie op de echte map Lanternroot Glade:
  - Cinder Runner: 40 HP (was 65), snelheid 13 (was 16).
  - Ember Fiend: 90 HP (was 120), snelheid 10 (was 12).
  - Obsidian Brute: 220 HP (was 260).
  - Wave 1: 5 Cinder Runners met 2 s ertussen (was 6 met 1,1 s). Wave 2: Cinder Runners met 1,4 s ertussen (was 0,9 s).
  - Boogschutter: 15 schade (was 12).
  - Resultaat in de simulatie (alleen Boogschutters, startbudget 500): voor 0 / 4 / 21 / 40 / 70 levens kwijt na wave 1 tot 5 (was 5 / 18 / 43 / 78 en verloren in wave 5).
- **BUG-005 onderzoek:** de CombatService schrijft nu `[CombatService] Klaar`, `Eerste aanval: ...` en per wave `Wave N: X aanvallen door Y Guardians` in de Output. De pijlen en bollen zijn groter en vliegen langzamer, met een flits bij de schutter. Nog niet getest in Studio.
- **Fase 3, stap F – lobby, wereld kiezen, voorbereiding en de eerste echte map** (verzoek eigenaar):
  - **Lobby Prism Haven** (GDD hoofdstuk 15): zwevend eiland op 300 studs hoogte met de Heartshard en vijf portalen. Alleen **Verdant Isles** is open; de andere werelden tonen "Binnenkort". Loop naar het groene portaal en houd **E** ingedrukt.
  - **Map Lanternroot Glade** (GDD hoofdstuk 11): terrain met gras, heuvels, rotsen en twee vijvers. Een wit stenen weg van 8 studs breed en ongeveer 490 studs lang, met 15 bochten. Gouden pijlen op de weg tonen de looprichting, gouden lantaarnpalen staan langs de rand. 45 Lanternroot-bomen met hangende lantaarns. Bij de start een paarse Rift, aan het einde de Rift Anchor. Bovenaanzicht: `Art/Maps/Preview_LanternrootGlade_bovenaanzicht.png`.
  - **30 seconden voorbereiding** voor wave 1, met een aftelklok bovenin het scherm en de knop **Start nu**. In co-op start het potje vroeg als meer dan de helft van de spelers op de knop drukt. Nog een keer drukken trekt je stem in.
  - Na het potje (gewonnen, verloren of gestopt) gaat iedereen na 10 seconden terug naar de lobby. Guardians en vijanden worden opgeruimd.
  - Nieuw: `ReplicatedStorage > Modules > MapConfig` (werelden, maps, lobby), `ServerScriptService > Services > MapService` (bouwt de map en de lobby) en `ServerScriptService > Services > MatchService` (lobby → arena → lobby).
  - Nieuw: `Remotes > RequestEarlyStart` (RemoteEvent, met rate limit).
  - `EnemyService`: nieuwe functies `LoadPath()` en `HasPath()`. De server wacht niet meer op `Workspace > Waypoints` bij het opstarten.
  - `WaveService`: voorbereiding met stemmen (`RequestEarlyStart()`), Workspace-attributen `PrepEndsAt`, `EarlyStartVotes` en `EarlyStartNeeded`.
  - `WaveConfig.Match`: `AutoStart` staat nu uit en `StartDelay` is 30. Met `AutoStart = true` werkt de oude testopstelling nog (zonder lobby).
  - `GuardianService`: niet plaatsen in de lobby, in het water, of op bomen, lantaarns en andere versiering. `MinDistanceFromPath` van 4 naar 6, omdat de weg 8 breed is.
  - HUD: banner bovenin met uitleg in de lobby, de aftelklok met "Start nu", en de uitslag met "Terug naar Prism Haven over N s". De Guardian-knoppen zijn verborgen in de lobby.
  - Afwijking van het GDD: maps horen als model in ServerStorage te staan, maar terrain kan daar niet in. Daarom bouwt de MapService de map in code, met een vaste seed (de map is iedere keer hetzelfde).
  - Nog niet getest in Studio.
- **Fase 3, stap E – drie nieuwe Guardians** (rollen goedgekeurd door de eigenaar):
  - **Kristalmagiër** (vertragen): 250 Essence, 5 schade, 1,2 s, range 12. Geraakte vijanden lopen 2 s lang 30% langzamer (GDD: Frostpup). Pad A *Kristalveld* (meer doelen, sterkere slow), pad B *Arcane schicht* (meer schade en range).
  - **Lavahamer** (splash): 350 Essence, 20 schade, 2 s, range 9, splash-straal 5. Pad A *Brede slag* (grotere straal), pad B *Magmakern* (meer schade).
  - **Gehoornde Ridder** (sterk van dichtbij): 400 Essence, 38 schade, 1,6 s, range 8. Pad A *Vlammend zwaard* (meer schade, sneller), pad B *Wijde zwaai* (meerdere doelen).
  - `EnemyService.ApplySlow()`: slows stapelen niet, de sterkste telt. Attribuut `SlowPercent` op de vijand.
  - `CombatService`: splash rond het doel en slow op iedere geraakte vijand. Iedere vijand wordt per aanval één keer geraakt.
  - `VFXController`: eigen effect per Guardian (pijl, blauwe bol, vuurring, zwaardflits). Vertraagde vijanden kleuren blauw.
  - Selectiepaneel toont splash-straal en vertraging.
  - Tijdelijke blokmodellen van de drie Guardians in `Import/TestSetup/GuardianTemplates.rbxmx`. Voorbeeld: `Art/Guardians/Preview_Blokmodellen.png`.
  - Nog niet getest in Studio.
- **Fase 3, stap D – upgraden, verkopen en doelkeuze (GDD hoofdstuk 4):**
  - Upgrade 0-4. Kosten 0,6 / 0,9 / 1,4 / 2,2 × de plaatsingskosten (Boogschutter: 120, 180, 280, 440). Upgrade 1: +30% schade, upgrade 2: +20% schade en +10% range, upgrade 3 en 4: het gekozen pad.
  - Boogschutter pad A *Dubbel schot* (2 doelen, upgrade 4: 3 doelen) en pad B *Zware pijl* (+60% schade, +4 range, upgrade 4 sneller).
  - Verkopen: 70% van alles wat erin zit, 100% in dezelfde wave waarin je hem plaatste.
  - Doelkeuze: Eerste, Laatste, Sterkste, Zwakste, Dichtstbij.
  - Nieuw `Remotes > GuardianAction` (Upgrade, Sell, SetTargetMode). De server controleert of het jouw Guardian is, of er een potje bezig is, het pad en je Essence.
  - Client: nieuw `Controllers > SelectionController`. Klik op je eigen Guardian voor een paneel rechts met stats, upgrade, pad A/B, doel en verkopen.
  - Nog niet getest in Studio.
- **Fase 3, stap B en C – de eerste Guardian (Boogschutter):**
  - `ReplicatedStorage > Modules > GuardianConfig`: stats per Guardian en regels voor plaatsen. Boogschutter: 200 Essence, 12 schade, 1 aanval per seconde, range 14 (Common DPS uit het GDD).
  - `ServerScriptService > Services > GuardianService`: plaatsen via `Remotes > PlaceGuardian`. De server controleert type, NaN, rate limit, potje bezig, grond, helling, PlacementZones, afstand tot pad en andere Guardians, limieten (solo 20, co-op 12, Boogschutter 6) en Essence.
  - `ServerScriptService > Services > CombatService`: Guardians schieten op de vijand die het verst langs het pad is. Schade op de server; `Remotes > GuardianFired` laat clients een pijl tekenen.
  - Client: `StarterPlayerScripts > ClientMain` met `Controllers > HUDController` (levens, wave, Essence linksboven), `PlacementController` (knop, doorzichtig voorbeeld met groene/rode range-cirkel, Q = stoppen) en `VFXController` (pijlen).
  - `ReplicatedStorage > Modules > Util > PathMath`: afstand tot het pad, gedeeld door server en client.
  - `Import/TestSetup/GuardianTemplates.rbxmx`: tijdelijk Boogschutter-model van blokken, naar de concept-art.
  - Nog niet getest in Studio.
- **Fase 3, stap A – Essence:** nieuwe `ServerScriptService > Services > EssenceService`. Iedere speler begint met 500 Essence, krijgt de `RewardCash` van iedere kill (co-op: gedeeld door het aantal spelers, maal 1,25) en na iedere wave een bonus van 100 + 10 × wavenummer. Zichtbaar in de spelerslijst. Een vijand die het einde haalt of verdwijnt bij Stop/Defeat levert niets op. Nog niet getest in Studio.
- `WaveConfig.Essence`: instellingen voor Essence (Start, WaveBonusBase, WaveBonusPerWave, CoopKillMultiplier).
- `EnemyService.EnemyKilled`: nieuw signaal, vuurt één keer als een vijand doodgaat.
- Testopstelling voor een lege place: `Roblox/Import/TestSetup/Waypoints.rbxmx` (testpad) en `Roblox/Import/TestSetup/EnemyTemplates.rbxmx` (drie tijdelijke blokvijanden).
- `Roblox/Import/ReplicatedStorage.rbxmx` bevat nu de map `Modules` zelf (vervangt `ReplicatedStorage_Modules.rbxmx`), zodat je die map niet eerst hoeft te maken.
- `Roblox/Import/`: importbestanden (`.rbxmx`) om alle scripts in één keer in Roblox Studio te laden, plus `tools/build_import_files.py` om ze opnieuw te maken.
- `Development/TechnicalAudit.md`: audit van de bestaande scripts en het plan in drie stappen.
- Mappenstructuur van het project.
- Game Design Document v1.0, plus uittreksels per onderwerp in `GameDesign/`.
- Prototype `WaveConfig` (3 vijandtypes: Cinder Runner, Obsidian Brute, Ember Fiend) en `WaveManager`.
- Roadmap, bug tracker en changelog.
