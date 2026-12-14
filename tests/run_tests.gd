extends Node
## Headless-Tests (als Szene starten, damit Autoloads/Importe vorhanden sind):
##   GODOT_MCP_RUNTIME=0 Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 120 --path . res://tests/run_tests.tscn

var _failures := 0


const TEST_SETTINGS := "user://test_settings.cfg"
const TEST_BEST := "user://test_bestzeiten.cfg"
const TEST_GHOSTS := "user://test_geister"


func _ready() -> void:
	# Tests dürfen die echten Einstellungen des Spielers nie anfassen
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	_test_settings()
	await _test_ui()
	await _test_car_selection()
	await _test_ghost()
	await _test_pace_notes()
	await _test_stage_layout()
	await _run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	_cleanup_ghost_files()
	print("TESTS: %s (%d Fehler)" % ["OK" if _failures == 0 else "FEHLGESCHLAGEN", _failures])
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		_failures += 1
		print("  FEHLER ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _test_settings() -> void:
	print("Einstellungen / Tastenbelegung")
	InputSetup.ensure()
	Settings.load_settings()
	check(InputSetup.get_keys("gas") == [KEY_W, KEY_UP], "Standard: Gas = W / ↑ (ohne Datei)")
	check(Settings.show_help, "Standard: Bedienungshilfe eingeblendet")
	check(InputSetup.keys_text("handbremse") == "Leertaste", "Anzeigename Leertaste")
	check(InputSetup.get_keys("pause") == [KEY_ESCAPE], "Pause fest auf Esc")

	# Ändern auf freie Taste
	var r := Settings.assign_key("gas", 0, KEY_I)
	check(r.ok and InputSetup.get_keys("gas")[0] == KEY_I, "Gas Taste 1 -> I")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_I
	check(InputMap.event_is_action(ev, "gas"), "InputMap reagiert auf neue Taste")
	ev.physical_keycode = KEY_W
	check(not InputMap.event_is_action(ev, "gas"), "alte Taste W ist nicht mehr Gas")

	# Konflikt: D (rechts) auf Handbremse -> Tausch, keine Doppelbelegung
	r = Settings.assign_key("handbremse", 0, KEY_D)
	check(r.ok and "getauscht" in r.message, "Konflikt wird gemeldet (%s)" % r.message)
	check(InputSetup.get_keys("handbremse")[0] == KEY_D, "Handbremse = D")
	check(InputSetup.get_keys("rechts")[0] == KEY_SPACE, "Rechts erhält die alte Handbremstaste")
	check(Settings.find_conflict(KEY_D, "handbremse", 0) == "", "D nur noch einmal belegt")

	# Gleiche Aktion, anderer Platz -> Plätze tauschen
	r = Settings.assign_key("links", 1, KEY_A)
	check(InputSetup.get_keys("links") == [KEY_LEFT, KEY_A], "Plätze innerhalb einer Aktion getauscht")

	# Esc ist reserviert; letzte Taste nicht wegnehmbar
	r = Settings.assign_key("kamera", 0, KEY_ESCAPE)
	check(not r.ok and InputSetup.get_keys("kamera")[0] == KEY_C, "Esc kann nicht belegt werden")
	r = Settings.assign_key("handbremse", 1, KEY_C)
	check(not r.ok and InputSetup.get_keys("kamera")[0] == KEY_C, "einzige Taste einer Aktion wird nicht gestohlen")
	r = Settings.assign_key("kamera", 0, KEY_NONE)
	check(not r.ok and InputSetup.get_keys("kamera")[0] == KEY_C, "leere Taste (ohne Code) wird abgelehnt")
	r = Settings.clear_key("kamera", 0)
	check(not r.ok, "letzte Taste einer Aktion kann nicht geleert werden")
	r = Settings.clear_key("gas", 1)
	check(r.ok and InputSetup.get_keys("gas") == [KEY_I, KEY_NONE], "zweiten Platz leeren")

	# Speichern -> InputMap zurücksetzen -> Laden stellt die Belegung wieder her
	Settings.show_help = false
	Settings.save_settings()
	check(FileAccess.file_exists(TEST_SETTINGS), "Einstellungsdatei geschrieben")
	InputSetup.apply_defaults()
	Settings.show_help = true
	Settings.load_settings()
	check(InputSetup.get_keys("gas") == [KEY_I, KEY_NONE], "Gas nach Laden = I")
	check(InputSetup.get_keys("handbremse")[0] == KEY_D and InputSetup.get_keys("rechts")[0] == KEY_SPACE, "Tausch nach Laden erhalten")
	check(not Settings.show_help, "Sichtbarkeit der Hilfe gespeichert")

	# Kaputte/doppelte Datei wird bereinigt
	var cfg := ConfigFile.new()
	cfg.load(TEST_SETTINGS)
	cfg.set_value("tasten", "kamera", [KEY_I, KEY_NONE])  # I ist schon Gas
	cfg.set_value("tasten", "zuruecksetzen", "unsinn")
	cfg.set_value("tasten", "handbremse", [KEY_NONE, KEY_NONE])
	cfg.save(TEST_SETTINGS)
	Settings.load_settings()
	check(Settings.find_conflict(KEY_I, "gas", 0) == "", "Doppelbelegung aus Datei bereinigt")
	check(InputSetup.get_keys("zuruecksetzen")[0] == KEY_R, "ungültiger Eintrag -> Standard")
	check(InputSetup.get_keys("handbremse")[0] != KEY_NONE, "Aktion ohne Taste in Datei -> Standard")

	# Standard wiederherstellen
	Settings.reset_defaults()
	check(InputSetup.get_keys("gas") == [KEY_W, KEY_UP] and InputSetup.get_keys("rechts") == [KEY_D, KEY_RIGHT], "Standard wiederhergestellt")
	check(Settings.show_help, "Hilfe nach Standard eingeblendet")
	Settings.load_settings()
	check(InputSetup.get_keys("handbremse")[0] == KEY_SPACE, "Standard auch gespeichert")


func _test_ui() -> void:
	print("HUD-Seitenleiste / Einstellungsmenü")
	var hud := Hud.new()
	add_child(hud)
	await frames(1)
	check(hud.is_help_visible(), "Seitenleiste standardmäßig sichtbar")
	check(hud.help_row_text(0) == "W / ↑", "Seitenleiste zeigt Gas-Tasten (%s)" % hud.help_row_text(0))
	Settings.assign_key("gas", 0, KEY_I)
	hud.refresh_controls()
	check(hud.help_row_text(0).begins_with("I"), "Umbelegung erscheint in der Seitenleiste (%s)" % hud.help_row_text(0))
	var toggle := InputEventAction.new()
	toggle.action = "hilfe"
	toggle.pressed = true
	Input.parse_input_event(toggle)
	await frames(2)
	check(not hud.is_help_visible(), "Hilfe-Taste blendet die Seitenleiste aus")
	Settings.load_settings()
	check(not Settings.show_help, "ausgeblendeter Zustand gespeichert")
	hud.set_help_visible(true)
	check(hud.is_help_visible(), "wieder einblendbar")

	# Einstellungsmenü: Taste per Tastendruck belegen
	var menu := SettingsMenu.new()
	add_child(menu)
	menu.open()
	(menu.find_child("Taste_kamera_0", true, false) as Button).pressed.emit()
	check(menu.is_listening(), "Menü wartet auf Tastendruck")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	var blank := InputEventKey.new()
	blank.pressed = true
	Input.parse_input_event(blank)
	await frames(2)
	check(menu.is_listening() and InputSetup.get_keys("kamera")[0] == KEY_C, "Tastendruck ohne Code wird ignoriert")
	Input.parse_input_event(key)
	await frames(2)
	check(not menu.is_listening() and InputSetup.get_keys("kamera")[0] == KEY_V, "Kamera per Tastendruck auf V gelegt")
	check((menu.find_child("Taste_kamera_0", true, false) as Button).text == "V", "Button zeigt neue Taste")
	(menu.find_child("Standard", true, false) as Button).pressed.emit()
	check(InputSetup.get_keys("kamera")[0] == KEY_C and InputSetup.get_keys("gas")[0] == KEY_W, "Button „Standard wiederherstellen“")
	menu.queue_free()
	hud.queue_free()
	await frames(1)


func _paint_of(model: Node) -> Color:
	var body: MeshInstance3D = model.find_child("Karosserie", true, false)
	return (body.get_active_material(0) as BaseMaterial3D).albedo_color


func _test_car_selection() -> void:
	print("Fahrzeug- und Lackierungsauswahl")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	Settings.load_settings()
	check(Settings.selected_car == "kompakt" and Settings.selected_livery == 0, "ohne Datei: Kompakt, Lackierung 1")
	var cars := CarCatalog.all()
	check(cars.size() >= 2, "mindestens zwei Fahrzeuge im Katalog")
	var ids := {}
	for c in cars:
		ids[c.id] = true
		check(c.id != "" and c.description != "" and c.liveries.size() >= 2, "%s: Kennung, Beschreibung, ≥2 Lackierungen" % c.display_name)
		check(c.rating_speed in range(1, 6) and c.rating_drift in range(1, 6), "%s: Bewertungen 1–5" % c.display_name)
	check(ids.size() == cars.size(), "Fahrzeug-Kennungen eindeutig")

	Settings.select_car("turbo", 1)
	Settings.selected_car = ""
	Settings.load_settings()
	check(Settings.selected_car == "turbo" and Settings.selected_livery == 1, "Auswahl gespeichert und geladen (Turbo, Lackierung 2)")
	Settings.select_car("turbo", 99)
	check(Settings.selected_livery == CarCatalog.by_id("turbo").liveries.size() - 1, "zu große Lackierungsnummer begrenzt")
	Settings.select_car("gibtsnicht", 2)
	check(Settings.selected_car == "kompakt" and Settings.selected_livery == 0, "unbekanntes Auto -> Standardauto")
	var cfg := ConfigFile.new()
	cfg.load(TEST_SETTINGS)
	cfg.set_value("auswahl", "auto", 42)
	cfg.set_value("auswahl", "lackierung", "rot")
	cfg.save(TEST_SETTINGS)
	Settings.load_settings()
	check(Settings.selected_car == "kompakt" and Settings.selected_livery == 0, "kaputte Auswahl in Datei -> Standard")
	Settings.select_car("turbo", 1)
	Settings.reset_defaults()
	check(Settings.selected_car == "turbo", "„Standard wiederherstellen“ (Steuerung) behält die Fahrzeugwahl")

	# Rennen übernimmt die Auswahl (ohne fest eingestelltes Auto in race.tscn)
	var race: Race = load("res://scenes/race.tscn").instantiate()
	race.save_best = false
	add_child(race)
	await frames(2)
	var turbo := CarCatalog.by_id("turbo")
	check(race.car_stats == turbo and race.car.livery_index == 1, "Rennen startet mit gewähltem Auto + Lackierung")
	check(_paint_of(race.car.get_node("Modell")).is_equal_approx(turbo.liveries[1].paint), "Lackfarbe im Rennen = gewählte Lackierung")
	race.queue_free()
	await frames(2)

	# Auswahlmenü
	var menu := CarSelectMenu.new()
	add_child(menu)
	menu.open()
	await frames(1)
	check(menu.current_stats() == turbo and menu.livery_index == 1, "Menü zeigt gespeicherte Auswahl")
	menu.select_car(menu.car_index + 1)
	check(Settings.selected_car != "turbo" and Settings.selected_livery == 0, "Autowechsel wird sofort gespeichert, Lackierung 1")
	menu.select_car(menu.car_index + cars.size())
	check(menu.current_stats().id == Settings.selected_car, "Wechsel läuft zyklisch")
	menu.select_livery(2)
	await frames(1)
	var cur := menu.current_stats()
	check(Settings.selected_livery == mini(2, cur.liveries.size() - 1), "Lackierung gewählt und gespeichert")
	check(_paint_of(menu._model).is_equal_approx(cur.liveries[Settings.selected_livery].paint), "Vorschau zeigt gewählte Lackierung")
	check(menu._swatches.get_child_count() == cur.liveries.size(), "ein Farbfeld je Lackierung")
	var started := [false]
	menu.start_pressed.connect(func(): started[0] = true)
	(menu.find_child("EtappeStarten", true, false) as Button).pressed.emit()
	check(started[0], "„Etappe starten“ löst Start aus")
	menu.queue_free()
	await frames(1)
	Settings.select_car("kompakt", 0)


func _cleanup_ghost_files() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_BEST))
	var dir := ProjectSettings.globalize_path(TEST_GHOSTS)
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


func _new_race(stats_path: String) -> Race:
	var race: Race = load("res://scenes/race.tscn").instantiate()
	race.best_path = TEST_BEST
	race.ghost_dir = TEST_GHOSTS
	race.car_stats = load(stats_path)
	add_child(race)
	return race


func _test_ghost() -> void:
	print("Bestzeit-Geist")
	_cleanup_ghost_files()
	# --- Aufzeichnung + Interpolation (synthetische Fahrt: 10 m/s geradeaus, Drehung um Y)
	var g := GhostData.new()
	g.interval = 0.1
	var t := 0.0
	while t <= 2.0 + 0.0001:
		g.record(t, Transform3D(Basis(Vector3.UP, t * 0.5), Vector3(0, 1, -10.0 * t)))
		t += 1.0 / 120.0
	check(g.sample_count() == 21, "10 Hz über 2 s -> 21 Proben (%d)" % g.sample_count())
	check(is_equal_approx(g.duration(), 2.0), "Dauer 2 s")
	var mid := g.transform_at(1.05)
	check(mid.origin.distance_to(Vector3(0, 1, -10.5)) < 0.01, "Position zwischen Proben interpoliert")
	check(absf(mid.basis.get_euler().y - 0.525) < 0.01, "Ausrichtung interpoliert")
	check(g.transform_at(99.0).origin.is_equal_approx(g.transform_at(2.0).origin), "nach dem Ende: letzte Probe")
	check(g.transform_at(-1.0).origin.is_equal_approx(Vector3(0, 1, 0)), "vor dem Start: erste Probe")

	# --- Speichern / Laden / kaputte Dateien
	g.time = 83.25
	g.car_id = "kompakt"
	g.livery = 2
	var path := TEST_GHOSTS + "/einzel.geist"
	check(g.save(path) == OK and FileAccess.file_exists(path), "Geist gespeichert")
	var l := GhostData.load_file(path)
	check(l != null and l.sample_count() == 21 and is_equal_approx(l.time, 83.25) and l.livery == 2 and l.car_id == "kompakt", "Geist geladen (Proben, Zeit, Auto, Lackierung)")
	check(l != null and l.transform_at(1.05).origin.distance_to(mid.origin) < 0.001, "geladener Geist spielt identisch ab")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("kein geist")
	f.close()
	check(GhostData.load_file(path) == null, "beschädigte Datei -> kein Geist")
	var old := g.to_dict()
	old["version"] = 0
	check(GhostData.from_dict(old) == null, "veraltete Version -> kein Geist")
	old = g.to_dict()
	old["data"] = PackedFloat32Array([1, 2, 3])
	check(GhostData.from_dict(old) == null, "unvollständige Proben -> kein Geist")
	check(GhostData.load_file(TEST_GHOSTS + "/gibtsnicht.geist") == null, "fehlende Datei -> kein Geist")

	# --- Rennen: Lauf aufzeichnen, als Bestzeit + Geist speichern
	Settings.ghost_enabled = true
	var race := _new_race("res://data/cars/kompakt.tres")
	await frames(2)
	check(race.ghost == null, "ohne Bestzeit kein Geist")
	race._countdown = 0.0
	await frames(2)
	race.car.player_controlled = false
	race.car.throttle_input = 1.0
	await frames(240)
	for gi in range(1, race.stage.gate_offsets.size()):
		race._on_gate_entered(gi, race.car)
	check(race.state == Race.State.FINISHED, "Lauf beendet")
	var gp := race.ghost_path()
	check(FileAccess.file_exists(gp), "Geist zur Bestzeit gespeichert (%s)" % gp.get_file())
	var saved := GhostData.load_file(gp)
	check(saved != null and is_equal_approx(saved.time, race.best_time), "Geist-Zeit = Bestzeit")
	check(saved != null and absf(saved.duration() - race.race_time) <= 0.11, "Aufzeichnung deckt die Fahrzeit ab (%.2f s)" % race.race_time)
	var moved := saved.transform_at(saved.duration()).origin.distance_to(saved.transform_at(0.0).origin) if saved else 0.0
	check(moved > 4.0, "Geist bewegt sich (%.1f m in %.1f s)" % [moved, saved.duration() if saved else 0.0])
	var best1 := race.best_time
	race.queue_free()
	await frames(2)

	# --- Nächster Versuch: Geist wird geladen und läuft synchron zur Fahrzeit
	race = _new_race("res://data/cars/kompakt.tres")
	await frames(2)
	check(is_equal_approx(race.best_time, best1), "Bestzeit geladen")
	check(race.ghost != null and race.ghost.is_inside_tree(), "Geist erscheint beim nächsten Versuch")
	if race.ghost:
		var bodies := race.ghost.find_children("*", "CollisionObject3D", true, false)
		check(bodies.is_empty(), "Geist hat keine Kollision")
		check(race.ghost.material().transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and race.ghost.material().albedo_color.a < 0.5, "Geist halbtransparent")
		race._countdown = 0.0
		await frames(122)
		var expect := race.best_ghost.transform_at(race.race_time).origin
		check(race.ghost.global_position.distance_to(expect) < 0.5, "Geist folgt der Aufzeichnung (t=%.2f s)" % race.race_time)
		check(race.ghost.global_position.distance_to(race.best_ghost.transform_at(0.0).origin) > 1.0, "Geist ist losgefahren")
	# langsamerer Lauf überschreibt den Geist nicht
	race.penalty = 500.0
	for gi in range(1, race.stage.gate_offsets.size()):
		race._on_gate_entered(gi, race.car)
	var after := GhostData.load_file(race.ghost_path())
	check(after != null and is_equal_approx(after.time, best1), "langsamerer Lauf behält alten Geist")
	race.queue_free()
	await frames(2)

	# --- Schalter aus: kein Geist; Einstellung wird gespeichert
	Settings.ghost_enabled = false
	Settings.save_settings()
	Settings.load_settings()
	check(not Settings.ghost_enabled, "Geist-Schalter gespeichert")
	race = _new_race("res://data/cars/kompakt.tres")
	await frames(2)
	check(race.ghost == null and race.best_ghost != null, "Schalter aus -> Geist geladen, aber nicht gezeigt")
	race.queue_free()
	await frames(2)
	# anderes Auto -> eigener Geist (keiner vorhanden)
	Settings.ghost_enabled = true
	race = _new_race("res://data/cars/turbo.tres")
	await frames(2)
	check(race.ghost == null and race.best_time == 0.0, "Geist + Bestzeit getrennt je Fahrzeug")
	race.queue_free()
	await frames(2)
	# Schalter in den Menüs
	var menu := SettingsMenu.new()
	add_child(menu)
	menu.open()
	var sw := menu.find_child("GeistSchalter", true, false) as CheckButton
	check(sw.button_pressed and sw.text.ends_with("An"), "Einstellungsmenü zeigt Geist-Schalter (An)")
	sw.button_pressed = false
	check(not Settings.ghost_enabled and sw.text.ends_with("Aus"), "Schalter im Einstellungsmenü schaltet aus (Text: Aus)")
	Settings.reset_defaults()
	check(Settings.ghost_enabled, "Standard: Geist an")
	menu.queue_free()
	var cs := CarSelectMenu.new()
	add_child(cs)
	cs.open()
	var sw2 := cs.find_child("GeistSchalterAuswahl", true, false) as CheckButton
	sw2.button_pressed = false
	Settings.load_settings()
	check(not Settings.ghost_enabled, "Schalter im Auswahlmenü schaltet aus und speichert")
	sw2.button_pressed = true
	cs.queue_free()
	await frames(1)
	_cleanup_ghost_files()


## Testkurve aus Abschnitten wie im Streckengenerator: ["G", m] / ["L"|"R", grad, radius];
## `bumps` = [[distanz, höhe, breite], ...] (Gauß-Buckel, negative Höhe = Mulde).
func _make_curve(segments: Array, bumps := []) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.5
	c.up_vector_enabled = false
	var pos := Vector3.ZERO
	var heading := 0.0  # 0 = -Z, positiv = nach rechts
	var dist := 0.0
	var pts: Array[Vector3] = [pos]
	for seg in segments:
		var n: int
		var dh := 0.0
		var ds := 2.0
		if seg[0] == "G":
			n = int(seg[1] / 2.0)
		else:
			var ang := deg_to_rad(seg[1])
			n = maxi(1, int(ang * seg[2] / 2.0))
			ds = ang * seg[2] / n
			dh = ang / n * (1.0 if seg[0] == "R" else -1.0)
		for i in n:
			heading += dh * 0.5
			pos += Vector3(sin(heading), 0, -cos(heading)) * ds
			heading += dh * 0.5
			dist += ds
			var p := pos
			for b in bumps:
				p.y += b[1] * exp(-pow((dist - b[0]) / b[2], 2.0) * 2.0)
			pts.append(p)
	for p in pts:
		c.add_point(p)
	return c


func _test_pace_notes() -> void:
	print("Pace Notes")
	var flat := PaceNotes.generate(_make_curve([["G", 400]]))
	check(flat.is_empty(), "Gerade ohne Höhen -> keine Notes (%d)" % flat.size())
	var gentle := PaceNotes.generate(_make_curve([["G", 100], ["R", 8, 300], ["G", 100]]))
	check(gentle.is_empty(), "flacher Knick (8°, R300) wird nicht angesagt")

	var notes := PaceNotes.generate(_make_curve([["G", 200], ["R", 90, 40], ["G", 200], ["L", 180, 12], ["G", 150], ["L", 50, 120], ["G", 100], ["R", 60, 70], ["G", 100]]))
	check(not notes.is_empty() and not notes[0].long, "R90/R40 (63 m) ist nicht lang")
	var summary := ", ".join(notes.map(func(n): return "%s@%d" % [n.text(), roundi(n.offset)]))
	print("    ", summary)
	check(notes.size() == 4, "vier Kurven erkannt (%d)" % notes.size())
	if notes.size() == 4:
		var r := notes[0]
		check(r.kind == PaceNotes.Kind.RIGHT and r.grade == 2, "R90/R40 -> Rechts 2 (%s, R≈%.0f m)" % [r.text(), r.radius])
		check(absf(r.offset - 200.0) < 20.0, "Kurveneingang an der richtigen Stelle (%.0f m)" % r.offset)
		check(absf(r.angle - 90.0) < 15.0, "Winkel ≈ 90° (%.0f°)" % r.angle)
		check(notes[1].kind == PaceNotes.Kind.LEFT and notes[1].grade == 0 and notes[1].text() == "Haarnadel links", "180°/R12 -> Haarnadel links (%s)" % notes[1].text())
		check(notes[1].is_warning() and not notes[3].is_warning(), "enge Kurven als Warnung markiert")
		check(notes[2].kind == PaceNotes.Kind.LEFT and notes[2].grade == 5, "L50/R120 -> Links 5 (%s)" % notes[2].text())
		check(notes[3].kind == PaceNotes.Kind.RIGHT and notes[3].grade == 4, "R60/R70 -> Rechts 4 (%s)" % notes[3].text())
	var lng := PaceNotes.generate(_make_curve([["G", 100], ["L", 90, 80], ["G", 100]]))
	var wide := PaceNotes.generate(_make_curve([["G", 100], ["R", 130, 35], ["G", 100]]))
	check(wide.size() == 1 and wide[0].long, "weit herumführende Kurve (130°) -> lang (%s)" % (wide[0].text() if wide.size() else "-"))
	check(lng.size() == 1 and lng[0].long and lng[0].text() == "Links 4 lang", "lange Kurve (R80, 125 m) -> Links 4 lang (%s)" % (lng[0].text() if lng.size() else "-"))
	check(PaceNotes.grade_for_radius(10.0) == 0 and PaceNotes.grade_for_radius(500.0) == 6, "Stufen-Grenzen")

	var hills := PaceNotes.generate(_make_curve([["G", 500]], [[150, 2.5, 14.0], [340, -2.5, 14.0]]))
	print("    ", ", ".join(hills.map(func(n): return "%s@%d" % [n.text(), roundi(n.offset)])))
	check(hills.size() == 2, "Kuppe + Senke erkannt, keine Flanken-Notes (%d)" % hills.size())
	if hills.size() == 2:
		check(hills[0].kind == PaceNotes.Kind.CREST and absf(hills[0].offset - 150.0) < 8.0, "Kuppe am Scheitel (%.0f m)" % hills[0].offset)
		check(hills[1].kind == PaceNotes.Kind.DIP and absf(hills[1].offset - 340.0) < 8.0, "Senke am Tiefpunkt (%.0f m)" % hills[1].offset)
	var small := PaceNotes.generate(_make_curve([["G", 400]], [[200, 0.4, 30.0]]))
	check(small.is_empty(), "sanfte Welle wird nicht angesagt")

	# Auswahl der nächsten Notes
	var up := PaceNotes.upcoming(notes, 0.0, 2)
	check(up.size() == 2 and up[0] == notes[0] and up[1] == notes[1], "upcoming: die nächsten zwei")
	up = PaceNotes.upcoming(notes, notes[0].offset + notes[0].length * 0.3, 2)
	check(up[0] == notes[0], "laufende Kurve bleibt bis zur Mitte stehen")
	up = PaceNotes.upcoming(notes, notes[0].offset + notes[0].length + 1.0, 2)
	check(up[0] == notes[1], "danach rückt die nächste nach")
	check(PaceNotes.upcoming(notes, 99999.0, 2).is_empty(), "nach der letzten Note: keine")

	# Echte Etappe: Notes passen zur Streckendefinition (wald_01, generate_stage.py)
	var race := _new_race("res://data/cars/kompakt.tres")
	await frames(2)
	var pn := race.pace_notes
	print("    Etappe: ", ", ".join(pn.map(func(n): return "%s@%d" % [n.text(), roundi(n.offset)])))
	var corners := pn.filter(func(n): return n.is_corner())
	var crests := pn.filter(func(n): return n.kind == PaceNotes.Kind.CREST)
	# definiert: 13 Kurven, davon L25/R250 bewusst unter der Ansage-Schwelle
	check(corners.size() >= 11 and corners.size() <= 13, "Etappe: Kurven angesagt (%d von 13 definierten)" % corners.size())
	# geplante Kuppen (generate_stage.py, waagerechte Distanz) – Kurven-Offsets sind 3D-Bogenlänge, daher etwas größer
	for cd in [560.0, 1330.0, 2050.0]:
		var hit := crests.filter(func(n): return n.offset >= cd - 5.0 and n.offset <= cd + 25.0)
		check(hit.size() == 1, "Etappe: geplante Kuppe bei %d m angesagt (%s)" % [cd, ", ".join(hit.map(func(n): return "%d m" % roundi(n.offset)))])
	check(crests.size() == 3, "Etappe: keine zusätzlichen Kuppen (%d)" % crests.size())
	var dips := pn.filter(func(n): return n.kind == PaceNotes.Kind.DIP)
	var near_crest := dips.filter(func(d): return crests.any(func(c): return absf(c.offset - d.offset) < 40.0))
	check(near_crest.is_empty(), "Etappe: keine Flanken-Senken an den Kuppen (%d)" % near_crest.size())
	var tight := corners.filter(func(n): return n.grade <= 2)
	check(tight.size() >= 2, "Etappe: enge Kurven (R35/R40) als Stufe ≤ 2 (%d)" % tight.size())
	var sorted := true
	for i in range(1, pn.size()):
		sorted = sorted and pn[i].offset >= pn[i - 1].offset
	check(sorted, "Notes nach Streckenposition sortiert")

	# HUD zeigt die nächste Note mit Entfernung und die danach
	Settings.show_pace_notes = true
	race.hud.set_pace_notes(PaceNotes.upcoming(pn, pn[0].offset - 123.0, 2), pn[0].offset - 123.0)
	check(race.hud.pace_text() == pn[0].text(), "HUD zeigt nächste Note (%s)" % race.hud.pace_text())
	check(race.hud.pace_distance_text() == "in 120 m", "HUD zeigt Entfernung (%s)" % race.hud.pace_distance_text())
	check(race.hud.pace_next_text() == pn[1].text(), "HUD zeigt die Note danach (%s)" % race.hud.pace_next_text())
	race.hud.set_pace_notes(PaceNotes.upcoming(pn, pn[0].offset - 2.0, 2), pn[0].offset - 2.0)
	check(race.hud.pace_distance_text() == "jetzt", "kurz davor: jetzt")
	race.hud.set_pace_notes(PaceNotes.upcoming(pn, pn[0].offset - 600.0, 2), pn[0].offset - 600.0)
	check(race.hud.pace_text() == "", "weit entfernt: ausgeblendet")
	# im laufenden Rennen aktualisiert
	race._countdown = 0.0
	await frames(3)
	var expect := PaceNotes.upcoming(pn, race.stage.closest_offset(race.car.global_position), 1)
	var shown_ok := expect.is_empty() or race.hud.pace_text() == expect[0].text() or expect[0].offset - race.stage.closest_offset(race.car.global_position) > Hud.PACE_RANGE
	check(shown_ok, "Rennen aktualisiert die Anzeige (%s)" % race.hud.pace_text())
	Settings.show_pace_notes = false
	race.hud.set_pace_notes(PaceNotes.upcoming(pn, pn[0].offset - 50.0, 2), pn[0].offset - 50.0)
	check(race.hud.pace_text() == "", "Schalter aus -> keine Pace Notes")
	Settings.save_settings()
	Settings.load_settings()
	check(not Settings.show_pace_notes, "Pace-Notes-Schalter gespeichert")
	Settings.reset_defaults()
	check(Settings.show_pace_notes, "Standard: Pace Notes an")
	var menu := SettingsMenu.new()
	add_child(menu)
	menu.open()
	var sw := menu.find_child("PaceSchalter", true, false) as CheckButton
	check(sw != null and sw.button_pressed and sw.text.ends_with("An"), "Einstellungsmenü: Pace-Notes-Schalter")
	menu.queue_free()
	race.queue_free()
	await frames(2)
	_cleanup_ghost_files()


## Etappe nach dem Neuerzeugen: Fahrbahn, Gelände, Tore, Zäune, Bäume, Felsen passen zur Mittellinie.
func _test_stage_layout() -> void:
	print("Etappen-Aufbau")
	var race := _new_race("res://data/cars/kompakt.tres")
	await frames(2)
	var st := race.stage
	var worst_ground := 0.0
	var worst_lat := 0.0
	var off := 0.0
	while off < st.length:
		var xf := st.transform_at(off)
		var p := st.to_local(xf.origin)
		worst_ground = maxf(worst_ground, absf(st.terrain_height(p.x, p.z) - p.y))
		# Querneigung der Fahrbahn: Gelände links/rechts am Fahrbahnrand
		var side := xf.basis.x * (st.road_width * 0.5)
		var l := st.to_local(xf.origin - side)
		var r := st.to_local(xf.origin + side)
		worst_lat = maxf(worst_lat, absf(st.terrain_height(l.x, l.z) - st.terrain_height(r.x, r.z)))
		off += 5.0
	check(worst_ground < 0.6, "Gelände unter der Mittellinie folgt der Fahrbahn (max %.2f m)" % worst_ground)
	check(worst_lat < 1.0, "Fahrbahn quer nicht gekippt (max %.2f m Höhenunterschied)" % worst_lat)
	var gates_ok := true
	for gi in st.gate_offsets.size():
		var gate := st.get_node("Tor_%d" % gi) as Node3D
		var exp := st.transform_at(st.gate_offsets[gi]).origin
		gates_ok = gates_ok and gate.global_position.distance_to(exp) < 0.05
	check(gates_ok, "Tore stehen auf der Mittellinie (%d)" % st.gate_offsets.size())
	var min_road := st.road_width * 0.5 + st.shoulder_width
	var fences := (st.get_node("ZaunMulti") as MultiMeshInstance3D).multimesh
	var f_bad := 0
	if fences.instance_count > 0:
		var fp0 := fences.get_instance_transform(0).origin
		print("    DEBUG Zaun0 ", fp0, " Kurve ", st.curve.get_closest_point(fp0), " Gelände ", st.terrain_height(fp0.x, fp0.z), " Stage ", st.global_position, " min_road ", min_road)
	for i in fences.instance_count:
		var fp := fences.get_instance_transform(i).origin
		var cp := st.curve.get_closest_point(fp)
		var lat := Vector2(fp.x - cp.x, fp.z - cp.z).length()
		if lat < min_road or lat > min_road + 4.0 or absf(fp.y - (st.terrain_height(fp.x, fp.z) - 0.05)) > 0.05:
			f_bad += 1
	check(fences.instance_count > 50 and f_bad == 0, "Zäune am Kurvenrand auf dem Gelände (%d Stück, %d daneben)" % [fences.instance_count, f_bad])
	var t_bad := 0
	var t_total := 0
	var t_float := 0
	for k in 4:
		var node := st.get_node_or_null("Baeume_%d" % k) as MultiMeshInstance3D
		if node == null:
			continue
		var mm := node.multimesh
		for i in range(0, mm.instance_count, 7):
			var tp := mm.get_instance_transform(i).origin
			var cp := st.curve.get_closest_point(tp)
			t_total += 1
			if Vector2(tp.x - cp.x, tp.z - cp.z).length() < min_road + 1.5:
				t_bad += 1
			if absf(tp.y - (st.terrain_height(tp.x, tp.z) - 0.2)) > 0.05:
				t_float += 1
	check(t_total > 300 and t_bad == 0, "keine Bäume auf der Fahrbahn (%d geprüft)" % t_total)
	check(t_float == 0, "Bäume stehen auf dem Gelände (%d schweben/versinken)" % t_float)
	var rocks := (st.get_node("FelsenMulti") as MultiMeshInstance3D).multimesh
	var r_bad := 0
	for i in rocks.instance_count:
		var rp := rocks.get_instance_transform(i).origin
		var cp := st.curve.get_closest_point(rp)
		if Vector2(rp.x - cp.x, rp.z - cp.z).length() < min_road + 1.0:
			r_bad += 1
	check(r_bad == 0, "keine Felsen auf der Fahrbahn (%d)" % rocks.instance_count)
	race.queue_free()
	await frames(2)


func _run() -> void:
	for car_path in ["res://data/cars/kompakt.tres", "res://data/cars/turbo.tres"]:
		print("Fahrzeug ", car_path)
		var race: Race = load("res://scenes/race.tscn").instantiate()
		race.save_best = false
		race.car_stats = load(car_path)
		add_child(race)
		await frames(2)
		var stage := race.stage
		var car := race.car
		check(stage.length > 1500.0, "Etappe länger als 1,5 km (%.0f m)" % stage.length)
		check(stage.gate_offsets.size() == stage.checkpoint_count + 2, "Start + Checkpoints + Ziel")
		check(car.get_node_or_null("Modell") != null, "Fahrzeugmodell geladen")

		# Auto setzt sich auf die Federn, fällt nicht durch
		await frames(120)
		var ground := stage.terrain_height(car.global_position.x, car.global_position.z)
		check(car.grounded_wheels == 4, "alle vier Räder am Boden (%d)" % car.grounded_wheels)
		check(car.global_position.y > ground - 1.0, "Auto über dem Gelände")
		check(race.state == Race.State.COUNTDOWN, "Countdown läuft")

		# Countdown überspringen, Vollgas
		race._countdown = 0.0
		await frames(2)
		car.player_controlled = false
		car.throttle_input = 1.0
		await frames(480)
		check(race.state == Race.State.RUNNING, "Rennen läuft")
		check(car.forward_speed > 15.0, "beschleunigt auf > 54 km/h (%.0f km/h)" % car.speed_kmh)
		check(race.race_time > 3.5, "Zeit läuft (%.2f s)" % race.race_time)

		# Bremsen
		car.throttle_input = 0.0
		car.brake_input = 1.0
		await frames(360)
		check(absf(car.forward_speed) < 3.0, "bremst ab (%.1f m/s)" % car.forward_speed)
		car.brake_input = 0.0

		# Handbremse in voller Fahrt erzeugt Rutschen
		car.throttle_input = 1.0
		car.place_at(stage.transform_at(400.0).translated(Vector3.UP * 0.8))
		car.linear_velocity = -car.global_basis.z * 20.0
		await frames(30)
		car.steer_input = 1.0
		car.handbrake_input = true
		var max_slip := 0.0
		for i in 60:
			await frames(1)
			max_slip = maxf(max_slip, car.slip_amount)
		car.steer_input = 0.0
		car.handbrake_input = false
		check(max_slip > 0.2, "Handbremse lässt das Heck rutschen (Schlupf %.2f)" % max_slip)

		# Reset mit Strafe
		race.reset_car()
		check(is_equal_approx(race.penalty, race.reset_penalty), "Reset gibt Zeitstrafe")
		await frames(60)
		check(car.global_position.y > stage.terrain_height(car.global_position.x, car.global_position.z) - 1.0, "nach Reset auf der Strecke")

		# Tore in falscher Reihenfolge zählen nicht, richtige Reihenfolge -> Ziel
		race._on_gate_entered(3, car)
		check(race.next_gate == 1, "falsches Tor ignoriert")
		for gi in range(1, stage.gate_offsets.size()):
			race._on_gate_entered(gi, car)
		check(race.state == Race.State.FINISHED, "Ziel erreicht nach allen Toren")
		check(race.splits.size() == stage.gate_offsets.size() - 1, "Zwischenzeiten + Endzeit erfasst")

		race.queue_free()
		await frames(2)
