# Architectuurvoorstel: werelden, Endless en Guardian-progressie

Status: **goedgekeurd door de eigenaar (15-12-2026)**, met de besluiten in deel 5. Fase A stap 1 is getest (15-12-2026). Fase A stap 2 is gebouwd (wacht op Studio-test).
Datum: 15-12-2026.

Dit document voegt twee opdrachten van de eigenaar samen:

1. *World, Matchmaking, Wave & Endless System*: 4 werelden, moeilijkheidsgraden, Endless, party, Endless-ranglijst en seizoensbeloningen.
2. *Guardian Collection, Progression, Premium, Free-to-Play & Live Service System*: verzameling, varianten, evolutie, fusion, mastery, talenten, eieren, quests, achievements, economie, premium, Battle Pass, guilds, World Boss, events, Sanctuary en Collectieboek.

Beide sluiten aan op wat al in het GDD staat (hoofdstuk 6, 7, 10, 12, 13, 14 en 16). Waar de opdracht en het GDD verschillen, staat dat bij de beslispunten (deel 4).

---

## Deel 1. Audit: wat er nu is

### 1.1 Server (ServerScriptService > Services)

| Service | Wat het nu doet | Herbruikbaar voor |
| --- | --- | --- |
| `DataService` | Het enige spelersprofiel (DataStore `SR_PlayerData_v1`): Coins, Owned, Loadout, Levels/XP, FreeBoxes, Purchases, Stats. Laden met 3 pogingen. Opslaan via UpdateAsync, autosave, BindToClose. Tijdelijk profiel wordt nooit opgeslagen. | **Alles wat bewaard moet worden.** Er komt geen tweede datasysteem: nieuwe velden komen in dit profiel. |
| `ShopService` + `ShopConfig` | Kisten: kansen per rarity, trekking op de server, duplicate wordt Coins, 5 gratis per dag, Robux via ProcessReceipt met bescherming tegen dubbel geven, PolicyService-controle. | **Eieren/hatching.** Een kist is in feite al een ei. |
| `GuardianService` | Plaatsen, upgraden (pad A/B), verkopen, limiet per rarity, alleen Guardians uit je team. | Varianten en evolutie (andere stats/model bij plaatsen). |
| `CombatService` | Aanvallen, splash, slow, stun, ketting, lava, buffs, farm. | Mastery (schade en kills tellen), talenten (stats aanpassen). |
| `EnemyService` | Vijanden op het pad, schild, genezen, splitsen, aura's. Signaal `EnemyKilled`. | Vijandendatabase, Endless-schaling. |
| `WaveService` + `WaveConfig` | 15 handgeschreven waves, voorbereiding, "Start nu", Victory/Defeat. Signalen `MatchStarted`, `WaveCompleted` en `MatchEnded`. | Wave-generator voor 50-100 waves en Endless. |
| `BossService` | Thornmaw met 3 fases. | BossDatabase, boss iedere 10 waves, World Boss. |
| `EssenceService` | Geld in het potje, co-op-deling. | Ongewijzigd. |
| `MatchService` | Lobby, tegel met aftelling, naar de arena, terug, beloningen (Coins, XP, RecordMatch), vangnet. | Party, keuze van wereld en moeilijkheid. |
| `MapService` + `LobbyKit` | Lobby Prism Haven, de map Lanternroot Glade, randen. | Nieuwe maps, lobbygebouwen voor nieuwe systemen. |
| `LeaderboardService` | 3 OrderedDataStore-ranglijsten, pcall, terugval. | Endless-ranglijst, seizoensranglijst, guild-ranglijst. |

### 1.2 Client (StarterPlayerScripts)

`UITheme` (vaste stijl, `ScaledRoot` voor kleine schermen), `ProfileController` (profiel ontvangen), `HUDController`, `PlacementController`, `SelectionController`, `VFXController`, `LoadoutController` ("Jouw Guardians"), `ShopController` (kisten), `SoundController` en `LobbyController`. Er is één afspraak voor schermen: het speler-attribuut `OpenPanel`, zodat er maar één scherm tegelijk open is. Nieuwe schermen gebruiken dezelfde stijl en dezelfde afspraak. **Er komen geen losse StarterGui-schermen:** alles wordt net als nu door een controller gebouwd.

### 1.3 Gegevens (ReplicatedStorage > Modules)

- `GuardianConfig`: 14 Guardians met Rarity, Role, Description, stats en upgradepaden. 6 rarities (Common t/m Mythic) met kleur en max op het veld. **Dit wordt de Guardian-database**; er komt geen tweede.
- `ProfileConfig`: start, team, Coins na een potje, levels 1-20 en ranglijsten.
- `MapConfig`: 5 werelden (alleen Verdant Isles open), 1 map en de lobby.
- `WaveConfig`: 8 vijanden, boss Thornmaw, 15 waves en Essence.
- `ShopConfig`: 2 kisten en de duplicate-Coins.

### 1.4 Wat ontbreekt (afhankelijkheden)

| Ontbreekt | Nodig voor | Gevolg |
| --- | --- | --- |
| **Sessie-locking** van het profiel (GDD 16 noemt ProfileStore) | Premium, Battle Pass, guilds, alles met Robux of waarde | Zonder lock kan een speler die snel van server wisselt een oudere versie laten opslaan. Dit moet er vóór de nieuwe valuta en aankopen komen. |
| **Wie maakte de kill / deed de schade** | Mastery, quests ("versla 100 vijanden met..."), achievements, World Boss | `EnemyKilled` geeft nu alleen het type en de beloning door. CombatService moet de Guardian en de eigenaar meegeven. |
| **Meer potjes tegelijk** | Party en matchmaking | Er is nu **één arena per server**. Een tweede groep krijgt "Er is al een ander potje bezig". Oplossing: per party een eigen server (TeleportService, gereserveerde server). Dat werkt alleen in een gepubliceerde game en is in Studio alleen deels te testen. |
| **Gems, Shards en Void Tokens** | Eieren, evolutie, Battle Pass | Staan in het GDD, maar zijn nog niet gebouwd. Er is alleen Coins. |
| **Element per Guardian** | Fusion, eieren per wereld, Collectieboek | GDD hoofdstuk 4 noemt elementen; `GuardianConfig` heeft ze nog niet. |
| **Modellen** voor evolutiestadia, varianten en skins | Evolutie, skins | Code kan kleuren, gloed en effecten toevoegen. Echte nieuwe modellen moet iemand in Studio of Blender maken. |
| **Game Pass- en Developer Product-ID's** | VIP, Battle Pass, premium winkel | Die maakt de eigenaar aan op create.roblox.com. Ik verzin geen ID's; de velden staan op 0 tot ze ingevuld zijn (zoals nu bij de Prismakist). |
| **MemoryStoreService / MessagingService** | Guilds en World Boss over meerdere servers | Alleen te testen in een gepubliceerde game met meerdere servers. |
| Echte co-op-schaling | Insane (minimaal 2 spelers) | Meerdere spelers kunnen nu al samen in één potje (tegel delen, meedoen). Er is nog geen moeilijkheid per aantal spelers. |

---

## Deel 2. Voorgestelde architectuur

### 2.1 Grondregels

1. **Eén profiel** (`DataService`). Nieuwe systemen krijgen een eigen deel van het profiel (bijvoorbeeld `Profile.Quests`) en praten via DataService-functies, nooit direct met de DataStore.
2. **Eén Guardian-database** (`GuardianConfig`, uitgebreid). Nieuwe Guardians en rarities = alleen gegevens erbij. Geen code.
3. **Configuratie in modules, logica in services.** Iedere nieuwe service heeft een config-module met alle getallen.
4. **De server beslist alles.** De client vraagt; de server controleert type, eigendom, valuta, cooldown en plek (lobby/arena).
5. **Bestaande systemen uitbreiden, niet vervangen.** Kisten worden eieren via ShopService. Het Team-scherm krijgt tabbladen. De lobby krijgt gebouwen via LobbyKit.

### 2.2 Profiel versie 2 (migratie)

Het huidige profiel blijft geldig. Een migratiefunctie zet versie 1 om naar versie 2 zonder iets kwijt te raken:

```
Version = 2
Coins, Loadout, FreeBoxes, Purchases, Stats      -- blijven zoals ze zijn
Currencies = { Gems, Shards = { Verdant, Frost, Ember, Prism, ... }, VoidTokens }
Guardians = {                                    -- vervangt Owned + Levels (oude data wordt overgenomen)
  [GuardianId] = { Level, XP, Stage, Mastery = { Kills, Damage, Matches, Bosses, Waves },
                   Talents = {}, Variants = { Normal = true, Shiny = true }, EquippedVariant, Skin }
}
Progress = { Cleared = { [World] = { Easy, Normal, Hard, Insane } }, EndlessBest = { [World] = wave } }
Quests, Achievements, Titles = { Owned, Equipped }, Codex = { Seen = {} }
Season = { Id, XP, Premium, Claimed = {} }, Archive = {}
Ledger = { laatste 50 transacties }              -- om te controleren of de economie klopt
```

Eén Guardian-ID = één regel, met de varianten als vinkjes. Zo heb je geen losse kopieën en dus ook geen duplicaten. Unieke kopieën zijn pas nodig bij trading; dat staat niet in deze opdracht.

### 2.3 Modules en services (wat nieuw is en wat uitgebreid wordt)

| Onderdeel | Aanpak |
| --- | --- |
| GuardianDatabase | **Uitbreiding van `GuardianConfig`:** Element, Evolution (stadia met naam, model, stat-bonus, ability), Variants, Skins, ObtainableFrom, IsLimited, IsExclusive, UnlockRequirements. Rarities in een tabel, zodat Celestial, Divine en Secret er alleen als gegevens bij komen. |
| Werelden en moeilijkheid | Uitbreiding van `MapConfig` (Worlds, Difficulties). |
| Waves, vijanden en bosses | Uitbreiding van `WaveConfig` met een wave-generator. Nieuwe `BossConfig` voor meerdere bosses; `BossService` wordt algemeen. |
| PartyService (nieuw) | Party maken, uitnodigen, klaar, starten, in dezelfde server. Later TeleportService. |
| EconomyConfig + valuta in DataService | `DataService.AddCurrency` / `TrySpend` met reden en ledger. **Geen aparte EconomyService met eigen opslag.** |
| VariantConfig | Shiny, Golden, Diamond, Prismatic, Corrupted, Seizoen: uiterlijk (materiaal, kleur, deeltjes) en optionele, begrensde stat-modifier. |
| MasteryService (nieuw) | Telt kills, schade, potjes, bosses en waves per Guardian (CombatService krijgt de eigenaar mee). Rangen uit `MasteryConfig`. |
| EvolutionService (nieuw) | Awakening en Ascension volgens GDD hoofdstuk 7: level, Shards, Coins, later Trials. |
| TalentConfig | Per Guardian 3 rijen met 2 keuzes (GDD). Resetten kost Coins. Toepassen in `GuardianConfig.GetStats`. |
| FusionConfig + FusionService | Recepten in config. **Niet-destructief (GDD):** de originelen blijven. Ontdekte recepten worden bewaard. |
| Eieren | **ShopService/ShopConfig uitgebreid** naar eieren per wereld (Basic, Verdant, Frost, Ember, Cosmic, Boss, Seizoen). Kansen zichtbaar; pity uit GDD hoofdstuk 6. |
| QuestService + AchievementService (nieuw) | Luisteren naar bestaande signalen (`MatchEnded`, `EnemyKilled`, `GuardianPlaced`, `BoxOpened`). Beloning altijd via de server, één keer per quest-ID en per dag. |
| SeasonService (nieuw) | Battle Pass, seizoens-XP en seizoensranglijst; seizoenen in config met start- en einddatum. Bij een nieuw seizoen wordt de oude stand gearchiveerd en worden geclaimde beloningen bewaard. |
| PremiumService (nieuw) | Game Passes (`UserOwnsGamePassAsync` op de server) en Developer Products via **de bestaande ProcessReceipt** (één handler voor de hele game; dubbel-bescherming bestaat al). |
| EventConfig + EventService | Event = een config-blok: datums, valuta, quests, vijanden, boss, beloningen. Werkt via de systemen hierboven. |
| GuildService, WorldBossService, SanctuaryService | Pas in de laatste fase (zie deel 3). |
| Schermen | Nieuwe controllers in dezelfde stijl. Het Team-scherm wordt de Guardian-hub met tabbladen (Info, Evolutie, Talenten, Mastery, Varianten). Er komen aparte schermen voor eieren, quests, achievements, Battle Pass, winkel, wereldkeuze en het Collectieboek. |

---

## Deel 3. Samengevoegde volgorde

Iedere stap is één push, met tests en de Studio-instructies. Na iedere stap wacht ik op jouw testresultaat.

**Fase A: fundament** (veel achter de schermen, weinig zichtbaar)

1. Profiel versie 2 met migratie, sessie-lock, valuta (Gems, Shards) en ledger.
2. Guardian-database uitbreiden: elementen, rarity-tabel (ook Celestial, Divine, Secret), velden voor evolutie, varianten en herkomst.

**Fase B: werelden en potjes** (opdracht 1)

3. Werelden en moeilijkheden (Easy 50, Normal 75, Hard 100, Insane 100; Insane ≥ 2 spelers, max 4), met serverregels.
4. Wave-generator en vijandendatabase, balans via simulatie.
5. BossDatabase: iedere 10 waves een boss.
6. Party in dezelfde server, met keuzescherm voor wereld en moeilijkheid en HUD "wave X / Y".
7. Endless, met schaling en Endless-ranglijst (bord en scherm).
8. Meer potjes tegelijk: eigen server per party (TeleportService). Alleen te testen in een gepubliceerde game.

**Fase C: Guardian-progressie** (opdracht 2)

9. Mastery (CombatService geeft de eigenaar mee).
10. Varianten: Shiny, Golden, Prismatic enzovoort, met eigen uiterlijk via code.
11. Evolutie: Awakening (level 20) en Ascension (level 40), met het evolutiescherm.
12. Talenten (skill tree) per Guardian.
13. Fusion, niet-destructief.

**Fase D: gratis progressie**

14. Eieren per wereld (uitbreiding kisten) met pity.
15. Dagelijkse en wekelijkse quests en dagelijkse login.
16. Achievements en titels.
17. Collectieboek met mijlpalen.

**Fase E: seizoen en premium**

18. Battle Pass (gratis en premium track) en seizoensbeloningen (top 10 Shiny, Champion-titel).
19. VIP en premium winkel (cosmetica en gemak).
20. Event-framework (eerste event als voorbeeld).

**Fase F: sociaal en live** (alleen goed te testen in een gepubliceerde game)

21. Guilds.
22. World Boss-events.
23. Persoonlijke Sanctuary.

Ruwe inschatting: Fase A + B is ongeveer 8 pushes en Fase C + D ongeveer 9 pushes. Fase E en F zijn elk groot genoeg voor meerdere weken. Het GDD zet Battle Pass, events, Celestial en Fusion op v1.x en later; deze volgorde houdt dat aan.

---

## Deel 4. Beslispunten voor de eigenaar

| # | Vraag | Mijn advies |
| --- | --- | --- |
| 1 | Rarities: de code gebruikt "Mythic", de opdracht "Mythical"; het GDD heeft "Transcendent", de opdracht "Divine" en "Secret". | Intern "Mythic" laten (anders breekt de opslag). In beeld mag "Mythical" staan. Celestial, Divine en Secret worden toegevoegd. Transcendent vervalt of wordt hetzelfde als Divine. |
| 2 | Shiny voor de top 10 met ×1,25 schade? | De opdracht zegt zelf "voordeel voorzichtig balanceren". Advies: **Shiny = uiterlijk plus titel, hooguit +5%.** ×1,25 maakt de top 10 elk seizoen sterker dan de rest, en dan blijft dezelfde groep bovenaan. |
| 3 | De Prismakist (Robux) geeft direct Epics, Legendaries en Mythics. | Past niet bij "geen pay-to-win" uit de nieuwe opdracht. Advies (zoals het GDD): Robux koopt Gems; Gems kopen eieren, die ook gratis te verdienen zijn. Of de Prismakist geeft alleen varianten en skins. |
| 4 | Fusion: originelen kwijt of houden? | Houden (GDD). Dan kan er niets waardevols verloren gaan. |
| 5 | Valuta: de opdracht noemt Evolution Stones, Fusion Materials, Seasonal Tokens en Mastery Points. | Gebruik de GDD-namen: **Shards** (= Evolution Stones), **Prism Shards** (= Fusion Materials), **Event-tokens** per event, en Mastery als voortgang per Guardian, niet als valuta. Zo blijft het bij 5 valuta's. |
| 6 | Wereldnamen | Overstappen naar Verdant Isles, Frostfall Kingdom, Ember Dominion en Shattered Dimension (Endless). Neon Rift en The Void komen later of vervallen. |
| 7 | Modellen voor evolutie, varianten en skins | Ik maak varianten met code (goud, kristal, gloed, deeltjes). Voor echte evolutiemodellen zijn modellen nodig. Ik kan eenvoudige gebouwde modellen maken, net als nu, of jij levert ze aan. |
| 8 | Volgorde | Fase A eerst, omdat valuta en aankopen zonder sessie-lock riskant zijn. Daarna B. |

---

## Deel 5. Besluiten van de eigenaar (15-12-2026)

1. **Rarities:** intern blijft `Mythic`; in beeld "Mythical". Nieuw: Celestial, Divine en Secret. Oude opgeslagen data blijft werken.
2. **Top 10 Shiny:** een unieke look, speciale animaties en effecten, en een exclusieve Top 10-titel. Rang 1 krijgt de Champion-titel. Maximaal +5% schade (instelbaar). Nooit twee keer aan dezelfde speler in hetzelfde seizoen. Toekomstige seizoenen kunnen nieuwe cosmetische varianten krijgen.
3. **Robux:** Robux koopt Gems. Eieren zijn ook gratis via gameplay te krijgen. Premium geeft geen verplichte gameplay-voordelen. Premium-skins en -varianten mogen exclusief zijn. Er is een duidelijk onderscheid tussen cosmetische items en gameplay-items.
4. **Fusion:** de originele Guardians blijven; fusion maakt een nieuwe. Recepten staan in config. Dubbele Guardians volgen de bestaande duplicate-regels.
5. **Valuta's:** Coins, Gems, Shards, Prism Shards en Event Tokens, met een centrale economy-config. Mastery is geen valuta.
6. **Werelden:** Verdant Isles, Frostfall Kingdom, Ember Dominion en Shattered Dimension (Endless). Neon Rift en The Void blijven bewaard als mogelijke uitbreidingen.
7. **Modellen:** varianten worden met code gemaakt. Evolutiestadia krijgen eigen modellen, met placeholders zolang die er niet zijn. Nieuwe modellen moeten toe te voegen zijn zonder code te herschrijven.
8. **Volgorde:** Fase A eerst. Iedere stap wordt getest en goedgekeurd voordat de volgende begint. Voor iedere aanpassing aan een belangrijk systeem komt er eerst een backup.

---

## Deel 6. Voorstel: geheim Admin-paneel (wacht op goedkeuring, nog geen code)

### 6.1 Audit

| Wat | Stand | Hergebruik voor het admin-paneel |
| --- | --- | --- |
| Admin-systeem | **Bestaat niet.** Er zijn geen rollen, geen admin-remotes en geen chatcommando's. | Nieuw, als losse service. |
| Achterdeurtjes | De code is doorzocht op `loadstring`, `getfenv`/`setfenv` en `require(<nummer>)`: **niets gevonden**. Het enige testhulpje is `StudioGrant`, en dat werkt alleen in Studio. | Blijft alleen voor Studio. |
| Remotes | Iedere remote controleert type, plek (lobby/arena) en heeft een cooldown. | Zelfde patroon voor de admin-remote. |
| Spelersdata | `DataService`: valuta's met logboek (`AddCurrency`, `TrySpendCurrency`), `GrantGuardian`, levels, statistieken en sessie-lock. | Alle admin-wijzigingen gaan via deze functies. De reden in het logboek wordt `admin:<UserId>:<reden>`. |
| Wedstrijden | `MatchService` (lobby/arena, teleport naar spawn), `WaveService`, `BossService`. | Dashboard (actieve potjes) en testacties. |
| Ranglijsten | `LeaderboardService`. | Dashboard. |
| UI | `UITheme`, `ScaledRoot` (schaalt op ieder scherm) en `OpenPanel`. | Zelfde stijl. |
| Ontbreekt nog | Guardian afnemen, varianten (Shiny/Golden), events, World Boss en Endless. | Die tabbladen komen pas als het systeem zelf bestaat. Het paneel bouwt geen eigen versie. |

### 6.2 Belangrijkste risico's en de aanpak

1. **De lijst met admins mag de client niet zien.** `AdminConfig` komt in **ServerStorage**, niet in ReplicatedStorage. Clients kunnen ServerStorage niet lezen.
2. **De admin-schermcode alleen naar admins.** De server kopieert de GUI pas naar de PlayerGui van een speler die toegang heeft. Andere spelers hebben de code niet eens.
3. **Iedere aanroep opnieuw controleren.** Er is één RemoteFunction `AdminRequest`. De server kijkt bij iedere aanroep naar de UserId: welke rol, mag deze rol deze actie, is de invoer geldig, en is de limiet niet overschreden. Wie geen admin is, krijgt geen antwoord. Herhaalde pogingen komen in het log.
4. **Niemand geeft zichzelf rechten.** Rollen staan in de code (`AdminConfig`, op UserId). De eigenaar is altijd `game.CreatorId` (bij een groepsgame: de groepseigenaar). Intrekken kan direct via een lijst "ingetrokken" in een DataStore die alleen Owner en HeadAdmin kunnen aanpassen. Rollen toevoegen kan alleen in de code.
5. **Limieten per rol.** Bijvoorbeeld: Moderator mag geen valuta geven; Admin maximaal X Gems per actie en per dag; HeadAdmin meer. Owner heeft geen limiet, maar krijgt wel een bevestiging boven een drempel. Alles is instelbaar.
6. **Extra bevestiging.** Voor permanente ban, grote bedragen, exclusieve of seizoens-Guardians en een seizoensreset geeft de server eerst een eenmalige code (30 s geldig). Het paneel toont een bevestigingsscherm met de oude en nieuwe waarde, en stuurt de code terug.
7. **Geen dubbele giften.** Iedere actie krijgt een uniek actie-ID; dezelfde actie twee keer versturen doet niets.
8. **Testacties alleen in een testomgeving.** Bosses spawnen, wave-nummer aanpassen en Endless testen kan alleen in Studio of in een test-place (`AdminConfig.TestPlaceIds`), nooit in een publiek potje.
9. **Offline spelers en de sessie-lock.** Een profiel aanpassen terwijl de speler op een andere server zit, botst met de sessie-lock. Daarom eerst alleen spelers in dezelfde server. Wijzigingen op afstand komen later, via MessagingService naar de server die de lock heeft.
10. **Bans via de officiële Roblox Ban API** (`Players:BanAsync` / `UnbanAsync`): tijdelijk of permanent, met reden en detectie van alt-accounts. Er komt geen eigen ban-lijst die zou kunnen lekken. De ban-geschiedenis komt in een eigen DataStore. Werkt alleen in een gepubliceerde game.
11. **Auditlog** in een eigen DataStore `SR_AdminAudit`, alleen door de server geschreven. Vastgelegd worden de admin-UserId, rol, actie, doel-UserId, oude en nieuwe waarde, tijd en reden. Een reden is verplicht bij straffen en giften.
12. **Geen commando-console.** Het paneel kan alleen vaste, vooraf gedefinieerde acties uitvoeren, geen vrije code.

### 6.3 Architectuur

- `ServerStorage > AdminConfig`: rollen, UserIds, rechten per rol, limieten, test-places en drempels voor bevestiging.
- `ServerScriptService > Services > AdminService`: toegangscontrole, de remote, rate limits, bevestigingscodes en het uitvoeren van acties via de bestaande services.
- `ServerScriptService > Services > AuditService`: het auditlog. Later ook de moderatiegeschiedenis en meldingen van spelers.
- `ServerStorage > AdminGui` (alleen voor admins gekopieerd) + `AdminController`: tabbladen Dashboard, Spelers, Guardians, Economie, Werelden, Events, Moderatie, Server-tools en Auditlog, in de Prism Haven-stijl.

### 6.4 Voorgestelde stappen

| Stap | Inhoud | Wanneer |
| --- | --- | --- |
| Admin 1 | AdminConfig, AdminService, auditlog. Paneel met Dashboard en Spelers: zoeken, profiel bekijken, valuta's en Guardians geven, kicken, naar een speler teleporteren. Alle 5 rollen getest in de simulatie. | Na Fase A stap 2 (Guardian-database), zodat het paneel de nieuwe velden direct kan tonen |
| Admin 2 | Moderatie: tijdelijke en permanente ban (Ban API), unban, geschiedenis, meldingen van spelers | Daarna |
| Admin 3 | Server-tools: aankondigingen, onderhoudsmodus, gecontroleerd afsluiten, diagnose, toeschouwen, vliegen in de lobby, economie-overzicht, dubbele beloningen | Daarna |
| Admin 4 | Tabbladen Guardians (varianten, evolutie, mastery), Werelden, Endless, Events en World Boss | Telkens wanneer dat systeem zelf gebouwd is (Fase B, C, E, F) |
| Admin 5 | Wijzigingen aan spelers op andere servers en offline spelers (MessagingService) | Na Fase B |

Nodig van de eigenaar:

- De Roblox-UserIds van het team, met hun rol.
- Is de game van een persoon of van een groep?
- Komt er een aparte test-place? Zo ja, welk PlaceId?
