# ADR 0001: Architekturentscheidungen als ADRs dokumentieren

- **Status:** Angenommen
- **Datum:** 2026-12-14

## Kontext
Das Rally-Projekt wird über viele Claude-Code-Sitzungen hinweg entwickelt. Entscheidungen
(Fahrphysik, Streckenaufbau, Asset-Pipeline, Co-Driver-Netzwerk …) müssen nachvollziehbar bleiben
und fließen am Projektende in die Präsentation ein. Das Verfahren hat sich im Vorgängerprojekt
(Snake Garden) bewährt.

## Entscheidung
Wesentliche Entscheidungen werden im Format nach Michael Nygard in `docs/adr/NNNN-titel.md`
festgehalten (Kontext, Entscheidung, Alternativen, Konsequenzen; Vorlage `0000-vorlage.md`).
Ersetzte ADRs bleiben erhalten und werden als „Ersetzt durch ADR NNNN“ markiert.

## Alternativen
- Entscheidungen nur im Sitzungsprotokoll: schwer auffindbar, keine klare Gültigkeit.
- Wiki außerhalb des Repos: nicht versioniert, geht beim Rechnerwechsel verloren.

## Konsequenzen
- Neue Sitzungen erfassen den Stand schnell über `CLAUDE.md` + ADRs.
- ADR-Auszüge sind direkt für die Abschlusspräsentation verwendbar.
- Geringer Zusatzaufwand pro Entscheidung.
