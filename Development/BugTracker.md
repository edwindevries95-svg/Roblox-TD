# Bug Tracker

Nieuwe bugs bovenaan. Vanaf 15-12-2026 komt iedere bug ook als issue op GitHub (https://github.com/edwindevries95-svg/Roblox-TD/issues), met wat er moet gebeuren. Ernst: Kritiek (game onspeelbaar of data-verlies), Hoog (exploit of grote fout), Middel (merkbaar), Laag (cosmetisch).

| ID | Gevonden | Bestand | Beschrijving | Ernst | Status |
| --- | --- | --- | --- | --- | --- |
| BUG-011 | 2026-12-15 | VFXController | Gemeld door eigenaar: de gif- en lavaplassen (Grimspore, Ignar) zijn niet altijd zichtbaar en zakken in de vloer. Oorzaak: de plas komt op een vaste hoogte onder de vijand (−1,9) en is maar 0,2 dik. Alleen beeld, de schade klopt. Wat er moet gebeuren: zie [issue #1](https://github.com/edwindevries95-svg/Roblox-TD/issues/1). | Laag | Opgelost, nog niet getest in Studio (issue #1) |
| BUG-010 | 2026-12-15 | UITheme | Gemeld door eigenaar (screenshot kistenkaart "Je kreeg Grimspore"): het vak voor het 3D-model was leeg, er stond alleen een stipje. Waarschijnlijke oorzaak: in het geïmporteerde Grimspore-model staat een onzichtbaar onderdeel (Root of Muzzle) ver van het model. De camera paste het hele kader in beeld, dus het model werd piepklein. Oplossing: de camera kijkt nu alleen naar zichtbare onderdelen. Werkt ook in het Team-scherm en de plaatskaarten. | Laag | Opgelost, nog niet getest in Studio |
| BUG-009 | 2026-12-15 | (onderzoek) | Gemeld door eigenaar: "de enemies komen nu niet meer". De UI-update veranderde alleen client-scripts; die sturen precies dezelfde signalen naar de server als de geteste versie, en in de nagebootste omgeving komen de waves gewoon. Waarschijnlijke verklaring: alleen Mossback Tender (Farm) en Seraphine (Support) geplaatst, die vallen niet aan. Die kaarten hebben nu een label FARM / SUPPORT. | Middel | Getest in Studio (15-12-2026): de vijanden komen. Oorzaak was dat Mossback Tender en Seraphine niet aanvallen |
| BUG-008 | 2026-12-15 | HUDController / PlacementController | Gemeld door eigenaar: "heel erg druk, kan amper wat plaatsen". In een klein venster bedekten het voorbereidingspaneel en de grote kaarten bijna het hele veld. | Middel | Opgelost en getest in Studio (15-12-2026) |
| BUG-007 | 2026-12-15 | MapService | Gemeld door eigenaar: rond de arena zat geen rand, je kon van het veld af lopen of springen. De rand van de lobby was maar 8 studs hoog. | Middel | Opgelost en getest in Studio (15-12-2026) |
| BUG-006 | 2026-12-14 | WaveConfig / GuardianConfig | Balans: in de eerste waves gaan vijanden er bijna allemaal doorheen. Simulatie op de echte map: met het startbudget (2 Boogschutters, beste plekken) komen 5 van de 6 vijanden in wave 1 erdoor. Oorzaak: vijanden te snel en te sterk voor het kleine stuk pad binnen de range. | Middel | Opgelost en getest in Studio (15-12-2026, met de balans voor 15 waves) |
| BUG-005 | 2026-12-14 | CombatService / VFXController | Gemeld door eigenaar: "ik zie de poppetjes niet schieten". Na de extra meldingen en grotere pijlen ziet de eigenaar wel schade, maar te weinig (zie BUG-006). | Hoog | Schieten werkt volgens de eigenaar (14-12-2026). Pijlen beter zichtbaar gemaakt |
| BUG-004 | 2026-12-14 | WaveManager | Waves 1-5 starten vast vanuit het script in plaats van vanuit een configureerbaar systeem. | Laag | Opgelost, getest in Studio (14-12-2026) |
| BUG-003 | 2026-12-14 | WaveManager | Een vijand die het einde van het pad haalt, verdwijnt zonder schade aan de basis te doen. `BaseDamage` wordt nog niet gebruikt. | Middel | Opgelost, getest in Studio (14-12-2026) |
| BUG-002 | 2026-12-14 | WaveManager | De netwerk-eigendom van vijanden staat niet op de server. Een exploiter dicht bij een vijand kan hem verplaatsen. | Hoog | Opgelost, getest in Studio (14-12-2026) |
| BUG-001 | 2026-12-14 | WaveManager | `Humanoid:MoveTo` stopt na 8 seconden als het waypoint niet bereikt is. Bij lange stukken pad (meer dan 64 studs bij snelheid 8) gaat een vijand dan alvast naar het volgende waypoint en snijdt bochten af. | Middel | Opgelost, getest in Studio (14-12-2026) |

## Oplossingen

### BUG-001 en BUG-002 – stap 1 van de technische audit

- **Oorzaak BUG-002:** vijanden waren Humanoid-modellen met physics. Roblox geeft de netwerk-eigendom van zo'n model aan de dichtstbijzijnde speler, die dan de positie bepaalt.
- **Oorzaak BUG-001:** `Humanoid:MoveTo` stopt na 8 seconden en de code controleerde niet of het waypoint bereikt was.
- **Oplossing:** nieuwe `EnemyService`. Het HumanoidRootPart is anchored, dus er zijn geen physics en geen client-eigendom. De server houdt per vijand de afstand langs het pad bij en zet de positie zelf, voor alle vijanden in één Heartbeat-lus.
- **Bestanden:** nieuw `Roblox/ServerScriptService/Services/EnemyService.lua`, gewijzigd `Roblox/ServerScriptService/WaveManager.server.lua`.
- **Getest:** in een nagebootste Roblox-omgeving (lang recht stuk van 150 studs, bocht, dood halverwege, vertraging via WalkSpeed).
- **Studio-test BUG-001 (14-12-2026):** geslaagd. Testpad van 360 studs: de eerste Cinder Runner (snelheid 16) kwam na 22,5 seconden aan, precies 360 / 16. Er is dus geen time-out en geen afgesneden bocht.
- **Studio-test BUG-002 (14-12-2026):** geslaagd. Tijdens Play staat `Anchored` aan op het HumanoidRootPart van een vijand in `Workspace.ActiveEnemies`.

### BUG-003 – stap 2 van de technische audit

- **Oorzaak:** er was nog geen basis met levens. `BaseDamage` werd wel op iedere vijand gezet, maar nergens gebruikt.
- **Oplossing:** nieuwe `BaseService` met 100 levens (GDD hoofdstuk 3). De EnemyService vuurt `EnemyReachedEnd`. Daarop trekt de BaseService de `BaseDamage` van die vijand af. Ongeldige schade (NaN, negatief, geen getal) wordt genegeerd. Bij 0 levens vuurt het signaal `Destroyed` precies één keer. De levens staan als attributen `BaseHealth` en `BaseMaxHealth` op Workspace.
- **Bestanden:** nieuw `Roblox/ServerScriptService/Services/BaseService.lua` en `Roblox/ReplicatedStorage/Modules/Util/Signal.lua`. Gewijzigd: `EnemyService.lua` (gebruikt het gedeelde Signal) en `WaveManager.server.lua`.
- **Getest:** in een nagebootste Roblox-omgeving met gesimuleerde tijd (6 Cinder Runners = 6 schade; ongeldige schade genegeerd; `Destroyed` vuurt één keer).
- **Studio-test (14-12-2026):** geslaagd. Wave 1: 6 Cinder Runners haalden het einde, elk 1 schade, levens 100 → 94.

### BUG-004 – stap 3 van de technische audit

- **Oorzaak:** het aantal waves (5), de pauzes en het starten stonden vast in een lus onderaan de WaveManager. Een potje had ook geen einde.
- **Oplossing:** instellingen in `WaveConfig.Match` (AutoStart, StartDelay, TotalWaves, Intermission, BaseMaxHealth). Nieuwe `WaveService` met `Start()` en `Stop()` die het potje afspeelt en eindigt met Victory, Defeat of Stopped. Ongeldige instellingen worden vervangen door de standaardwaarde, met een waarschuwing. `WaveManager` is nu een kort opstartscript. De koppeling tussen vijanden en basis (BUG-003) zit nu in de WaveService.
- **Bestanden:** nieuw `Roblox/ServerScriptService/Services/WaveService.lua`. Gewijzigd: `WaveConfig.lua` (alleen `Match` toegevoegd), `EnemyService.lua` (`ClearAll()` toegevoegd) en `WaveManager.server.lua`.
- **Getest:** in een nagebootste Roblox-omgeving met gesimuleerde tijd: verlies bij wave 5 als niemand vijanden doodt, winst na 2 waves, stoppen en herstarten, ongeldige instellingen, AutoStart uit, plus de bewegingstest van BUG-001.
- **Studio-test (14-12-2026):** geslaagd. Volledig potje zonder torens: waves 1 t/m 5 liepen achter elkaar, in wave 5 gingen de levens naar 0, gevolgd door `De basis is vernietigd.` en `Potje beëindigd: Defeat (wave 5)`. Precies zoals berekend.

## Een bug melden

Schrijf op: wat je deed, wat je verwachtte, wat er gebeurde, en de tekst uit het Output-venster in Studio.
