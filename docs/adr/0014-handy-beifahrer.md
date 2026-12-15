# ADR 0014: Lokaler Handy-Beifahrer

- **Status:** Angenommen
- **Datum:** 2026-12-15

## Kontext
ADR 0003, Priorität 2: Ein Beifahrer verfolgt die Fahrt im Browser eines Handys/Tablets im selben
lokalen Netzwerk (Live-Karte, Pace Notes) – ohne Online-Dienst, ohne App, optional, Solo-Fahren unverändert.

## Entscheidung
- **Server im Spiel** (`scripts/codriver/codriver_server.gd`, `CoDriverServer`): schlanker HTTP/1.1-Server
  auf Godots `TCPServer` (Port 8765, sonst die nächsten 9), Antwort + `Connection: close` je Anfrage.
  Knoten „Beifahrer“ an der Szenenwurzel (überlebt Menü ↔ Rennen), läuft auch im Pausenmenü.
  - `GET /` – mobile Seite (`CoDriverPage`, eine Datei ohne externe Ressourcen, als GDScript-Konstante,
    damit sie im Export ohne Sonderfilter enthalten ist).
  - `GET /api/etappe` – Mittellinie (lokale x/z alle 8 m), Tore, alle Pace Notes; je Rennen gecacht.
  - `GET /api/status` – Position, Richtung, Strecke, Fortschritt, Zeit, Tempo, Gang, Untergrund, Pause,
    nächste 4 Notes mit Entfernung. Die Seite fragt ~7×/s ab (Polling statt WebSocket: einfacher,
    robust gegen WLAN-Aussetzer, Datenmenge < 1 KB).
  - `POST /api/signal?n=<note>` – zeigt die Note im Spiel als kurzen Hinweis („Beifahrer“) mit
    Doppelton (`Sfx` „hinweis“); Sperrzeit 0,6 s.
- **Sicherheit / nur lokal:** Gegenstellen außerhalb privater/Loopback/Link-Local-Adressen bekommen 403;
  alle `/api/*` brauchen ein zufälliges 16-stelliges Sitzungs-Token aus dem QR-Code (neu bei jedem
  Start); nur GET/POST, Anfragen ≤ 4 KB, 3 s Zeitlimit, max. 16 Verbindungen, keine Dateizugriffe,
  `Cache-Control: no-store`, `nosniff`. Kein Internetzugang nötig oder genutzt.
- **Optional und sauber beendet:** Einstellung `[beifahrer] aktiv` (Standard **aus**; „Standard
  wiederherstellen“ schaltet aus). Ein-/Ausschalten im Einstellungsmenü startet/stoppt sofort; Rennen
  melden sich an/ab (Handy zeigt „Warte auf eine Etappe“); Spielende/Ausschalten schließt Port und
  Verbindungen.
- **QR-Code per Code** (`QrCode`): Byte-Modus, Stufe M, Versionen 1–6, Reed-Solomon, Maskenwahl nach
  Strafpunkten. Anzeige `CoDriverPanel` (QR + Adresse + „Handy verbunden“) unten rechts im Hauptmenü
  und rechts im Pausenmenü – nur dort, nicht über Einstellungen/Fahrzeugwahl.
- **Handy-Seite:** Karte (Norden oben oder in Fahrtrichtung mitgedreht), gefahrener Teil, Tore, nächste
  Notes als Punkte, Auto als Pfeil; darunter die nächsten Notes groß mit Symbol und Entfernung; Antippen
  = Signal; Fortschrittsbalken, Zeit, Verbindungspunkt, Hinweise bei Token-/Verbindungsfehlern.

## Alternativen
- WebSocket (`WebSocketPeer`): weniger Latenz, aber Upgrade-Handshake, Reconnect-Logik; Polling reicht.
- Eigener Port-Scan/mDNS-Name statt QR: mDNS nicht überall verfügbar; QR + Text-Adresse ist eindeutig.
- QR-Bibliothek/Bilddatei: fremder Code bzw. statisch – die Adresse ändert sich mit Netz und Token.

## Konsequenzen
- Windows fragt beim ersten Einschalten ggf., ob das Spiel im **privaten** Netzwerk erreichbar sein darf
  (Firewall) – das muss der Spieler bestätigen; Tests und Sichtprüfungen binden nur an 127.0.0.1.
- Tests: QR (Formatbits, Reed-Solomon-Referenz, vollständiges Zurücklesen), Server (Start/Stopp, Port
  wieder frei, Token, Seite, Etappe, Status folgt dem Auto, Signal + Ton, Sperrzeit, 404/405/413,
  Pause, Rennende), Einstellung, Anzeige. Autopilot mit `beifahrer=<port>` für Sichtprüfungen in Echtzeit.
