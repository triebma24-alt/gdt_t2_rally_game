# ADR 0013: Dritte und vierte Umgebung – Schnee und Tal

- **Status:** Angenommen
- **Datum:** 2026-12-15

## Kontext
ADR 0003 sieht vier Umgebungen vor (Wald/Herbst, Wüste/Schotter, Schnee, Tal). Wald und Wüste
existieren mit Etappenkatalog (ADR 0012). Ziel: Schnee und Tal mit derselben Pipeline, ohne
Sonderwege im Code.

## Entscheidung
- **Schnee – Etappe 1** (`schnee_01`, 1,9 km): technisch, zwei Haarnadeln, drei sanfte Kuppen.
  Piste `schnee` (Grip 0,60), daneben neuer Untergrund **`tiefschnee`** (Grip 0,50, Rollwiderstand
  0,085, kräftiger weißer Schneestaub, Reifengeräusch „weich“ wie Gras/Schnee). Kaltes, helles Licht
  (niedrigere Belichtung wegen der hellen Flächen). Deko: `tanne_schnee` (+ einige normale Tannen),
  `fels_schnee`, `zaun_schnee`, kollisionsfreie `schneehaufen`.
- **Tal – Etappe 1** (`tal_01`, 2,0 km): fließende Kurvenfolgen mit großen Radien, eine Kehre, zwei
  Kuppen; Schotterpiste zwischen Wiesen (`gras`). Deko: `baum_laub` (+ Tannen), `fels`, `zaun`,
  kollisionsfreie `busch_gruen` mit Blüten. Weidezäune auch an weiten Kurven (`fence_radius` 110 m).
- Deko-Modelle in `make_props.py` mit je eigenem Zufallsstrom (bestehende GLBs bleiben gleich).
- Bestzeit, Geist (`Schnee_Etappe_1__<auto>.geist`, `Tal_Etappe_1__<auto>.geist`), Pace Notes,
  Randschürze und Lage-/Abstandsprüfung kommen ohne neuen Code aus Katalog, Titel und `StageBuilder`.
- **Autopilot** fährt Kurven mit Tempo ∝ √(Grip der Piste / Grip Schotter), wie ein Fahrer, der sich
  dem Untergrund anpasst (auf Schotter unverändert; auf Schnee vorher 2 Resets mit dem Turbo).

## Alternativen
- Piste und Gelände beide `schnee`: kein Nachteil beim Verlassen der Piste → eigener Tiefschnee.
- Eigene Physik für Schnee (z. B. Spurrillen): später möglich, für v1.0 reicht Grip/Rollwiderstand.

## Konsequenzen
- Alle vier geplanten Umgebungen haben je eine Etappe; zweite Etappen je Umgebung folgen.
- Tests: `STAGE_PLAN` in `run_tests.gd` (geplante Kuppen, Kurvenabschnitte, Untergründe) je Etappe;
  Aufbau-Prüfung läuft über alle Katalog-Etappen.
