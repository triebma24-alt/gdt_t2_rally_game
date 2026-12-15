class_name CoDriverServer
extends Node
## Lokaler Handy-Beifahrer (ADR 0014): schlanker HTTP-Server auf `TCPServer`, nur im lokalen Netz.
## Das Handy öffnet die Seite (QR-Code), holt einmal die Etappe (Karte + Pace Notes) und fragt dann
## ~7× pro Sekunde den Status ab (Position, Tempo, nächste Notes). Antippen einer Note schickt ein
## Signal, das im Spiel als kurzer Hinweis erscheint.
##
## Sicherheit: Antworten nur an private/Loopback-Adressen (sonst 403), jede Datenabfrage braucht das
## zufällige Sitzungs-Token aus dem QR-Code, nur GET/POST, Anfragen max. 4 KB, Zeitlimit, keine Dateien.
## Lebensdauer: läuft nur, wenn in den Einstellungen eingeschaltet (`CoDriverServer.sync`); hängt als
## Knoten „Beifahrer“ an der Wurzel (überlebt Szenenwechsel Menü <-> Rennen) und schließt beim
## Ausschalten bzw. Spielende Port und Verbindungen.

const NODE_NAME := "Beifahrer"
const DEFAULT_PORT := 8765
const PORT_TRIES := 10
const MAX_CLIENTS := 16
const MAX_REQUEST := 4096
const REQUEST_TIMEOUT := 3.0
const SIGNAL_COOLDOWN := 0.6
## So lange (s) nach der letzten Abfrage gilt das Handy als verbunden.
const CONNECTED_WINDOW := 2.5
## Abstand der Kartenpunkte (m).
const MAP_STEP := 8.0

## Laufender Server (oder null).
static var current: CoDriverServer

var bind_address := "*"
var port := 0
var token := ""
var requests := 0
var rejected := 0
## Für Tests/Anzeige: zuletzt ausgelöste Signale.
var signals: PackedStringArray = []

var _server: TCPServer
var _clients: Array[Dictionary] = []
var _race: WeakRef
var _last_seen_ms := -100000
var _last_signal_ms := -100000
var _stage_cache := ""
var _stage_cache_id := 0


## Startet/stoppt den Server passend zu `Settings.codriver_enabled`. Gibt den laufenden Server zurück.
static func sync(tree: SceneTree, bind := "*", first_port := DEFAULT_PORT) -> CoDriverServer:
	if Settings.codriver_enabled:
		if current == null or not is_instance_valid(current):
			var s := CoDriverServer.new()
			s.name = NODE_NAME
			s.bind_address = bind
			if not s.start(first_port):
				s.free()
				return null
			current = s
			tree.root.add_child.call_deferred(s)
		return current
	shutdown()
	return null


## Server beenden (Port + Verbindungen schließen) und Knoten entfernen.
static func shutdown() -> void:
	if current != null and is_instance_valid(current):
		current.stop()
		if current.is_inside_tree():
			current.queue_free()
		else:
			current.free()
	current = null


## Rennen anmelden (Live-Daten); null = kein Rennen (Handy zeigt „Warte auf Etappe“).
static func attach(race: Node) -> void:
	if current != null and is_instance_valid(current):
		current._race = weakref(race) if race else null
		current._stage_cache = ""


static func detach(race: Node) -> void:
	if current != null and is_instance_valid(current) and current.race() == race:
		current._race = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # auch im Pausenmenü erreichbar


func _exit_tree() -> void:
	stop()
	if current == self:
		current = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		stop()


func start(first_port := DEFAULT_PORT) -> bool:
	stop()
	var crypto := Crypto.new()
	token = crypto.generate_random_bytes(8).hex_encode()
	_server = TCPServer.new()
	for i in PORT_TRIES:
		if _server.listen(first_port + i, bind_address) == OK:
			port = first_port + i
			print("Handy-Beifahrer: Server auf Port %d (%s)" % [port, bind_address])
			return true
	push_warning("Handy-Beifahrer: kein freier Port ab %d" % first_port)
	_server = null
	return false


func stop() -> void:
	for c in _clients:
		(c.peer as StreamPeerTCP).disconnect_from_host()
	_clients.clear()
	if _server:
		_server.stop()
		_server = null
		print("Handy-Beifahrer: Server beendet")


func is_running() -> bool:
	return _server != null and _server.is_listening()


func race() -> Race:
	return _race.get_ref() as Race if _race else null


## Handy hat in den letzten Sekunden Daten abgefragt.
func is_connected_phone() -> bool:
	return Time.get_ticks_msec() - _last_seen_ms < CONNECTED_WINDOW * 1000.0


## Adresse für das Handy (beste LAN-Adresse dieses PCs).
func url() -> String:
	var ips := lan_addresses()
	var host := ips[0] if not ips.is_empty() else "127.0.0.1"
	return "http://%s:%d/?t=%s" % [host, port, token]


## IPv4-Adressen dieses PCs im lokalen Netz, bevorzugt 192.168.*, dann 10.*, dann 172.16–31.*.
static func lan_addresses() -> PackedStringArray:
	var out: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if is_local_ip(ip):
			out.append(ip)
	out.sort_custom(func(a: String, b: String): return _rank(a) < _rank(b) or (_rank(a) == _rank(b) and a < b))
	return PackedStringArray(out)


static func _rank(ip: String) -> int:
	if ip.begins_with("192.168."):
		return 0
	if ip.begins_with("10."):
		return 1
	return 2


## Private, Loopback- oder Link-Local-Adresse (IPv4/IPv6) – nur solche Gegenstellen werden bedient.
static func is_local_ip(ip: String) -> bool:
	var a := ip.to_lower()
	if a.begins_with("::ffff:"):
		a = a.substr(7)
	if a == "::1" or a.begins_with("fe80:") or a.begins_with("fc") or a.begins_with("fd"):
		return a.contains(":")
	var parts := a.split(".")
	if parts.size() != 4:
		return false
	for p in parts:
		if not p.is_valid_int() or int(p) < 0 or int(p) > 255:
			return false
	var b0 := int(parts[0])
	var b1 := int(parts[1])
	return b0 == 127 or b0 == 10 or (b0 == 192 and b1 == 168) or (b0 == 172 and b1 >= 16 and b1 <= 31) \
			or (b0 == 169 and b1 == 254)


# ---------------------------------------------------------------- Verbindungen

func _process(_delta: float) -> void:
	if _server == null:
		return
	while _server.is_connection_available():
		var peer := _server.take_connection()
		if not is_local_ip(peer.get_connected_host()):
			rejected += 1
			_send(peer, 403, "text/plain; charset=utf-8", "Nur im lokalen Netzwerk.".to_utf8_buffer())
			peer.disconnect_from_host()
			continue
		if _clients.size() >= MAX_CLIENTS:
			_send(peer, 503, "text/plain; charset=utf-8", "Zu viele Verbindungen.".to_utf8_buffer())
			peer.disconnect_from_host()
			continue
		_clients.append({"peer": peer, "buf": PackedByteArray(), "t": Time.get_ticks_msec()})
	var now := Time.get_ticks_msec()
	for i in range(_clients.size() - 1, -1, -1):
		var c: Dictionary = _clients[i]
		var peer: StreamPeerTCP = c.peer
		peer.poll()
		var st := peer.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			var n := peer.get_available_bytes()
			if n > 0:
				# alles abholen (ungelesene Bytes beim Schließen würden die Antwort per RST verwerfen),
				# aber nur bis zur Grenze puffern
				var res := peer.get_data(n)
				if res[0] == OK and c.buf.size() < MAX_REQUEST:
					c.buf.append_array((res[1] as PackedByteArray).slice(0, MAX_REQUEST - c.buf.size()))
		var buf: PackedByteArray = c.buf
		var head_end := _find_header_end(buf)
		var done := false
		if head_end >= 0:
			_handle(peer, buf.slice(0, head_end).get_string_from_utf8())
			done = true
		elif buf.size() >= MAX_REQUEST:
			_send(peer, 413, "text/plain; charset=utf-8", PackedByteArray())
			done = true
		elif st != StreamPeerTCP.STATUS_CONNECTED or now - int(c.t) > REQUEST_TIMEOUT * 1000.0:
			done = true
		if done:
			peer.disconnect_from_host()
			_clients.remove_at(i)


static func _find_header_end(buf: PackedByteArray) -> int:
	for i in range(0, buf.size() - 3):
		if buf[i] == 13 and buf[i + 1] == 10 and buf[i + 2] == 13 and buf[i + 3] == 10:
			return i
	return -1


func _handle(peer: StreamPeerTCP, head: String) -> void:
	requests += 1
	var first := head.get_slice("\r\n", 0).split(" ")
	if first.size() < 2:
		_send(peer, 400, "text/plain; charset=utf-8", PackedByteArray())
		return
	var method := first[0]
	var target := first[1]
	var path := target.get_slice("?", 0)
	var query := _parse_query(target.get_slice("?", 1) if target.contains("?") else "")
	if path == "/" or path == "/index.html":
		if method != "GET":
			_send(peer, 405, "text/plain; charset=utf-8", PackedByteArray())
			return
		_send(peer, 200, "text/html; charset=utf-8", CoDriverPage.HTML.to_utf8_buffer())
		return
	if not path.begins_with("/api/"):
		_send(peer, 404, "text/plain; charset=utf-8", "Nicht gefunden.".to_utf8_buffer())
		return
	if query.get("t", "") != token:
		_send(peer, 403, "application/json", JSON.stringify({"fehler": "token"}).to_utf8_buffer())
		return
	_last_seen_ms = Time.get_ticks_msec()
	match path:
		"/api/etappe":
			_send(peer, 200, "application/json", stage_json().to_utf8_buffer())
		"/api/status":
			_send(peer, 200, "application/json", JSON.stringify(status_data()).to_utf8_buffer())
		"/api/signal":
			if method != "POST":
				_send(peer, 405, "application/json", PackedByteArray())
				return
			var code := send_signal(int(query.get("n", "-1")))
			_send(peer, code, "application/json", JSON.stringify({"ok": code == 200}).to_utf8_buffer())
		_:
			_send(peer, 404, "application/json", PackedByteArray())


static func _parse_query(q: String) -> Dictionary:
	var out := {}
	for pair in q.split("&", false):
		var k := pair.get_slice("=", 0).uri_decode()
		out[k] = pair.get_slice("=", 1).uri_decode() if pair.contains("=") else ""
	return out


static func _send(peer: StreamPeerTCP, code: int, ctype: String, body: PackedByteArray) -> void:
	var reason := {200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found", 405: "Method Not Allowed",
		409: "Conflict", 413: "Payload Too Large", 429: "Too Many Requests", 503: "Service Unavailable"}
	var head := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\n" % [
		code, reason.get(code, "OK"), ctype, body.size()]
	head += "X-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n"
	var data := head.to_utf8_buffer()
	data.append_array(body)
	peer.put_data(data)


# ---------------------------------------------------------------- Daten

## Etappe für die Karte: Mittellinie (lokale x/z alle 8 m), Tore, Pace Notes. Je Rennen zwischengespeichert.
func stage_json() -> String:
	var r := race()
	if r == null or r.stage == null:
		return JSON.stringify({"rennen": false})
	if _stage_cache != "" and _stage_cache_id == r.get_instance_id():
		return _stage_cache
	var st: StageBuilder = r.stage
	var pts := []
	var off := 0.0
	while off < st.length + MAP_STEP:
		var p := st.curve.sample_baked(minf(off, st.length))
		pts.append([snappedf(p.x, 0.1), snappedf(p.z, 0.1)])
		off += MAP_STEP
	var gates := []
	for g in st.gate_offsets:
		var p := st.curve.sample_baked(g)
		gates.append({"offset": snappedf(g, 0.1), "x": snappedf(p.x, 0.1), "z": snappedf(p.z, 0.1)})
	var notes := []
	for i in r.pace_notes.size():
		var n: PaceNotes.Note = r.pace_notes[i]
		var p := st.curve.sample_baked(n.offset)
		notes.append({"i": i, "art": ["links", "rechts", "kuppe", "senke"][n.kind], "stufe": n.grade,
			"lang": n.long, "text": n.text(), "warnung": n.is_warning(), "offset": snappedf(n.offset, 0.1),
			"laenge": snappedf(n.length, 0.1), "x": snappedf(p.x, 0.1), "z": snappedf(p.z, 0.1)})
	_stage_cache = JSON.stringify({"rennen": true, "titel": st.stage_title, "laenge": snappedf(st.length, 0.1),
		"punkte": pts, "tore": gates, "notes": notes})
	_stage_cache_id = r.get_instance_id()
	return _stage_cache


## Live-Status: Position/Richtung (lokale Etappenkoordinaten), Tempo, Zeit, nächste Notes mit Entfernung.
func status_data() -> Dictionary:
	var r := race()
	if r == null or r.stage == null or r.car == null:
		return {"rennen": false}
	var st: StageBuilder = r.stage
	var car: Car = r.car
	var p := st.to_local(car.global_position)
	var fwd := st.global_basis.inverse() * -car.global_basis.z
	var off: float = st.closest_offset(car.global_position)
	var next := []
	if r.state != Race.State.FINISHED:
		var notes: Array[PaceNotes.Note] = r.pace_notes
		for n in PaceNotes.upcoming(notes, off, 4):
			next.append({"i": notes.find(n), "dist": roundi(n.offset - off)})
	var state_name: String = ["countdown", "laeuft", "ziel"][r.state]
	return {"rennen": true, "zustand": state_name, "zeit": snappedf(r.race_time + r.penalty, 0.01),
		"strafe": r.penalty, "x": snappedf(p.x, 0.01), "z": snappedf(p.z, 0.01),
		"richtung": snappedf(atan2(fwd.x, -fwd.z), 0.001), "offset": snappedf(off, 0.1),
		"fortschritt": snappedf(clampf((off - st.start_offset) / (st.finish_offset - st.start_offset), 0.0, 1.0), 0.001),
		"tempo": roundi(car.speed_kmh), "gang": car.gear, "untergrund": Surfaces.DATA.get(car.current_surface, {}).get("name", ""),
		"naechste": next, "pause": r.get_tree().paused, "etappe": st.stage_title}


## Signal vom Handy: Note `index` (oder -1 = allgemeiner Hinweis) im Spiel anzeigen. HTTP-Code zurück.
func send_signal(index: int) -> int:
	var r := race()
	if r == null:
		return 409
	var now := Time.get_ticks_msec()
	if now - _last_signal_ms < SIGNAL_COOLDOWN * 1000.0:
		return 429
	var text := "Achtung!"
	if index >= 0:
		if index >= r.pace_notes.size():
			return 400
		text = (r.pace_notes[index] as PaceNotes.Note).text()
	_last_signal_ms = now
	signals.append(text)
	if r.has_method("codriver_hint"):
		r.codriver_hint(text)
	return 200
