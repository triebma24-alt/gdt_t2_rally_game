extends Node
## Fahrbarkeitstest: ein einfacher Autopilot fährt die Etappe ab (Lenken auf einen Punkt voraus,
## Tempo nach Krümmung). Prüft, dass Physik + Strecke ohne Überschlag/Durchfallen bis ins Ziel tragen.
##   GODOT_MCP_RUNTIME=0 Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 120 --path . res://tests/autopilot.tscn [-- auto=turbo] [etappe=wueste_01] [geist=user://autopilot.geist]
## Mit `geist=` wird die Fahrt als Geist-Datei gespeichert (z. B. für Sichtprüfungen der Wiedergabe).
## Mit `beifahrer=<port>` läuft der Handy-Beifahrer-Server (nur 127.0.0.1) mit; ohne --fixed-fps in
## Echtzeit starten, die Adresse steht im Log („BEIFAHRER http://…“), nach dem Ziel 30 s Halt.

@export var car_path := "res://data/cars/kompakt.tres"
@export var time_limit := 400.0
var ghost_out := ""
var stage_id := "wald_01"
var codriver_port := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("auto="):
			car_path = "res://data/cars/%s.tres" % arg.substr(5)
		elif arg.begins_with("geist="):
			ghost_out = arg.substr(6)
		elif arg.begins_with("etappe="):
			stage_id = arg.substr(7)
		elif arg.begins_with("beifahrer="):
			codriver_port = int(arg.substr(10))
	if codriver_port > 0:
		Settings.load_once()
		Settings.codriver_enabled = true  # nur für diesen Lauf, wird nicht gespeichert
		var s := CoDriverServer.sync(get_tree(), "127.0.0.1", codriver_port)
		print("BEIFAHRER http://127.0.0.1:%d/?t=%s" % [s.port, s.token])
	var race: Race = load("res://scenes/race.tscn").instantiate()
	race.save_best = false
	race.car_stats = load(car_path)
	race.stage_scene = load(StageCatalog.by_id(stage_id).scene)
	add_child(race)
	await get_tree().physics_frame
	race._countdown = 0.0
	var car := race.car
	var stage := race.stage
	await get_tree().physics_frame
	car.player_controlled = false
	var max_speed := 0.0
	var t := 0.0
	var log_t := 0.0
	var stuck := 0.0
	var grip_factor := sqrt(Surfaces.grip(stage.road_surface) / Surfaces.grip("schotter"))
	while race.state != Race.State.FINISHED and t < time_limit:
		await get_tree().physics_frame
		t += 1.0 / 120.0
		var off := stage.closest_offset(car.global_position)
		var look := stage.transform_at(off + 12.0 + absf(car.forward_speed) * 0.5).origin
		var local := car.global_transform.affine_inverse() * look
		car.steer_input = clampf(local.x / maxf(-local.z, 1.0) * 2.5, -1.0, 1.0)
		# Kurvigkeit voraus -> Zieltempo
		var a := stage.transform_at(off + 10.0).basis.z
		var b := stage.transform_at(off + 45.0).basis.z
		var bend := a.angle_to(b)
		# wie ein Fahrer: Kurventempo ~ Wurzel aus dem Grip der Piste (Schotter = Bezug, Faktor 1)
		var target := lerpf(38.0, 13.0, clampf(bend / 1.2, 0.0, 1.0)) * grip_factor
		car.throttle_input = 1.0 if car.forward_speed < target else 0.0
		car.brake_input = 1.0 if car.forward_speed > target + 4.0 else 0.0
		max_speed = maxf(max_speed, car.speed_kmh)
		if t - log_t > 10.0:
			log_t = t
			print("  t=%5.1f s  Strecke %5.0f m  %3.0f km/h  Räder %d" % [t, off, car.speed_kmh, car.grounded_wheels])
		stuck = stuck + 1.0 / 120.0 if absf(car.forward_speed) < 1.0 else 0.0
		if stuck > 3.0 or (car.global_basis.y.dot(Vector3.UP) < 0.2 and absf(car.forward_speed) < 2.0):
			print("  Reset bei %.0f m (%s)" % [off, "festgefahren" if stuck > 3.0 else "Überschlag"])
			race.reset_car()
			stuck = 0.0
	var ok := race.state == Race.State.FINISHED
	print("AUTOPILOT %s/%s: %s, Zeit %s, Resets %d, Vmax %.0f km/h" % [
		stage_id, car_path.get_file(), "ZIEL" if ok else "NICHT IM ZIEL", Hud.format_time(race.race_time + race.penalty),
		roundi(race.penalty / race.reset_penalty), max_speed])
	if ok and ghost_out != "" and race.best_ghost:
		print("Geist gespeichert: %s (%d Proben, Fehler %d)" % [ghost_out, race.best_ghost.sample_count(), race.best_ghost.save(ghost_out)])
	if codriver_port > 0:
		await get_tree().create_timer(30.0).timeout
		CoDriverServer.shutdown()
	get_tree().quit(0 if ok else 1)
