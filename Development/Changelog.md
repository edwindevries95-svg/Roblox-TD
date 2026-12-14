# Changelog

## [Unreleased]

### Opgelost
- **BUG-003 (Middel):** vijanden die het einde van het pad halen, doen nu hun `BaseDamage` als schade aan de basis (100 levens). Bij 0 levens starten er geen nieuwe waves meer.
- **BUG-002 (Hoog):** vijanden worden nu volledig door de server bewogen. Het HumanoidRootPart is anchored, dus spelers kunnen nooit eigenaar worden van de beweging van een vijand.
- **BUG-001 (Middel):** vijanden volgen het pad nu exact, ook bij lange stukken en scherpe bochten. Er is geen time-out van 8 seconden meer.

### Gewijzigd
- Nieuw: `ServerScriptService > Services > BaseService` voor de levens van de basis. De levens staan als attributen `BaseHealth` en `BaseMaxHealth` op Workspace.
- Nieuw: `ReplicatedStorage > Modules > Util > Signal`, een gedeeld signaal-object. De EnemyService gebruikt dit nu in plaats van een eigen kopie; de werking is gelijk.
- Nieuw: `ServerScriptService > Services > EnemyService` voor spawnen en beweging van vijanden.
- `WaveManager` gebruikt nu de EnemyService. De wave-lus zelf is niet veranderd.
- Vijanden botsen niet meer met elkaar of met spelers (`CanCollide` uit). Torens kunnen ze nog steeds vinden: `CanQuery` en `CanTouch` staan aan.
- Vijanden staan met hun voeten op de grond onder de waypoints, ook als een waypoint een beetje zweeft.

### Toegevoegd
- `Development/TechnicalAudit.md`: audit van de bestaande scripts en het plan in drie stappen.

### Toegevoegd
- Mappenstructuur van het project.
- Game Design Document v1.0, plus uittreksels per onderwerp in `GameDesign/`.
- Prototype `WaveConfig` (3 vijandtypes: Cinder Runner, Obsidian Brute, Ember Fiend) en `WaveManager`.
- Roadmap, bug tracker en changelog.
