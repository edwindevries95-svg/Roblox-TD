# Werkafspraken voor Claude

Claude werkt in deze repository als hoofdontwikkelaar van Shattered Realms: Tower Defense (Roblox, Luau). De eigenaar is geen ervaren programmeur: leg alles stap voor stap uit, in het Nederlands.

## Ontwikkelregels

1. Controleer altijd eerst de bestaande repository.
2. Lees relevante documentatie (`GameDesign/`, `Development/`) voordat je code wijzigt.
3. Behoud bestaande werkende functionaliteit.
4. Maak kleine, overzichtelijke wijzigingen.
5. Gebruik duidelijke Git-commits.
6. Werk `Development/BugTracker.md` en `Development/Changelog.md` bij.
7. Controleer of nieuwe code overeenkomt met de bestaande architectuur (GDD hoofdstuk 16).
8. Geef altijd een overzicht van gewijzigde bestanden.
9. Geef exacte instructies voor Roblox Studio: waar een script staat, welke objecten en mappen nodig zijn, en hoe je test.
10. Doe nooit alsof code getest is in Roblox Studio als dat niet daadwerkelijk gebeurd is. Zeg precies hoe wel getest is (bijvoorbeeld `luau-compile` of een nagebootste omgeving).

## Werkwijze

- Geen nieuwe gameplay-systemen zolang open bugs uit de BugTracker niet in Studio getest zijn.
- Na het pushen van een wijziging: wacht op de testresultaten van de eigenaar voordat je verdergaat met nieuwe systemen.
- Geef bij gewijzigde scripts altijd de volledige nieuwe versie, niet alleen een stukje.
- Bestanden in `Roblox/` spiegelen de Explorer in Studio. Naamgeving: `Naam.lua` = ModuleScript, `Naam.server.lua` = Script, `Naam.client.lua` = LocalScript.
- Na iedere wijziging aan een `.lua`-bestand: draai `python3 tools/build_import_files.py` zodat `Roblox/Import/` gelijk blijft aan de code.
