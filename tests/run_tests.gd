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
	await _test_stages()
	for e in StageCatalog.all():
		await _test_stage_layout(e.id)
	await _test_effects_audio()
	await _test_qr()
	await _test_codriver()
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


func _new_race(stats_path: String, stage_id := "") -> Race:
	var race: Race = load("res://scenes/race.tscn").instantiate()
	race.best_path = TEST_BEST
	race.ghost_dir = TEST_GHOSTS
	race.car_stats = load(stats_path)
	if stage_id != "":
		race.stage_scene = load(StageCatalog.by_id(stage_id).scene)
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
func _test_stage_layout(stage_id: String) -> void:
	print("Etappen-Aufbau ", stage_id)
	var race := _new_race("res://data/cars/kompakt.tres", stage_id)
	await frames(2)
	var st := race.stage
	var worst_ground := 0.0
	var worst_ground_at := 0.0
	var worst_above := -INF
	var worst_lat := 0.0
	var off := 0.0
	while off < st.length:
		var xf := st.transform_at(off)
		var p := st.to_local(xf.origin)
		var gd := st.terrain_height(p.x, p.z) - p.y
		worst_above = maxf(worst_above, gd)
		if -gd > worst_ground:
			worst_ground = -gd
			worst_ground_at = off
		# Querneigung der Fahrbahn: Gelände links/rechts am Fahrbahnrand
		var side := xf.basis.x * (st.road_width * 0.5)
		var l := st.to_local(xf.origin - side)
		var r := st.to_local(xf.origin + side)
		worst_lat = maxf(worst_lat, absf(st.terrain_height(l.x, l.z) - st.terrain_height(r.x, r.z)))
		off += 5.0
	check(worst_above < 0.0, "Gelände ragt nirgends durch die Fahrbahn (höchstens %.2f m darunter)" % -worst_above)
	check(worst_ground < 1.0, "Gelände unter der Mittellinie folgt der Fahrbahn, Schürze deckt (max %.2f m bei %.0f m)" % [worst_ground, worst_ground_at])
	check(worst_lat < 1.0, "Fahrbahn quer nicht gekippt (max %.2f m Höhenunterschied)" % worst_lat)
	var gates_ok := true
	for gi in st.gate_offsets.size():
		var gate := st.get_node("Tor_%d" % gi) as Node3D
		var exp := st.transform_at(st.gate_offsets[gi]).origin
		gates_ok = gates_ok and gate.global_position.distance_to(exp) < 0.05
	check(gates_ok, "Tore stehen auf der Mittellinie (%d)" % st.gate_offsets.size())
	var min_road := st.road_width * 0.5 + st.shoulder_width
	# MultiMesh-Lagen sind im Headless-Renderer nicht lesbar -> Kollisionskörper prüfen (gleiche Stellen;
	# Zaun-Körper 0,6 m über dem Fuß, Stämme 2 m, Felsen 0,3·Größe)
	var f_bad := 0
	var fences := st.get_node("Zaeune").get_children()
	for cs in fences:
		var fp: Vector3 = cs.position - Vector3.UP * 0.6
		var cp := st.curve.get_closest_point(fp)
		var lat := Vector2(fp.x - cp.x, fp.z - cp.z).length()
		if lat < min_road or lat > min_road + 4.0 or absf(fp.y - (st.terrain_height(fp.x, fp.z) - 0.05)) > 0.05:
			f_bad += 1
	check(fences.size() > 30 and f_bad == 0, "Zäune am Kurvenrand auf dem Gelände (%d Stück, %d daneben)" % [fences.size(), f_bad])
	var t_bad := 0
	var t_float := 0
	var t_min := INF
	var trunks := st.get_node("Baumstaemme").get_children()
	for cs in trunks:
		var tp: Vector3 = cs.position - Vector3.UP * 2.0
		var cp := st.curve.get_closest_point(tp)
		var td := Vector2(tp.x - cp.x, tp.z - cp.z).length()
		t_min = minf(t_min, td)
		if td < min_road + 3.0:
			t_bad += 1
		if absf(tp.y - (st.terrain_height(tp.x, tp.z) - 0.2)) > 0.05:
			t_float += 1
	check(trunks.size() > st.tree_count * 0.05 and t_bad == 0, "Bäume mit Abstand zur Fahrbahn (%d Stämme, nächster %.1f m von der Mitte)" % [trunks.size(), t_min])
	check(t_float == 0, "Bäume stehen auf dem Gelände (%d schweben/versinken)" % t_float)
	var r_bad := 0
	var rocks := st.get_node("Felsen").get_children()
	for cs in rocks:
		var rp: Vector3 = cs.position
		var cp := st.curve.get_closest_point(rp)
		if Vector2(rp.x - cp.x, rp.z - cp.z).length() < min_road + 1.0:
			r_bad += 1
	check(rocks.size() > 50 and r_bad == 0, "keine Felsen auf der Fahrbahn (%d, %d zu nah)" % [rocks.size(), r_bad])
	var tri_ok := true
	for n in ["Zaeune", "Baumstaemme", "Felsen"]:
		tri_ok = tri_ok and st.get_node(n).get_meta("hindernis", "") != ""
	check(tri_ok, "Hindernisse markiert (Zaun/Baum/Fels für Anprall-Ton)")
	if not st.shrub_models.is_empty():
		var shrubs := st.find_children("Bodendecker_*", "MultiMeshInstance3D", false, false)
		var shrub_n := 0
		for sh in shrubs:
			shrub_n += (sh as MultiMeshInstance3D).multimesh.instance_count
		check(shrub_n > st.shrub_count * 0.8, "Bodendecker gestreut (%d)" % shrub_n)
		check(st.find_children("*", "CollisionObject3D", true, false).all(func(b): return not String(b.name).begins_with("Bodendecker")), "Bodendecker ohne Kollision")
	race.queue_free()
	await frames(2)


## Betrag der Frequenz `hz` im Signal (Goertzel, normiert) – prüft Tonhöhen ohne FFT.
func _goertzel(sig: PackedVector2Array, hz: float, rate: float) -> float:
	var w := TAU * hz / rate
	var c := 2.0 * cos(w)
	var s1 := 0.0
	var s2 := 0.0
	for v in sig:
		var s0 := v.x + c * s1 - s2
		s2 = s1
		s1 = s0
	return sqrt(maxf(s1 * s1 + s2 * s2 - c * s1 * s2, 0.0)) / sig.size()


func _rms(sig: PackedVector2Array) -> float:
	var e := 0.0
	for v in sig:
		e += v.x * v.x
	return sqrt(e / maxf(sig.size(), 1))


func _max_step(sig: PackedVector2Array) -> float:
	var m := 0.0
	for i in range(1, sig.size()):
		m = maxf(m, absf(sig[i].x - sig[i - 1].x))
	return m


func _test_effects_audio() -> void:
	print("Partikel + Ton")
	# --- Einmal-Effekte
	var all_ok := true
	for n in Sfx.NAMES:
		var smp := Sfx.samples(n)
		var peak := 0.0
		for v in smp:
			peak = maxf(peak, absf(v))
		all_ok = all_ok and smp.size() > 1000 and smp.size() < Sfx.RATE * 2 and peak > 0.1 and peak <= 1.0
	check(all_ok, "Effektklänge erzeugt, hörbar, ohne Übersteuerung (%d)" % Sfx.NAMES.size())
	var wav := Sfx.stream("ziel")
	check(wav.data.size() == Sfx.samples("ziel").size() * 2 and Sfx.stream("ziel") == wav, "WAV 16 bit, zwischengespeichert")

	# --- Motor: Tonhöhe folgt der Drehzahl, Last macht lauter, weiche Übergänge
	var eng := EngineSynth.new(22050.0)
	eng.target_rpm = 1500.0
	eng.rpm = 1500.0
	var lo := eng.render(11025)
	var f_lo := EngineSynth.firing_hz(1500.0)
	check(_goertzel(lo, f_lo, 22050.0) > 3.0 * _goertzel(lo, f_lo * 1.37, 22050.0), "Motor: Grundton bei %.0f Hz (1500 U/min)" % f_lo)
	eng.target_rpm = 6000.0
	eng.rpm = 6000.0
	var hi := eng.render(11025)
	var f_hi := EngineSynth.firing_hz(6000.0)
	check(_goertzel(hi, f_hi, 22050.0) > 3.0 * _goertzel(hi, f_lo, 22050.0), "Motor: bei 6000 U/min Grundton %.0f Hz" % f_hi)
	eng.target_load = 0.0
	eng.cur_load = 0.0
	var idle_rms := _rms(eng.render(8000))
	eng.target_load = 1.0
	eng.cur_load = 1.0
	var load_rms := _rms(eng.render(8000))
	check(load_rms > idle_rms * 1.3, "Motor unter Last lauter (%.2f > %.2f)" % [load_rms, idle_rms])
	eng.target_rpm = 1000.0
	var jump := eng.render(220)  # 10 ms nach Gaswegnahme
	check(eng.rpm > 4000.0, "Drehzahl fällt geglättet, nicht sprunghaft (%.0f nach 10 ms)" % eng.rpm)
	eng.render(22050)
	check(absf(eng.rpm - 1000.0) < 50.0, "Drehzahl erreicht das Ziel (%.0f)" % eng.rpm)
	var peak_e := 0.0
	for v in hi + jump:
		peak_e = maxf(peak_e, absf(v.x))
	check(peak_e <= 0.81 and _max_step(jump) < 0.5, "Motor ohne Übersteuerung/Knackser (Spitze %.2f)" % peak_e)

	# --- Reifen
	var ts := TireSynth.new(22050.0)
	ts.kind = TireSynth.Kind.LOOSE
	ts.target_amount = 0.0
	check(_rms(ts.render(4000)) < 0.001, "Reifen still ohne Rutschen")
	ts.target_amount = 1.0
	ts.amount = 1.0
	var loose := _rms(ts.render(8000))
	check(loose > 0.05, "Schotter knirscht beim Rutschen (%.2f)" % loose)
	ts.kind = TireSynth.Kind.SQUEAL
	var sq := ts.render(8000)
	check(_goertzel(sq, 880.0, 22050.0) > 3.0 * _goertzel(sq, 300.0, 22050.0), "Asphalt quietscht um 880 Hz")
	check(TireSynth.kind_for("schotter") == TireSynth.Kind.LOOSE and TireSynth.kind_for("gras") == TireSynth.Kind.SOFT and TireSynth.kind_for("asphalt") == TireSynth.Kind.SQUEAL, "Reifengeräusch je Untergrund")

	# --- Staub-Formel
	var st := {"grounded": true, "surface": "schotter", "skid": 1.0, "front": false, "driven": false, "slip": 0.0}
	var k_slide := CarEffects.dust_intensity(st, 15.0, 0.0)
	check(k_slide > 0.6, "Driften auf Schotter: viel Staub (%.2f)" % k_slide)
	st.skid = 0.0
	var k_roll := CarEffects.dust_intensity(st, 25.0, 0.0)
	check(k_roll > 0.05 and k_roll < 0.4, "zügig auf Schotter: leichte Staubfahne (%.2f)" % k_roll)
	check(CarEffects.dust_intensity(st, 3.0, 0.0) == 0.0, "langsam ohne Rutschen: kein Staub")
	st.surface = "asphalt"
	st.skid = 1.0
	check(CarEffects.dust_intensity(st, 15.0, 0.0) == 0.0, "Asphalt: kein Staub")
	st.surface = "gras"
	check(CarEffects.dust_intensity(st, 15.0, 0.0) < k_slide, "Gras staubt weniger als Schotter")
	st.grounded = false
	check(CarEffects.dust_intensity(st, 15.0, 0.0) == 0.0, "Rad in der Luft: kein Staub")

	# --- Im Rennen
	Settings.volume_engine = 0.8
	var race := _new_race("res://data/cars/kompakt.tres")
	await frames(2)
	check(race.effects != null and race.audio != null, "Rennen hat Staub und Ton")
	race.countdown_seconds = 3.0
	await frames(int(3.2 * 120))
	var cd := Array(race.audio.played).count("countdown")
	check(cd == 3 and race.audio.played.has("los"), "Countdown-Töne 3·kurz + LOS (%d)" % cd)
	var car := race.car
	car.player_controlled = false
	race.audio.update_targets(0.0)
	check(absf(race.audio.engine.target_rpm - EngineSynth.IDLE_RPM) < 1.0, "Stand ohne Gas: Leerlauf")
	car.throttle_input = 1.0
	await frames(2)
	race.audio.update_targets(0.0)
	check(race.audio.engine.target_rpm > 1500.0 and race.audio.engine.target_load > 0.9, "Gas: Drehzahl und Last steigen (%.0f)" % race.audio.engine.target_rpm)
	var shifted := false
	var max_gear := 1
	for i in 600:
		await get_tree().physics_frame
		race.audio.update_targets(1.0 / 120.0)
		max_gear = maxi(max_gear, car.gear)
		if race.audio.is_shifting():
			shifted = true
			check(race.audio.engine.target_load == 0.0, "beim Hochschalten kurz Gas weg")
			break
	check(shifted, "Hochschalten erkannt (Gang %d)" % max_gear)
	# Driften mit Handbremse auf Schotter -> Staub an den Hinterrädern + Reifengeräusch
	for i in 240:
		await get_tree().physics_frame
	car.steer_input = 1.0
	car.handbrake_input = true
	var dust_seen := false
	var tire_seen := 0.0
	var color_ok := false
	for i in 90:
		await get_tree().physics_frame
		race.audio.update_targets(1.0 / 120.0)
		tire_seen = maxf(tire_seen, race.audio.tires.target_amount)
		for w in 4:
			if race.effects.emitter(w).emitting and race.effects.intensity(w) > 0.3:
				dust_seen = true
				var dc := race.effects.dust_color(w)
				var exp_c: Color = Surfaces.DATA[car.wheel_states()[w].surface]["dust"]
				color_ok = color_ok or (is_equal_approx(dc.r, exp_c.r) and is_equal_approx(dc.g, exp_c.g))
	check(dust_seen, "Driften wirbelt Staub auf")
	check(color_ok, "Staubfarbe passt zum Untergrund")
	check(tire_seen > 0.3, "Reifen rutschen hörbar (%.2f)" % tire_seen)
	var mat := race.effects.emitter(0).draw_pass_1.surface_get_material(0) as StandardMaterial3D
	check(mat.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED and mat.distance_fade_min_distance >= 2.0, "Staub blendet nahe der Kamera aus (Sicht frei)")
	car.steer_input = 0.0
	car.handbrake_input = false
	car.throttle_input = 0.0
	# Reset-Ton
	race.reset_car()
	check(race.audio.played.has("reset"), "Reset-Ton")
	await frames(30)
	check(not race.effects.emitter(0).emitting and not race.effects.emitter(2).emitting, "nach Stillstand kein Staub")

	# Sprung: aus 3 m Höhe fallen lassen -> Landung (Staubstoß + Ton)
	var landings := [0.0]
	car.landed.connect(func(sv: float): landings[0] = sv)
	var before := race.effects.landing_count()
	car.place_at(race.stage.transform_at(300.0).translated(Vector3.UP * 3.0))
	for i in 150:
		await get_tree().physics_frame
	check(landings[0] > 0.3, "Landung erkannt (Stärke %.2f)" % landings[0])
	check(race.effects.landing_count() > before, "Landung wirbelt Staub auf")
	check(race.audio.played.has("landung"), "Landegeräusch")

	# Anprall: Hindernis-Wand vor das Auto stellen und hineinfahren
	var hits := []
	car.impact.connect(func(sv: float, kind: String): hits.append([sv, kind]))
	var xf := race.stage.transform_at(600.0)
	car.place_at(xf.translated(Vector3.UP * 0.9))
	var wall := StaticBody3D.new()
	wall.set_meta("hindernis", "zaun")
	var ws := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 3, 1)
	ws.shape = box
	wall.add_child(ws)
	race.add_child(wall)
	wall.global_transform = Transform3D(xf.basis, xf.origin - xf.basis.z * 25.0 + Vector3.UP * 1.5)
	car.throttle_input = 1.0
	for i in 480:
		await get_tree().physics_frame
		if not hits.is_empty():
			break
	car.throttle_input = 0.0
	check(not hits.is_empty() and hits[0][1] == "zaun", "Anprall an Hindernis erkannt (%s)" % str(hits))
	check(race.audio.played.has("aufprall_hart") or race.audio.played.has("aufprall_weich"), "Anprallgeräusch")
	wall.queue_free()
	# Ziel -> Bestzeit-Klang
	for gi in range(1, race.stage.gate_offsets.size()):
		race._on_gate_entered(gi, car)
	check(race.audio.played.has("bestzeit"), "Ziel mit neuer Bestzeit: Fanfare")
	race.queue_free()
	await frames(2)
	_cleanup_ghost_files()

	# --- Lautstärken
	Settings.set_volume("motor", 0.5)
	check(absf(AudioSetup.bus_linear(AudioSetup.BUS_ENGINE) - 0.5) < 0.01, "Motor-Bus auf 50 %")
	Settings.set_volume("effekte", 0.0)
	check(AudioSetup.bus_linear(AudioSetup.BUS_EFFECTS) == 0.0, "Effekte 0 % = stumm")
	Settings.set_volume("gesamt", 1.7)
	check(Settings.volume_master == 1.0, "Lautstärke begrenzt auf 100 %")
	Settings.load_settings()
	check(is_equal_approx(Settings.volume_engine, 0.5) and Settings.volume_effects == 0.0, "Lautstärken gespeichert und geladen")
	var cfg := ConfigFile.new()
	cfg.load(TEST_SETTINGS)
	cfg.set_value("audio", "motor", "laut")
	cfg.save(TEST_SETTINGS)
	Settings.load_settings()
	check(is_equal_approx(Settings.volume_engine, Settings.DEFAULT_VOLUME), "ungültiger Wert -> Standard")
	Settings.reset_defaults()
	check(Settings.volume_effects == Settings.DEFAULT_VOLUME and AudioSetup.bus_linear(AudioSetup.BUS_EFFECTS) > 0.7, "Standard wiederherstellen: Ton 80 %")
	var menu := SettingsMenu.new()
	add_child(menu)
	menu.open()
	var sl := menu.find_child("Lautstaerke_motor", true, false) as HSlider
	check(sl != null and is_equal_approx(sl.value, 80.0), "Einstellungsmenü: Motor-Regler auf 80")
	sl.value = 35.0
	check(is_equal_approx(Settings.volume_engine, 0.35), "Regler setzt die Lautstärke (35 %)")
	await frames(2)
	var panel := menu.get_child(1) as Control
	var vp := menu.get_viewport_rect().size
	check(panel.size.x <= vp.x and panel.size.y <= vp.y, "Menü passt auf 1920×1080 (%.0f×%.0f)" % [panel.size.x, panel.size.y])
	Settings.reset_defaults()
	menu.queue_free()
	await frames(1)


func _test_stages() -> void:
	print("Etappen")
	var ids := {}
	for e in StageCatalog.all():
		ids[e.id] = true
		var sc: PackedScene = load(e.scene)
		var inst := sc.instantiate() as StageBuilder
		check(inst != null and inst.stage_title == e.title, "%s: Szene + Titel passen (%s)" % [e.id, inst.stage_title if inst else "-"])
		var path := inst.get_node("Mittellinie") as Path3D
		check(path.curve.resource_path == e.curve, "%s: Mittellinie aus %s" % [e.id, e.curve.get_file()])
		var l := StageCatalog.length_of(e.id)
		check(l > 1500.0 and l < 4000.0, "%s: Länge %.0f m" % [e.id, l])
		inst.free()
	check(ids.size() == StageCatalog.all().size() and ids.size() >= 2, "Etappen-Kennungen eindeutig (%d Etappen)" % ids.size())
	# Auswahl speichern/laden
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	Settings.load_settings()
	check(Settings.selected_stage == "wald_01", "ohne Datei: erste Etappe")
	Settings.select_stage("wueste_01")
	Settings.load_settings()
	check(Settings.selected_stage == "wueste_01", "Etappenwahl gespeichert und geladen")
	Settings.select_stage("gibtsnicht")
	check(Settings.selected_stage == "wald_01", "unbekannte Etappe -> erste")
	Settings.select_stage("wueste_01")
	Settings.reset_defaults()
	check(Settings.selected_stage == "wueste_01", "Standard wiederherstellen behält die Etappe")
	# Rennen nutzt die Auswahl
	var race := _new_race("res://data/cars/kompakt.tres")
	await frames(2)
	check(race.stage.stage_title == "Wüstenpiste – Etappe 1", "Rennen startet die gewählte Etappe")
	race.queue_free()
	await frames(2)
	for sid in STAGE_PLAN:
		await _test_stage_plan(sid)
	var kompakt: CarStats = load("res://data/cars/kompakt.tres")
	check(StageCatalog.best_time("wald_01", kompakt, TEST_BEST) == 0.0, "Wald-Bestzeit von den anderen Etappen unberührt")
	# Hauptmenü: Etappenwahl
	Settings.select_stage("wald_01")
	var mm: MainMenu = load("res://scenes/main_menu.tscn").instantiate()
	add_child(mm)
	await frames(1)
	var name_l := mm.find_child("EtappenName", true, false) as Label
	var info_l := mm.find_child("EtappenInfo", true, false) as Label
	check(name_l.text == "Herbstwald – Etappe 1" and info_l.text.begins_with("Wald/Herbst"), "Menü zeigt gewählte Etappe (%s)" % info_l.text)
	var top_before: Color = mm._bg_gradient.get_color(0)
	(mm.find_child("NaechsteEtappe", true, false) as Button).pressed.emit()
	check(name_l.text == "Wüstenpiste – Etappe 1" and Settings.selected_stage == "wueste_01", "▶ wechselt zur Wüste und speichert")
	check(info_l.text.contains("Bestzeit 0") or info_l.text.contains("Bestzeit –"), "Info zeigt Bestzeit-Feld (%s)" % info_l.text)
	check(mm._bg_gradient.get_color(0) != top_before, "Hintergrund passt sich der Umgebung an")
	var seen := ["wald_01", "wueste_01"]
	for k in StageCatalog.all().size() - 2:
		(mm.find_child("NaechsteEtappe", true, false) as Button).pressed.emit()
		seen.append(Settings.selected_stage)
	check(seen == StageCatalog.all().map(func(e): return e.id), "▶ läuft alle Etappen der Reihe nach durch (%s)" % ", ".join(seen))
	(mm.find_child("NaechsteEtappe", true, false) as Button).pressed.emit()
	check(Settings.selected_stage == "wald_01", "▶ am Ende springt zur ersten Etappe")
	(mm.find_child("VorherigeEtappe", true, false) as Button).pressed.emit()
	check(Settings.selected_stage == StageCatalog.all()[-1].id, "◀ rückwärts zyklisch")
	mm.queue_free()
	Settings.select_stage("wald_01")
	await frames(1)
	_cleanup_ghost_files()


# ---------------------------------------------------------------- Handy-Beifahrer (ADR 0014)

func _test_qr() -> void:
	print("QR-Code")
	# Formatinformation Stufe M, Masken 0–7 (Tabelle aus ISO/IEC 18004)
	var fmt := ["101010000010010", "101000100100101", "101111001111100", "101101101001011",
		"100010111111001", "100000011001110", "100111110010111", "100101010100000"]
	var fmt_ok := true
	for m in 8:
		fmt_ok = fmt_ok and String.num_int64(QrCode.format_bits(0, m), 2).lpad(15, "0") == fmt[m]
	check(fmt_ok, "Formatinformation (Stufe M, 8 Masken) wie in der Norm")
	# Reed-Solomon: bekanntes Beispiel „HELLO WORLD“, Version 1-M
	var data := PackedByteArray([32, 91, 11, 120, 209, 114, 220, 77, 67, 64, 236, 17, 236, 17, 236, 17])
	var ecc := QrCode.rs_ecc(data, 10)
	check(ecc == PackedByteArray([196, 35, 39, 119, 235, 215, 231, 226, 93, 23]), "Reed-Solomon wie Referenzbeispiel (%s)" % str(ecc))
	var url := "http://192.168.178.23:8765/?t=0123456789abcdef"
	var q := QrCode.encode(url)
	check(q != null and q.version == 4 and q.size == 33, "Adresse passt in Version 4 (33×33) – %s" % (str(q.version) if q else "null"))
	# Finder-Muster in drei Ecken, Taktlinien, dunkles Modul
	var finder_ok := true
	for c in [Vector2i(0, 0), Vector2i(q.size - 7, 0), Vector2i(0, q.size - 7)]:
		for y in 7:
			for x in 7:
				var d := maxi(absi(x - 3), absi(y - 3))
				finder_ok = finder_ok and q.is_dark(c.x + x, c.y + y) == (d != 2)
	check(finder_ok, "Finder-Muster in drei Ecken")
	var timing_ok := true
	for i in range(8, q.size - 8):
		timing_ok = timing_ok and q.is_dark(i, 6) == (i % 2 == 0) and q.is_dark(6, i) == (i % 2 == 0)
	check(timing_ok and q.is_dark(8, q.size - 8), "Taktlinien + dunkles Modul")
	# Formatinformation aus der Matrix lesen (beide Kopien) und Daten vollständig zurücklesen
	var f1 := 0
	var f2 := 0
	for i in 15:
		var b1: bool
		if i < 6:
			b1 = q.is_dark(8, i)
		elif i == 6:
			b1 = q.is_dark(8, 7)
		elif i == 7:
			b1 = q.is_dark(8, 8)
		elif i == 8:
			b1 = q.is_dark(7, 8)
		else:
			b1 = q.is_dark(14 - i, 8)
		var b2 := q.is_dark(q.size - 1 - i, 8) if i < 8 else q.is_dark(8, q.size - 15 + i)
		f1 |= int(b1) << i
		f2 |= int(b2) << i
	check(f1 == QrCode.format_bits(0, q.mask) and f2 == f1, "Formatinformation in beiden Kopien (Maske %d)" % q.mask)
	check(_qr_read(q) == url, "QR-Code zurückgelesen = Adresse (Demaskieren, Zickzack, Blöcke, Fehlerkorrektur)")
	check(QrCode.encode("x".repeat(107)) == null and QrCode.encode("x".repeat(106)).version == 6, "Kapazität: 106 Bytes (Version 6), mehr -> null")
	var img := q.to_image(6, 3)
	check(img.get_width() == (33 + 6) * 6 and img.get_pixel(0, 0).r > 0.9 and img.get_pixel(18, 18).r < 0.1, "Bild mit Ruhezone (%d px)" % img.get_width())
	await frames(1)


## Liest Bytes aus einem QR-Code zurück (unabhängig vom Erzeuger-Bitstrom: Matrix -> Codewörter -> Daten).
func _qr_read(q: QrCode) -> String:
	var fn: Array = q._fn
	var bits: Array[int] = []
	var right := q.size - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in q.size:
			for j in 2:
				var x := right - j
				var y := q.size - 1 - vert if ((right + 1) & 2) == 0 else vert
				if fn[y][x] == 0:
					var dark := q.is_dark(x, y)
					var inv := false
					match q.mask:
						0: inv = (x + y) % 2 == 0
						1: inv = y % 2 == 0
						2: inv = x % 3 == 0
						3: inv = (x + y) % 3 == 0
						4: inv = (x / 3 + y / 2) % 2 == 0
						5: inv = x * y % 2 + x * y % 3 == 0
						6: inv = (x * y % 2 + x * y % 3) % 2 == 0
						7: inv = ((x + y) % 2 + x * y % 3) % 2 == 0
					bits.append(int(dark != inv))
		right -= 2
	var cw := PackedByteArray()
	for i in range(0, bits.size() - 7, 8):
		var b := 0
		for k in 8:
			b = (b << 1) | bits[i + k]
		cw.append(b)
	var t: Array = QrCode.VERSIONS_M[q.version]
	var blocks: int = t[2]
	var ec_len: int = t[1]
	var per: int = (int(t[0]) - ec_len * blocks) / blocks
	var data := PackedByteArray()
	for b in blocks:
		var d := PackedByteArray()
		var e := PackedByteArray()
		for i in per:
			d.append(cw[i * blocks + b])
		for i in ec_len:
			e.append(cw[per * blocks + i * blocks + b])
		if QrCode.rs_ecc(d, ec_len) != e:
			return "<Fehlerkorrektur passt nicht>"
		data.append_array(d)
	if data[0] >> 4 != 0b0100:
		return "<kein Byte-Modus>"
	var n := ((data[0] & 0xF) << 4) | (data[1] >> 4)
	var out := PackedByteArray()
	for i in n:
		out.append(((data[1 + i] & 0xF) << 4) | (data[2 + i] >> 4))
	return out.get_string_from_utf8()


## Einfache HTTP-Anfrage an den lokalen Server (der Server läuft im selben Prozess weiter).
func _http(port: int, method: String, path: String, raw := "") -> Dictionary:
	var peer := StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1", port)
	var t := 0
	while peer.get_status() == StreamPeerTCP.STATUS_CONNECTING and t < 300:
		await frames(1)
		peer.poll()
		t += 1
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return {"code": -1, "body": "", "head": ""}
	var req := raw if raw != "" else "%s %s HTTP/1.1\r\nHost: handy\r\n\r\n" % [method, path]
	peer.put_data(req.to_utf8_buffer())
	var buf := PackedByteArray()
	t = 0
	while t < 600:
		await frames(1)
		t += 1
		peer.poll()
		# Godot meldet „getrennt“ erst, wenn keine Bytes mehr anstehen -> nichts geht verloren
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var n := peer.get_available_bytes()
		if n > 0:
			buf.append_array(peer.get_data(n)[1])
	var text := buf.get_string_from_utf8()
	var head := text.get_slice("\r\n\r\n", 0)
	return {"code": int(head.get_slice(" ", 1)) if head != "" else -1, "head": head, "body": text.substr(head.length() + 4)}


func _test_codriver() -> void:
	print("Handy-Beifahrer")
	# Standard: aus -> kein Server, Solo-Fahren unverändert
	Settings.reset_defaults()
	check(not Settings.codriver_enabled, "Handy-Beifahrer standardmäßig aus")
	var race := _new_race("res://data/cars/kompakt.tres", "wald_01")
	await frames(2)
	check(CoDriverServer.current == null and get_tree().root.get_node_or_null("Beifahrer") == null, "ohne Einschalten kein Server")
	race.queue_free()
	await frames(2)
	# Adressfilter
	var local_ok := CoDriverServer.is_local_ip("192.168.1.20") and CoDriverServer.is_local_ip("10.0.0.5") \
		and CoDriverServer.is_local_ip("172.20.1.1") and CoDriverServer.is_local_ip("127.0.0.1") \
		and CoDriverServer.is_local_ip("::ffff:192.168.0.9") and CoDriverServer.is_local_ip("::1") \
		and CoDriverServer.is_local_ip("fe80::1")
	var public_no := not CoDriverServer.is_local_ip("8.8.8.8") and not CoDriverServer.is_local_ip("172.32.0.1") \
		and not CoDriverServer.is_local_ip("192.169.1.1") and not CoDriverServer.is_local_ip("2001:db8::1") \
		and not CoDriverServer.is_local_ip("::ffff:1.2.3.4") and not CoDriverServer.is_local_ip("abc")
	check(local_ok and public_no, "nur private/Loopback-Adressen werden bedient")
	check(Array(CoDriverServer.lan_addresses()).all(func(ip): return CoDriverServer.is_local_ip(ip) and not ip.begins_with("127.")),
		"angezeigte Adressen sind LAN-Adressen (%s)" % ", ".join(CoDriverServer.lan_addresses()))
	# Einschalten (Test nur auf Loopback, damit keine Firewall-Abfrage erscheint)
	Settings.codriver_enabled = true
	var s := CoDriverServer.sync(get_tree(), "127.0.0.1", 18765)
	await frames(2)
	check(s != null and s.is_running() and s.port >= 18765 and s.token.length() == 16, "Server läuft (Port %d, Token %d Zeichen)" % [s.port if s else 0, s.token.length() if s else 0])
	check(s.get_parent() == get_tree().root and s.name == "Beifahrer", "Server hängt an der Wurzel (überlebt Szenenwechsel)")
	check(CoDriverServer.sync(get_tree(), "127.0.0.1", 18765) == s, "erneutes sync startet keinen zweiten Server")
	var port := s.port
	var tk := s.token
	var r := await _http(port, "GET", "/?t=" + tk)
	check(r.code == 200 and r.head.contains("text/html") and r.body.contains("<canvas") and r.body.contains("/api/status") and r.body.contains("/api/signal"),
		"Webseite ausgeliefert (%d, %d Bytes)" % [r.code, r.body.length()])
	check(r.head.contains("Content-Length: %d" % r.body.to_utf8_buffer().size()), "Content-Length stimmt (UTF-8)")
	r = await _http(port, "GET", "/api/status")
	var r2 := await _http(port, "GET", "/api/status?t=falsch")
	check(r.code == 403 and r2.code == 403, "Daten ohne bzw. mit falschem Token: 403")
	r = await _http(port, "GET", "/api/status?t=" + tk)
	check(r.code == 200 and JSON.parse_string(r.body).rennen == false, "ohne Rennen: rennen = false")
	r = await _http(port, "GET", "/../etc/passwd")
	r2 = await _http(port, "DELETE", "/")
	check(r.code == 404 and r2.code == 405, "unbekannter Pfad 404, falsche Methode 405")
	r = await _http(port, "", "", "GET /" + "a".repeat(5000))
	check(r.code == 413, "zu lange Anfrage abgewiesen (%d)" % r.code)
	# Rennen meldet sich an
	race = _new_race("res://data/cars/kompakt.tres", "wald_01")
	await frames(3)
	check(s.race() == race, "Rennen beim Server angemeldet")
	r = await _http(port, "GET", "/api/etappe?t=" + tk)
	var st = JSON.parse_string(r.body)
	check(r.code == 200 and st.rennen and st.titel == "Herbstwald – Etappe 1", "Etappe: Titel")
	check(absi(st.punkte.size() - int(race.stage.length / 8.0) - 1) <= 2 and st.tore.size() == race.stage.gate_offsets.size(),
		"Etappe: Karte %d Punkte, %d Tore" % [st.punkte.size(), st.tore.size()])
	var p0 := race.stage.curve.sample_baked(0.0)
	check(absf(st.punkte[0][0] - p0.x) < 0.11 and absf(st.punkte[0][1] - p0.z) < 0.11, "Karte in Etappenkoordinaten")
	check(st.notes.size() == race.pace_notes.size() and st.notes[0].text == race.pace_notes[0].text()
		and st.notes.all(func(n): return n.art in ["links", "rechts", "kuppe", "senke"]), "Etappe: alle %d Pace Notes mit Text/Art" % st.notes.size())
	r = await _http(port, "GET", "/api/status?t=" + tk)
	var js = JSON.parse_string(r.body)
	var lp := race.stage.to_local(race.car.global_position)
	check(js.rennen and js.zustand == "countdown" and absf(js.x - lp.x) < 0.5 and absf(js.z - lp.z) < 0.5, "Status: Position des Autos (%.1f, %.1f)" % [js.x, js.z])
	var up := PaceNotes.upcoming(race.pace_notes, race.stage.closest_offset(race.car.global_position), 4)
	check(js.naechste.size() == up.size() and int(js.naechste[0].i) == race.pace_notes.find(up[0])
		and absf(js.naechste[0].dist - (up[0].offset - js.offset)) <= 1.0, "Status: nächste Notes mit Entfernung (%s)" % str(js.naechste))
	check(s.is_connected_phone(), "Handy gilt nach Abfrage als verbunden")
	# Auto weiter vorn: Position, Richtung und Notes folgen
	race._countdown = 0.0
	await frames(2)
	var xf := race.stage.transform_at(900.0)
	race.car.place_at(xf.translated(Vector3(0, 0.9, 0)))
	await frames(6)
	r = await _http(port, "GET", "/api/status?t=" + tk)
	js = JSON.parse_string(r.body)
	var fwd: Vector3 = -xf.basis.z
	var heading := atan2(fwd.x, -fwd.z)
	check(js.zustand == "laeuft" and absf(js.offset - 900.0) < 4.0 and absf(angle_difference(js.richtung, heading)) < 0.15,
		"Status folgt dem Auto (Strecke %.0f m, Richtung %.2f/%.2f)" % [js.offset, js.richtung, heading])
	check(js.naechste.size() > 0 and js.naechste[0].dist >= -60 and race.pace_notes[int(js.naechste[0].i)].offset > 850.0, "nächste Note voraus")
	# Signal vom Handy
	var played_before: int = race.audio.played.size()
	r = await _http(port, "POST", "/api/signal?n=2&t=" + tk)
	await frames(1)
	check(r.code == 200 and s.signals[-1] == race.pace_notes[2].text() and race.hud._center.text == race.pace_notes[2].text()
		and race.hud._sub.text == "Beifahrer", "Signal: Hinweis im Spiel (%s)" % race.hud._center.text)
	check(race.audio.played.size() > played_before and race.audio.played[-1] == "hinweis", "Signal: Hinweiston")
	r = await _http(port, "POST", "/api/signal?n=3&t=" + tk)
	r2 = await _http(port, "GET", "/api/signal?n=3&t=" + tk)
	check(r.code == 429 and r2.code == 405, "Signal: Sperrzeit 429, nur POST")
	OS.delay_msec(int(CoDriverServer.SIGNAL_COOLDOWN * 1000) + 50)
	r = await _http(port, "POST", "/api/signal?n=99999&t=" + tk)
	check(r.code == 400, "Signal: ungültige Note 400")
	# Pausenmenü: Server antwortet weiter, QR-Anzeige sichtbar
	race._toggle_pause()
	await frames(2)
	r = await _http(port, "GET", "/api/status?t=" + tk)
	check(r.code == 200 and JSON.parse_string(r.body).pause == true, "auch in der Pause erreichbar")
	var panel := race.hud.find_child("BeifahrerAnzeige", true, false) as CoDriverPanel
	panel.refresh()
	check(panel != null and panel.is_visible_in_tree() and panel.url_text().begins_with("http://") and panel.url_text().ends_with(":%d/" % port)
		and panel.qr_texture() != null, "Pausenmenü zeigt QR-Code und Adresse (%s)" % panel.url_text())
	await frames(1)
	var vr := race.hud.get_viewport().get_visible_rect()
	check(vr.encloses(panel.get_global_rect()), "QR-Anzeige liegt ganz im Bild (%s)" % str(panel.get_global_rect()))
	race.hud.open_settings()
	panel.refresh()
	check(not panel.visible, "QR-Anzeige verschwindet, solange die Einstellungen offen sind")
	race.hud._settings.close()
	race._toggle_pause()
	# Rennen endet -> abgemeldet, Server läuft weiter
	race.queue_free()
	await frames(3)
	r = await _http(port, "GET", "/api/status?t=" + tk)
	r2 = await _http(port, "POST", "/api/signal?n=0&t=" + tk)
	check(s.race() == null and JSON.parse_string(r.body).rennen == false and r2.code == 409, "Rennende: abgemeldet, Handy wartet")
	# Einstellung speichern/laden
	Settings.save_settings()
	Settings.codriver_enabled = false
	Settings.load_settings()
	check(Settings.codriver_enabled, "Einstellung gespeichert und geladen")
	var menu := SettingsMenu.new()
	add_child(menu)
	menu.open()
	await frames(1)
	var sw := menu.find_child("BeifahrerSchalter", true, false) as CheckButton
	check(sw != null and sw.button_pressed, "Schalter im Einstellungsmenü")
	# Ausschalten -> Port frei, Knoten weg
	sw.button_pressed = false
	await frames(3)
	check(not Settings.codriver_enabled and CoDriverServer.current == null and get_tree().root.get_node_or_null("Beifahrer") == null,
		"Ausschalten beendet den Server")
	var probe := TCPServer.new()
	check(probe.listen(port, "127.0.0.1") == OK, "Port %d wieder frei" % port)
	probe.stop()
	r = await _http(port, "GET", "/")
	check(r.code == -1, "keine Antwort mehr nach dem Ausschalten")
	menu.queue_free()
	Settings.reset_defaults()
	await frames(1)


## Plan je Etappe (aus generate_stage.py): geplante Kuppen (m), Anzahl Kurvenabschnitte,
## Untergrund Piste/Gelände, erwartete Deko-Modelle.
const STAGE_PLAN := {
	"wueste_01": {"crests": [400.0, 760.0, 1180.0, 1700.0, 2120.0], "corners": 8, "road": "schotter", "terrain": "sand"},
	"schnee_01": {"crests": [470.0, 1050.0, 1720.0], "corners": 10, "road": "schnee", "terrain": "tiefschnee"},
	"tal_01": {"crests": [620.0, 1480.0], "corners": 11, "road": "schotter", "terrain": "gras"},
}


func _test_stage_plan(sid: String) -> void:
	var plan: Dictionary = STAGE_PLAN[sid]
	var info := StageCatalog.by_id(sid)
	print("Etappe ", sid)
	var race := _new_race("res://data/cars/kompakt.tres", sid)
	await frames(2)
	var st := race.stage
	check(st.stage_title == info.title, "%s: Titel %s" % [sid, st.stage_title])
	check(st.road_surface == plan.road and st.terrain_surface == plan.terrain and Surfaces.DATA.has(plan.terrain),
		"%s: Piste %s, daneben %s" % [sid, st.road_surface, st.terrain_surface])
	check(Surfaces.grip(plan.terrain) <= Surfaces.grip(plan.road), "%s: neben der Piste nicht griffiger" % sid)
	check(TireSynth.kind_for(plan.road) != TireSynth.Kind.NONE and TireSynth.kind_for(plan.terrain) != TireSynth.Kind.NONE,
		"%s: Reifengeräusch für beide Untergründe" % sid)
	check(Surfaces.DATA[plan.terrain]["dust"].a > 0.0, "%s: Staub/Schneestaub neben der Piste" % sid)
	var crests := race.pace_notes.filter(func(n): return n.kind == PaceNotes.Kind.CREST)
	var corners := race.pace_notes.filter(func(n): return n.is_corner())
	print("    ", ", ".join(race.pace_notes.map(func(n): return "%s@%d" % [n.text(), roundi(n.offset)])))
	var crest_hit := 0
	for cd in plan.crests:
		if crests.any(func(n): return n.offset >= cd - 5.0 and n.offset <= cd + 25.0):
			crest_hit += 1
	check(crest_hit == plan.crests.size(), "%s: alle %d geplanten Kuppen angesagt (%d)" % [sid, plan.crests.size(), crest_hit])
	check(corners.size() >= plan.corners - 3 and corners.size() <= plan.corners + 1,
		"%s: Kurven angesagt (%d, geplant %d Abschnitte)" % [sid, corners.size(), plan.corners])
	# Auto steht beim Start auf der Piste
	await frames(30)
	check(race.car.current_surface == plan.road, "%s: Auto startet auf der Piste (%s)" % [sid, race.car.current_surface])
	# eigene Bestzeit + eigener Geist
	race._countdown = 0.0
	await frames(3)
	race.car.global_position = st.to_global(st.transform_at(st.start_offset + 20.0).origin) + Vector3.UP * 0.6
	await frames(12)
	for gi in range(1, st.gate_offsets.size()):
		race._on_gate_entered(gi, race.car)
	var kompakt: CarStats = load("res://data/cars/kompakt.tres")
	check(StageCatalog.best_time(sid, kompakt, TEST_BEST) > 0.0, "%s: eigene Bestzeit gespeichert" % sid)
	var gp := race.ghost_path()
	check(FileAccess.file_exists(gp) and gp.get_file().begins_with(info.title.split(" ")[0]), "%s: eigener Geist %s" % [sid, gp.get_file()])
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
