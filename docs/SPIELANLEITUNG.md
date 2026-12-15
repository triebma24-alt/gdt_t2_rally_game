# Rallye Spiel – Spielanleitung

Fahr allein gegen die Uhr: eine Etappe von Start bis Ziel, so schnell wie möglich – und gegen den
Geist deiner eigenen Bestzeit. Vier Umgebungen, zwei Autos, Pace Notes wie bei einem echten Beifahrer
und auf Wunsch ein Beifahrer auf dem Handy.

![Allrad Turbo driftet durch eine Kurve im Herbstwald](screenshots/wald_drift.png)

## 1. Spiel starten

Das Spiel läuft unter **Windows** und braucht keine Internetverbindung.

1. **Herunterladen:** auf GitHub unter `github.com/triebma24-alt/gdt_t2_rally_game` auf **Code → Download ZIP**
   klicken und die ZIP-Datei entpacken (oder `git clone` verwenden).
2. **Godot 4.8 holen:** die Standard-Version von Godot 4.8 für Windows von `godotengine.org` laden und
   entpacken – eine Installation ist nicht nötig.
3. **Projekt öffnen:** Godot starten, **Importieren** wählen und die Datei `project.godot` im entpackten
   Ordner auswählen. Beim ersten Öffnen werden Modelle und Texturen importiert (dauert etwa eine Minute).
4. **Losfahren:** oben rechts auf **▶ Projekt starten** klicken oder **F5** drücken.

> Tipp: Das Spiel ist für 1920 × 1080 gemacht, passt sich aber jeder Fenstergröße an.

## 2. Hauptmenü und Fahrzeugwahl

![Hauptmenü mit Etappenwahl](screenshots/menue_etappe.png)

- **◀ / ▶** wählt die Etappe – angezeigt werden Länge, Umgebung und deine Bestzeit.
- **Etappe starten** öffnet die Fahrzeugwahl.
- **Einstellungen**: Tasten, Anzeige, Ton und Handy-Beifahrer (siehe Abschnitt 8).
- **Beenden** schließt das Spiel.

In der **Fahrzeugwahl** dreht sich das Auto in einer 3D-Vorschau. Du vergleichst die Bewertungen
(Tempo, Beschleunigung, Handling, Drift) und wählst eine von drei Lackierungen. Mit dem Schalter
„Bestzeit-Geist mitfahren lassen“ entscheidest du, ob der Geist mitfährt. Deine Wahl wird gespeichert.

![Fahrzeugwahl mit 3D-Vorschau](screenshots/menue_fahrzeug.png)

## 3. Steuerung

| Aktion | Taste 1 | Taste 2 |
|---|---|---|
| Gas | W | ↑ |
| Bremse / Rückwärts | S | ↓ |
| Lenken links | A | ← |
| Lenken rechts | D | → |
| Handbremse | Leertaste | |
| Kamera wechseln (Verfolger ↔ Cockpit) | C | |
| Zurücksetzen auf die Strecke (+3 s) | R | |
| Bedienungshilfe ein/aus | H | F1 |
| Neustart (im Ziel) | Enter | Num-Enter |
| Pause / Menü | Esc (fest) | |

Im **Cockpit** schaust du dich mit der **Maus** um. Alle Tasten außer Esc lassen sich in den
Einstellungen umbelegen.

## 4. Ein Rennen fahren

1. **Countdown:** 3 – 2 – 1 – **LOS!** Erst dann nimmt das Auto Gas an.
2. **Start, Checkpoints, Ziel:** Fahre durch alle Tore. An jedem Checkpoint siehst du deine
   **Zwischenzeit** und den Abstand zur Bestzeit (− = schneller, + = langsamer).
3. **Abgeflogen?** Mit **R** setzt du das Auto auf die Strecke zurück – das kostet **3 Sekunden**.
   Wer unter die Strecke fällt, wird automatisch zurückgesetzt.
4. **Ziel:** Deine Zeit erscheint groß in der Mitte. Bei einer neuen Bestzeit wird sie samt Geist
   gespeichert. **Enter** startet neu, **Esc** führt ins Menü.

**Pausenmenü (Esc):** Weiter · Neustart · Einstellungen · Hauptmenü.

![HUD am Start der Herbstwald-Etappe](screenshots/wald_start.png)

**Das HUD:**

- **oben links:** Zeit, Bestzeit, Strafzeit
- **oben Mitte:** Fortschrittsbalken und die nächste **Pace Note** mit Entfernung, rechts daneben die danach
- **unten rechts:** Tempo, Gang und der aktuelle Untergrund
- **rechts:** Bedienungshilfe mit allen Tasten (**H** oder **F1** blendet sie aus)

## 5. Pace Notes lesen

Die Pace Notes kündigen an, was als Nächstes kommt – berechnet aus dem Streckenverlauf.

| Note | Bedeutung |
|---|---|
| **Links 6 / Rechts 6** | sehr schnelle, leichte Kurve – voll durch |
| **5 · 4** | mittlere Kurve – leicht vom Gas |
| **3** | deutliche Kurve – bremsen |
| **2 · 1** (rot) | enge Kurve – kräftig bremsen |
| **Haarnadel** (rot) | Kehre – stark bremsen, Handbremse hilft |
| **… lang** | die Kurve zieht sich über eine lange Strecke |
| **Kuppe** | kurz vom Gas – das Auto hebt sonst ab |
| **Senke** | Mulde – das Auto federt ein |

Je kleiner die Zahl, desto enger die Kurve. Die Entfernung („in 90 m“, „jetzt“) zählt bis zum
Kurveneingang herunter.

## 6. Etappen und Autos

| Etappe | Länge | Charakter |
|---|---|---|
| **Herbstwald – Etappe 1** | 2,2 km | Schotter durch Tannen und Herbstlaub, enge Kehren, drei Kuppen |
| **Wüstenpiste – Etappe 1** | 2,2 km | schnelle Geraden, fünf Sprungkuppen; neben der Piste bremst Sand |
| **Schnee – Etappe 1** | 1,9 km | wenig Halt, zwei Haarnadeln; neben der Piste bremst Tiefschnee |
| **Tal – Etappe 1** | 2,0 km | fließende Kurvenfolgen zwischen Wiesen und Weidezäunen |

| Auto | Antrieb | Stärken |
|---|---|---|
| **Kompakt 1.6** | Front | leicht und wendig, verzeiht Fehler, Handling 5/5, Drift 4/5 |
| **Allrad Turbo** | Allrad | schnellstes Auto, zieht brachial aus Kurven – früh bremsen, Tempo 5/5 |

![Allrad Turbo auf der Schnee-Etappe](screenshots/schnee.png)

## 7. Fahrtipps

- **Untergrund zählt:** Asphalt greift am besten, dann Schotter; Gras, Sand, Schnee und Tiefschnee sind
  rutschig und bremsen. Der Untergrund steht unten rechts im HUD.
- **Vor der Kurve bremsen**, nicht in ihr – dann früh wieder ans Gas.
- **Handbremse** kurz antippen, um das Heck in enge Kehren zu werfen; zu lange gehalten kostet Tempo.
- **Kuppen:** kurz lupfen, sonst landest du neben der Piste.
- **Bestzeit-Geist:** Der halbtransparente Wagen zeigt deine beste Fahrt. Bleib an ihm dran – er
  zeigt dir die Linie und wo du Zeit verlierst. Er fährt ohne Kollision.

![Kompakt hinter dem Bestzeit-Geist](screenshots/tal_geist.png)

## 8. Einstellungen

- **Steuerung:** Taste anklicken, neue Taste drücken. Rechtsklick leert den Platz, Esc bricht ab.
  Ist eine Taste schon belegt, werden die beiden getauscht.
- **Anzeige:** Bedienungshilfe, Pace Notes und Bestzeit-Geist ein- oder ausschalten.
- **Ton:** Lautstärke gesamt, Motor und Effekte. Alle Klänge entstehen per Code.
- **Handy-Beifahrer:** siehe nächster Abschnitt.
- **Standard wiederherstellen** setzt alles zurück.

Die Einstellungen gelten im Hauptmenü und im Pausenmenü gleichermaßen.

## 9. Handy-Beifahrer (optional)

Ein Mitspieler verfolgt die Fahrt auf dem Handy oder Tablet: Live-Karte der Etappe mit dem Auto und die
nächsten Pace Notes mit Entfernung. Tippt er eine Note an, erscheint sie im Spiel als Hinweis mit Signalton.

1. PC und Handy müssen im **selben WLAN** sein. Eine Internetverbindung ist nicht nötig.
2. In den **Einstellungen** „Handy-Beifahrer (lokales WLAN)“ einschalten.
3. Fragt Windows nach einer Firewall-Freigabe: **nur private Netzwerke** erlauben.
4. Den **QR-Code** unten rechts im Hauptmenü (oder rechts im Pausenmenü) mit der Handy-Kamera scannen.
5. Auf dem Handy oben rechts zwischen **Karte: Norden** und **Karte: Fahrtrichtung** umschalten.

Der Beifahrer ist standardmäßig aus und nur im lokalen Netz erreichbar. Beim Ausschalten oder Beenden
des Spiels wird die Verbindung geschlossen.

![Handy-Ansicht: Live-Karte und Pace Notes](screenshots/handy-1.png)

## 10. Speicherstände und Hilfe

Bestzeiten, Geister und Einstellungen liegen unter
`%APPDATA%\Godot\app_userdata\Rallye Spiel\` (`bestzeiten.cfg`, `geister\`, `settings.cfg`).
Wer dort löscht, beginnt von vorn.

| Problem | Lösung |
|---|---|
| Auto steckt fest oder liegt auf dem Dach | **R** drücken (+3 s) |
| Tasten reagieren nicht wie erwartet | Einstellungen → **Standard wiederherstellen** |
| Seitenleiste verdeckt die Sicht | **H** oder **F1** |
| Handy findet das Spiel nicht | gleiches WLAN? Firewall für private Netze erlaubt? Gast-WLANs blockieren Geräte untereinander oft |
| Kein Geist zu sehen | erst eine Fahrt ins Ziel bringen; Schalter „Bestzeit-Geist“ an? |

Viel Spaß auf der Piste!
