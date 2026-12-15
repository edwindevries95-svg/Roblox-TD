# Mijlpaal 1: testlijst ("Battle start klaar")

Besluit eigenaar (15-12-2026): "pas bij onze 1e mijlpaal wil ik alles testen". Alles hieronder is gebouwd en getest in een **nagebootste omgeving** (simulatie, UI-test en schermafbeeldingen), maar **nog niet in Roblox Studio**. Deze lijst test alles in één keer.

Werkt iets niet? Schrijf het nummer op (bijvoorbeeld "7.3 werkt niet"), met wat je zag en, als die er is, de rode tekst uit de Output. Claude zet het als issue op GitHub met wat er moet gebeuren.

---

## 0. Voorbereiden (één keer)

1. **Backup van je place:** in Studio **File > Save to File As…** en bewaar een kopie (bijvoorbeeld `voor-mijlpaal1.rbxl`).
2. **Bestanden ophalen** van GitHub (main): de map `Roblox/Import/` met:
   - `ReplicatedStorage.rbxmx`
   - `ServerScriptService.rbxmx`
   - `StarterPlayerScripts.rbxmx`
   - `TestSetup/GuardianTemplates.rbxmx`
   - `TestSetup/EnemyTemplates.rbxmx`
3. **Oude versies weghalen** in de Explorer (rechtsklik > Delete):
   - ReplicatedStorage > `Modules`, `GuardianTemplates` en `EnemyTemplates`
   - ServerScriptService > `Services` en `WaveManager`
   - StarterPlayer > StarterPlayerScripts > `ClientMain`, `Controllers` en `UI`
4. **Nieuwe versies invoegen** (rechtsklik op de map > **Insert from File…**):
   - `ReplicatedStorage.rbxmx`, `GuardianTemplates.rbxmx` en `EnemyTemplates.rbxmx` in **ReplicatedStorage**
   - `ServerScriptService.rbxmx` in **ServerScriptService**
   - `StarterPlayerScripts.rbxmx` in **StarterPlayer > StarterPlayerScripts**
5. **Controleren:** nieuw zijn
   - ServerScriptService > Services > `GameClock` en `GameSpeedService`
   - StarterPlayerScripts > Controllers > `BossIntroController`
6. Open **View > Output**. Klik op **Play**. In de Output moet staan (zonder rode regels):
   - `[GuardianConfig] STUDIO-TEST: Grimspore kost 1 Essence`
   - `[GuardianService] Guardian-database: 15 Guardians, 0 problemen`
   - `[BossService] Klaar` en `[GameSpeedService] Klaar`

---

## 1. Alleen spelen (Play)

Klik op **Play**. Loop in de lobby naar het portaal van Verdant Isles en ga op de groene tegel staan.

### 1. Guardian-database (Fase A stap 2) en BUG-010
- [ ] 1.1 Open **Team**. Onder iedere naam staat "RARITY · Rol · Element".
- [ ] 1.2 Grimspore staat ertussen als vrijgespeeld (Studio-test), met een zichtbaar model.
- [ ] 1.3 Open een kist bij de kisten in het oosten. Het model in de kistenkaart is goed zichtbaar en niet piepklein (BUG-010).

### 2. AOE-stappen 1-4
- [ ] 2.1 In **Team** staat bij Lavahamer een regel **Gebied**: "Cirkel · straal 9 rond zichzelf" (de vuurring is zo groot als zijn range).
- [ ] 2.2 Bij Sparkwright: "Ketting · 3 doelen · −15% per sprong". Bij Ignar: "Cirkel · straal 6 · blijft liggen …".
- [ ] 2.3 Aan het einde van een potje staat in de Output een **Schade-overzicht** per Guardian.
- [ ] 2.4 (Optioneel) AOE-debug: zet tijdens Play in de Explorer bij Players > jouw naam een attribuut `AOEDebug` (boolean, aan). Gebiedsaanvallen worden 1 s rood getekend, met de schade boven de vijanden.

### 3. Battle-start stap 1: Klaar en 3-2-1
- [ ] 3.1 In de arena staat onder de wave-kaart de knop **Klaar**, en in de kaart "Plaatsen: 30 s".
- [ ] 3.2 Klik direct op **Klaar**: het potje begint **niet** meteen. Eerst "Iedereen klaar · start over … s" (minimaal 10 s plaatsen).
- [ ] 3.3 Daarna groot **3 – 2 – 1** in beeld en dan **BATTLE START!** met "Wave 1 / 15".
- [ ] 3.4 Nog een keer: klik op **Klaar** en dan nog een keer (Klaar ✓ wordt Klaar). Het aftellen begint dan niet.
- [ ] 3.5 Niets aanklikken: na 30 s begint het aftellen vanzelf.

### 4. Plaatsen, Studio-test en vuurring
- [ ] 4.1 Grimspore kost **1 Essence** en is te plaatsen.
- [ ] 4.2 Onder je eigen Guardians ligt een **groene ring** op de grond.
- [ ] 4.3 Lavahamer slaat op de grond: een **vuurring rond zichzelf** raakt alle vijanden binnen zijn range.
- [ ] 4.4 De plassen van Grimspore en de lava van Ignar liggen **op** de vloer en zakken niet weg (issue #1). Kijk ook bij grote vijanden.

### 5. Battle-start stap 2: timer en statistieken
- [ ] 5.1 Rechts naast de wave-kaart loopt een timer "⏱ 00:00" vanaf BATTLE START.
- [ ] 5.2 Aan het einde (gewonnen of verloren) staat naast de uitslag een paneel **Statistieken**: per Guardian schade, AOE, boss en kills, plus de speeltijd. De timer staat dan stil.

### 6. Battle-start stap 4: snelheid (alleen)
- [ ] 6.1 Onder de timer staat de knop **▶ 1x**. Klik erop: hij wordt meteen **▶▶ 2x** (paars) en er staat kort "Snelheid: 2x".
- [ ] 6.2 Op 2x lopen vijanden en waves zichtbaar twee keer zo snel, en Guardians schieten twee keer zo vaak.
- [ ] 6.3 Klik nog een keer: terug naar 1x.
- [ ] 6.4 Een nieuw potje begint altijd op 1x.

### 7. Battle-start stap 3: boss-intro
Speel op 2x door tot wave 15 (ongeveer 7 minuten).
- [ ] 7.1 Als Thornmaw verschijnt: een grote naamkaart **THORNMAW** met in het groen "de Overwoekering".
- [ ] 7.2 De camera gaat ongeveer 2 s naar de boss en glijdt daarna terug naar jou. Er is een golf in het groen rond de boss.
- [ ] 7.3 Het spel loopt gewoon door (geen pauze). Bossmuziek en gebrul zijn er ook (als de geluids-ID's ingevuld zijn).
- [ ] 7.4 Kies **Overslaan**: kaart weg en de camera meteen terug.
- [ ] 7.5 Was je net een Guardian aan het plaatsen toen de boss kwam? Dan wel de kaart, maar geen camerashot.

---

## 2. Met twee spelers (Clients and Servers)

In Studio: tabblad **Test** > bij **Clients and Servers** kies **2 Players** > **Start**. Er openen drie vensters (een server en twee spelers). Laat beide spelers naar het portaal lopen. Stoppen: **Cleanup** (of **Stop**) in het Test-tabblad.

### 8. Klaar met twee
- [ ] 8.1 Er staat een lijstje wie klaar is ("✓ Naam" en "… Naam").
- [ ] 8.2 De knop toont "Klaar ✓ (1/2)". Pas als **beide** klaar zijn, begint het aftellen.
- [ ] 8.3 Trekt één speler "Klaar" in tijdens het aftellen, dan stopt het aftellen.

### 9. Eigen Guardians herkennen
- [ ] 9.1 Iedere speler ziet alleen onder zijn **eigen** Guardians een groene ring.
- [ ] 9.2 Wijs met de muis de Guardian van de ander aan: "Van <naam>" verschijnt erboven, en verdwijnt als je wegwijst.

### 10. Snelheid stemmen
- [ ] 10.1 Speler 1 klikt **▶ 1x**. De snelheid blijft nog 1x. Speler 2 ziet "<naam> wil 2x (1/2)" met **Ja** en **Nee**; speler 1 ziet "wachten op de anderen".
- [ ] 10.2 Speler 2 klikt **Ja**: beiden op 2x.
- [ ] 10.3 Speler 2 stelt 1x voor, speler 1 klikt **Nee**: het blijft 2x, met de melding "<naam> zegt nee: blijft 2x".
- [ ] 10.4 Stel iets voor en wacht 15 s zonder te antwoorden: "Geen antwoord: blijft …".

### 11. Statistieken met twee
- [ ] 11.1 Aan het einde staat in **Statistieken** ook een stuk **Spelers** met beide spelers en hun schade.

---

## 3. Telefoon (optioneel)

Tabblad **Test** > **Device** (emulatie) > kies een telefoon, en klik op **Play**.
- [ ] 12.1 Tik op een kaart en dan op de grond: het voorbeeld gaat erheen, maar de Guardian wordt nog **niet** geplaatst.
- [ ] 12.2 De knoppen **Plaats** (groen zodra er een plek is) en **Annuleer** staan boven de kaarten. Plaats zet de Guardian neer; Annuleer stopt.
- [ ] 12.3 Zie je de knoppen niet in de emulatie? Noteer het: dan controleren we het op een echte telefoon.

---

## Wat niet in deze mijlpaal zit

- De echte 3D-modellen (eerst de blokmodellen; eigenaar kijkt later naar 3D).
- Een profielinstelling "intro's altijd overslaan" (komt met Start 5, de wereldintro).
- Start 5 en 6 (na Fase B), Fase B en het admin-paneel.
- Geluids-ID's voor `CountdownTick`, `BattleStart`: die zijn nog leeg (stil) tot er een ID is.
