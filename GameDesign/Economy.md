# Economie, rarity en summoning

Uittreksel uit het [Game Design Document](GameDesignDocument.md). Bij verschillen is het volledige document leidend.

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
