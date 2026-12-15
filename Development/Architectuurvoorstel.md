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

### 6.5 Besluiten van de eigenaar (15-12-2026)

Het admin-paneel is **goedgekeurd**, met de rollen Owner, HeadAdmin, Admin, Moderator en Tester. Het wordt volledig server-authoritative, met rechten op UserId.

- **Eigendom:** PRISM HAVEN is persoonlijk eigendom van het Roblox-account van de eigenaar, niet van een groep.
- **Owner:** UserId **2789709547**, permanent. Het systeem herkent de Owner op UserId, nooit op gebruikersnaam.
  - Dit UserId staat vast in `AdminConfig`.
  - Ter controle moet het gelijk zijn aan `game.CreatorId`. Klopt dat niet, dan geeft de server een waarschuwing in de Output, maar het vaste UserId blijft Owner.
  - De Owner kan nooit worden ingetrokken, ook niet via de DataStore-lijst. Zo houdt de Owner altijd toegang.
- **Rollen beheren:** alleen de Owner mag HeadAdmins en Admins toevoegen of verwijderen.
  - Dat gaat in het paneel en wordt bewaard in een eigen DataStore (`SR_AdminRoles`), naast de vaste lijst in `AdminConfig`.
  - Iedere wijziging komt in het auditlog.
  - De Owner-rol zelf kan niemand via het paneel geven.
  - Dit vervangt de eerdere regel "rollen toevoegen kan alleen in de code".
- **Admins nu:** alleen de Owner. Teamleden worden later door de Owner toegevoegd.
- **Testomgeving:** voorlopig dezelfde place. Er komt geen aparte test-place zonder toestemming van de eigenaar. Aan het eind van iedere grote fase maakt de eigenaar een volledige backup als acceptatieomgeving.
- **Testacties gescheiden van normaal spel:** omdat we in de echte place testen, werkt het zo:
  - Gebruikt een admin een testactie in een potje (boss spawnen, wave overslaan, Endless testen), dan wordt dat potje gemarkeerd als **testpotje**.
  - Een testpotje schrijft nooit naar ranglijsten, seizoensresultaten of seizoensbeloningen, en telt niet mee voor `Victories` of `HighestWave`.
  - Iedereen in dat potje ziet een duidelijk label "TESTPOTJE".
  - In Studio is ieder potje met een testactie altijd een testpotje.
- **Giften en wijzigingen:** valuta's, spelersdata, exclusieve Guardians en seizoensbeloningen worden met oude en nieuwe waarde gelogd. Admins kunnen niets ongemerkt aan ranglijsten of seizoensbeloningen veranderen. Zo'n actie kan alleen met bevestiging en komt altijd in het log.
- **Alle** adminacties worden gelogd, ook geweigerde pogingen.
- **Wanneer:** pas na de goedgekeurde stappen ervoor. Eerst de test van Fase A stap 2, dan AOE-stap 1 en 2, ieder apart getest. Daarna Admin 1, als de eigenaar dat goedkeurt.

---

## Deel 7: AOE-schade en combat-balans (audit en plan)

Status: **goedgekeurd door de eigenaar (15-12-2026)**, zie 7.4. AOE-stap 1 t/m 4 zijn gebouwd (wacht op Studio-test). Stap 5 (debug in het admin-paneel) komt na Admin 1, stap 6 (Ultimate) met de evolutie. Bestaande schadewaarden blijven gelijk tot de eigenaar iets anders goedkeurt.

### 7.1 Audit: wat er nu al is

| Onderdeel | Waar | Wat het doet |
| --- | --- | --- |
| Eén schadepunt | `EnemyService.DealDamage(model, amount, executeBelow, burns)` | **Alle** schade loopt hierlangs: Fracture (Hexa), schild, afmaken (Vesper), branden en de grondslag van de Colossus. Geeft de echte schade terug. |
| Doelen zoeken | `EnemyService.FindTargets(pos, range, mode, count, minRange)` | Cirkel in het platte vlak, met doelkeuze (First, Strongest enzovoort). |
| Splash (cirkel rond het doel) | `CombatService.attackProjectile`, veld `SplashRadius` | Lavahamer, Brakka, Ignar. Max 100 doelen, ieder doel maar één keer per aanval (`alreadyHit`). |
| Ketting | `attackProjectile`, velden `ChainCount`, `ChainFalloff`, `ChainRange` | Sparkwright. Afname per sprong bestaat al. |
| Blijvend gebied | `stepLava` en `lavaPools`, velden `LavaDps`, `LavaDuration` | Ignar. Tikt om de 0,5 s, brandt. |
| Cirkel rond de Guardian | `attackArea`, `Kind = "Aura"` of `"Hybrid"` (Pulse) | Sylvaran, de lichtgolf van Kael. |
| Buffs | `getSupportBuff`, `Kind = "Support"` | Seraphine. |
| Kill-signaal | `EnemyService.EnemyKilled(typeKey, reward, model)` | Zegt **niet** wie de kill maakte. |
| Teller | `countAttack` in CombatService | Alleen aantal aanvallen per wave, voor de Output. |
| Bosses | `WaveConfig` (Thornmaw, met `Boss`-tabel), `BossService` | Geen aparte schade-vermenigvuldiger voor bosses. |
| Kritieke treffers | – | **Bestaan niet.** |
| Match-ID | – | **Bestaat niet.** |

**Conclusie:** de basis is goed. Er is één schadepunt (`DealDamage`) en één plek die aanvallen uitvoert (`CombatService`). Splash, ketting, lava en aura bestaan al. Er ontbreken drie dingen: wie de schade deed (attributie), de vormen Line, Cone, Global en Ultimate, en een nette configuratie per aanval. We bouwen **geen tweede schadesysteem**. We breiden deze twee services uit.

### 7.2 Plan

**1. Eén schadeberekening, op de plek die er al is.**

- `DealDamage` krijgt één extra, optioneel argument: een `source`-tabel met Guardian-record, speler, aanvalstype en aanval-ID.
- Oude aanroepen zonder `source` blijven precies zo werken.
- De volgorde van de berekening wordt vastgelegd en beschreven:
  1. Basisschade (met level, upgrades en Support).
  2. Afname over afstand (falloff).
  3. Boss-vermenigvuldiger.
  4. Fracture, dan schild.
  5. Afmaken (execute).
- **Geen dubbele treffer:** iedere aanval krijgt een ID. Eén vijand kan per aanval maar één keer geraakt worden. Dit bestaat al als `alreadyHit` en wordt voor alle vormen gebruikt.
- **Crits:** nu niet. Komen er later crits, dan is dat een nieuw veld met standaard 0, dus geen verandering aan de balans.

**2. AOE-vormen als configuratie.**

- In `GuardianConfig` komt per Guardian een optionele tabel `AOE`, met de velden uit de opdracht: `Type`, `Radius`, `Damage`, `Width`, `Length`, `MaxTargets`, `Cooldown`, `DamageFalloff`, `DOTDuration`, `DOTInterval`, `BossDamageMultiplier`, `VisualEffect` en `Animation`.
- Het staat in één tabel en niet in 14 losse velden, zodat het overzichtelijk blijft bij honderden Guardians.
- `GetStats` vult missende velden met standaardwaarden.
- `Validate` controleert de waarden: geen negatieve straal, MaxTargets ≥ 1, en zo verder.

| Type | Hoe | Nu al? |
| --- | --- | --- |
| Circle | Cirkel rond het doel of rond de Guardian | Ja (Splash, Aura); wordt omgezet naar de nieuwe vorm |
| Chain | Springt van vijand naar vijand | Ja (Sparkwright) |
| Persistent | Gebied dat blijft liggen en tikt | Ja (lava); wordt algemeen, niet alleen lava |
| Line | Rechthoek vanaf de Guardian richting het doel (`Width` × `Length`) | Nieuw |
| Cone | Kegel richting het doel (hoek + lengte) | Nieuw |
| Global | Iedere vijand op het veld, met `MaxTargets` als grens | Nieuw |
| Ultimate | Een grote aanval met eigen cooldown, gebruikt een van de vormen hierboven | Nieuw; komt samen met evolutie (Fase C) |

- Het zoeken gebeurt met één nieuwe functie `EnemyService.FindInShape(shape, ...)`. Die loopt één keer langs de vijanden.
- **Belangrijk:** de bestaande Guardians krijgen hun huidige gedrag in de nieuwe vorm. Lavahamer met `SplashRadius = 5` wordt `AOE = {Type = "Circle", Radius = 5}`. Zelfde getallen, zelfde schade. De simulatie vergelijkt voor en na met een vaste wave; de schade moet gelijk zijn.

**3. Attributie: één event, geen tweede systeem.**

- `EnemyService` krijgt het signaal `DamageDealt(info)`. `EnemyKilled` krijgt een extra (laatste) argument met de attributie van de laatste treffer.
- `info` bevat: Guardian-ID, record, speler, vijand(type), echte schade, aanvalstype, match-ID en tijd.
- **Match-ID:** `WaveService` maakt bij de start van ieder potje een GUID.
- Mastery, quests, achievements, World Boss en statistieken luisteren later allemaal naar dit ene signaal. Niemand telt zelf schade.
- Schade van lava of DoT telt voor de Guardian die het gebied legde.

**4. Statistieken voor balans.**

- Een kleine `CombatStats`-teller (deel van CombatService, geen eigen service) houdt per potje per Guardian-ID bij:
  - totale schade;
  - kills;
  - aantal aanvallen;
  - gemiddeld aantal geraakte vijanden per aanval;
  - schade aan bosses.
- Aan het eind van het potje komt een samenvatting in de Output.
- Later toont het admin-paneel dit.
- Geen DataStore-schrijfacties per treffer; alleen tellen in het geheugen.

**5. AOE Debug Mode.**

- Hoort bij het admin-paneel (deel 6) en komt pas als Admin 1 gebouwd is.
- Alleen in Studio of een test-place, en alleen voor admins.
- De server stuurt vormen (cirkel, lijn, kegel) alleen naar die admin. Die ziet ze ongeveer 1 s als doorzichtige onderdelen, plus een getal per treffer.
- Tot het paneel er is: in Studio een attribuut `AOEDebug` aan de speler, net als `StudioGrant`.

**6. Prestaties.**

- Eén zoekronde per aanval, geen `GetPartsInPart` en geen Touched.
- Max-doelen per aanval.
- Effecten één `FireAllClients` per aanval, niet per vijand.
- DoT-tikken gaan samen in één lijst, zoals de lava nu.
- Doel: 30 Guardians en 150 vijanden zonder merkbare vertraging. Dit wordt gemeten in de simulatie en daarna door de eigenaar in Studio.

**7. Guardian Details (Team-scherm).**

Onder de stats komt een regel, bijvoorbeeld "Aanval: Cirkel · straal 5 · max 100 doelen". Voor Line staat er "breedte × lengte", voor DoT "X schade per Y s, Z s lang".

### 7.3 Stappen (ieder apart getest en goedgekeurd)

| Stap | Inhoud | Zichtbaar? |
| --- | --- | --- |
| AOE 1 | `source`-argument, match-ID, `DamageDealt`, attributie in `EnemyKilled`, CombatStats-samenvatting. Gedrag precies gelijk. | Alleen in de Output |
| AOE 2 | `AOE`-tabel in de config, de bestaande Splash, Chain, Lava en Aura omgezet. Simulatie bewijst dezelfde schade. | Nee |
| AOE 3 | Nieuwe vormen Line, Cone en Global, getest op een testGuardian in de simulatie. Debug-attribuut in Studio. | Alleen met debug |
| AOE 4 | AOE-info in het Team-scherm | Ja |
| AOE 5 | Debug Mode in het admin-paneel | Na Admin 1 |
| AOE 6 | Ultimate-aanvallen | Met evolutie (Fase C) |

### 7.4 Besluiten van de eigenaar (15-12-2026)

- Het AOE-plan is **goedgekeurd**. AOE-stap 1 en 2 komen vóór de volgende grote ontwikkelingsstap, maar pas na de Studio-test van Fase A stap 2.
- `BossDamageMultiplier` is standaard **1.0**.
- Bestaande damage, range, attack speed en andere combatwaarden veranderen **niet**. Alle bestaande aanvallen moeten precies hetzelfde blijven werken. Een test in de simulatie bewijst dat de schade voor en na gelijk is.
- Attributie gaat via `EnemyService.DealDamage`. Er komt geen tweede schadesysteem. Per treffer worden vastgelegd:
  - de Guardian;
  - de eigenaar (speler);
  - de geraakte vijand;
  - de schade;
  - het soort treffer: normaal, AOE of crit;
  - het potje.
- **Critical Hits: ja.** Zo werkt het:
  - Velden per Guardian: `CritChance` (0-1), `CritMultiplier` (bijvoorbeeld 1.5) en `CritEnabled` (aan/uit).
  - **Alles staat standaard op 0 of uit.** Zo verandert er niets aan de huidige balans. Welke Guardians crits krijgen en met welke waarden, kiest de eigenaar later.
  - De server gooit de dobbelsteen, nooit de client.
  - **Eén worp per aanval, niet per vijand.** Een crit geldt voor alle vijanden van die ene aanval (splash, ketting, kegel), en per vijand maar één keer. Zo kan een AOE-aanval nooit meerdere keren een crit stapelen.
  - DoT-tikken en lava doen geen crits.
  - Komt de crit in de berekening, dan na de basisschade en vóór de boss-vermenigvuldiger.
  - Crit-treffers krijgen een eigen markering in de attributie, zodat de client later een ander getal of effect kan tonen.
  - Crits worden onderdeel van AOE-stap 1, met een test op de kans en op "één keer per aanval".

### 7.5 Oorspronkelijke vragen (beantwoord in 7.4)

1. **Volgorde:** moet AOE 1 en 2 vóór Fase A stap 3 / Fase B? Mijn advies: ja. AOE 1 is klein, en attributie is nodig voor mastery en quests.
2. **BossDamageMultiplier:** standaard 1,0 (niets verandert). Mag dat zo?
3. **Crits:** wil je crits in het spel? Zo nee, dan bouwen we ze niet.
4. **Nieuwe vormen:** Line, Cone en Global krijgen pas een echte Guardian als jij een Guardian en waarden kiest. Tot dan bestaan ze alleen voor tests.

---

## Deel 8: Start van een gevecht (audit en plan)

Status: **goedgekeurd door de eigenaar (15-12-2026)**, zie 8.5. Start 1-4 worden samen getest bij **mijlpaal 1** (besluit eigenaar 15-12-2026). Start 1 tot en met 4 zijn gebouwd (Start 2: speltimer, statistiekenscherm, eigenaarsring en mobiele knoppen; Start 3: boss-intro in de nieuwe `BossIntroController`, instellingen in `WaveConfig.BossIntro`; Start 4: één spelklok `GameClock` en de stemming in `GameSpeedService`, instellingen in `WaveConfig.Speed`). Bij Start 1: `MatchState` blijft `Starting` voor bestaande code, de fase staat in het nieuwe attribuut `MatchPhase`.

### 8.1 Audit: wat er al is

| Onderdeel uit de opdracht | Bestaat al? | Waar |
| --- | --- | --- |
| MatchmakingService / PartyService | **Nee, die bestaan niet.** Matchmaking is nu de tegel voor een portaal in de lobby: wie erop staat, gaat na 5 s samen naar de arena. Een echte party staat gepland als Fase B stap 6. | `MatchService` |
| Map laden, pad, basis, Essence, potjestatus | Ja | `MatchService` → `MapService.BuildMap`, `EnemyService` (pad), `BaseService.Reset`, `EssenceService.ResetAll`, `WaveService.Start` |
| Wedstrijdstatus voor alle clients | Ja, via `Workspace`-attributen: `MatchState`, `CurrentWave`, `PrepEndsAt` (servertijd) | `WaveService` |
| Voorbereiding voor wave 1 | Ja: 30 s (`WaveConfig.Match.StartDelay`), knop "Start nu" | `WaveService`, `HUDController` |
| "Start nu" door één speler | Een **meerderheid** van de spelers moet stemmen, niet alle spelers | `WaveService.votesNeeded` |
| Plaatsen: keuze, voorbeeld, range-cirkel, groen/rood, kosten, touch | Ja | `PlacementController`, `GuardianService.TryPlace` (server controleert alles) |
| Eigenaar van een Guardian | Alleen als attribuut `OwnerUserId`; **niet zichtbaar** | `GuardianService` |
| HUD: wave X / Y, vijanden over, basis-HP, Essence, Coins, upgradepaneel, bossbalk | Ja | `HUDController`, `SelectionController` |
| Speltimer, snelheid (2x) | **Nee** | – |
| Aftellen 3-2-1, BATTLE START | **Nee** (alleen de klok van de voorbereiding) | – |
| Intro (camera over de map) | **Nee** | – |
| Boss: titel, fases, waarschuwingen, bossmuziek, bossbalk | Ja | `BossService` (`BossEvent`), `HUDController`, `SoundController`, `VFXController` |
| Boss-intro (naamkaart, camera) | **Nee** | – |
| Speler weg tijdens het potje | Ja: Guardians, Essence, stemmen en de lock worden opgeruimd | `GuardianService`, `EssenceService`, `WaveService`, `DataService` |
| Werelden, moeilijkheden, Endless, minimum spelers voor Insane | **Nog niet**: dat zijn Fase B stap 3, 6 en 7 | – |

**Conclusie:** het meeste fundament bestaat al. We bouwen **geen** tweede matchmaking- of wave-systeem.
- `WaveService` krijgt duidelijkere fases.
- `MatchService` krijgt de controles bij de start.
- De HUD krijgt de nieuwe schermen erbij.

Wat over wereld, moeilijkheid, party en Endless gaat, kan pas volledig als Fase B stap 3 en 6 klaar zijn.

### 8.2 Plan

**1. Eén duidelijke volgorde van fases, op de server** (`WaveService`, uitbreiding van `State`):

`Preparing` (controleren en laden) → `Intro` (optioneel) → `Deployment` (plaatsen) → `Countdown` (3-2-1) → `Running` / `Intermission` → `Victory` / `Defeat`.

- Iedere fase staat in `Workspace`-attributen: `MatchState` en `PhaseEndsAt` (servertijd). Alle clients zien dus hetzelfde moment, ook wie later binnenkomt.
- Alle tijden staan in `WaveConfig.Match`: `IntroSeconds`, `DeploymentSeconds` (nu `StartDelay` = 30), `CountdownSeconds` (3) en `MinDeploymentSeconds`.
- Bij de start controleert `MatchService`:
  - wie in de party/op de tegel staat en een geladen profiel heeft;
  - de wereld en de moeilijkheid (vanaf Fase B);
  - het minimum aantal spelers (Insane ≥ 2);
  - of de loadouts geldig zijn.

  Klopt iets niet, dan start het potje niet en krijgt de speler een nette melding.

**2. Plaatsen voor wave 1** (bestaat grotendeels):

- Guardians plaatsen mag in `Deployment`, en ook al tijdens `Intro`.
- Nieuw: een **eigenaarsrand** op het veld. Je eigen Guardians krijgen een kleine ring in jouw kleur, die van anderen een naamlabel als je ze aanwijst. Alleen op de client.
- Op mobiel: de bestaande touch-bediening, plus knoppen "Plaats" en "Annuleer" onder het voorbeeld, zodat je niet hoeft te dubbeltikken.

**3. Niemand start per ongeluk voor iedereen:**

- "Start nu" wordt **"Klaar"**. Het gevecht begint pas als **alle** spelers in de arena klaar zijn, of als de tijd om is.
- Er is ook een minimale plaatstijd (`MinDeploymentSeconds`, bijvoorbeeld 10 s).
- Alleen spelen: "Klaar" start meteen, maar wel na de minimale tijd.
- Gaat een speler weg, dan telt hij niet meer mee voor "alle spelers klaar".

**4. Aftellen:**

- De server zet `Countdown` met `PhaseEndsAt`. Iedere client toont 3, 2, 1, "BATTLE START!" op basis van de servertijd, dus synchroon.
- Er komt een geluid per tel uit de bestaande `SoundController`.

**5. Intro** (optioneel, alleen op de client, **wacht nooit op iemand**):

- Een camerarit van ongeveer 5 s:
  1. overzicht van de map;
  2. het vijandenportaal (eerste waypoint);
  3. de basis (laatste waypoint).
- Daarna kaarten met de wereldnaam, de moeilijkheid, "wave 1 / 50" of "Endless", en "Bereid je voor!".
- De camera blijft 3D.
- Knop **"Overslaan"**. Een instelling "Intro altijd overslaan" komt in het profiel.
- De server wacht niet op de intro: de plaatstijd loopt gewoon.

**6. Wereld- en moeilijkheidskaart** (bij aankomst in de arena): wereld, afbeelding, moeilijkheid, aantal waves of Endless, spelers in de party, en de beloning bij winst.

- **Afbeeldingen:** er zijn nog geen wereld-afbeeldingen geüpload. We verzinnen geen asset-ID's.
- Tot er echte art is, tekent de code een kaart in de kleuren van de wereld, met het kristal-motief.
- Een echte afbeelding komt in `MapConfig` (`Artwork = "rbxassetid://..."`) zodra de eigenaar die uploadt.

**7. HUD-uitbreiding:**

- Speltimer (mm:ss vanaf "BATTLE START").
- Endless-teller (vanaf Fase B stap 7).
- Snelheidsknop (1x / 2x).
  - **Snelheid wordt door de server bepaald.** Er komt één klok-vermenigvuldiger die vijanden, aanvallen, waves, lava en bosses samen sneller laat lopen.
  - De schade per aanval verandert niet.
  - Met meerdere spelers moeten alle spelers 2x kiezen, anders blijft het 1x.

**8. Boss-intro:**

- Bij het verschijnen van een boss vuurt `BossService` "Intro".
- De client toont een grote naamkaart ("THORNMAW, DE OVERWOEKERING") met effecten, en de bossmuziek begint.
- Optioneel: een camerashot van 2 s op de boss. Die is over te slaan en staat uit als de speler intro's overslaat.
- Het spel **pauzeert niet** (bij meerdere spelers kan dat niet eerlijk).

### 8.3 Stappen (ieder apart getest en goedgekeurd)

| Stap | Inhoud | Afhankelijk van |
| --- | --- | --- |
| Start 1 | Fases op de server (Preparing, Deployment, Countdown), `PhaseEndsAt`, "Klaar" met alle spelers en een minimale tijd, aftellen 3-2-1 "BATTLE START!", controles bij de start | – |
| Start 2 | HUD: speltimer, eigenaarsrand op Guardians, mobiele knoppen bij plaatsen | Start 1 |
| Start 3 | Boss-intro (naamkaart, effecten, muziek, optionele camera) | – |
| Start 4 | Snelheid 1x/2x via één server-klok | Start 1 |
| Start 5 | Intro met camerarit en de wereld- en moeilijkheidskaart | Fase B stap 3 (werelden en moeilijkheden) |
| Start 6 | Party-controle, minimum voor Insane en Endless-weergave | Fase B stap 6 en 7 |

Snelheid (Start 4) raakt alle timers van de server en heeft daarom het meeste risico. Die stap krijgt een eigen simulatietest: een potje op 2x moet dezelfde schade en dezelfde uitkomst geven als op 1x, alleen in de helft van de tijd.

### 8.4 Vragen aan de eigenaar

1. **"Klaar":** moeten **alle** spelers klaar zijn (mijn advies), of is een meerderheid genoeg (zoals nu)?
2. **Tijden:** plaatstijd 30 s, minimaal 10 s en aftellen 3 s. Goed zo?
3. **Snelheid:** alleen 1x en 2x, of ook 3x? En moeten bij meerdere spelers alle spelers akkoord zijn?
4. **Intro:** bij ieder potje (over te slaan) of alleen de eerste keer per wereld?
5. **Valuta in het potje:** in het potje betaal je met **Essence**, en Coins zijn voor de lobby. In de opdracht staat "player coins". Bedoel je Essence (staat al in de HUD), of wil je ook de Coins in het potje zien?
6. **Volgorde:** Start 1 tot en met 4 kunnen vóór Fase B. Start 5 en 6 komen na Fase B stap 3 en 6. Akkoord?

### 8.5 Besluiten van de eigenaar (15-12-2026)

1. **Ready:**
   - **Iedereen** moet Ready zijn; een meerderheid is niet genoeg.
   - Trekt iemand Ready in, dan stopt het aftellen.
   - Bij een disconnect controleert de server de Ready-status opnieuw.
   - Alles gebeurt op de server.
   - Er komt een overzicht van wie Ready is.
2. **Tijden** (in te stellen in `WaveConfig.Match`): plaatsen standaard 30 s, minimaal 10 s, aftellen 3 s.
3. **Snelheid:**
   - Alleen 1x en 2x; 3x eventueel later.
   - Een verandering moet door **alle** actieve spelers worden goedgekeurd. Bij afwijzing blijft de huidige snelheid.
   - De server bepaalt de echte snelheid.
4. **Boss-intro:**
   - Iedere nieuwe boss krijgt een korte intro: naam, model, health bar en effecten.
   - De intro is over te slaan.
   - Unieke intro's per boss kunnen later via config.
5. **Wereldintro:** uitgebreid de eerste keer dat een speler een wereld speelt, daarna korter of overgeslagen. Altijd over te slaan.
6. **Valuta:**
   - Essence alleen in het gevecht; Coins blijven de vaste lobbyvaluta.
   - Beide alleen tonen waar ze ertoe doen.
   - Geen economie- of beloningslogica veranderen zonder toestemming.
7. **Volgorde:**
   - Start 1-4 vóór Fase B; Start 5-6 na de wereld- en party-systemen.
   - Bestaande voorbereidingstijd, plaatsen, HUD en bossbalk hergebruiken.
   - Geen tweede matchmaking-, plaats- of wave-systeem.
8. **Extra:**
   - Eigen Guardians duidelijk herkenbaar (Start 2).
   - Ready-overzicht (Start 1).
   - Een uitgebreid **statistiekenscherm na het potje**, met schade, AOE-schade, kills en bossschade per Guardian en per speler. Dit gebruikt het bestaande schade-overzicht (`CombatService.GetMatchStats`) en komt in Start 2.
9. Alle bestaande damage- en AOE-waarden blijven gelijk. Iedere stap wordt apart getest, met een backup en een changelog.

### 8.6 Lavahamer als vuurring (gebouwd 15-12-2026, wacht op Studio-test)

De eigenaar koos voor de Lavahamer (afbeelding met de vuurring) een **vuurring rond zichzelf** in plaats van een cirkel rond het doel. Dat wordt gebouwd na de Studio-test van de huidige versie:
- `AOE = { Type = "Circle", Center = "Self" }`, met een straal die gelijk is aan zijn range (9, en mee met range-upgrades). Pad A geeft de ring +2 en daarna +1 studs.
- Schade (30), aanvalssnelheid, prijs en range blijven gelijk.
- Het effect op de client komt rond de Lavahamer zelf, zo groot als de ring.
- Dit verandert de balans: hij raakt meer vijanden. Er komt een balanssimulatie voor en na.
- **Gebouwd** met `Radius = "Range"` (nieuw in de AOE-tabel). Balans voor/na: potje van 15 waves met de starterset 30 → 55 levens over. Zie de Changelog.
