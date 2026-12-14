extends Node
## Headless-Tests (als Szene starten, damit Autoloads/Importe vorhanden sind):
##   GODOT_MCP_RUNTIME=0 Godot_v4.8-stable_win64_console.exe --headless --fixed-fps 120 --path . res://tests/run_tests.tscn

var _failures := 0


func _ready() -> void:
	await _run()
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
