# Shattered Realms: Tower Defense – Game Design Document v1.0

Versie 1.4 – 15 december 2026 (nieuwe UI-stijl, camera altijd 3D; zie hoofdstuk 15)

Versie 1.3 – 14 december 2026 (prototype: 15 waves, 4 nieuwe vijanden, balans aangepast; zie hieronder)

Versie 1.2 – 14 december 2026 (kisten in de lobby met Coins, gratis en Robux; team van 5 kiezen; 14 Guardians in het prototype)

Versie 1.1 – 14 december 2026 (Gems te koop met Robux; Guardians zijn personages)

## Leeswijzer en kernbeslissingen

Shattered Realms wordt een Tower Defense waarin de map zelf breekt en verandert tijdens het potje. Guardians versterken elkaar via zichtbare Resonance-links. Elke boss is een gevallen Guardian die je later kunt bevrijden en verzamelen. Dit document legt de eerste speelbare versie (MVP) vast en laat zien hoe die doorgroeit naar vijf werelden.

Ieder onderdeel heeft een label:

- **\[MVP\]**: zit in de eerste speelbare versie. Zonder dit onderdeel lanceren we niet.
- **\[v1.x\]**: eerste updates na de lancering, binnen ongeveer 3 maanden.
- **\[Later\]**: hoort bij de visie, maar bouwen we pas als de basis stabiel is en er spelers zijn.

Alle getallen zijn startwaarden. In Fase 3 en Fase 7 stellen we ze bij op basis van playtests. Daarom zetten we ze in configuratiebestanden en niet in de code.

### Zeven keuzes waarin ik afwijk van of aanvul op de briefing

| # | Voorstel | Waarom dit beter is |
| --- | --- | --- |
| 1 | **Gewijzigd 14-12-2026, besluit eigenaar: Gems zijn wél te koop voor Robux.** Oorspronkelijk voorstel was: niet verkopen. | Summoning met gekochte Gems valt onder de Roblox-regels voor betaalde willekeurige items: kansen altijd zichtbaar, en per speler PolicyService controleren zodat de Gem-winkel verborgen is in landen waar dit niet mag. Pity, Purification en de Beginner-banner houden een eerlijke gratis weg open. |
| 2 | **Celestial en Transcendent zitten niet in de MVP.** Transcendent komt nooit uit een summon. Die rarity verdien je alleen met endgame-quests. | Met 15 Guardians zijn acht rarities te veel. De hoogste rarity voelt alleen speciaal als je hem niet kunt kopen of gokken. |
| 3 | **Elke boss is een gecorrumpeerde Guardian.** Versla je hem vaak genoeg, dan bevrijd je hem (Purification) en komt hij in je collectie. | Dit is een gratis weg naar sterke Guardians. Het verbindt verhaal, bosses en collectie in één systeem en geeft reden om maps te herhalen. |
| 4 | **Bonds werken op plaatsing, niet alleen op teamsamenstelling.** | Een bond voor "drie Guardians in je team" is een vinkje in een menu. Een bond die alleen werkt als je twee torens naast elkaar zet, is een strategische keuze op de map. |
| 5 | **Ranked wordt geen PvP maar een seizoensklassement in PvE**, met genormaliseerde Guardian-levels. Bouwen doen we pas in v2. | PvP Tower Defense is moeilijk eerlijk te houden en vraagt veel spelers tegelijk. Een eerlijk klassement in Endless en Challenge geeft dezelfde competitie met minder risico. |
| 6 | **Vijanden zijn op de server geen Humanoids of physics-objecten, maar data.** De clients tekenen ze. | Dit is het verschil tussen 40 en 400 vijanden tegelijk zonder lag, vooral op mobiel. |
| 7 | **Snelheid 2x is gratis voor iedereen.** | Veel TD-games verkopen 2x speed. Dat voelt als betalen om minder te wachten en ergert spelers. |

### Status van de systemen

| Systeem | Status |
| --- | --- |
| Game Design Document | In review |
| Technische architectuur | Ontwerp in dit document, uitwerking in Fase 2 |
| Alle overige systemen | Nog niet gestart |

### Bestaande assets en code

Er bestaan al twee scripts, twee vijandmodellen en twee torenmodellen. Dit document bouwt daarop voort en gooit niets weg.

| Onderdeel | Wat er is | Plek in het ontwerp |
| --- | --- | --- |
| `WaveConfig` (ModuleScript in ReplicatedStorage > Modules) | 3 vijandtypes, 3 vaste waves, automatische scaling daarna, HP-multiplier +22% per wave | Blijft de basis van het wave-systeem. Het formaat (groepen met Type, Count, Interval, DelayAfter) is precies goed. |
| `WaveManager` (Script) | Spawnt vijanden langs genummerde Waypoints met Humanoid:MoveTo | Werkt als prototype. In Fase 3 wordt het de EnemyService (zie hoofdstuk 16). |
| Model Obsidian Brute | Stenen kolos met hamer, oranje lavabarsten, paarse Void-runes | Tank-vijand (hoofdstuk 9) |
| Model Cinder Runner | Renner met kap en masker, lavabarsten, wapperende cape | Snelle vijand (hoofdstuk 9) |
| Ember Fiend | Alleen stats, nog geen model | Basisvijand (hoofdstuk 9) |
| Torenmodel met vuurkorf | Stenen toren, vlammende korf, lantaarns | Flame-toren (zie open vraag over torens of personages) |
| Torenmodel met kristal | Stenen toren, zwevend paars kristal, runen | Arcane-toren (zie open vraag) |

De stijl van deze modellen wordt de standaard: **donkere gefacetteerde steen, gloeiende barsten in de elementkleur en paarse runes waar The Void heeft toegeslagen.**

## 1. Het definitieve gameconcept

**Pitch in één zin:** verzamel Guardians uit gebroken dimensies, verbind ze tot krachtige formaties en houd stand terwijl The Void de map onder je voeten verscheurt.

### Kerngegevens

| Onderdeel | Keuze |
| --- | --- |
| Genre | Tower Defense met collectie, RPG-progressie en co-op |
| Platform | Roblox: mobiel, pc, console en tablet. Mobiel is leidend in het UI-ontwerp. |
| Doelgroep | 10-16 jaar als kern, 16+ als fanatieke collectors en ranglijstjagers |
| Spelers per potje | 1-4 |
| Lengte van een potje | 18-25 minuten op 1x, 12-16 minuten op 2x |
| Sessielengte | 30-60 minuten: 2 potjes plus lobby-activiteit |
| Tone of voice | Episch maar hoopvol. Geen horror. Humor via kleinere Guardians. |

### Het verhaal in het kort

Lang geleden waren de dimensies één wereld: **het Prisma**. De Wardens, de eerste Guardians, bewaakten het hart ervan, de **Heartshard**. Iets uit de leegte tussen de sterren, **The Void**, sloeg de Heartshard aan stukken. Elke scherf werd een eigen dimensie: de **Shattered Realms**.

De scheuren tussen de werelden heten **Rifts**. Daaruit kruipt Void-corruptie die alles verandert in paars-zwart kristal. De oude Wardens vielen één voor één en werden zelf monsters: dat zijn de bosses.

De speler is een nieuwe **Guardian-Bearer**. Die kan Guardians oproepen uit hun **Core Shard**, een kristal dat iedere Guardian draagt. Het doel: de Realms terugwinnen, gevallen Wardens bevrijden en ontdekken wie **The First Voidborn** is. De twist voor later (World 5): The First Voidborn is de eerste Guardian-Bearer, de mentor van de speler.

### Visuele identiteit: "Gebroken glas en licht"

Een screenshot moet direct herkenbaar zijn. Daarvoor gebruiken we vier vaste regels:

1. **Gefacetteerde stijl.** Alles is low-poly met scherpe kristalvlakken, geen ronde cartoonvormen. Dat oogt uniek en is licht voor mobiel.
2. **De Core Shard.** Elke Guardian draagt een gloeiend kristal op borst, hoofd of wapen. De kleur toont het element. Bij evolutie groeit het kristal uit tot een kroon, vleugels of wapen.
3. **Void is altijd paars-zwart met cyaan randen.** Gecorrumpeerde objecten zijn half veranderd in donker kristal met lichtgevende barsten. Spelers zien in een oogopslag wat "vijandig" is.
4. **Elke wereld heeft één hoofdkleur plus Void.** Verdant Isles: jadegroen en goud. Emberfall: oranje en basalt. Frostveil: ijsblauw en zilver. Neon Rift: magenta en chroom. The Void: zwart, paars en sterrenlicht.

### De vijf pijlers

| Pijler | Wat de speler voelt | Belangrijkste systemen |
| --- | --- | --- |
| Slim plaatsen | "Door mijn opstelling won ik." | Resonance Links, Realm Nodes, element-voordelen |
| Spektakel | "Dat moment was episch." | Ultimates, Convergence, Realm Shifts, boss-fases |
| Verzamelen | "Nog één Guardian en mijn set is compleet." | Summoning, Purification, evolutie, Codex-bonussen |
| Samen | "Met vrienden is het het leukst." | Co-op, gedeelde Shatter Meter, trading, clans |
| Ontdekken | "Wat zit er achter de volgende Rift?" | Werelden, verhaal, geheime maps, lore-fragmenten |

## 2. Het unieke onderscheid

De meeste Roblox TD-games draaien om dezelfde formule: units trekken, op een vaste map zetten en upgraden tot de cijfers hoog genoeg zijn. Wij onderscheiden ons met zes systemen die elkaar versterken. Elk systeem is klein genoeg om te bouwen en samen geven ze een eigen gevoel.

| # | Systeem | Wat het doet | Label |
| --- | --- | --- | --- |
| 1 | **Realm Shifts** | Op vaste momenten (wave 15 en tijdens de boss) breekt de map. Een brug stort in, een pad verlegt zich of een eiland zakt weg. Het nieuwe pad wordt 2 waves vooraf aangekondigd met barsten en geluid. Je plaatsing van wave 1 is dus niet automatisch goed tot wave 30. | MVP |
| 2 | **Resonance Links** | Guardians die een bond delen en binnen 10 studs van elkaar staan, verbinden zich met een zichtbare lichtstraal. Dan krijgen ze een gezamenlijk effect. Plaatsing wordt puzzelen. | MVP |
| 3 | **Realm Nodes** | Elke map heeft 3-5 speciale plekken met een bonus, zoals meer range of extra Essence. In co-op moet je overleggen wie welke Node krijgt. | MVP |
| 4 | **Shatter Meter en Convergence** | Kills vullen een gedeelde teammeter. Vol? Dan kan iedereen een Ultimate gebruiken. Gebruiken twee of meer spelers hun Ultimate binnen 3 seconden van elkaar, dan volgt een Convergence: een extra explosie en een korte cinematic. | MVP solo-meter, v1.x Convergence |
| 5 | **Purification** | Iedere boss is een gevallen Guardian. Wie hem vaak genoeg verslaat, verzamelt Purification Fragments en ontgrendelt die Guardian gratis. | MVP voor 1 boss, v1.x voor de rest |
| 6 | **Gebroken-glas-stijl** | Gefacetteerde kristallen, gloeiende Core Shards en paarse Void-barsten. Je herkent de game aan één screenshot. | MVP |

### Waarom deze combinatie werkt

- **Plaatsing blijft belangrijk.** Realm Shifts en Nodes zorgen dat er per map een beste opstelling is, maar dat die halverwege kan veranderen. Dat beloont nadenken en niet alleen een hoog level.
- **Collectie heeft een strategisch doel.** Door de Resonance Links wil je specifieke combinaties hebben, niet alleen de hoogste rarity.
- **Samenspelen is echt samenspelen.** In veel co-op TD's speelt iedereen naast elkaar zijn eigen spel. Bij ons delen spelers de Shatter Meter, de Nodes en de Convergence-momenten.
- **Gratis spelers hebben een duidelijk pad.** Purification en story-beloningen geven sterke Guardians zonder geluk of Robux.

### Wat we bewust niet doen

- Geen bekende anime- of filmpersonages en geen herkenbare kopieën van units uit andere games.
- Geen units die alleen sterker zijn omdat ze zeldzamer zijn.
- Geen dagelijkse inlogbeloningen die je straffen als je een dag mist. Een gemiste dag pauzeert de reeks in plaats van hem te resetten.

## 3. De volledige gameplay-loop

De game draait op drie loops die in elkaar passen: seconden (in het gevecht), minuten (een potje) en dagen (progressie). Elke loop eindigt met een beloning die de volgende loop voedt.

### Loop 1: het gevecht (5-30 seconden)

Zie vijand, kies Guardian, plaats of upgrade, zie het effect, verdien Essence. De speler maakt ongeveer elke 10 seconden een beslissing. Belangrijk: er moet altijd iets te doen zijn, maar nooit zoveel dat mobiele spelers het niet bijhouden.

### Loop 2: het potje (12-25 minuten)

1. **Lobby:** kies een map, moeilijkheid en een loadout van 5 Guardians. In co-op stemt het team over de map.
2. **Voorbereiding (20 seconden):** de map laadt. Spelers zien het pad, de Realm Nodes en de spawnpunten. Startbudget: 500 Essence per speler.
3. **Waves 1-9: opbouw.** Eenvoudige vijanden. De speler zet zijn kern neer en kiest of hij investeert in een farm-Guardian.
4. **Wave 10: Elite-wave.** Eerste echte test met een Elite-vijand.
5. **Waves 11-14: specialisatie.** Eerste Guardians bereiken upgrade 3 en kiezen een pad (A of B).
6. **Wave 15: Realm Shift.** De map verandert. Spelers moeten misschien Guardians verkopen (100% terug als de plek verdwijnt) en opnieuw plaatsen.
7. **Wave 20: Elite-wave plus mini-boss.** Shatter Meter is meestal vol: eerste Ultimate.
8. **Waves 21-29: eindspel.** Alle vijandtypes door elkaar. Hier wint of verliest de opstelling.
9. **Wave 30: boss.** Drie fases, met een Realm Shift in fase 2.
10. **Resultaat:** beloningen, MVP-statistieken per speler en een knop voor "opnieuw" of "volgende map".

**Levens:** de basis (de Rift Anchor) heeft 100 HP. Een vijand die erdoor komt, kost zijn vaste basisschade: 1 tot 15, zie hoofdstuk 9. Een boss die doorkomt is altijd game over. Dit sluit aan op het veld BaseDamage dat al in WaveConfig staat.

### Essence tijdens het potje

| Bron | Hoeveelheid |
| --- | --- |
| Start | 500 per speler |
| Kill | Per vijandtype, zie hoofdstuk 9. In co-op gedeeld door alle spelers, maal 1,25. |
| Wave-bonus | 100 + 10 × wavenummer, voor iedere speler volledig |
| Vroeg starten | "Call wave early" geeft 5-25% van de volgende wave-bonus, afhankelijk van hoeveel tijd je overslaat |
| Farm-Guardians | Zie Mossback Tender |
| Verkopen | 70% van alles wat je in die Guardian stopte. 100% in dezelfde wave waarin je hem plaatste. |

Een speler verdient in een normaal potje zonder farm ongeveer 14.000-16.000 Essence. Dat getal is het anker voor alle balans.

### Plaatsing en timing

- **Plaatsingslimiet:** solo maximaal 20 Guardians op het veld. In co-op 12 per speler.
- **Limiet per Guardian:** hoe zeldzamer, hoe minder exemplaren. Common 6, Uncommon 5, Rare 4, Epic 3, Legendary 2, Mythic 1.
- **Upgrades:** iedere Guardian heeft in het potje upgrade 0 tot en met 4. Bij upgrade 3 kies je pad A of B.
- **Targeting:** iedere Guardian kan wisselen tussen Eerste, Laatste, Sterkste, Zwakste en Dichtstbij.
- **Abilities:** sommige Guardians hebben een actieve ability met cooldown. Ultimates kosten Shatter Meter.
- **Snelheid:** 1x of 2x. In co-op stemt het team. Gratis.

### Loop 3: progressie (dagen en weken)

Beloningen uit potjes (Coins, Gems, Shards, XP) gaan naar summoning, levels en evolutie. Sterkere Guardians openen moeilijkere maps. Daar liggen betere beloningen en nieuwe Guardians via Purification. Dagelijkse en wekelijkse quests geven elke sessie een klein doel.

## 4. Het Guardian-systeem

Een Guardian is een verzamelbaar personage dat in het potje als toren werkt. Iedere Guardian heeft één duidelijke rol, één element en één ding dat alleen hij kan. Twee Guardians met dezelfde rol verschillen altijd in hoe ze die rol vervullen.

### Vaste eigenschappen per Guardian

| Eigenschap | Uitleg |
| --- | --- |
| Naam en titel | Bijvoorbeeld "Lyra Coldwhisper, Glacier Ranger" |
| Realm | De dimensie van herkomst. Telt voor Realm-bonds. |
| Rarity | Common tot Transcendent |
| Element | Flame, Frost, Verdant, Storm, Radiant of Void |
| Rol | Primaire rol, zie hieronder |
| Schadetype | Physical of Arcane |
| Aanvalstype | Single, Splash, Chain, Pierce, Beam, Aura, Summon of geen |
| Plaatsingskosten | In Essence |
| Damage, Attack interval, Range | Basiswaarden op upgrade 0 en level 1 |
| Doelen | Grond, Lucht of beide. Kan wel of niet Veiled-vijanden zien. |
| Passive | Altijd actief |
| Ability | Actief (met cooldown) of automatisch |
| Ultimate | Alleen Epic en hoger. Kost Shatter Meter. |
| Upgradepad | Upgrade 0-4 in het potje, met pad A of B bij upgrade 3 |
| Evolutie | Base, Awakened, Ascended |
| Mastery | Rang 1-10 met talentkeuzes |

### Elementen

Elk element is sterk tegen één ander element: +25% schade. Tegen het element dat sterk is tegen hem doet hij −20%. Dat is genoeg om ertoe te doen, maar niet zoveel dat je zonder de juiste counter niet kunt winnen.

| Element | Sterk tegen | Thema en speelstijl |
| --- | --- | --- |
| Flame | Verdant | Burn-schade over tijd. Blokkeert regeneratie. |
| Verdant | Storm | Wortels, vertraging en economie |
| Storm | Frost | Chain-aanvallen, snelle schoten |
| Frost | Flame | Vertragen en bevriezen. Brittle: bevroren vijanden krijgen meer schade. |
| Radiant | Void | Buffs, detectie van Veiled-vijanden, schilden breken |
| Void | Radiant | Debuffs en executes. Zeldzaam bij Guardians, vaak bij vijanden. |

De meeste vijanden in World 1 zijn neutraal of Void. Element-voordeel is dus vooral belangrijk tegen Elites en bosses.

### Schadetypes en verdediging

- **Physical:** wordt verminderd door **Armor** (bijvoorbeeld −40%). Doet normale schade tegen schilden.
- **Arcane:** negeert Armor. Doet 150% schade tegen **Shields**.
- **Shield:** een extra HP-balk die eerst weg moet. Zolang het schild er is, werken slows en stuns maar half.

Zo heeft elk team een mix nodig van Physical en Arcane. Een team met alleen Physical loopt vast op schilden.

### Rollen

| Rol | Wat hij doet | Voorbeeld uit de eerste 15 |
| --- | --- | --- |
| DPS | Veel schade op één doel | Thornling, Lyra, Vesper |
| Splash | Schade aan groepen | Emberkit, Ignar |
| Slow | Vijanden vertragen | Frostpup, Sylvaran |
| Farm | Essence genereren | Mossback Tender |
| Support / Buffer | Andere Guardians sterker maken | Seraphine |
| Debuffer | Vijanden kwetsbaarder maken | Hexa |
| Crowd Control | Stunnen en tegenhouden | Brakka |
| Summoner | Eigen units op het pad sturen | Fennick |
| Specialist | Lucht, Veiled of chain | Shardwing, Sparkwright |
| Hybrid | Wisselt tussen rollen | Kael |

### Het power-budget: zo blijft rarity eerlijk

Iedere Guardian krijgt een budget. Dat budget meten we in **effectieve DPS per 100 Essence** bij upgrade 4, inclusief splash, slows en buffs. Startwaarden:

| Rarity | Budget t.o.v. Common | Wat de extra rarity geeft |
| --- | --- | --- |
| Common | 100% | Eenvoudig, goedkoop, veel exemplaren |
| Uncommon | 104% | Eerste speciale effecten |
| Rare | 108% | Een duidelijke niche |
| Epic | 112% | Ultimate, complexere ability |
| Legendary | 116% | Spelveranderende ability, maximaal 2 op het veld |
| Mythic | 120% | Uniek mechanisme, maximaal 1 op het veld |

Een Mythic is dus hooguit 20% efficiënter dan een Common. Het grootste verschil zit in **wat** hij kan, niet in hoeveel schade hij doet. Een team met alleen Commons en Uncommons moet Normal en Hard kunnen winnen.

### Upgrades in het potje

| Upgrade | Kosten (× plaatsingskosten) | Typisch effect |
| --- | --- | --- |
| 0 | 1,0 (plaatsen) | Basis |
| 1 | 0,6 | +30% schade |
| 2 | 0,9 | +20% schade, +10% range |
| 3 | 1,4 | Kies pad A of B |
| 4 | 2,2 | Versterking van het gekozen pad |

Een Guardian volledig upgraden kost dus 6,1 keer zijn plaatsingskosten. Kiezen tussen "veel goedkope Guardians" en "een paar volledig geüpgradede" is een echte afweging.

## 5. De eerste 15 Guardians

De MVP-roster telt 3 Commons, 3 Uncommons, 3 Rares, 3 Epics, 2 Legendaries en 1 Mythic. Iedere rol uit hoofdstuk 4 is minstens één keer gedekt. De drie Commons plus Mossback Tender zijn de startset: een nieuwe speler kan daarmee de eerste map winnen.

### Stats op upgrade 0, level 1

| # | Guardian | Rarity | Element | Rol | Type | Kosten | Dmg | Interval (s) | Range | Doelen |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Thornling | Common | Verdant | DPS | Single, Physical | 200 | 12 | 1,0 | 14 | Grond + lucht |
| 2 | Emberkit | Common | Flame | Splash | Splash r4, Arcane | 300 | 9 | 1,5 | 12 | Grond |
| 3 | Frostpup | Common | Frost | Slow | Single, Arcane | 250 | 5 | 1,2 | 11 | Grond |
| 4 | Mossback Tender | Uncommon | Verdant | Farm | Geen | 350 | – | – | – | – |
| 5 | Sparkwright | Uncommon | Storm | Chain | Chain 3, Arcane | 400 | 10 | 1,3 | 12 | Grond + lucht |
| 6 | Shardwing Scout | Uncommon | Radiant | Anti-lucht, detectie | Single, Arcane | 350 | 14 | 1,4 | 20 | Grond + lucht |
| 7 | Brakka | Rare | Verdant | Crowd Control | Splash r6, Physical | 550 | 30 | 2,5 | 8 | Grond |
| 8 | Lyra Coldwhisper | Rare | Frost | Sniper DPS | Single, Physical | 650 | 60 | 2,8 | 30 | Grond + lucht |
| 9 | Hexa | Rare | Void | Debuffer | Single, Arcane | 500 | 6 | 1,0 | 13 | Grond + lucht |
| 10 | Captain Fennick Brassheart | Epic | Storm | Summoner | Summon | 900 | – | 10,0 | 12 | Grond |
| 11 | Seraphine | Epic | Radiant | Buffer | Aura r12 | 850 | – | – | 12 | – |
| 12 | Ignar Cindermaw | Epic | Flame | Zware splash | Splash r6, Physical | 1.000 | 55 | 3,0 | 26 | Grond |
| 13 | Vesper | Legendary | Void | Boss-killer | Single, Physical | 1.400 | 45 | 0,9 | 16 | Grond + lucht |
| 14 | Sylvaran | Legendary | Verdant | Zone-control | Zone, Arcane | 1.300 | 18/s | – | 14 | Grond |
| 15 | Kael | Mythic | Radiant/Void | Hybrid | Beam of Single | 2.200 | zie tekst | zie tekst | 18 | Grond + lucht |

Range is in studs. Ter vergelijking: een standaard Roblox-avatar is ongeveer 5 studs hoog.

### Common

**1. Thornling** — Een klein zaadwezen met een doornenboog en een groen kristal als zaadkern. Altijd vrolijk, altijd te klein voor zijn boog.

- Passive *Splinter Shot:* elk 5e schot gaat door 2 vijanden heen.
- Pad A *Bramble Volley:* schiet 2 pijlen per aanval (−20% schade per pijl).
- Pad B *Heartwood Arrow:* +60% schade, +4 range.
- Waarom gebruiken: goedkoop, raakt lucht. De ruggengraat van ieder vroeg team.

**2. Emberkit** — Een vosje van smeulende as dat vuurballen spuwt. Zijn staart is een vlam die feller brandt bij elke upgrade.

- Passive *Kindle:* raakt voor 3 seconden een burn van 2 schade per seconde. Burn stopt regeneratie.
- Pad A *Wildfire:* burn springt bij een kill over naar 1 vijand in de buurt.
- Pad B *Flare Burst:* splash-radius 4 naar 6, interval 1,5 naar 1,2.
- Waarom gebruiken: de enige Common tegen groepen en regenererende vijanden.

**3. Frostpup** — Een ijswolfje met kristallen op zijn rug. Blaft rijp.

- Passive *Chill:* 30% slow, 2 seconden. Stapelt niet met andere Frostpups.
- Pad A *Permafrost:* elke 4e aanval bevriest het doel 1 seconde (bosses 0,2 seconden).
- Pad B *Frost Howl:* elke 6 seconden een slow van 20% op alle vijanden binnen range.
- Waarom gebruiken: maakt elke andere Guardian beter door vijanden langer in range te houden.

### Uncommon

**4. Mossback Tender** — Een oude schildpad met een tuin op zijn schild. Hij oogst kristalfruit.

- Passive *Harvest:* aan het einde van elke wave 40 / 80 / 130 / 190 / 260 Essence (per upgrade). Maximaal 3 op het veld.
- Pad A *Bountiful Grove:* +15% opbrengst voor andere Mossbacks binnen 10 studs.
- Pad B *Seed of Plenty:* elke 5 waves een gratis upgrade voor een willekeurige Common in de buurt.
- Waarom gebruiken: ruil vroege verdediging voor een sterker eindspel. Volledig geüpgraded kost hij 2.135 Essence en verdient dat in ongeveer 9 waves terug.

**5. Sparkwright** — Een kleine uitvinder van messing en kristal met een bliksemstaf. Praat te snel.

- Passive *Arc:* bliksem springt naar 3 doelen, −15% schade per sprong.
- Pad A *Overcharge:* springt naar 5 doelen.
- Pad B *Ion Lance:* raakt 1 doel voor 250% schade. Schilden krijgen 200%.
- Waarom gebruiken: de goedkoopste Arcane-bron tegen schilden en groepen.

**6. Shardwing Scout** — Een vogel van doorzichtig Radiant-kristal. Ziet alles.

- Passive *True Sight:* onthult Veiled-vijanden binnen 14 studs voor alle Guardians. +75% schade tegen vliegende vijanden.
- Pad A *Eagle Eye:* True Sight-radius 14 naar 22.
- Pad B *Skypiercer:* +60% schade tegen vliegende vijanden en Elites.
- Waarom gebruiken: zonder hem zijn Veiled-vijanden onzichtbaar.

### Rare

**7. Brakka, de Stenen Wachter** — Een golem van mossteen met een kristallen vuist. Traag, onverzettelijk.

- Passive *Tremor:* elke 3e klap stunt 1 seconde. Bosses en Elites 0,3 seconden, daarna 6 seconden immuun.
- Pad A *Earthshaker:* stun 1 naar 1,5 seconden.
- Pad B *Rubble Wall:* gestunde vijanden worden 3 studs teruggeduwd (niet bij bosses).
- Waarom gebruiken: de beste manier om snelle en springende vijanden te stoppen.

**8. Lyra Coldwhisper, Glacier Ranger** — Een jager uit een gletsjer met een boog van één ijskristal. Staat graag hoog.

- Passive *Brittle:* +25% schade tegen vertraagde of bevroren vijanden. Standaardtargeting: Sterkste.
- Pad A *Piercing Cold:* schoten gaan door de hele lijn heen.
- Pad B *Deadeye:* +80% schade, interval 2,8 naar 3,2.
- Waarom gebruiken: lange range en zware schoten tegen tanks. Bondt sterk met Frostpup.

**9. Hexa, Rift Seer** — Een zwevend masker met zes ogen, gevangen tussen dimensies. Fluistert.

- Passive *Fracture:* elke treffer +4% schade genomen, maximaal 5 stapels (+20%). Bij 5 stapels −25% Armor.
- Pad A *Shatterpoint:* maximaal 8 stapels.
- Pad B *Hex Field:* raakt 3 doelen tegelijk.
- Waarom gebruiken: maakt het hele team sterker tegen tanks en bosses.

### Epic

**10. Captain Fennick Brassheart** — Een luchtpiraat-vos met een uurwerk-airship en een team mechanische helpers.

- Ability *Deploy Cogsprite:* elke 10 seconden loopt een Cogsprite (150 HP) achteruit over het pad. Hij blokkeert de eerste vijand 1,5 seconden en doet 25 schade. Maximaal 3 tegelijk.
- Pad A *Ironclad Crew:* Cogsprites 300 HP en blokkeren 2,5 seconden.
- Pad B *Spark Payload:* Cogsprites ontploffen voor 120 splash-schade.
- Ultimate *Full Broadside* (100% meter): het airship vliegt over het pad en doet 1.500 schade, verdeeld over alle vijanden die het raakt.
- Waarom gebruiken: koopt tijd. Sterk als vijanden het einde van het pad bijna bereiken.

**11. Seraphine, Dawnbell Oracle** — Een priesteres met een klok van licht als hart. Haar gezang zie je als gouden ringen.

- Passive *Dawn Aura:* Guardians binnen 12 studs +15% schade, +10% range.
- Ability *Hymn of Dawn* (cooldown 45 s): +30% aanvalssnelheid voor 8 seconden in haar aura.
- Pad A *Choir:* aura 12 naar 16 studs.
- Pad B *Radiant Edict:* aura geeft ook +20% schade tegen schilden.
- Ultimate *Sunrise Choir:* 10 seconden lang +40% schade voor alle Guardians op de map. Schilden van vijanden −50%.
- Waarom gebruiken: het hart van een compacte opstelling. Beloont slim groeperen.

**12. Ignar Cindermaw** — Een enorme salamander met een vulkaan-mortier op zijn rug.

- Passive *Lava Pool:* inslagen laten 4 seconden lava achter: 10 schade per seconde. Minimale range 8 studs.
- Pad A *Twin Bore:* 2 granaten per salvo.
- Pad B *Magma Core:* +70% schade, lava duurt 7 seconden.
- Ultimate *Caldera:* 5 meteoren op de 5 dichtste groepen, elk 400 splash-schade.
- Waarom gebruiken: de sterkste splash in de MVP, maar raakt geen lucht.

### Legendary

**13. Vesper, de Rift Huntress** — Een jager met een kettingzeis van een gebroken maan. Jaagt al eeuwen op The Void, en draagt er zelf een stukje van.

- Passive *Reaper's Due:* gewone vijanden onder 12% HP worden direct gedood. +30% schade tegen Elites en bosses.
- Ability *Severance* (cooldown 30 s): één treffer van 600% op de sterkste vijand in range.
- Pad A *Crescent:* Severance raakt ook 2 vijanden achter het doel voor 50%.
- Pad B *Hunter's Oath:* elke kill verkort Severance met 2 seconden.
- Ultimate *Moonfall:* 6 seconden lang 3x aanvalssnelheid en oneindige range.
- Waarom gebruiken: de beste boss-killer. Zwak tegen grote groepen.

**14. Sylvaran, de Worldroot** — Een oeroude boomgeest met een kroon van kristalbladeren. De gecorrumpeerde versie is de boss Thornmaw.

- Passive *Root Field:* legt wortels op het pad binnen 14 studs: 40% slow en 18 schade per seconde.
- Ability *Overgrowth* (cooldown 40 s): alle gewone vijanden in range staan 2,5 seconden vast.
- Pad A *Deep Roots:* Root Field ook buiten zijn range, tot 20 studs verderop langs het pad.
- Pad B *Thorn Bloom:* vijanden die in de Root Field sterven, laten een doornplant achter die 3 seconden schade doet.
- Ultimate *Worldroot Awakens:* 6 seconden lang staat het hele pad in een Root Field.
- Verkrijgen: **niet via summoning**. Alleen via Purification van Thornmaw (zie hoofdstuk 10). De eerste gratis Legendary voor iedere speler.

### Mythic

**15. Kael, de Gebroken Koning** — Ooit de leider van de Wardens. Hij probeerde The Void tegen te houden en werd half gecorrumpeerd. Zijn lichaam is half goud licht, half paars kristal. Story-personage met een rol in alle vijf werelden.

- Passive *Two Crowns:* wissel gratis van houding (cooldown 5 s).
  - **Radiant-houding:** een straal die door de lijn heen gaat, 30 schade per 0,5 seconde. Guardians binnen 10 studs +10% schade.
  - **Void-houding:** 140 schade per 1,6 seconden op één doel. Elke kill geeft een Void Charge. Bij 10 Charges volgt een explosie van 800 schade.
- Pad A *Sovereign Light:* Radiant-straal raakt ook vliegende vijanden en onthult Veiled.
- Pad B *Voidbrand:* Void Charge na 6 kills in plaats van 10.
- Ultimate *Realm Breaker:* splijt het scherm. Alle vijanden krijgen 8% van hun max HP als schade (bosses 3%). Gewone vijanden gaan 15 studs terug.
- Waarom gebruiken: kan zich aanpassen aan elke wave. Moeilijk optimaal te spelen, dus een uitdaging voor ervaren spelers.

## 6. Rarity- en summoning-systeem

Summoning kost alleen Gems. Gems verdien je door te spelen en zijn ook te koop met Robux (besluit eigenaar, 14-12-2026). Alle kansen staan zichtbaar in de Summoning Portal. Elke summon telt mee voor een pity-teller die nooit verloren gaat.

### De acht rarities

| Rarity | Kleur | Hoe te krijgen | Max op het veld | Label |
| --- | --- | --- | --- | --- |
| Common | Grijs-wit | Summon, starterset | 6 | MVP |
| Uncommon | Groen | Summon, quests | 5 | MVP |
| Rare | Blauw | Summon, quests | 4 | MVP |
| Epic | Paars | Summon | 3 | MVP |
| Legendary | Goud | Summon, Purification | 2 | MVP |
| Mythic | Rood-roze, geanimeerd | Summon (0,3%), Rift Sparks | 1 | MVP |
| Celestial | Wit met sterrenhemel | Limited banners (0,05%), seizoensbeloningen | 1 | v1.x |
| Transcendent | Prisma, alle kleuren | Alleen endgame-quests in The Void. Nooit summonen of traden. | 1 | Later |

### Standaard banner: kansen per summon

| Rarity | Kans |
| --- | --- |
| Common | 46,0% |
| Uncommon | 28,0% |
| Rare | 16,5% |
| Epic | 7,0% |
| Legendary | 2,2% |
| Mythic | 0,3% |

Kosten: 1 summon = 50 Gems. 10 summons = 450 Gems (één gratis).

### Pity: vier vangnetten

1. **10-summon-garantie:** elke 10x-summon bevat minstens één Epic of hoger.
2. **Legendary soft pity:** vanaf summon 60 zonder Legendary stijgt de kans met +2% per summon.
3. **Legendary hard pity:** summon 80 zonder Legendary geeft gegarandeerd een Legendary.
4. **Rift Sparks:** elke summon geeft 1 Rift Spark. Voor 300 Sparks kies je zelf een Mythic of Legendary van de huidige banner.

Pity-tellers gelden per banner-type: standaard en limited. Ze worden opgeslagen in het profiel en verlopen nooit.

### Duplicate protection en conversie

- **Eerste Legendary:** bij de eerste Legendary uit pity krijg je er een die je nog niet hebt, als die bestaat.
- **Duplicates worden Echoes.** Een dubbele Guardian wordt een Echo van die Guardian. Echoes geven "sterren" (maximaal 5). Elke ster geeft +2% stats en een cosmetisch frame. Het maximale voordeel is dus +10%: merkbaar, maar nooit beslissend.
- **Na 5 sterren** wordt een duplicate omgezet in Shards: Common 5, Uncommon 10, Rare 25, Epic 60, Legendary 150, Mythic 400. Legendary en Mythic geven ook 20 of 60 Rift Sparks.

### Kisten in de lobby (prototype, besluit eigenaar 14-12-2026)

Op verzoek van de eigenaar is er al vóór de Summoning Portal en Gems een eenvoudige manier om Guardians te krijgen: de **Kistenhoek** in Prism Haven. Dit is een tussenstap. Als de Summoning Portal uit dit hoofdstuk gebouwd wordt (Fase 4), besluiten we samen of de kisten blijven, opgaan in de banners of verdwijnen.

| Kist | Betalen | Kansen | Opmerking |
| --- | --- | --- | --- |
| Kristalkist | 300 Coins, of 5 keer per dag gratis (telt per UTC-dag, niet opsparen) | Common 40% · Uncommon 35% · Rare 18% · Epic 6% · Legendary 0,9% · Mythic 0,1% | Alles is ook zonder Robux te halen |
| Prismakist | 99 Robux (Developer Product) | Rare 50% · Epic 35% · Legendary 12% · Mythic 3% | Alleen Rare of beter |

- Eerst wordt een rarity getrokken volgens de tabel, daarna een willekeurige Guardian van die rarity. Server en scherm gebruiken dezelfde getallen (`ShopConfig`).
- Heb je de Guardian al, dan krijg je Coins: Common 40, Uncommon 80, Rare 150, Epic 300, Legendary 800, Mythic 2.000. (Echoes en sterren uit dit hoofdstuk komen later.)
- Roblox-regels: de Prismakist is verborgen waar PolicyService betaalde willekeurige items verbiedt. Lukt die controle niet, dan is hij ook verborgen. Kansen staan altijd in beeld. Iedere Robux-aankoop wordt via het PurchaseId maar één keer gegeven.
- Coins verdien je in potjes: 30 per gehaalde wave, plus 100 bij een overwinning. Nieuwe spelers beginnen met 500 Coins en de 4 starters (Boogschutter, Kristalmagiër, Lavahamer, Gehoornde Ridder).
- Afwijking van de GDD: Sylvaran (Legendary) komt nu ook uit kisten. Volgens "Gratis manieren om Guardians te krijgen" hieronder krijg je hem via Purification (Thornmaw 10x verslaan). Dat bouwen we pas met de bosses.
- **Team (loadout):** je kiest maximaal 5 Guardians die je hebt, bij de Teamzuil of met de knop Team in de lobby. In een potje kun je alleen die Guardians plaatsen. De server controleert dit. Het scherm "Jouw Guardians" toont al je Guardians als kaarten, met zoeken, sorteren (rarity, level, schade, range, prijs, naam) en filters per rarity; rechts staat alle informatie van de gekozen Guardian met de knop "In team" / "Uit team". Het team wordt meteen opgeslagen.
- Opslag: een eenvoudige DataStore met UpdateAsync (`DataService`). ProfileStore met sessie-locking (hoofdstuk 16) komt vóór trading.

### Banners

| Banner | Inhoud | Label |
| --- | --- | --- |
| Standaard | Alle summonbare Guardians | MVP |
| Beginner | Eerste 20 summons voor 35 Gems. Na 20 summons gegarandeerd een Epic. Eenmalig. | MVP |
| Rate-up | Eén Legendary of Mythic krijgt 50% van de kans van zijn rarity. Loopt 2 weken. | v1.x |
| Event | Event Guardians, 4 weken. Komen na een jaar terug in de standaard banner. | v1.x |
| Celestial | Celestial Guardians, alleen tijdens seizoensfinales | Later |

### Gratis manieren om Guardians te krijgen

| Manier | Voorbeeld |
| --- | --- |
| Starterset | Thornling, Emberkit, Frostpup, Mossback Tender |
| Story-beloningen | Eerste clear van map 2: Shardwing Scout |
| Purification | Thornmaw 10x verslaan: Sylvaran (Legendary) |
| Codex-mijlpalen | 10 Guardians verzameld: een gratis Rare-keuze |
| Quests | Wekelijkse quest-ketens: Shards en Gems |
| Events | Event-ladder geeft de event-Guardian gratis bij voltooiing |
| Trading | Na 3 dagen account-leeftijd en speler-level 15 |

### Roblox-regels en transparantie

- **Gems zijn te koop met Robux** (besluit eigenaar, 14-12-2026). Summoning is daarmee een betaald willekeurig item en valt onder de [Roblox-regels over betaalde willekeurige items](https://create.roblox.com/docs/production/monetization/paid-random-items).
- De server controleert per speler `PolicyService:GetPolicyInfoForPlayerAsync`. Staat `ArePaidRandomItemsRestricted` aan, dan ziet die speler de Gem-winkel niet. Gratis verdiende Gems blijven gewoon bruikbaar.
- Kansen staan altijd zichtbaar voor de summon-knop. De server gebruikt exact de getallen uit dezelfde configuratie die de UI toont.
- Een summon-geschiedenis van de laatste 100 summons is altijd in te zien.
- Ook met gekochte Gems blijft alle gameplay bereikbaar zonder Robux. Pity, de Beginner-banner en Purification blijven de gratis wegen naar sterke Guardians.

### Bekend zwak punt van de MVP

In de MVP is Vesper de enige summonbare Legendary, en Kael de enige Mythic. Een Legendary-pull is dus altijd Vesper. Dat werkt voor een testversie, maar niet voor een publieke lancering. Advies: voeg vóór de lancering 2 extra Legendaries toe (zie planning).

## 7. Evolution en progressie

Iedere Guardian groeit in drie stadia: **Base (level 1-20), Awakened (21-40) en Ascended (41-60)**. Elk stadium voelt als een nieuw personage: ander model, nieuwe effecten en een sterkere ability. Daarnaast zijn er Mastery, talenten, Prismatic-varianten en de Codex.

### Levels

- Elk level geeft +1,2% schade en +1,2% effect van abilities. Level 60 is dus +70,8%.
- **XP:** alle 5 Guardians in je loadout krijgen XP na een potje. Guardians die je echt plaatste krijgen 50% extra.
- **Coins per level:** 25 × het nieuwe level. Level 1 naar 20 kost samen ongeveer 5.200 Coins.
- **Tomes:** XP-items uit quests en boss-drops, om Guardians te levelen die je weinig gebruikt.
- **Level-cap:** op level 20 en 40 stopt een Guardian tot je hem evolueert.

**Prototype (15-12-2026):** alleen het eerste stadium is gebouwd: level 1-20, daarna stopt een Guardian tot de Awakening (komt later). XP: 10 per gehaalde wave voor iedere Guardian in je team, +50 bij winst, +50% voor Guardians die je plaatste. Een level kost XP (40 + 20 × huidig level) en Coins (25 × nieuw level). De bonus van +1,2% per level geldt voor schade, lava, de lichtgolf, oogst en buff, niet voor range of snelheid. Tomes komen later. Instellingen in `ProfileConfig.Levels`.

### Evolutie-eisen

| Stap | Level | Element Shards | Prism Shards | Void Tokens | Coins | Extra |
| --- | --- | --- | --- | --- | --- | --- |
| Awakening | 20 | 20 (Common) tot 120 (Mythic) | – | – | 2.000 tot 20.000 | **Awakening Trial** halen |
| Ascension | 40 | 60 tot 360 | 10 tot 60 | 20 tot 120 | 8.000 tot 80.000 | **Ascension Trial** halen |

De Trials zijn korte uitdagingen van 10 waves waarin die Guardian de hoofdrol speelt. Zo verdien je een evolutie, in plaats van alleen grondstoffen te betalen. Duplicates (Echoes) kunnen maximaal de helft van de Element Shards vervangen.

### Wat evolutie geeft

| Stadium | Stats | Gameplay | Visueel |
| --- | --- | --- | --- |
| Base | Basis | Passive en ability | Kleine Core Shard |
| Awakened | +10% | Nieuwe passive of een sterkere ability | Core Shard groeit, gloeiende barsten in de elementkleur, nieuwe idle-animatie, nieuwe titel |
| Ascended | +15% | Sterkere Ultimate. Commons tot Rares krijgen een **Ascended Trait**. | Nieuw model, aura-effect, eigen geluid bij plaatsen, gouden naambord |

### Twee voorbeelden

**Frostpup → Rimehound → Glacier Alpha**

- *Rimehound* (Awakened): groter, met een manen van ijskristal. Nieuw: slow-duur 2 naar 3 seconden.
- *Glacier Alpha* (Ascended): een wolf zo groot als Brakka. Ascended Trait *Pack Leader*: andere Frostpups binnen 10 studs krijgen +20% slow-effect.

**Lyra Coldwhisper → Lyra, Winter's Edge → Lyra, Queen of the Long Night**

- *Winter's Edge* (Awakened): boog wordt een kristallen kruisboog. Nieuw: *Frozen Quiver*, elke 4e pijl bevriest 1 seconde.
- *Queen of the Long Night* (Ascended): ijskroon en een mantel van sneeuwstorm. Nieuwe Ultimate *Avalanche Arrow*: een pijl over het hele pad die 1.200 schade doet en alles 2 seconden bevriest.

### Mastery (rang 1-10)

Mastery-punten verdien je door een Guardian te gebruiken: schade, kills, waves overleefd en bosses verslagen. Mastery laat zien dat je een Guardian echt kent.

| Rang | Beloning |
| --- | --- |
| 2 | Titel, bijvoorbeeld "Frost Tamer" |
| 3 | Talent-rij 1 |
| 5 | Mastery-frame en profielicoon |
| 6 | Talent-rij 2 |
| 8 | Unieke emote met die Guardian |
| 9 | Talent-rij 3 |
| 10 | Geanimeerde rand, badge op je profiel, een standbeeld in de Collection Room |

### Talenten (kleine skill tree)

Per Guardian 3 rijen met elk 2 keuzes. Talenten zijn **zijwegen, geen pure kracht**: ze veranderen hoe een Guardian speelt. Resetten kost 500 Coins.

Voorbeeld Emberkit:

| Rij | Keuze A | Keuze B |
| --- | --- | --- |
| 1 | Burn duurt 5 s, maar doet 30% minder per seconde | Burn doet 50% meer, maar duurt 2 s |
| 2 | +3 range | Raakt ook vliegende vijanden voor 50% |
| 3 | Bij een kill verschijnt een vlammenpoel van 2 s | Elke 10e aanval is een vuurbal met dubbele radius |

### Prismatic-varianten

Iedere summon heeft 1% kans op een **Prismatic** versie: dezelfde Guardian met regenboog-kristallen, een eigen glinstering en een zeldzaam frame. Puur cosmetisch, maar zeer gewild om te verzamelen en te traden. **\[MVP\]**

### Codex (collectieboek)

De Codex toont alle Guardians, ook de nog onbekende als silhouet. Mijlpalen geven beloningen, maar alleen kleine of cosmetische:

| Mijlpaal | Beloning |
| --- | --- |
| 5 Guardians | 300 Gems |
| 10 Guardians | Gratis Rare naar keuze |
| Alle Guardians van één Realm | Banner voor je lobby-plaats en +1 loadout-preset |
| 10 Guardians Awakened | Titel "Awakener" en 1.000 Gems |
| Eerste Ascended | Lobby-aura |

### Fusion **\[Later\]**

Twee specifieke Ascended Guardians kunnen samen een **Fusion Guardian** maken, bijvoorbeeld Emberkit + Frostpup = *Steamwyrm*. Je raakt de originelen niet kwijt: ze gaan 7 dagen "op reis". Dit is een endgame-doel voor spelers met grote collecties. Voor de MVP is Fusion alleen het omzetten van overtollige Shards naar het element dat je nodig hebt (3 voor 1).

## 8. Guardian Bonds

Bonds werken op twee niveaus. **Realm Bonds** kijken naar je loadout en geven een kleine passieve bonus. **Resonance Links** kijken naar je plaatsing op de map en geven sterke, zichtbare combo-effecten. Het tweede niveau is het hart van het systeem.

### Niveau 1: Realm Bonds (loadout)

| Bond | Voorwaarde | Effect |
| --- | --- | --- |
| Verdant Kin | 3 Guardians uit Verdant Isles | +5% range |
| Verdant Kin II | 5 Guardians uit Verdant Isles | +8% range, +5% schade |
| Wanderers | 3 Guardians uit verschillende Realms | +3% Essence uit kills |
| Element Harmony | 3 verschillende elementen | +4% schade |

Realm Bonds stapelen maximaal tot +10% totaal. Ze zijn een duwtje, nooit een verplichting.

### Niveau 2: Resonance Links (plaatsing)

Een Link ontstaat als twee Guardians met een passende combinatie **binnen 10 studs** van elkaar staan. Er verschijnt een lichtstraal tussen hen in de kleur van de combinatie. Regels:

- Iedere Guardian kan maximaal **1 Element-Link en 1 Story-Link** tegelijk hebben.
- Het effect start bij upgrade 1 van beide Guardians en wordt sterker bij upgrade 3.
- In co-op werken Links ook tussen Guardians van verschillende spelers. Dat is bewust: het stimuleert samen bouwen.
- Tijdens het plaatsen toont de range-cirkel welke Links je zou activeren.

### Element-Links

| Link | Combinatie | Effect |
| --- | --- | --- |
| Thermal Shock | Flame + Frost | Een vijand met zowel burn als slow krijgt een ontploffing van 60 schade (× wave-schaal). Daarna 4 s cooldown per vijand. |
| Superconductor | Storm + Frost | Chain-aanvallen springen +2 keer naar vertraagde vijanden |
| Wildfire | Flame + Verdant | Burn verspreidt zich naar 1 vijand in de buurt bij elke kill |
| Grounding | Storm + Verdant | Storm-schade stunt vijanden die in een Root Field of slow staan 0,3 s |
| Dawnfire | Radiant + Flame | Burn doet ook 200% schade tegen schilden |
| Eclipse | Radiant + Void | Beide Guardians +20% schade. Maar zelden: weinig Guardians zijn Void. |

### Story-Links

Story-Links verbinden personages met een gedeeld verleden. Ze geven een gezamenlijke ability met een korte animatie.

| Link | Guardians | Effect | Verhaal |
| --- | --- | --- | --- |
| Packbond | Lyra + Frostpup | Lyra's pijlen vertragen 30%. Frostpup krijgt +3 range. | Frostpup is Lyra's jachtgezel. |
| Brass Brigade | Fennick + Sparkwright | Cogsprites worden Shock Cogs met chain-bliksem | Sparkwright bouwt Fennick's machines. |
| Oath of the Broken Crown | Kael + Vesper | Gezamenlijke ability *Crownfall* (cooldown 90 s): 2.500 schade op de sterkste vijand en 3 s stun | Vesper was Kael's laatste ridder. |
| Rootsong | Sylvaran + Mossback Tender | Mossback +25% opbrengst. Root Field +4 studs. | De Mossbacks hoeden Sylvaran's bos. |
| Dawn and Dusk | Seraphine + Hexa | Hexa's stapels gaan 40% sneller. Seraphine's aura toont Veiled-vijanden. | Tweelingzussen, gescheiden door The Void. |

### Waarom dit werkt

- **Plaatsing wordt puzzelen:** je wilt Lyra en Frostpup bij elkaar, maar Lyra hoort hoog en ver weg en Frostpup dicht bij het pad.
- **Collectie krijgt richting:** spelers jagen op een specifieke Guardian om een Link te maken, niet alleen op de hoogste rarity.
- **Verhaal wordt gameplay:** spelers leren de relaties tussen personages kennen door ze te gebruiken.
- **Technisch eenvoudig:** de server controleert Links alleen bij plaatsen, verkopen of upgraden. Er is geen berekening per frame nodig.

### Balans van het prototype (v1.3, 14-12-2026)

Het prototype heeft 15 waves op Lanternroot Glade, zonder Guardian-levels en evolutie. Daarom wijken deze getallen af van de rest van dit document. Ze staan in de config-bestanden, dus terugzetten kan altijd.

| Onderdeel | GDD | Prototype | Waarom |
| --- | --- | --- | --- |
| HP-groei vijanden per wave | +22% | +10% | 22% is voor 30 waves met levels en evolutie |
| Wave-bonus | 100 + 10 × wave | 150 + 25 × wave, rustwave 5 en 11: +150 / +250 | Genoeg Essence voor 15 waves |
| Kosten Epic, Legendary, Mythic | Seraphine 850, Ignar 1.000, Sylvaran 1.300, Vesper 1.400, Kael 2.200 | 600, 700, 900, 1.000, 1.550 (schade ook ×0,7) | Halverwege het potje te plaatsen; even efficiënt per Essence |
| Starters | Lavahamer 20 per 2 s, Kristalmagiër 5, Gehoornde Ridder 38 per 1,6 s | 30 per 1,6 s, 8, 45 per 1,4 s | Ze deden te weinig voor hun prijs (power-budget) |
| Nieuwe Guardians (schade) | Sparkwright 10, Brakka 30, Lyra 60, Hexa 6 | 15, 50, 70, 18 | Power-budget: per 100 Essence ongeveer zoveel als een Common, plus 4-20% |
| Mossback Tender oogst | 40 / 80 / 130 / 190 / 260 | 60 / 120 / 195 / 285 / 390 | In 15 waves verdien je hem anders niet terug |

Gecontroleerd met een simulatie: alleen starters winnen met 19 van de 100 levens; met Ignar of Vesper erbij ruim 70; met Sylvaran of Kael ruim 30. Nog niet in Studio gespeeld.

## 9. De eerste 10 vijanden

Iedere vijand stelt de speler één vraag, en iedere vraag heeft minstens twee antwoorden uit de 15 Guardians. De drie bestaande types uit `WaveConfig` (Ember Fiend, Cinder Runner, Obsidian Brute) zijn de basis. Hun schaal is het anker voor de rest: snelheid in studs per seconde (WalkSpeed) en een HP-multiplier van +22% per wave.

**Verhaal:** de eerste Rifts openden in Emberfall. Daarom komen de eerste indringers in Verdant Isles van daar: wezens van lava en obsidiaan, met paarse Void-runes. Halverwege World 1 verschijnen gecorrumpeerde bewoners van de Isles zelf. Zo teasen we World 2 al in World 1.

### Overzicht

| # | Vijand | Type | HP | Snelheid | Essence | Schade aan basis | Speciaal | Eerste wave | Antwoord |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Ember Fiend | Basic | 120 | 12 | 18 | 2 | – | 1 | Alles |
| 2 | Cinder Runner | Fast | 65 | 16 | 12 | 1 | Komt in zwermen | 1 | Frostpup, Sparkwright, Emberkit |
| 3 | Obsidian Brute | Tank | 260 (voorstel: 450) | 8 | 28 | 3 | Armor 40% tegen Physical | 3 | Lyra, Hexa, Arcane-schade |
| 4 | Gloomwisp | Flying | 90 | 11 | 15 | 2 | Alleen te raken door Guardians met "lucht" | 5 | Shardwing, Thornling, Lyra |
| 5 | Prism Sentinel | Shielded | 150 + 200 schild | 9 | 30 | 3 | Schild eerst. Slows en stuns half zolang het schild er is. | 7 | Sparkwright, Seraphine, Arcane |
| 6 | Mossmender | Regenerating | 220 | 10 | 24 | 2 | 4% max HP per seconde terug na 2 s zonder schade. Burn blokkeert dit. | 9 | Emberkit, constante schade |
| 7 | Void Hatcher | Splitter | 300 | 8 | 20 | 3 | Valt bij dood uiteen in 3 Voidlings (40 HP, snelheid 14) | 12 | Splash, Ignar, Brakka |
| 8 | Riftstalker | Blink | 160 | 11 | 22 | 2 | Springt elke 5 s 8 studs vooruit, behalve als hij vertraagd of gestund is | 14 | Frostpup, Brakka, Sylvaran |
| 9 | Hollow Shade | Veiled | 140 | 12 | 25 | 2 | Onzichtbaar tot een Guardian met True Sight hem ziet | 16 | Shardwing Scout, Kael (pad A) |
| 10 | Runebound Colossus | Elite | 2.400 | 6 | 200 | 15 | Armor 40%. Aura: vijanden in de buurt +20% snelheid. Op 50% HP: grondslag, Guardians binnen 8 studs 2 s uitgeschakeld. | 10 en 20 | Hexa + Lyra, Vesper, focus |

HP is de waarde op wave 1. De HP op wave *w* is HP × (1 + 0,22 × (w − 1)): op wave 30 dus 7,4 keer zo veel. Dat is de formule die al in `WaveConfig.GetHealthMultiplier` staat.

**Voorstel Obsidian Brute:** met 260 HP is hij maar 2,2 keer zo sterk als een Ember Fiend. Met Armor erbij is dat prima voor wave 3. Wil je dat hij als echte tank voelt, verhoog dan naar 450 HP. Die keuze maken we in de playtest van Fase 3.

### Modellen en uiterlijk

| Vijand | Uiterlijk | Model |
| --- | --- | --- |
| Ember Fiend | Klein, gebogen lava-wezen met gloeiende klauwen | Nog maken |
| Cinder Runner | Renner met kap, masker en wapperende cape | **Klaar** |
| Obsidian Brute | Stenen kolos met hamer en paarse runes | **Klaar** |
| Gloomwisp | Zwevende kwal van rook met een paarse kern | Nog maken |
| Prism Sentinel | Kristallen ridder met een zeshoekig schild van licht | Nog maken |
| Mossmender | Gecorrumpeerd boomwezen dat zichzelf met mos dichtnaait | Nog maken |
| Void Hatcher | Opgezwollen kristalcocon op poten | Nog maken |
| Riftstalker | Mager, vierpotig wezen dat flikkert | Nog maken |
| Hollow Shade | Halfdoorzichtige mantel zonder lichaam | Nog maken (shader-effect) |
| Runebound Colossus | Obsidian Brute, 1,6x zo groot, met veel meer runes | Variant van het bestaande model |

### Elite-affixen **\[v1.x\]**

Vanaf Hard kan iedere vijand een Elite worden: 3x HP, een gouden rand en één willekeurig affix. Voorbeelden: *Hasted* (+30% snelheid), *Warded* (schild van 50% HP), *Vampiric* (geneest vijanden in de buurt) en *Splitting* (splitst bij dood). Daarmee maken 10 vijandtypes tientallen combinaties.

### Regels voor wave-opbouw

- Elke nieuwe vijand verschijnt eerst alleen of in een kleine groep, met een korte uitleg-pop-up bij de eerste ontmoeting.
- Maximaal 2 "vragen" tegelijk tot wave 20. Daarna alles door elkaar.
- Om de 5 waves een "rustwave" met makkelijke vijanden en extra Essence, om te upgraden en opnieuw te plaatsen.
- Op het scherm staan maximaal 120 vijanden tegelijk (prestatiegrens). Endless wordt daarna moeilijker via HP, niet via aantallen.

## 10. De eerste 3 bosses

Iedere map in World 1 eindigt met een eigen boss op wave 30. Elke boss is een gevallen Warden en wordt na genoeg overwinningen een speelbare Guardian via Purification. Bosses hebben fases op vaste HP-percentages, een Realm Shift en een duidelijke waarschuwing (2 seconden vooraf) voor elke grote aanval.

### Moeilijkheidsgraden

| Graad | Boss-HP | Extra | Beloning |
| --- | --- | --- | --- |
| Normal | ×1,0 | – | ×1,0 |
| Hard | ×1,6 | Elke fase één extra aanval | ×1,5 |
| Nightmare | ×2,5 | Extra vierde fase en Elite-affixen | ×2,2 en een Nightmare-titel |

Boss-HP hieronder is voor solo op Normal. In co-op geldt de multiplayer-schaal uit hoofdstuk 14.

### Boss 1: Thornmaw, the Overgrowth (map 1, Lanternroot Glade)

De gecorrumpeerde Sylvaran. Een kruipende berg van zwarte doornen met een paars gloeiend hart. Leert spelers dat bosses fases hebben.

- **HP:** 25.000. **Snelheid:** 4. **Element:** Verdant (zwak tegen Flame).
- **Fase 1 (100-60%):** *Bramble Wall:* plaatst elke 15 s een doornmuur op een willekeurige Guardian. Die schiet 4 s niet. Spelers kunnen de muur weghalen door erop te tikken (5 tikken).
- **Fase 2 (60-25%):** *Seed Burst:* laat elke 8 s 4 Mossmenders achter. **Realm Shift:** een wortel breekt door de grond en het pad wordt 15% langer. Een voordeel, als beloning voor het bereiken van fase 2.
- **Fase 3 (onder 25%):** *Bloom of Ruin:* geneest 1% per seconde zolang hij niet brandt. Flame-Guardians zijn hier de sleutel.
- **Purification:** 1 / 2 / 3 Fragments per overwinning (Normal / Hard / Nightmare). 10 Fragments = **Sylvaran**.

### Boss 2: The Hollow Matriarch (map 2, Skyfall Ferry)

Een gigantische mot van rook en gebroken glas, de moeder van alle Gloomwisps. Een vliegende boss: wie geen anti-lucht heeft, verliest.

- **HP:** 40.000. **Snelheid:** 5. **Vliegend.** **Element:** Void (zwak tegen Radiant).
- **Fase 1 (100-65%):** *Dust Veil:* elke 12 s wordt ze 3 s Veiled. True Sight blijft dus belangrijk.
- **Fase 2 (65-30%):** *Brood Swarm:* spawnt elke 10 s 6 Gloomwisps. **Realm Shift:** de touwbruggen tussen de eilanden draaien. Twee plaatsingszones komen dichter bij het pad, twee verder weg.
- **Fase 3 (onder 30%):** *Moonless Night:* de map wordt donker. Range van alle Guardians −25%, behalve Radiant-Guardians, die gloeien en hun volle range houden.
- **Purification \[v1.x\]:** wordt **Lumora, de Lichtmot** (Legendary, Radiant, support). Lumora kan een van de twee extra Legendaries voor de lancering worden.

### Boss 3: The Corrupted Guardian (map 3, Shattered Sanctum)

Aldren, de Warden van de Isles. Een kolos van steen en kristal met een hamer, half overgenomen door paarse runes. Het bestaande Obsidian Brute-model is een sterke basis voor zijn stijl. Dit is het einde van het World 1-verhaal.

- **HP:** 60.000. **Snelheid:** 3,5. **Element:** Radiant gecorrumpeerd door Void.
- **Fase 1 (100-65%):** *Shard Volley:* elke 10 s raken 2 Guardians "gebarsten". Ze doen 4 s niets. Spelers kunnen ze 2 s eerder herstellen door erop te tikken.
- **Fase 2 (65-30%):** *Warden's Judgement:* slaat met zijn hamer op het pad en stunt alles binnen 10 studs 2 s. **Realm Shift:** het Sanctum breekt in twee. Een plaatsingszone zakt weg. Guardians op die zone gaan met 100% terugbetaling terug naar je hand. Een nieuwe brug maakt het pad 20% langer.
- **Fase 3 (onder 30%):** *Void Overload:* elke 20 s een schild van 15% van zijn max HP. Immuun voor slows onder 30%. Arcane-schade en Seraphine's Ultimate zijn de sleutel.
- **Na de overwinning:** Aldren wordt kort weer zichzelf en waarschuwt voor The First Voidborn. Cutscene: een enorme Rift opent naar Emberfall. Daarmee eindigt World 1.
- **Purification \[v1.x\]:** wordt **Aldren, Warden of the Isles** (Legendary, Radiant, crowd control en tank).

### Prototype: Thornmaw in een potje van 15 waves (15-12-2026)

Zolang een potje 15 waves heeft, is Thornmaw de finale van wave 15. Afgestemd met de simulatie:

| | GDD (30 waves) | Prototype (15 waves) |
| --- | --- | --- |
| HP | 25.000 | 900 × 2,4 (wave 15) = 2.160 |
| Snelheid | 4 | 3,5 |
| Fase 1 Doornmuur | elke 15 s, 4 s, wegtikken (5 tikken) | elke 12 s, 4 s. Wegtikken komt later |
| Fase 2 Zaadstorm | elke 8 s 4 Mossmenders, Realm Shift (pad 15% langer) | elke 9 s 2 Mossmenders. Realm Shift komt later |
| Fase 3 Bloei van Verderf | 1% per seconde | 0,5% per seconde |
| Purification | Fragments | komt later |

Slows en stuns werken half op de boss (`CrowdControlResist`). De Colossus zit niet meer in wave 15, zodat de boss de hoofdact is.

### Technische opzet

Bosses gebruiken een **fase-machine:** een configuratie per boss met fases, HP-drempels en een lijst aanvallen met cooldowns. Een nieuwe boss is daardoor vooral data, plus een paar nieuwe aanvallen. De server bepaalt alles. De client krijgt een signaal "aanval X start over 2 s op positie Y" en speelt dan de animatie en effecten af.

## 11. World 1: Verdant Isles en drie maps

Verdant Isles is een archipel van zwevende eilanden boven een eindeloze wolkenzee. Watervallen vallen van de randen in het niets. Ooit was dit de tuin van de Wardens. Nu kruipen paarse kristalbarsten door het gras en hangen er Rifts in de lucht.

### Visuele identiteit

| Element | Keuze |
| --- | --- |
| Kleuren | Jadegroen, warm goud, wit steen. Void: paars met cyaan randen. Indringers uit Emberfall: oranje gloed. |
| Vormen | Gefacetteerde rotsen, kristalpilaren, ruïnes met ronde bogen, grote lantaarnbomen |
| Licht | Gouden namiddag. Hoe verder in de wereld, hoe meer Void-paars in de lucht. |
| Geluid | Windbellen, harp, kristalklanken. Bij een Rift: een lage brom. |
| Signatuur-object | De Lanternroot: een boom met hangende kristallantaarns die doven als The Void dichtbij komt |

### De drie maps

|  | Map 1: Lanternroot Glade | Map 2: Skyfall Ferry | Map 3: Shattered Sanctum |
| --- | --- | --- | --- |
| Rol | Tutorial en eerste overwinning | Leert lucht en gesplitste paden | Eindexamen van World 1 |
| Pad | Eén lang kronkelend pad, ongeveer 420 studs | Twee ingangen die halverwege samenkomen | Kort pad (300 studs) met 2 Rift-portalen |
| Plaatsingsruimte | Veel, ruim | Gemiddeld, verdeeld over eilanden | Weinig, zorgvuldig kiezen |
| Realm Nodes | 3 | 4 | 5 |
| Realm Shift (wave 15) | Een houten brug stort in. Het pad maakt een omweg (+12%). Twee plaatsingsplekken verdwijnen. | De eilanden drijven: de ene ingang sluit, een nieuwe opent aan de andere kant | Een vloer breekt open. Het pad loopt nu over twee niveaus. |
| Nieuwe vijanden | Ember Fiend, Cinder Runner, Obsidian Brute, Mossmender | Gloomwisp, Prism Sentinel, Void Hatcher | Riftstalker, Hollow Shade, Runebound Colossus |
| Boss | Thornmaw | The Hollow Matriarch | The Corrupted Guardian |
| Ontgrendelen | Direct | Map 1 Normal gewonnen | Map 2 Normal gewonnen |
| Eerste clear | 500 Gems, Thornling-skin "Lantern" | 500 Gems, Shardwing Scout | 800 Gems, titel "Isle Warden" |

### Realm Nodes in World 1

| Node | Effect | Komt voor op |
| --- | --- | --- |
| Crystal Spire | +15% range voor de Guardian op deze plek | Alle maps |
| Lumen Well | +20 Essence per wave voor de eigenaar | Map 1 en 3 |
| High Ground | Raakt ook vliegende vijanden, ook als de Guardian dat normaal niet kan | Map 2 |
| Void Scar | Kan niet bebouwd worden. Vijanden die hier lopen, worden 15% sneller. Een Radiant-Guardian binnen 8 studs "reinigt" de Scar. | Map 3 |

Nodes zijn gemarkeerd met een glinsterende cirkel. Er past maar één Guardian op.

### Bouwregels voor maps

- Het pad bestaat uit genummerde Waypoints, net als nu in de map Workspace > Waypoints. Per map en per Realm Shift-toestand is er een eigen set Waypoints.
- Plaatsingszones zijn onzichtbare Parts met de naam "PlacementZone". Alleen daarop mag je bouwen. Dat maakt de controle op de server eenvoudig en veilig.
- Maps worden in ServerStorage bewaard en bij de start van een potje gekopieerd naar Workspace.
- Maximaal ongeveer 5.000 parts per map, voor mobiele spelers.
- Iedere map en de lobby hebben rondom een onzichtbare muur van 200 studs hoog (`MapConfig.Boundary`). Komt een speler toch buiten het veld of valt hij eronder, dan zet de server hem binnen een halve seconde terug op de startplek.

### Later in de wereld **\[v1.x\]**

- **Geheime map:** *The Drowned Garden*, ontgrendeld door op alle 3 maps alle Lumen Wells te bezetten. Bevat een verborgen Epic Guardian.
- **Challenge-varianten:** dezelfde maps met speciale regels, zie hoofdstuk 13.

## 12. De economie

Vijf valuta's, elk met één duidelijk doel. Alle gameplay is bereikbaar zonder Robux. Robux koopt uiterlijk, gemak zonder kracht en steun aan de game.

### Valuta's

| Valuta | Doel | Bronnen | Uitgaven | Verhandelbaar |
| --- | --- | --- | --- | --- |
| **Coins** | Basisprogressie | Potjes, quests, verkoop van Shards | Levels, evolutie, talent-reset, trade-kosten | Nee |
| **Gems** | Summoning en speciale unlocks | Quests, eerste clears, Codex, achievements, events | Summons, extra Trial-pogingen, inventaris-uitbreiding (ook te koop met Robux) | Nee |
| **Essence** | Alleen tijdens het potje | Kills, wave-bonus, farm-Guardians | Plaatsen en upgraden | Verdwijnt na het potje |
| **Shards** | Evolutie en crafting | Potjes (per element), duplicates, bosses | Awakening, Ascension, Shard Fusion | Nee |
| **Void Tokens** | Endgame | Nightmare-bosses, Endless vanaf wave 40 | Ascension, endgame-cosmetica, later Transcendent | Nee |

Shards bestaan in twee soorten: **Element Shards** (zes kleuren) en zeldzame **Prism Shards** (van bosses op Hard en Nightmare). Alleen Guardians zelf kunnen getraded worden, geen valuta. Dat maakt het lastig om valuta voor echt geld door te verkopen.

**Gebouwd (15-12-2026).** De vijf valuta's van het profiel (besluit eigenaar): Coins, Gems, Shards, Prism Shards en Event Tokens (per event). Ze staan in `EconomyConfig`, met startwaarde en maximum. Element Shards en Void Tokens uit de tabel hierboven vallen voorlopig onder Shards en Prism Shards. Essence blijft geld in het potje.

### Verdientempo (actieve speler, World 1 Normal)

| Valuta | Per gewonnen potje | Per dag bij ongeveer 1 uur spelen |
| --- | --- | --- |
| Coins | 300-400 | 1.200-1.500 |
| Gems | 25-40 | 300-400 (inclusief dagelijkse quests van 150) |
| Element Shards | 8-15 | 30-50 |
| Prism Shards | 0 / 1 / 3 (Normal / Hard / Nightmare) | 0-6 |
| Void Tokens | Alleen Nightmare en Endless 40+ | 0-15 |

Dat betekent:

- **6 tot 8 summons per dag.** Gemiddeld een Legendary per 5-7 dagen.
- **Eerste Awakening** van een Common: na 1-2 dagen.
- **Eerste Ascension:** na 3-5 weken.
- **Gekozen Mythic via 300 Rift Sparks:** na ongeveer 6-7 weken.

### Inflatie tegengaan

- Kosten van levels en evolutie groeien sneller dan het verdientempo. Late progressie blijft dus waardevol.
- Trading kost Coins: 5% van de geschatte waarde, minimaal 100.
- Wekelijkse limiet op Gems uit Endless, zodat farmen niet de enige optie wordt.
- Alle bronnen en uitgaven worden gelogd (hoofdstuk 16). Zo zien we het als iets uit balans raakt.

### Verdienmodel (Robux)

Regel: **Robux koopt uiterlijk, gemak, steun aan de game en Gems.** Geen Essence, geen XP-boosts en geen Guardians direct.

| Product | Wat je krijgt | Prijs (indicatie) | Label |
| --- | --- | --- | --- |
| Gem-pakketten (developer products) | Gems voor summons. Alleen zichtbaar waar betaalde willekeurige items zijn toegestaan. | Prijzen volgen in Fase 10 | MVP |
| VIP (gamepass) | Gouden naam, VIP-lounge in de lobby, exclusieve emote, +2 loadout-presets, 1 extra quest-wissel per dag | 399 R$ | MVP |
| Guardian-skins | Volledig nieuw uiterlijk, eigen effecten en geluid | 149-499 R$ | v1.x |
| Lobby-effecten | Trails, aura's, voetstappen, binnenkomst-effect | 99-299 R$ | v1.x |
| Emotes | Animaties in de lobby en na een overwinning | 49-99 R$ | v1.x |
| Realm Pass (per seizoen) | Premium-track met cosmetica. De gratis track geeft Gems en Shards. | 499 R$ | v1.x |
| Extra loadout-presets | Sla meer teams op | 99 R$ per preset | MVP |
| Private server | Eigen server met vrienden | 100 R$ per maand | MVP |
| Event-cosmetica | Tijdelijke skins en effecten | 99-399 R$ | Later |

Gratis spelers krijgen ook skins: via Mastery, events, de gratis Realm Pass-track en Codex-mijlpalen. Betalende spelers moeten opvallen, maar niet winnen.

## 13. De eerste tien uur gameplay

De eerste 10 minuten bepalen of een speler blijft. De eerste 10 uur bepalen of hij terugkomt. Elk uur introduceert één nieuw systeem en geeft één grote beloning.

### Tijdlijn

| Tijd | Wat de speler doet | Nieuw systeem | Grote beloning |
| --- | --- | --- | --- |
| 0:00-0:03 | Intro-cutscene van 30 s (overslaan mag). Spawnt direct in een tutorial-gevecht op Lanternroot Glade, wave 1-5. | Plaatsen, upgraden | Gevoel van "ik kan dit" |
| 0:03-0:10 | Tutorial eindigt met een mini-Realm Shift en een Ultimate van een geleende Kael. Daarna de lobby. | Shatter Meter, Realm Shift | Kael zien: "die wil ik" |
| 0:10-0:20 | Eerste summon in de Portal. De tutorial geeft 450 Gems: genoeg voor een 10x-summon met Epic-garantie. | Summoning | Een Epic Guardian |
| 0:20-1:00 | Lanternroot Glade op Normal, 30 waves, tegen Thornmaw | Volledig potje, boss | Eerste clear: 500 Gems |
| 1:00-2:00 | Daily quests, eerste Guardian naar level 10, Codex bekijken | Quests, levels, Codex | 5 Guardians: 300 Gems |
| 2:00-3:00 | Skyfall Ferry. Leert lucht en de eerste Resonance Link (Packbond of Thermal Shock). | Resonance Links | Shardwing Scout gratis |
| 3:00-4:00 | Eerste co-op potje. De game nodigt actief uit via "Join een team" in de Portal Room. | Co-op | Co-op-titel, extra Coins |
| 4:00-5:00 | Eerste Awakening Trial (bijvoorbeeld Frostpup naar Rimehound) | Evolutie | Eerste Awakened Guardian |
| 5:00-6:30 | Shattered Sanctum, verliezen en opnieuw proberen. Map 1 op Hard voor Purification. | Moeilijkheid, Purification | Fragments voor Sylvaran |
| 6:30-8:00 | Corrupted Guardian verslaan. World 1 cutscene. | Verhaal | 800 Gems, titel, teaser World 2 |
| 8:00-9:00 | Endless Mode ontgrendeld. Eerste plek op het vriendenklassement. | Endless, leaderboards | Wekelijkse ranglijstbeloning |
| 9:00-10:00 | Sylvaran gepurificeerd (Thornmaw 10x op Normal of 4x op Hard). Eerste trade. | Purification, trading | Eerste gratis Legendary |

### Spelmodi

| Modus | Beschrijving | Label |
| --- | --- | --- |
| Story | Maps per wereld, met verhaal en eerste-clear-beloningen | MVP |
| Endless | Zo lang mogelijk overleven op een gekozen map. Na wave 30 elke 5 waves een boss, elke 10 waves een Realm Shift. | MVP |
| Co-op | Story en Endless met 2-4 spelers | MVP |
| Boss Rush | Alleen de boss, met 3.000 start-Essence, zo snel mogelijk | v1.x |
| Challenge | Wekelijks wisselende regels. Voorbeelden: "Alleen Commons", "Elke 3 waves een Realm Shift", "Geen upgrades boven 2". | v1.x |
| Ranked | Seizoensklassement op Endless en Challenge, met genormaliseerde levels (iedereen level 40) | Later |

### Wat de speler daarna motiveert

- **Week 1-2:** Legendary halen, eerste Ascension, Nightmare-moeilijkheid.
- **Maand 1-3:** World 2 (Emberfall), events, Mastery 10, de gekozen Mythic via Rift Sparks.
- **Lange termijn:** volledige Codex, Prismatic-varianten, seizoenen, clan-ranglijsten, Fusion en Transcendent.

## 14. Multiplayer

Co-op met maximaal 4 spelers is de kern. Ieder speler heeft een eigen Essence, eigen Guardians en eigen upgrades. De Shatter Meter, de levens van de basis, de Realm Nodes en de Resonance Links zijn gedeeld. Zo speelt iedereen zijn eigen stijl, maar win je alleen samen.

### Hoe een co-op-potje werkt

- **Essence:** de wave-bonus krijgt iedereen volledig. Kill-Essence wordt gedeeld door het aantal spelers, maal 1,25. Wie minder kills maakt, loopt dus niet achter.
- **Plaatsingslimiet:** 12 Guardians per speler (solo 20).
- **Shatter Meter:** gedeeld. Elke speler mag zijn eigen Ultimate gebruiken zodra de meter vol is. Iedere Ultimate kost 100%. Twee Ultimates binnen 3 s = Convergence **\[v1.x\]**.
- **Realm Nodes:** wie het eerst bouwt, heeft hem. Een ping-systeem ("Ik wil deze Node") helpt overleggen zonder chat.
- **Snelheid en vroeg starten:** meerderheid van stemmen.
- **Iemand vertrekt:** zijn Guardians blijven 60 s staan en worden daarna verkocht. De Essence gaat verdeeld naar de overige spelers.

### Moeilijkheid schalen met aantal spelers

Meer spelers betekent meer Guardians. De vijanden krijgen meer HP, niet meer exemplaren, omdat meer vijanden de server en mobiele spelers zwaarder belast.

| Spelers | HP vijanden | HP bosses | Beloningen |
| --- | --- | --- | --- |
| 1 | ×1,0 | ×1,0 | ×1,0 |
| 2 | ×1,7 | ×1,8 | ×1,1 |
| 3 | ×2,3 | ×2,5 | ×1,15 |
| 4 | ×2,9 | ×3,2 | ×1,2 |

Co-op geeft iets meer beloning, zodat samen spelen de voordeligste keuze is. Deze multipliers testen we in Fase 6 met echte groepen.

### Party-systeem en vrienden uitnodigen

- In de lobby maak je een party (max 4). De leider kiest de map. Iedereen zet zich op "Klaar".
- Vrienden uitnodigen via de Roblox-uitnodiging en via een lijst "Vrienden online in Shattered Realms".
- Spelers zonder party kunnen een **Rift Gate** in de Portal Room instappen: een platform dat na 20 s, of als het vol is, met iedereen erop vertrekt. Snelle matchmaking zonder menu's.

### Trading **\[MVP, eenvoudig\]**

Trading is waar scams en duplicatie-bugs gebeuren. Daarom bouwen we het zeer voorzichtig.

1. Alleen in de Trading Plaza in de lobby, tussen twee spelers in dezelfde server.
2. Eisen: account ouder dan 3 dagen, speler-level 15, maximaal 20 trades per dag.
3. Elke speler legt maximaal 4 Guardians in het venster. Niet verhandelbaar: starter-Guardians, Purification-Guardians, Mythics in de eerste 7 dagen na het krijgen.
4. **Elke wijziging zet beide "Accepteren" terug op nee.**
5. Beide accepteren, dan volgt een **bevestigingsscherm** met een duidelijk overzicht: rarity, level, Prismatic ja of nee en een waarschuwing bij een grote waardeverschil.
6. Beide bevestigen, dan wacht de server nog 5 s. Annuleren kan dan nog.
7. De server controleert opnieuw of beide spelers alles nog hebben, voert de ruil in één stap uit en slaat beide profielen direct op.
8. Elke trade krijgt een uniek ID en komt in een log. Zo kunnen we bij problemen terugkijken.

Geen valuta en geen Robux in trades. Dat maakt de belangrijkste scams onmogelijk.

### Overige sociale systemen

| Systeem | Wat het is | Label |
| --- | --- | --- |
| Spelersprofiel | Level, favoriete Guardian, beste Endless-wave, Codex-percentage, titels | MVP |
| Leaderboards | Endless per map, totaal aantal Guardians, wekelijkse reset | MVP |
| Clans | Tot 30 leden, clan-banner, wekelijkse clan-quest, clan-ranglijst | v1.x |
| Events | Tijdelijke maps, event-Guardians, gezamenlijke doelen ("de server verslaat 1 miljoen vijanden") | v1.x |
| Competities | Seizoensklassement (Ranked), clan-toernooien | Later |

## 15. UI/UX-structuur

De UI wordt eerst voor een telefoon in landscape ontworpen en daarna opgeschaald naar pc. Elke knop is minstens 44 × 44 pixels. Belangrijke informatie staat nooit alleen in een kleur: elementen hebben ook een eigen icoonvorm.

### Lobby: de fysieke ruimtes

De lobby is een zwevend eiland, **Prism Haven**: het laatste veilige stuk van de oude Heartshard. Spelers lopen rond, en elke ruimte opent ook een menu.

| Ruimte | Functie | Label |
| --- | --- | --- |
| Portal Room | Map kiezen, party maken, Rift Gates voor snelle co-op | MVP |
| Summoning Portal | Summonen, kansen, pity-teller, geschiedenis | MVP |
| Collection Room | Codex, eigen Guardians bekijken, loadouts. Mastery-10-standbeelden. | MVP |
| Evolution Chamber | Levels, Awakening, Ascension, talenten, Shard Fusion | MVP |
| Daily Quest Board | Dagelijkse en wekelijkse quests | MVP |
| Training Grounds | Guardians gratis testen op een oefendoel met DPS-meter | MVP (eenvoudig) |
| Trading Plaza | Trades, met tafels waar je samen aan gaat staan | MVP (eenvoudig) |
| Leaderboard Hall | Grote borden met ranglijsten, top-3 als standbeeld | v1.x |

Het midden van de lobby is de Heartshard: een groot gebroken kristal dat bij elke nieuwe wereld een stukje herstelt. Zo zien spelers de voortgang van het verhaal terug in de lobby.

**Gebouwd (prototype, 15-12-2026).** Het eiland heeft straal 60. De indeling (`MapService`, bouwstenen in `LobbyKit`):

| Plek | Wat er staat | Werking |
| --- | --- | --- |
| Midden | Plein met zwevend Hartkristal, draaiende scherven, lantaarns | Sfeer; paden naar alle plekken |
| Zuid | Spawn, welkomstboog "PRISM HAVEN", wegwijzer | Startplek |
| West | Guardian-bibliotheek: toren, zwevende boeken, standbeelden | Teamzuil opent "Jouw Guardians" (eerste vorm van de Collection Room) |
| Oost | Kristalwerkplaats: hal, kisten, 2 oproepmachines | Opent de kistenwinkel (eerste vorm van de Summoning Portal) |
| Noord | Verdant-poort om de wachttegel; 4 kleine poorten "Binnenkort" | Portal Room: op de tegel staan = aftellen naar de map |
| Zuidwest | Upgrade-schrijn | Opent het Team-scherm bij een Guardian die kan levelen (eerste vorm van de Evolution Chamber) |
| Noordoost | 3 ranglijstborden + "Mijn scores" | Eerste vorm van de Leaderboard Hall |

Een gesloten wereld zet je open met `Unlocked = true` en een `Map` in `MapConfig.Worlds`; de grote poort verschijnt dan vanzelf.

### HUD tijdens het potje

| Plek op het scherm | Inhoud |
| --- | --- |
| Boven midden | Wave-nummer, timer tot volgende wave, knop "Call wave early" |
| Boven links | Levens van de basis, Essence |
| Boven rechts | Snelheid 1x/2x, instellingen, co-op-spelers met hun Essence |
| Onder midden | Hotbar met 5 Guardian-kaarten: icoon, kosten, aantal geplaatst en limiet |
| Rechts | Shatter Meter (verticaal) en de knop voor de Ultimate |
| Paneel bij een Guardian | Upgrade, pad A of B, targeting, verkopen, Links-overzicht |
| Midden (tijdelijk) | Waarschuwingen: nieuwe vijand, Realm Shift, boss-aanval |

### Plaatsen op mobiel

1. Tik op een kaart in de hotbar.
2. Een doorschijnende Guardian volgt je vinger. Groen = mag, rood = mag niet. De range-cirkel en mogelijke Links zijn zichtbaar.
3. Laat los om te plaatsen, of tik op het kruisje om te annuleren.
4. Op pc: klikken en de toetsen 1-5 voor de kaarten.

### Schermen en menu's

| Scherm | Belangrijkste inhoud |
| --- | --- |
| Hoofdmenu | Spelen, Collectie, Summon, Quests, Winkel, Instellingen |
| Collectie | Raster met filters (rarity, element, rol), Guardian-detail met 3D-model, stats, Links, evolutiepad |
| Loadout | 5 slots, presets, Realm Bonds die actief worden |
| Summon | Banner, kansen, pity, 1x en 10x, animatie (overslaan na de eerste keer) |
| Resultaat | Overwinning of verlies, beloningen, MVP-statistieken, opnieuw of volgende |
| Winkel | Alleen cosmetica, VIP en Realm Pass, met duidelijke prijzen |
| Instellingen | Grafische kwaliteit, geluid, schaduwen uit, effecten minder, taal |

### Camera (besluit eigenaar 15-12-2026)

De game is **altijd 3D**. Je speelt met de gewone Roblox-camera achter je eigen poppetje, ook tijdens een potje. Er komt **geen bovenaanzicht** en geen vaste camera van bovenaf. Alle UI (HUD, kaarten, panelen) ligt over het 3D-beeld heen. Informatie boven vijanden en Guardians (levensbalk, schadegetallen) staat als zwevend label in de 3D-wereld.

### Stijl van de UI

Besluit eigenaar 15-12-2026: de UI moet "gelikt" ogen, op het niveau van de populaire Tower Defense-games op Roblox, maar met een eigen uiterlijk. Alle stijlregels staan op één plek: `StarterPlayerScripts > UI > UITheme`.

- Panelen van donker glas: paars verloop van boven naar beneden, een gouden rand van 3 px en ronde hoeken.
- Dikke, ronde knoppen met een verloop (boven licht, onder donker) en een donkere rand. Ze veren bij aanraken en indrukken. Kleuren met een vaste betekenis: groen = doen/kopen, goud = Coins, rood = verkopen of gevaar, grijs = kan nu niet.
- Titels en grote getallen in Fredoka One met een donkere rand. Gewone tekst in Gotham.
- Iconen zijn kristallen (een gedraaid vierkantje met verloop): rood = levens, paars = Essence, goud = Coins. Dit past bij "Gebroken glas en licht" en heeft geen plaatjes uit de Creator Store nodig.
- Getallen lopen op als ze veranderen. Panelen ploppen open. Animaties duren maximaal 0,3 s, behalve het openen van een kist (ongeveer 1 s schudden, dan onthullen).
- Kaarten tonen het 3D-model van de Guardian (ViewportFrame), met rand en verloop in de rarity-kleur.
- Feedback in de wereld: levensbalk boven iedere vijand (groen, geel, rood; lichtblauw voor een schild), zwevende schadegetallen, glasscherven bij een kill, een ring en vonken bij plaatsen en upgraden.
- Rarity-kleuren altijd hetzelfde (zie hoofdstuk 6).
- Nederlands en Engels vanaf de MVP, via Roblox-vertaling (Localization).
- Geluid (prototype): alle plekken staan in `SoundConfig` (muziek voor lobby, gevecht, boss, winst en verlies; effecten per aanvalssoort, kill, basis geraakt, wave, plaatsen, upgraden, level-up, kist, boss-aanvallen, klik). De SoundController speelt ze af, met een knop om muziek of alles uit te zetten. Geluiden kies je zelf in de Creator Store (Toolbox > Audio); een lege plek blijft stil.
- Nog niet gedaan: echte modellen in plaats van blokmodellen.

## 16. Technische architectuur

De server beslist alles: schade, Essence, plaatsing, summons en opslag. De client toont alleen wat de server zegt en stuurt verzoeken ("ik wil hier Thornling plaatsen"). Elk systeem is een eigen ModuleScript met één taak.

### Places

| Place | Inhoud |
| --- | --- |
| Lobby (startplace) | Prism Haven, collectie, summoning, trading, party's |
| Match | Eén place voor alle maps. De gekozen map, moeilijkheid en party komen mee via TeleportService. |

In de MVP mag alles eerst in één place, zolang lobby en match gescheiden services zijn. Splitsen doen we in Fase 6.

### Mappenstructuur in Roblox Studio

```
ReplicatedStorage
  Modules
    WaveConfig          (bestaat al)
    GuardianConfig
    EnemyConfig
    RarityConfig
    Constants
    Util
      Signal
      Trove
  EnemyTemplates        (bestaat al: modellen)
  GuardianTemplates
  Remotes               (wordt door de server gemaakt)

ServerScriptService
  Main                  (Script: start alle services)
  Services
    DataService
    EconomyService
    InventoryService
    SummonService
    MatchService
    WaveService         (wordt de huidige WaveManager)
    EnemyService
    GuardianService     (plaatsen, upgraden, verkopen)
    CombatService
    BossService
    PartyService
    TradeService
    QuestService
  Packages
    ProfileStore

StarterPlayer > StarterPlayerScripts
  ClientMain            (LocalScript)
  Controllers
    UIController
    PlacementController
    EnemyRenderController
    VFXController
    InputController

StarterGui
  (alleen ScreenGuis, zonder logica)

ServerStorage
  Maps
  BossArenas
```

Deze structuur staat ook in de repository onder `Roblox/`.

### Vijanden: van Humanoids naar data

De huidige WaveManager laat vijanden lopen met Humanoid:MoveTo. Voor een prototype is dat prima. Voor 100+ vijanden in co-op op mobiel is het te zwaar. Het doel voor Fase 3:

1. De server houdt per vijand alleen getallen bij: type, HP, afstand langs het pad en snelheid.
2. Elke 0,1 s berekent de server de nieuwe afstand. De positie volgt uit de Waypoints.
3. De server stuurt 10x per seconde een compact pakket (id + afstand) via een UnreliableRemoteEvent. Spawn en dood gaan via een gewone RemoteEvent.
4. De client plaatst en animeert de modellen zelf en schuift ze vloeiend tussen updates.
5. Projectielen zijn alleen visueel op de client. De server rekent schade direct uit.

Resultaat: honderden vijanden zonder physics op de server, en exploiters kunnen vijanden niet verplaatsen.

### Review van de bestaande code

| Bestand | Bevinding | Ernst | Wanneer oplossen |
| --- | --- | --- | --- |
| WaveConfig | Goed opgezet: data los van logica, scaling-formule apart. Behouden. | – | – |
| WaveManager | Humanoid:MoveTo stopt na 8 seconden als het doel niet bereikt is. Bij een lange rechte lijn (meer dan 64 studs bij snelheid 8) gaat een Brute dan alvast naar het volgende waypoint en snijdt bochten af. | Middel | Begin Fase 3 |
| WaveManager | De netwerk-eigendom van vijanden staat niet op de server. Een exploiter dicht bij een vijand kan hem dan verplaatsen. Oplossing: SetNetworkOwner(nil) op de root part. | Hoog | Begin Fase 3 |
| WaveManager | Een vijand die het einde haalt, verdwijnt zonder schade aan de basis te doen. BaseDamage wordt nog niet gebruikt. | Middel | Fase 3 (levens toevoegen) |
| WaveManager | Waves 1-5 starten vast vanuit het script. Later bepaalt de MatchService wanneer een potje begint. | Laag | Fase 3 |

We vervangen niets dat werkt zonder eerst een getest alternatief te hebben. Eerst lossen we de twee kleine problemen op. Daarna bouwen we EnemyService ernaast en schakelen pas over als die beter werkt.

### Data en opslag

- **ProfileStore** (open-source module) voor spelersdata: sessie-locking voorkomt dat twee servers tegelijk hetzelfde profiel schrijven, wat duplicatie bij trades tegengaat.
- Autosave elke 60 s en direct na summons, trades en aankopen.
- Het profiel heeft een versienummer. Bij een nieuwe versie past een migratiefunctie oude profielen aan.
- Aankopen: ProcessReceipt slaat het PurchaseId op in het profiel, zodat niemand twee keer iets krijgt.
- Leaderboards via OrderedDataStore, met een sleutel per week.

**Gebouwd (Fase A stap 1, 15-12-2026).** In plaats van de open-source ProfileStore is de bestaande `DataService` uitgebreid, zodat er één datasysteem blijft:

- Een sessie-lock in het profiel zelf (UpdateAsync, `ProfileConfig.Session`).
- Profielversies met omzetstappen (`ProfileMigrations`) en een backup van het oude profiel.
- Valuta's en een transactielogboek. De getallen staan in `EconomyConfig` (zie hoofdstuk 12).

Voorbeeld van het profiel:

```
{
  Version = 1,
  Coins = 0, Gems = 450, VoidTokens = 0,
  Shards = { Flame = 0, Frost = 0, Verdant = 0, Storm = 0, Radiant = 0, Void = 0, Prism = 0 },
  Guardians = { [uniekId] = { Id = "Thornling", Level = 1, Stage = "Base", Stars = 0, Prismatic = false, MasteryXP = 0, Talents = {} } },
  Loadouts = { { uniekId1, uniekId2, ... } },
  Pity = { Standard = { SinceLegendary = 0, Sparks = 0 } },
  Progress = { ClearedMaps = {}, PurificationFragments = {} },
  Quests = {}, Purchases = {}, Settings = {},
}
```

### Beveiliging

- Elke RemoteEvent heeft een validatiefunctie die types controleert (geen NaN, geen oneindige getallen, strings maximaal 50 tekens).
- **Rate limits:** maximaal 10 plaatsingen per seconde, 2 summons per seconde, 1 trade-actie per 0,5 s.
- **Plaatsing:** de server controleert of de Guardian in je loadout zit, of je genoeg Essence hebt, of de plek op een PlacementZone ligt, niet op het pad, niet te dicht bij een andere Guardian en of de limiet nog niet bereikt is.
- **Summons:** de server trekt met Random.new(), slaat de uitkomst eerst op en laat daarna de animatie zien.
- Geen RemoteFunctions van server naar client (een client kan dan de server laten wachten).
- Admin-commando's alleen voor een vaste lijst UserIds.

### Prestaties en mobiel

- Doel: 60 fps op een middenklasse telefoon met 120 vijanden en 40 Guardians.
- Instelling "Minder effecten": minder deeltjes, geen schaduwen.
- Vijandmodellen: maximaal 2.000 driehoeken, in drie detailniveaus.
- Effecten uit een vaste pool hergebruiken in plaats van steeds nieuwe maken.

### Foutafhandeling

- Elke service start in een pcall. Als één service faalt, logt Main dit duidelijk en draaien de andere door.
- DataStore-fouten: drie nieuwe pogingen met oplopende wachttijd. Lukt laden niet, dan krijgt de speler een melding en wordt hij niet met een leeg profiel in het spel gezet.
- Een eigen Logger-module met niveaus (Info, Warn, Error) en een prefix per service, zoals "\[WaveManager\]" nu al.

### Werkwijze met de repository

In het begin kopiëren we scripts met de hand tussen Studio en de map `Roblox/` in de repository. Zodra het project groeit, raad ik **Rojo** aan: dat synchroniseert de bestanden automatisch met Studio. Dat voeren we in als jij er klaar voor bent, niet eerder.

## 17. Realistische ontwikkelplanning

Bij 10-15 uur per week is een closed alpha met vrienden haalbaar rond week 26 en een publieke lancering rond week 34, ongeveer 8 maanden. De grootste onzekerheid is niet de code, maar de 3D-modellen: 15 Guardians in 3 stadia, 10 vijanden, 3 bosses en 3 maps.

*Het roadmap-diagram met weken per fase staat in [Development/Roadmap.md](../Development/Roadmap.md).*

Elke mijlpaal is een harde poort: pas als die criteria gehaald zijn, beginnen we aan de volgende fase.

### Wat iedere fase oplevert

| Fase | Oplevering | Klaar als |
| --- | --- | --- |
| 1 Game Design Document | Dit document | Jij keurt de kernkeuzes goed |
| 2 Technische architectuur | Mappenstructuur, Main-script, services-loader, configuratiemodules, Remotes met validatie | Studio start zonder fouten en elke service meldt zich in de Output |
| 3 Basis Tower Defense | Bestaande WaveManager verbeterd, daarna EnemyService, plaatsen, upgraden, verkopen, combat, levens, Essence, 30 waves op map 1 | Solo een volledig potje zonder fouten, met 4 Guardians en 4 vijandtypes |
| 4 Collectie en inventory | ProfileStore, inventaris, loadouts, summoning met pity, Codex | Data blijft bewaard na opnieuw joinen; 1.000 test-summons kloppen met de kansen |
| 5 Upgrades en evolutie | Levels, Awakening, Ascension, pad A/B, Resonance Links | Een Guardian kan van level 1 naar Ascended |
| 6 Multiplayer en co-op | Party's, teleport naar match-place, co-op-schaal, gedeelde Shatter Meter | 4 spelers spelen een potje zonder desync |
| 7 Maps, vijanden, bosses | Map 2 en 3, alle 10 vijanden, 3 bosses met fases, Realm Shifts | Alle drie de maps zijn op Normal te winnen met de startset plus een paar summons |
| 8 Lobby, UI, afwerking | Prism Haven, alle menu's, mobiele bediening, geluid, effecten | Een nieuwe tester begrijpt de game zonder uitleg van ons |
| 9 Quests, trading, events | Daily en weekly quests, veilige trading, Endless-leaderboards, 2 extra Legendaries (Lumora, Aldren) | Trading doorstaat een test met opzettelijke scam-pogingen |
| 10 Testen en lancering | Prestaties op telefoons, balans uit test-data, Robux-producten, iconen en thumbnails | 60 fps op een middenklasse telefoon; geen kritieke bugs open |

### Wat we bewust uitstellen

- **v1.x (maand 1-3 na lancering):** Convergence, Elite-affixen, Boss Rush, Challenge Mode, clans, events, rate-up-banners, skins, Realm Pass, Purification van boss 2 en 3, World 2 Emberfall.
- **Later:** Ranked, Fusion, Celestial en Transcendent, World 3-5, clan-toernooien.

### Grootste risico's

| Risico | Gevolg | Aanpak |
| --- | --- | --- |
| 3D-modellen kosten meer tijd dan gepland | Alpha schuift op | Starten met eenvoudige placeholders; modellen parallel laten maken |
| Balans klopt niet | Te makkelijk of te moeilijk | Alle getallen in configuratie; een simpele DPS-simulatie in Fase 3 |
| Data-verlies of duplicatie | Vertrouwen van spelers weg | ProfileStore, trade-log en testen met twee accounts voor iedere trade-release |
| Scope groeit | Nooit klaar | Alles buiten de MVP-lijst gaat naar v1.x, zonder uitzondering |

### Volgende stap

Zodra je dit document goedkeurt, starten we Fase 2: de mappenstructuur in Studio, het Main-script en de eerste twee kleine verbeteringen aan je WaveManager. Steeds één script tegelijk, met een test per stap.
