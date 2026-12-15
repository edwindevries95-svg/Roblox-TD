# Grimspore – 3D-model voor Roblox

Bron: de FBX van de eigenaar (Meshy, versie "-2", 168 cm hoog, voeten op de grond).
De versie van 12 cm is precies hetzelfde model, alleen kleiner en met het midden als
draaipunt. Daarom is "-2" gebruikt.

| Bestand | Wat |
|---|---|
| `Grimspore.glb` | het model: 18.999 driehoeken, kleurtextuur 1024×1024 zit erin |
| `Grimspore_color.png` | kleurtextuur (ColorMap), 1024×1024 |
| `Grimspore_normal.png` | NormalMap (optioneel) |
| `Grimspore_roughness.png` | RoughnessMap (optioneel) |
| `Grimspore_metallic.png` | MetalnessMap (optioneel) |
| `Grimspore_preview.png` | voorbeeldafbeelding, niet uploaden |

## Wat is er aangepast aan het origineel

- 3.251.280 → 18.999 driehoeken (Roblox: maximaal ongeveer 20.000 per MeshPart).
  De UV's en de textuur zijn bewaard.
- De ronde stenen sokkel met slijmring, paddenstoeltjes en sporenbeestjes is eraf
  (die was 7,5 studs breed). De gifplassen komen al uit het Flask-effect.
- Weer geschaald naar 168 cm = 6 studs hoog, voeten op y = 0.
- 180° gedraaid: het gezicht kijkt naar −Z, de voorkant in Roblox.

## Afmetingen in Studio

MeshPart `Size` = **6,14 × 6,0 × 3,08 studs** (X × Y × Z).
Muzzle (de kruik), gemeten vanaf het midden onder de voeten: **X −1,8 · Y 2,3 · Z −0,4**.
