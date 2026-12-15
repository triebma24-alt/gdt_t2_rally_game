extends Node
## Showcase-Clips für das Gameplay-Video (Projektabschluss). Ein Aufruf = ein Clip; aufgenommen mit
## Godots Movie Maker (siehe tools/projektende/make_video.sh):
##   GODOT_MCP_RUNTIME=0 Godot_v4.8-stable_win64_console.exe --path . res://tests/showcase.tscn \
##     --resolution 1920x1080 --write-movie build/video/<clip>.avi --fixed-fps 30 --quit-after <bilder> -- clip=<name>
## Ein einfacher Autopilot fährt (wie tests/autopilot.gd), dazu je Clip gezielte Aktionen.
## Schreibt nichts in die echten Einstellungen/Bestzeiten (nur user://showcase_*).

const CLIPS := {
	# Etappe, Auto, Startpunkt in m (-1 = normaler Start mit Countdown, -2 = Start ohne Countdown,
	# -3 = 120 m vor dem Ziel, -4 = 70 m vor der ersten engen Kurve ab 300 m), Anfangstempo m/s
	"menue": {},
	"start": {"stage": "wald_01", "car": "kompakt", "offset": -1.0, "speed": 0.0},
	"drift": {"stage": "wald_01", "car": "turbo", "offset": -4.0, "speed": 19.0},  # -4 = vor der ersten engen Kurve
	"cockpit": {"stage": "wueste_01", "car": "kompakt", "offset": 860.0, "speed": 22.0},
	"sprung": {"stage": "wueste_01", "car": "turbo", "offset": 300.0, "speed": 30.0},
	"schnee": {"stage": "schnee_01", "car": "turbo", "offset": 500.0, "speed": 18.0},
	"geist": {"stage": "tal_01", "car": "kompakt", "offset": -2.0, "speed": 0.0},
	"beifahrer": {"stage": "tal_01", "car": "turbo", "offset": 520.0, "speed": 20.0},
	"ziel": {"stage": "wald_01", "car": "turbo", "offset": -3.0, "speed": 24.0},  # -3 = 120 m vor dem Ziel
}
const GHOST_FILE := "user://showcase_tal_turbo.geist"

var clip := "start"
var race: Race
var t := 0.0
var _done := {}
var _handbrake_until := -1.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("clip="):
			clip = arg.substr(5)
	# eigene Einstellungsdatei: Menüklicks/Schalter ändern nie die echten Einstellungen des Spielers
	Settings.path = "user://showcase_settings.cfg"
	Settings.load_once()
	if clip == "menue":
		_menu_clip()
		return
	var c: Dictionary = CLIPS[clip]
	# nur im Speicher – nichts wird gespeichert
	Settings.show_help = clip == "start"
	Settings.show_pace_notes = true
	Settings.ghost_enabled = true
	Settings.codriver_enabled = clip == "beifahrer"
	if Settings.codriver_enabled:
		CoDriverServer.sync(get_tree(), "127.0.0.1", 18830)
	race = load("res://scenes/race.tscn").instantiate()
	race.best_path = "user://showcase_bestzeiten.cfg"
	race.ghost_dir = "user://showcase_geister"
	race.save_best = clip == "ziel"
	race.car_stats = load("res://data/cars/%s.tres" % c.car)
	race.stage_scene = load(StageCatalog.by_id(c.stage).scene)
	add_child(race)
	await get_tree().physics_frame
	race.car.player_controlled = false
	if c.offset != -1.0:
		race._countdown = 0.0
	var start_at: float = c.offset
	if c.offset == -3.0:
		start_at = race.stage.finish_offset - 120.0
	elif c.offset == -4.0:
		for n in race.pace_notes:
			if n.offset > 300.0 and n.is_corner() and n.grade <= 3:
				start_at = n.offset - 70.0
				break
	if start_at >= 0.0:
		var xf := race.stage.transform_at(start_at)
		race.car.place_at(xf.translated(Vector3(0, 0.9, 0)))
		race.car.linear_velocity = -xf.basis.z * c.speed
		race.camera.snap()
	if clip == "geist":
		race.use_ghost_file(GHOST_FILE)
	if clip == "ziel":
		# kurz vor dem Ziel: alle Checkpoints gelten als durchfahren, alte Bestzeit 1:40
		race.next_gate = race.stage.gate_offsets.size() - 1
		race.race_time = 84.0
		race.best_time = 100.0


## Hauptmenü: Etappen durchblättern, Fahrzeugwahl öffnen, Auto + Lackierung wechseln.
func _menu_clip() -> void:
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	var tl := get_tree()
	for i in [1, 2, 3, 0]:
		await tl.create_timer(1.1).timeout
		menu.select_stage(i)
	await tl.create_timer(1.0).timeout
	menu._open_car_select()
	for step in [[1, 0], [1, 1], [1, 2], [0, 1]]:
		await tl.create_timer(1.1).timeout
		menu._car_select.select_car(step[0])
		menu._car_select.select_livery(step[1])


func _physics_process(delta: float) -> void:
	if race == null or race.car == null:
		return
	t += delta
	_drive()
	match clip:
		"cockpit":
			_once("cockpit_an", 1.5, func(): race.camera.toggle_mode())
			_once("cockpit_aus", 6.3, func(): race.camera.toggle_mode())
		"beifahrer":
			_once("signal", 3.0, func():
				var off := race.stage.closest_offset(race.car.global_position)
				var nx := PaceNotes.upcoming(race.pace_notes, off, 1)
				if not nx.is_empty():
					CoDriverServer.current.send_signal(race.pace_notes.find(nx[0])))


func _once(key: String, at: float, f: Callable) -> void:
	if t >= at and not _done.has(key):
		_done[key] = true
		f.call()


## Autopilot wie in tests/autopilot.gd, dazu Handbremse in engen Kurven (sieht nach Rallye aus, staubt).
func _drive() -> void:
	var car := race.car
	var stage := race.stage
	var off := stage.closest_offset(car.global_position)
	var look := stage.transform_at(off + 12.0 + absf(car.forward_speed) * 0.5).origin
	var local := car.global_transform.affine_inverse() * look
	car.steer_input = clampf(local.x / maxf(-local.z, 1.0) * 2.5, -1.0, 1.0)
	var a := stage.transform_at(off + 10.0).basis.z
	var b := stage.transform_at(off + 45.0).basis.z
	var bend := a.angle_to(b)
	var grip := sqrt(Surfaces.grip(stage.road_surface) / Surfaces.grip("schotter"))
	var target := lerpf(38.0, 13.0, clampf(bend / 1.2, 0.0, 1.0)) * grip
	if clip == "sprung":
		target = 32.0  # volle Fahrt über die Kuppe
	if clip == "geist":
		target *= 0.92  # etwas langsamer als der Geist (Turbo), damit er sichtbar davonzieht
	car.throttle_input = 1.0 if car.forward_speed < target else 0.0
	car.brake_input = 1.0 if car.forward_speed > target + 4.0 else 0.0
	# Handbremse am Kurveneingang enger Kurven (Stufe ≤ 4): Heck kommt, Staub fliegt
	if clip in ["drift", "schnee"]:
		for n in PaceNotes.upcoming(race.pace_notes, off - 2.0, 1):
			if n.offset - off < 6.0 and n.grade <= 4 and n.is_corner() and not _done.has(n):
				_done[n] = true
				_handbrake_until = t + 0.7
	car.handbrake_input = t < _handbrake_until
