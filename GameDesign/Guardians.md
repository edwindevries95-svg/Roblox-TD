# Guardians

Uittreksel uit het [Game Design Document](GameDesignDocument.md). Bij verschillen is het volledige document leidend.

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

### Na de eerste 15 toegevoegd

**Grimspore** (Epic, Verdant/Void, gifplas): een sporen-alchemist met een paddenstoelhoed, snavelmasker, zeis, lantaarn en een kan vol gif. Ontwerp van de eigenaar (15-12-2026).

- Gooit iedere 2 seconden een sporenfles (range 20). Die doet geen inslagschade. Waar hij landt, blijft 4 seconden een **gifplas** liggen (straal 5): 16 schade per seconde voor iedereen erin. Plassen stapelen.
- Gif is geen vuur: Mossmenders genezen gewoon. Sterk tegen groepen en vijanden die stilstaan (stun van Brakka, slow), zwak tegen snelle vijanden.
- Pad A *Giftige nevel:* plas +1,5 straal en +30% schade; upgrade 4: plas duurt 2 s langer, +20% schade.
- Pad B *Sporenregen:* 2 flessen tegelijk; upgrade 4: +30% schade en sneller gooien.
- Prijs 700 Essence, zoals Ignar. In de balanssimulatie ongeveer even sterk per Essence als Ignar.
- Gebruikt `AOE = { Type = "Persistent" }` uit het AOE-systeem.

## 7. Evolution en progressie

Iedere Guardian groeit in drie stadia: **Base (level 1-20), Awakened (21-40) en Ascended (41-60)**. Elk stadium voelt als een nieuw personage: ander model, nieuwe effecten en een sterkere ability. Daarnaast zijn er Mastery, talenten, Prismatic-varianten en de Codex.

### Levels

- Elk level geeft +1,2% schade en +1,2% effect van abilities. Level 60 is dus +70,8%.
- **XP:** alle 5 Guardians in je loadout krijgen XP na een potje. Guardians die je echt plaatste krijgen 50% extra.
- **Coins per level:** 25 × het nieuwe level. Level 1 naar 20 kost samen ongeveer 5.200 Coins.
- **Tomes:** XP-items uit quests en boss-drops, om Guardians te levelen die je weinig gebruikt.
- **Level-cap:** op level 20 en 40 stopt een Guardian tot je hem evolueert.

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
