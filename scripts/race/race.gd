class_name Race
extends Node3D
## Ablauf einer Einzeletappe auf Zeit (ADR 0003):
## Countdown -> Fahrt mit Zwischenzeiten an Checkpoints -> Ziel; Reset (R) mit Zeitstrafe;
## Bestzeit + Bestzwischenzeiten je Etappe/Auto in user://bestzeiten.cfg,
## Bestzeit-Geist (Aufzeichnung der Bestfahrt) in user://geister/ (ADR 0009).

enum State { COUNTDOWN, RUNNING, FINISHED }

@export var stage_scene: PackedScene
@export var car_stats: CarStats
@export var livery_index := 0
@export var reset_penalty := 3.0
@export var countdown_seconds := 3.0
## Bestzeiten + Geister laden/speichern (in Tests aus oder auf Testpfade umgeleitet).
@export var save_best := true
@export var best_path := "user://bestzeiten.cfg"
@export var ghost_dir := "user://geister"
## Abtastintervall der Geist-Aufzeichnung (s).
@export var ghost_interval := 0.1

var stage: StageBuilder
var car: Car
var camera: CameraRig
var hud: Hud

var state := State.COUNTDOWN
var race_time := 0.0
var penalty := 0.0
var next_gate := 1
var splits: PackedFloat32Array = []
var best_time := 0.0
var best_splits: PackedFloat32Array = []
var _countdown := 0.0
var _last_count := -1

## Aufzeichnung des laufenden Versuchs und geladener Bestzeit-Geist (falls vorhanden).
var recording := GhostData.new()
var best_ghost: GhostData
var ghost: GhostCar
var effects: CarEffects
var audio: CarAudio
## Pace Notes der Etappe (aus der Mittellinie berechnet).
var pace_notes: Array[PaceNotes.Note] = []


func _ready() -> void:
	InputSetup.ensure()
	process_mode = Node.PROCESS_MODE_ALWAYS  # Pause-Taste muss auch pausiert funktionieren
	if stage_scene == null:
		# Auswahl aus dem Menü (Settings) – Tests können stage_scene direkt setzen
		stage_scene = load(Settings.selected_stage_info().scene)
	if car_stats == null:
		# Auswahl aus dem Menü (Settings) – Tests setzen car_stats direkt
		car_stats = Settings.selected_stats()
		livery_index = Settings.selected_livery
	stage = stage_scene.instantiate()
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stage)
	stage.gate_entered.connect(_on_gate_entered)
	pace_notes = PaceNotes.generate(stage.curve, stage.start_offset - 10.0, stage.finish_offset)

	car = Car.new()
	car.name = "Auto"
	car.stats = car_stats
	car.livery_index = livery_index
	car.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(car)
	car.place_at(_start_transform())

	effects = CarEffects.new()
	effects.setup(car)
	effects.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(effects)
	audio = CarAudio.new()
	audio.setup(car)
	audio.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(audio)

	camera = CameraRig.new()
	camera.name = "Kamera"
	camera.target = car
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(camera)
	camera.current = true
	camera.snap()

	hud = Hud.new()
	add_child(hud)
	hud.resume_pressed.connect(_toggle_pause)
	hud.restart_pressed.connect(restart)
	hud.quit_pressed.connect(to_main_menu)

	_load_best()
	hud.set_best(best_time)
	_spawn_ghost()
	_begin_countdown()
	# Handy-Beifahrer (ADR 0014): nur wenn eingeschaltet; Live-Daten dieses Rennens anmelden
	if CoDriverServer.sync(get_tree()):
		CoDriverServer.attach(self)


func _exit_tree() -> void:
	CoDriverServer.detach(self)


## Signal vom Handy-Beifahrer: kurzer Hinweis + Doppelton.
func codriver_hint(text: String) -> void:
	hud.show_message(text, "Beifahrer", 1.2)
	audio.play("hinweis", 0.8)


func _start_transform() -> Transform3D:
	var xf := stage.transform_at(stage.start_offset - 6.0)
	xf.origin += Vector3.UP * 0.9
	return xf


func _begin_countdown() -> void:
	state = State.COUNTDOWN
	race_time = 0.0
	penalty = 0.0
	next_gate = 1
	splits.clear()
	recording = GhostData.new()
	recording.interval = ghost_interval
	recording.car_id = car_stats.id
	recording.livery = livery_index
	_countdown = countdown_seconds
	_last_count = -1
	car.controls_enabled = false
	hud.set_time(0.0)
	hud.set_penalty(0.0)


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	match state:
		State.COUNTDOWN:
			_countdown -= delta
			var n := ceili(_countdown)
			if n != _last_count and n > 0:
				_last_count = n
				hud.show_message(str(n), stage.stage_title, 0.0)
				audio.play("countdown", 0.8)
			if _countdown <= 0.0:
				state = State.RUNNING
				car.controls_enabled = true
				recording.record(0.0, car.global_transform)
				hud.show_message("LOS!", "", 1.0)
				audio.play("los", 0.9)
		State.RUNNING:
			race_time += delta
			recording.record(race_time, car.global_transform)
			if ghost:
				ghost.set_time(race_time)
			hud.set_time(race_time + penalty)
			if car.global_position.y < stage.min_height - 30.0:
				reset_car()
	hud.set_car_state(car)
	var off := stage.closest_offset(car.global_position)
	hud.set_progress((off - stage.start_offset) / (stage.finish_offset - stage.start_offset))
	hud.set_pace_notes(PaceNotes.upcoming(pace_notes, off, 2) if state != State.FINISHED else [], off)


func _unhandled_input(event: InputEvent) -> void:
	if hud.is_settings_open():
		return
	if event.is_action_pressed("pause"):
		_toggle_pause()
	elif get_tree().paused:
		return
	elif event.is_action_pressed("zuruecksetzen") and state == State.RUNNING:
		reset_car()
	elif event.is_action_pressed("neustart") and state == State.FINISHED:
		restart()


func _toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	hud.show_pause(p)
	camera.update_mouse_mode(p)


## Auto zurück auf die Strecke (nicht über das nächste Tor hinaus), Zeitstrafe.
func reset_car() -> void:
	var off := stage.closest_offset(car.global_position)
	if next_gate < stage.gate_offsets.size():
		off = minf(off, stage.gate_offsets[next_gate] - 4.0)
	var xf := stage.transform_at(maxf(off - 4.0, 2.0))
	xf.origin += Vector3.UP * 0.9
	car.place_at(xf)
	camera.snap()
	penalty += reset_penalty
	hud.set_penalty(penalty)
	audio.play("reset", 0.7)
	hud.show_message("+%d s" % roundi(reset_penalty), "Zurückgesetzt", 1.0)


func to_main_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_gate_entered(index: int, body: Node3D) -> void:
	if body != car or state != State.RUNNING or index != next_gate:
		return
	var t := race_time + penalty
	var last := stage.gate_offsets.size() - 1
	next_gate += 1
	if index == last:
		_finish(t)
		return
	splits.append(t)
	var sub := "Zwischenzeit %d: %s" % [index, Hud.format_time(t)]
	var si := splits.size() - 1
	if si < best_splits.size():
		sub += "   (" + Hud.format_delta(t - best_splits[si]) + ")"
	hud.show_message("", sub, 2.5)


func _finish(t: float) -> void:
	state = State.FINISHED
	car.controls_enabled = false
	splits.append(t)
	var sub := "%s: Neustart · %s: Menü" % [InputSetup.keys_text("neustart"), InputSetup.keys_text("pause")]
	var title := "ZIEL  " + Hud.format_time(t)
	var new_best := best_time <= 0.0 or t < best_time
	audio.play("bestzeit" if new_best else "ziel", 0.9)
	if new_best:
		if best_time > 0.0:
			title += "\nNeue Bestzeit! (" + Hud.format_delta(t - best_time) + ")"
		else:
			title += "\nErste Bestzeit!"
		best_time = t
		best_splits = splits.duplicate()
		recording.record(race_time, car.global_transform)
		recording.time = t
		best_ghost = recording
		_save_best()
		hud.set_best(best_time)
	else:
		title += "\n(" + Hud.format_delta(t - best_time) + ")"
	hud.show_message(title, sub, 0.0)


func _key() -> String:
	return "%s|%s" % [stage.stage_title, car_stats.display_name]


## Datei des Geists für diese Etappe + dieses Auto, z. B. user://geister/Herbstwald_Etappe_1__kompakt.geist
func ghost_path() -> String:
	var slug := stage.stage_title.replace("–", "").replace(" ", "_").validate_filename()
	while slug.contains("__"):
		slug = slug.replace("__", "_")
	return "%s/%s__%s.geist" % [ghost_dir, slug.trim_suffix("_"), car_stats.id]


func _load_best() -> void:
	if not save_best:
		return
	var cfg := ConfigFile.new()
	if cfg.load(best_path) != OK:
		return
	best_time = cfg.get_value(_key(), "zeit", 0.0)
	best_splits = PackedFloat32Array(cfg.get_value(_key(), "zwischenzeiten", []))
	if best_time > 0.0:
		var g := GhostData.load_file(ghost_path())
		# Nur ein Geist, der zur gespeicherten Bestzeit gehört, wird abgespielt
		if g and is_equal_approx(g.time, best_time):
			best_ghost = g


func _save_best() -> void:
	if not save_best:
		return
	var cfg := ConfigFile.new()
	cfg.load(best_path)
	cfg.set_value(_key(), "zeit", best_time)
	cfg.set_value(_key(), "zwischenzeiten", Array(best_splits))
	cfg.save(best_path)
	if best_ghost:
		var err := best_ghost.save(ghost_path())
		if err != OK:
			push_warning("Geist konnte nicht gespeichert werden: %s" % error_string(err))


## Beliebige Geist-Datei abspielen (Sichtprüfung, z. B. mit Autopilot-Fahrt `geist=`).
func use_ghost_file(path: String) -> bool:
	var g := GhostData.load_file(path)
	if g == null:
		return false
	best_ghost = g
	_spawn_ghost()
	return ghost != null


func _spawn_ghost() -> void:
	if best_ghost == null or not Settings.ghost_enabled:
		return
	if ghost:
		ghost.queue_free()
	ghost = GhostCar.new()
	ghost.process_mode = Node.PROCESS_MODE_PAUSABLE
	ghost.setup(best_ghost, car_stats)
	ghost.player = car
	add_child(ghost)
