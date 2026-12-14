# Werelden en verhaal

Uittreksel uit het [Game Design Document](GameDesignDocument.md). Bij verschillen is het volledige document leidend.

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

### Later in de wereld **\[v1.x\]**

- **Geheime map:** *The Drowned Garden*, ontgrendeld door op alle 3 maps alle Lumen Wells te bezetten. Bevat een verborgen Epic Guardian.
- **Challenge-varianten:** dezelfde maps met speciale regels, zie hoofdstuk 13.
