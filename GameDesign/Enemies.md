# Vijanden en bosses

Uittreksel uit het [Game Design Document](GameDesignDocument.md). Bij verschillen is het volledige document leidend.

## 9. De eerste 10 vijanden

Iedere vijand stelt de speler één vraag, en iedere vraag heeft minstens twee antwoorden uit de 15 Guardians. De drie bestaande types uit `WaveConfig` (Ember Fiend, Cinder Runner, Obsidian Brute) zijn de basis. Hun schaal is het anker voor de rest: snelheid in studs per seconde (WalkSpeed) en een HP-multiplier van +22% per wave.

**Verhaal:** de eerste Rifts openden in Emberfall. Daarom komen de eerste indringers in Verdant Isles van daar: wezens van lava en obsidiaan, met paarse Void-runes. Halverwege World 1 verschijnen gecorrumpeerde bewoners van de Isles zelf. Zo teasen we World 2 al in World 1.

### Overzicht

| # | Vijand | Type | HP | Snelheid | Essence | Schade aan basis | Speciaal | Eerste wave | Antwoord |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Ember Fiend | Basic | 90 (was 120) | 10 (was 12) | 18 | 2 | – | 1 | Alles |
| 2 | Cinder Runner | Fast | 40 (was 65) | 13 (was 16) | 12 | 1 | Komt in zwermen | 1 | Frostpup, Sparkwright, Emberkit |
| 3 | Obsidian Brute | Tank | 220 (was 260) | 8 | 28 | 3 | Armor 40% tegen Physical | 3 | Lyra, Hexa, Arcane-schade |
| 4 | Gloomwisp | Flying | 90 | 11 | 15 | 2 | Alleen te raken door Guardians met "lucht" | 5 | Shardwing, Thornling, Lyra |
| 5 | Prism Sentinel | Shielded | 110 + 140 schild (GDD 150 + 200) | 9 | 30 | 3 | Schild eerst. Slows en stuns half zolang het schild er is. | 6 | Sparkwright, Seraphine, Arcane |
| 6 | Mossmender | Regenerating | 160 (GDD 220) | 10 | 24 | 2 | 4% max HP per seconde terug na 2 s zonder schade. Burn (Lavahamer, Ignar, lava) blokkeert dit 4 s. | 8 | Emberkit, constante schade |
| 7 | Void Hatcher | Splitter | 220 (GDD 300) | 8 | 20 | 3 | Valt bij dood uiteen in 3 Voidlings (30 HP, snelheid 14) | 12 | Splash, Ignar, Brakka |
| 8 | Riftstalker | Blink | 160 | 11 | 22 | 2 | Springt elke 5 s 8 studs vooruit, behalve als hij vertraagd of gestund is | 14 | Frostpup, Brakka, Sylvaran |
| 9 | Hollow Shade | Veiled | 140 | 12 | 25 | 2 | Onzichtbaar tot een Guardian met True Sight hem ziet | 16 | Shardwing Scout, Kael (pad A) |
| 10 | Runebound Colossus | Elite | 900 (GDD 2.400) | 6 | 200 | 10 (GDD 15) | Armor 40% (nog niet gebouwd). Aura: vijanden in de buurt +20% snelheid. Op 50% HP: grondslag, Guardians binnen 8 studs 2 s uitgeschakeld. | 10 en 15 | Hexa + Lyra, Vesper, focus |

**Gebouwd 14-12-2026 (Fase 3 afronden):** Prism Sentinel, Mossmender, Void Hatcher (met Voidling) en Runebound Colossus. Een potje op Lanternroot Glade heeft nu 15 waves (`WaveConfig`). Omdat er nog geen Guardian-levels, evolutie of 30 waves zijn, zijn de getallen afgestemd met een simulatie op de echte map:
- HP-groei per wave **+10%** in plaats van +22% (`WaveConfig.HealthPerWave`).
- Wave-bonus **150 + 25 × wave** in plaats van 100 + 10 × wave. Rustwaves 5 en 11 geven 150 en 250 extra.
- Doel: een team van alleen starters (Boogschutter, Lavahamer, Kristalmagiër, Gehoornde Ridder) wint met goed spel; alleen Boogschutters halen het net niet.
- Nog niet gebouwd: Gloomwisp (vliegend), Riftstalker (springen), Hollow Shade (onzichtbaar) en Armor tegen Physical. Die hebben schadetypes en "lucht"/True Sight nodig.

**Playtest 14-12-2026 (Fase 3):** de eerste drie vijanden zijn langzamer en zwakker gemaakt (BUG-006). Met de oude waarden haalde je wave 1 niet met het startbudget. De andere vijanden zijn nog niet gebouwd; hun waarden stellen we bij als ze er zijn.

HP is de waarde op wave 1. De HP op wave *w* is HP × (1 + 0,22 × (w − 1)): op wave 30 dus 7,4 keer zo veel. (Prototype met 15 waves: 0,10 in plaats van 0,22.) Dat is de formule die al in `WaveConfig.GetHealthMultiplier` staat.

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

### Technische opzet

Bosses gebruiken een **fase-machine:** een configuratie per boss met fases, HP-drempels en een lijst aanvallen met cooldowns. Een nieuwe boss is daardoor vooral data, plus een paar nieuwe aanvallen. De server bepaalt alles. De client krijgt een signaal "aanval X start over 2 s op positie Y" en speelt dan de animatie en effecten af.
