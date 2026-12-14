# Shattered Realms: Tower Defense

Een Roblox Tower Defense-game waarin spelers Guardians uit gebroken dimensies verzamelen, ze slim plaatsen en samen standhouden tegen The Void. Gebouwd in Roblox Studio met Luau.

## Status

| Fase | Onderdeel | Status |
| --- | --- | --- |
| 1 | Game Design Document | In review |
| 2 | Technische architectuur | Nog niet gestart |
| 3 | Basis Tower Defense | Prototype; alle 4 bugs uit de audit opgelost in code, wacht op test in Studio (zie `Development/TechnicalAudit.md`) |
| 4-10 | Overige fases | Nog niet gestart |

Zie [Development/Roadmap.md](Development/Roadmap.md) voor de volledige planning.

## Mappenstructuur

```
├── README.md                 Dit bestand
├── GameDesign/               Het ontwerp van de game
│   ├── GameDesignDocument.md Het volledige document (leidend)
│   ├── Guardians.md          Guardian-systeem, de 15 Guardians, evolutie, bonds
│   ├── Enemies.md            Vijanden en bosses
│   ├── Worlds.md             Concept, verhaal, World 1 en de maps
│   └── Economy.md            Rarity, summoning, valuta's, verdienmodel
├── Roblox/                   Kopie van de scripts, in dezelfde mappen als in Studio
│   ├── ReplicatedStorage/
│   ├── ServerScriptService/
│   ├── StarterPlayer/
│   └── StarterGui/
├── Art/                      Concept-art en referenties
│   ├── Guardians/
│   ├── Enemies/
│   ├── Maps/
│   └── UI/
└── Development/
    ├── Roadmap.md            Fases, mijlpalen en wat klaar is
    ├── BugTracker.md         Bekende bugs
    └── Changelog.md          Wat er per versie veranderd is
```

## Werkwijze

1. Scripts worden in Roblox Studio gemaakt en getest.
2. Werkt een script, dan komt de nieuwste versie in de map `Roblox/`, op dezelfde plek als in Studio.
3. Bestandsnamen volgen de Rojo-conventie, zodat we later automatisch kunnen synchroniseren:
   - `Naam.lua` = ModuleScript
   - `Naam.server.lua` = Script (server)
   - `Naam.client.lua` = LocalScript (client)
4. Elke wijziging komt in [Development/Changelog.md](Development/Changelog.md). Bugs komen in [Development/BugTracker.md](Development/BugTracker.md).
