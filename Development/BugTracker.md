# Bug Tracker

Nieuwe bugs bovenaan. Ernst: Kritiek (game onspeelbaar of data-verlies), Hoog (exploit of grote fout), Middel (merkbaar), Laag (cosmetisch).

| ID | Gevonden | Bestand | Beschrijving | Ernst | Status |
| --- | --- | --- | --- | --- | --- |
| BUG-004 | 2026-12-14 | WaveManager | Waves 1-5 starten vast vanuit het script. Later moet een MatchService bepalen wanneer een potje begint. | Laag | Open |
| BUG-003 | 2026-12-14 | WaveManager | Een vijand die het einde van het pad haalt, verdwijnt zonder schade aan de basis te doen. `BaseDamage` wordt nog niet gebruikt. | Middel | Open |
| BUG-002 | 2026-12-14 | WaveManager | De netwerk-eigendom van vijanden staat niet op de server. Een exploiter dicht bij een vijand kan hem verplaatsen. Oplossing: `SetNetworkOwner(nil)` op de root part. | Hoog | Open |
| BUG-001 | 2026-12-14 | WaveManager | `Humanoid:MoveTo` stopt na 8 seconden als het waypoint niet bereikt is. Bij lange stukken pad (meer dan 64 studs bij snelheid 8) gaat een vijand dan alvast naar het volgende waypoint en snijdt bochten af. | Middel | Open |

## Een bug melden

Schrijf op: wat je deed, wat je verwachtte, wat er gebeurde, en de tekst uit het Output-venster in Studio.
