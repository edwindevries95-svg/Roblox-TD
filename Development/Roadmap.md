# Roadmap

Indicatie bij 10-15 uur per week. Weken tellen vanaf de start van Fase 1. Een fase begint pas als de mijlpaal van de vorige fase gehaald is.

| Fase | Onderdeel | Weken | Klaar als | Status |
| --- | --- | --- | --- | --- |
| 1 | Game Design Document | 1 | De kernkeuzes zijn goedgekeurd | In review |
| 2 | Technische architectuur | 2-3 | Studio start zonder fouten en elke service meldt zich in de Output | Nog niet gestart |
| 3 | Basis Tower Defense | 4-8 | Solo een volledig potje zonder fouten, met 4 Guardians en 4 vijandtypes | Gebouwd: 15 waves, 14 Guardians, 8 vijandtypes. Wacht op Studio-test |
| 4 | Collectie en inventory | 9-11 | Data blijft bewaard na opnieuw joinen; 1.000 test-summons kloppen met de kansen | Eerste versie (kisten, team, opslag) vervroegd op verzoek eigenaar |
| 5 | Upgrades en evolutie | 12-14 | Een Guardian kan van level 1 naar Ascended | Levels 1-20 gebouwd en getest (15-12-2026). Awakening en Ascension volgen |
| 6 | Multiplayer en co-op | 15-17 | 4 spelers spelen een potje zonder desync | Nog niet gestart |
| 7 | Maps, vijanden, bosses | 18-22 | Alle drie de maps zijn op Normal te winnen | Boss 1 Thornmaw gebouwd en getest (15-12-2026) |
| 8 | Lobby, UI, afwerking | 23-26 | Een nieuwe tester begrijpt de game zonder uitleg | UI-stijl en feedback gebouwd en getest (15-12-2026) |
| 9 | Quests, trading, events | 27-30 | Trading doorstaat een test met opzettelijke scam-pogingen | Nog niet gestart |
| 10 | Testen en lancering | 31-34 | 60 fps op een middenklasse telefoon; geen kritieke bugs open | Nog niet gestart |

## Mijlpalen

| Week | Mijlpaal |
| --- | --- |
| 8 | Solo speelbaar |
| 17 | 4 spelers samen |
| 26 | Closed alpha met vrienden |
| 34 | Publieke lancering |

## Bewust uitgesteld

- **v1.x (maand 1-3 na lancering):** Convergence, Elite-affixen, Boss Rush, Challenge Mode, clans, events, rate-up-banners, skins, Realm Pass, Purification van boss 2 en 3, World 2 Emberfall.
- **Later:** Ranked, Fusion, Celestial en Transcendent, World 3-5, clan-toernooien.

## Systemen die klaar zijn

| Systeem | Bestand | Sinds |
| --- | --- | --- |
| Wave-configuratie (prototype) | `Roblox/ReplicatedStorage/Modules/WaveConfig.lua` | Voor v0.1 |
| Wave-spawner (prototype) | `Roblox/ServerScriptService/WaveManager.server.lua` | Voor v0.1 |
| Server-side vijandbeweging | `Roblox/ServerScriptService/Services/EnemyService.lua` | Audit stap 1 (getest in Studio) |
| Levens van de basis | `Roblox/ServerScriptService/Services/BaseService.lua` | Audit stap 2 (getest in Studio) |
| Instelbaar wave-verloop | `Roblox/ServerScriptService/Services/WaveService.lua` | Audit stap 3 (getest in Studio) |
| Essence (geld in een potje) | `Roblox/ServerScriptService/Services/EssenceService.lua` | Fase 3 stap A (wacht op Studio-test) |
| Guardians aanvallen | `Roblox/ServerScriptService/Services/CombatService.lua` | Fase 3 stap B (wacht op Studio-test) |
| Guardians plaatsen | `GuardianService.lua`, `PlacementController.lua` | Fase 3 stap C (wacht op Studio-test) |
| Upgraden, verkopen, doelkeuze | `GuardianService.lua`, `SelectionController.lua` | Fase 3 stap D (wacht op Studio-test) |
| Kristalmagiër, Lavahamer, Gehoornde Ridder (slow, splash, melee) | `GuardianConfig.lua`, `CombatService.lua` | Fase 3 stap E (wacht op Studio-test) |
| HUD (levens, wave, Essence) | `Roblox/StarterPlayer/StarterPlayerScripts/Controllers/HUDController.lua` | Fase 3 stap C (wacht op Studio-test) |
| Lobby Prism Haven, wereld kiezen, terug naar lobby | `MatchService.lua`, `MapService.lua` | Fase 3 stap F (wacht op Studio-test) |
| Map Lanternroot Glade met terrain, zichtbaar pad | `MapConfig.lua`, `MapService.lua` | Fase 3 stap F (wacht op Studio-test) |
| 30 s voorbereiding en "Start nu" | `WaveService.lua`, `HUDController.lua` | Fase 3 stap F (wacht op Studio-test) |
| Opslag spelersdata (Coins, Guardians, team) | `Roblox/ServerScriptService/Services/DataService.lua` | Kisten en team (getest 15-12-2026) |
| Kistenhoek: Coins, 5 gratis per dag, Robux | `ShopService.lua`, `ShopConfig.lua`, `ShopController.lua` | Kisten en team (getest 15-12-2026) |
| Team van 5 kiezen | `DataService.lua`, `LoadoutController.lua`, `PlacementController.lua` | Kisten en team (getest 15-12-2026) |
| 10 nieuwe Guardians (ketting, stun, fracture, lava, executie, aura, support, farm, hybride) | `GuardianConfig.lua`, `CombatService.lua`, `EnemyService.lua` | Kisten en team (getest 15-12-2026) |
| Coins na een potje | `MatchService.lua` | Kisten en team (getest 15-12-2026) |
| 4 nieuwe vijanden (schild, genezen, splitsen, elite met aura en grondslag) | `WaveConfig.lua`, `EnemyService.lua`, `CombatService.lua` | Fase 3 afronden (getest 15-12-2026) |
| Potje van 15 waves met rustwaves, balans doorgerekend | `WaveConfig.lua`, `EssenceService.lua` | Fase 3 afronden (getest 15-12-2026) |
| Gelikte UI: UITheme, HUD, kaarten met 3D-model, upgradepaneel, wave-aankondiging, uitslag | `UI/UITheme.lua`, alle Controllers | UI-stijl (getest 15-12-2026) |
| Levensbalken, schadegetallen, glasscherven, plaats- en upgrade-effecten | `VFXController.lua` | UI-stijl (getest 15-12-2026) |
| Randen om arena en lobby, vangnet | `MapService.lua`, `MatchService.lua` | BUG-007 (getest 15-12-2026) |
| HUD schaalt mee met het scherm | `UI/UITheme.lua` (`ScaledRoot`) | BUG-008 (getest 15-12-2026) |
| Boss Thornmaw met 3 fases, bossbalk en effecten | `BossService.lua`, `WaveConfig.lua`, `HUDController.lua`, `VFXController.lua` | Fase 7 boss 1 (getest 15-12-2026) |
| Levels 1-20 voor Guardians: XP na een potje, level-up voor Coins, +1,2% per level | `ProfileConfig.lua`, `DataService.lua`, `MatchService.lua`, `GuardianService.lua`, `LoadoutController.lua` | Fase 5 levels (getest 15-12-2026) |
| Geluid: muziek per moment, effecten bij aanvallen, kills, boss en menu's, knop "Geluid" | `SoundConfig.lua`, `SoundController.lua`, `UITheme.lua` | Fase 8 geluid (getest 15-12-2026) |
| Team-scherm "Jouw Guardians": zoeken, sorteren, filters, infopaneel, team meteen opgeslagen | `LoadoutController.lua` | Fase 8 UI (getest 15-12-2026) |
| Prism Haven uitgebreid: plein met Hartkristal, bibliotheek, werkplaats, poorten, upgrade-schrijn | `MapService.lua`, `LobbyKit.lua`, `LobbyController.lua` | Fase 8 lobby (getest 15-12-2026) |
| Ranglijsten (overwinningen, hoogste wave, Guardians) en "Mijn scores" | `LeaderboardService.lua`, `DataService.lua`, `LobbyController.lua` | Fase 8 lobby (getest 15-12-2026) |
| Profiel v2: omzetting met backup, sessie-lock, valuta's (Gems, Shards, Prism Shards, Event Tokens), logboek, EconomyConfig | `DataService.lua`, `ProfileMigrations.lua`, `EconomyConfig.lua` | Fase A stap 1 (getest 15-12-2026) |
| Guardian-database: elementen, 9 rarities, evolutiestadia, herkomst, packs, controle, modellen met placeholder | `GuardianConfig.lua`, `GuardianModels.lua`, `GuardianService.lua`, `ShopService.lua` | Fase A stap 2 (eigenaar: "ga verder", 15-12-2026) |
| AOE en combat: attributie per treffer, potje-ID, Critical Hits, AOE-tabel (Circle, Chain, Persistent, Line, Cone, Global), schade-overzicht, AOE-debug, gebiedsinfo in het Team-scherm | `EnemyService.lua`, `CombatService.lua`, `WaveService.lua`, `GuardianConfig.lua`, `VFXController.lua`, `LoadoutController.lua` | AOE-stap 1-4 (eigenaar: "ga verder", 15-12-2026) |
| Nieuwe Guardian Grimspore (Epic, gifplas) met model en effect | `GuardianConfig.lua`, `VFXController.lua`, `tools/build_import_files.py` | Getest 15-12-2026; plassen soms in de vloer: issue #1 |
| Lavahamer: vuurring rond zichzelf (straal = range, groeit mee met range-upgrades) | `GuardianConfig.lua`, `VFXController.lua` | Architectuurvoorstel 8.6 (wacht op Studio-test) |
| Battle-start stap 1: iedereen Klaar met overzicht, minimale plaatstijd, aftellen 3-2-1, "BATTLE START!", controles bij de start | `WaveService.lua`, `MatchService.lua`, `HUDController.lua`, `SoundController.lua`, `WaveConfig.lua`, `SoundConfig.lua` | Mijlpaal 1 (wacht op Studio-test) |
| Battle-start stap 2: speltimer, statistiekenscherm na het potje (per Guardian en per speler), ring onder je eigen Guardians, naam bij aanwijzen, knoppen Plaats/Annuleer op telefoon en tablet | `CombatService.lua`, `WaveService.lua`, `HUDController.lua`, `VFXController.lua`, `PlacementController.lua` | Mijlpaal 1 (wacht op Studio-test) |
| Battle-start stap 3: boss-intro met naamkaart, effect op de grond, camerashot van 2 s (over te slaan), instelbaar per boss | `BossIntroController.lua` (nieuw), `BossService.lua`, `VFXController.lua`, `WaveConfig.lua`, `ClientMain.client.lua` | Mijlpaal 1 (wacht op Studio-test) |
| Battle-start stap 4: snelheid 1x/2x via één spelklok; iedereen moet akkoord zijn | `GameClock.lua` (nieuw), `GameSpeedService.lua` (nieuw), `EnemyService.lua`, `CombatService.lua`, `BossService.lua`, `WaveService.lua`, `WaveManager.server.lua`, `HUDController.lua`, `WaveConfig.lua` | Mijlpaal 1 (wacht op Studio-test) |
