class_name Car
extends RigidBody3D
## Arcade-Rallyeauto mit vier Raycast-Rädern (ADR 0004).
##
## Je Rad: Strahl nach unten -> Feder/Dämpfer; Reifenkräfte (Seitenführung + Antrieb/Bremse)
## werden durch Reibwert(Untergrund) x Radlast begrenzt (Reibkreis) -> Rutschen/Driften.

signal surface_changed(surface: String)
## Aufsetzen nach einem Sprung; Stärke 0..1 aus der Sinkgeschwindigkeit (ADR 0011).
signal landed(strength: float)
## Anprall an ein Hindernis (Metadatum `hindernis`: zaun, baum, fels); Stärke 0..1 aus dem Geschwindigkeitsverlust.
signal impact(strength: float, kind: String)

## Mindestflugzeit (s), ab der ein Aufsetzen als Landung zählt.
const LANDING_MIN_AIR := 0.18

@export var stats: CarStats
@export var livery_index := 0
## Liest die Tastatur selbst (false z. B. für Tests, dann Eingaben per Code setzen).
@export var player_controlled := true

# Eingaben (0..1 bzw. -1..1)
var throttle_input := 0.0
var brake_input := 0.0
var steer_input := 0.0
var handbrake_input := false
var controls_enabled := true

# Zustand für HUD/Kamera/Effekte
var forward_speed := 0.0          ## m/s, vorwärts positiv
var speed_kmh := 0.0
var gear := 1
var rpm := 0.0                    ## 0..1 innerhalb des Gangs
var grounded_wheels := 0
var slip_amount := 0.0            ## 0..1, wie stark das Auto rutscht
var current_surface := ""
var reversing := false

var cockpit_anchor: Marker3D
var cabin_node: Node3D

var _wheels: Array[Dictionary] = []
var _steer := 0.0
var _model: Node3D
## Flugzeit seit dem letzten Bodenkontakt (s).
var air_time := 0.0
var _prev_velocity := Vector3.ZERO
var _impact_cooldown := 0.0


func _ready() -> void:
	if stats == null:
		stats = load("res://data/cars/kompakt.tres")
	_setup_body()
	_setup_model()
	_setup_wheels()
	contact_monitor = true
	max_contacts_reported = 4


func _setup_body() -> void:
	mass = stats.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = stats.center_of_mass
	continuous_cd = true
	can_sleep = false
	angular_damp = 0.6
	var pm := PhysicsMaterial.new()
	pm.friction = 0.25
	pm.bounce = 0.05
	physics_material_override = pm

	var body := CollisionShape3D.new()
	body.name = "KarosserieForm"
	var box := BoxShape3D.new()
	box.size = stats.body_size
	body.shape = box
	body.position = stats.body_offset
	add_child(body)

	var cabin := CollisionShape3D.new()
	cabin.name = "KabinenForm"
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(stats.body_size.x * 0.82, 0.45, stats.body_size.z * 0.42)
	cabin.shape = cbox
	cabin.position = stats.body_offset + Vector3(0, stats.body_size.y / 2 + 0.22, 0.45)
	add_child(cabin)

	cockpit_anchor = Marker3D.new()
	cockpit_anchor.name = "CockpitKamera"
	cockpit_anchor.position = Vector3(0, 0.82, -0.2)
	add_child(cockpit_anchor)


func _setup_model() -> void:
	_model = build_model(stats, livery_index)
	if _model == null:
		return
	add_child(_model)
	cabin_node = _model.find_child("Kabine", true, false)


func _setup_wheels() -> void:
	var defs := [
		["Rad_VL", -1.0, stats.wheel_front_z, true],
		["Rad_VR", 1.0, stats.wheel_front_z, true],
		["Rad_HL", -1.0, stats.wheel_rear_z, false],
		["Rad_HR", 1.0, stats.wheel_rear_z, false],
	]
	for d in defs:
		var front: bool = d[3]
		var driven: bool = (stats.drive == 2) or (stats.drive == 0 and front) or (stats.drive == 1 and not front)
		var visual: Node3D = _model.find_child(d[0], true, false) if _model else null
		_wheels.append({
			"name": d[0],
			"mount": Vector3(d[1] * stats.wheel_half_track, stats.wheel_mount_y, d[2]),
			"front": front,
			"driven": driven,
			"visual": visual,
			"prev_comp": 0.0,
			"dist": stats.suspension_rest + stats.wheel_radius,
			"grounded": false,
			"spin": 0.0,
			"surface": "",
			"slip": 0.0,
			"skid": 0.0,
			"contact": Vector3.ZERO,
		})


func _physics_process(delta: float) -> void:
	if player_controlled:
		_read_input()
	if not controls_enabled:
		throttle_input = 0.0
		steer_input = 0.0
		brake_input = 1.0
		handbrake_input = true

	var b := global_basis
	var up := b.y
	var fwd := -b.z
	forward_speed = linear_velocity.dot(fwd)
	speed_kmh = forward_speed * 3.6
	var top := stats.top_speed_kmh / 3.6
	var speed_frac := clampf(absf(forward_speed) / top, 0.0, 1.0)

	# Lenkung: Tastatur-Glättung, geschwindigkeitsabhängiger Einschlag
	var rate := stats.steer_speed * (1.6 if signf(steer_input) != signf(_steer) or steer_input == 0.0 else 1.0)
	_steer = move_toward(_steer, steer_input, rate * delta)
	var max_angle := deg_to_rad(lerpf(stats.max_steer_deg, stats.high_speed_steer_deg, clampf(absf(forward_speed) / 33.0, 0.0, 1.0)))
	var steer_angle := _steer * max_angle

	# Automatik / Rückwärtsgang
	var drive_force := 0.0
	var brake_amount := 0.0
	if controls_enabled and brake_input > 0.0 and forward_speed < 0.8 and throttle_input == 0.0:
		reversing = true
	elif throttle_input > 0.0 or forward_speed > 1.5:
		reversing = false
	if reversing:
		var rev := stats.reverse_speed_kmh / 3.6
		drive_force = -stats.engine_force * 0.55 * brake_input * clampf(1.0 - absf(forward_speed) / rev, 0.0, 1.0)
		brake_amount = throttle_input
	else:
		drive_force = stats.engine_force * throttle_input * clampf(1.0 - speed_frac * speed_frac, 0.0, 1.0)
		brake_amount = brake_input
	gear = 1 if reversing else clampi(int(speed_frac * stats.gear_count) + 1, 1, stats.gear_count)
	rpm = fmod(speed_frac * stats.gear_count, 1.0) if not reversing else speed_frac

	var driven_count := 0
	for w in _wheels:
		if w.driven:
			driven_count += 1

	var space := get_world_3d().direct_space_state
	var ray_len := stats.suspension_rest + stats.wheel_radius
	var mass_per_wheel := mass / 4.0
	var com_world := global_transform * center_of_mass
	grounded_wheels = 0
	var slip_sum := 0.0
	var surface_votes := {}

	for w in _wheels:
		var mount: Vector3 = global_transform * (w.mount as Vector3)
		var q := PhysicsRayQueryParameters3D.create(mount, mount - up * ray_len, collision_mask, [get_rid()])
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			w.grounded = false
			w.prev_comp = 0.0
			w.dist = ray_len
			w.slip = 0.0
			w.skid = 0.0
			continue
		w.grounded = true
		grounded_wheels += 1
		var dist := mount.distance_to(hit.position)
		w.dist = dist
		var comp := ray_len - dist
		var comp_vel: float = (comp - w.prev_comp) / delta
		w.prev_comp = comp
		var spring := maxf(0.0, stats.spring_strength * comp + stats.spring_damping * comp_vel)
		apply_force(up * spring, mount - global_position)

		var normal: Vector3 = hit.normal
		var contact: Vector3 = hit.position
		w.contact = contact
		var wfwd := fwd
		if w.front:
			wfwd = fwd.rotated(up, -steer_angle)
		wfwd = (wfwd - normal * wfwd.dot(normal)).normalized()
		var wright := wfwd.cross(normal).normalized()
		var pv := linear_velocity + angular_velocity.cross(contact - global_position)
		var v_long := pv.dot(wfwd)
		var v_lat := pv.dot(wright)

		var surface := Surfaces.of_collider(hit.collider)
		w.surface = surface
		surface_votes[surface] = surface_votes.get(surface, 0) + 1
		var mu := Surfaces.grip(surface) * (stats.grip_front if w.front else stats.grip_rear)
		var hb_rear: bool = handbrake_input and not w.front
		if hb_rear:
			mu *= stats.handbrake_rear_grip
		var max_f := mu * spring

		var f_lat := -v_lat * mass_per_wheel * stats.lateral_stiffness
		var f_long := 0.0
		if w.driven and driven_count > 0:
			f_long += drive_force / driven_count
		var stop_force := v_long * mass_per_wheel / delta
		var brake_cap := stats.brake_force / 4.0 * brake_amount
		if hb_rear:
			brake_cap += stats.brake_force / 4.0 * 0.9
		f_long -= clampf(stop_force, -brake_cap, brake_cap)
		f_long -= clampf(v_long, -1.0, 1.0) * Surfaces.rolling(surface) * spring

		var f := Vector2(f_lat, f_long)
		var demand := f.length()
		w.slip = 0.0
		if demand > max_f and demand > 0.0:
			w.slip = clampf((demand - max_f) / maxf(max_f, 1.0), 0.0, 1.0)
			f *= max_f / demand
		w.skid = maxf(w.slip, clampf(absf(v_lat) / 6.0, 0.0, 1.0))
		if hb_rear and absf(v_long) > 2.0:
			w.skid = maxf(w.skid, 0.6)  # blockierte Hinterräder schleifen
		slip_sum += w.skid

		# Kraftangriff etwas über dem Aufstandspunkt -> weniger Überschlagneigung
		var apply_at := contact + up * (com_world - contact).dot(up) * 0.65
		apply_force(wright * f.x + wfwd * f.y, apply_at - global_position)

	slip_amount = slip_sum / 4.0
	_update_surface(surface_votes)

	var v2 := linear_velocity.length_squared()
	apply_central_force(-linear_velocity * sqrt(v2) * stats.air_drag)
	if grounded_wheels > 0:
		apply_central_force(-up * stats.downforce * v2)
	else:
		# In der Luft: sanft aufrichten, damit Sprünge landbar bleiben
		var align := up.cross(Vector3.UP)
		apply_torque(align * mass * 6.0 - angular_velocity * mass * 0.8)

	_update_wheel_visuals(steer_angle, delta)
	_detect_events(delta)


## Landungen nach Sprüngen und Anpralle an Hindernisse erkennen (für Staub und Geräusche).
func _detect_events(delta: float) -> void:
	if grounded_wheels == 0:
		air_time += delta
	else:
		if air_time >= LANDING_MIN_AIR:
			landed.emit(clampf(-_prev_velocity.y / 8.0, 0.1, 1.0))
		air_time = 0.0
	_impact_cooldown = maxf(_impact_cooldown - delta, 0.0)
	var dv := (_prev_velocity - linear_velocity).length()
	if _impact_cooldown <= 0.0 and dv > 1.5:
		for body in get_colliding_bodies():
			if body.has_meta("hindernis"):
				impact.emit(clampf(dv / 12.0, 0.05, 1.0), str(body.get_meta("hindernis")))
				_impact_cooldown = 0.35
				break
	_prev_velocity = linear_velocity


## Zustand je Rad für Effekte: Aufstandspunkt, Untergrund, Rutschen 0..1, Bodenkontakt.
func wheel_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w in _wheels:
		out.append({"name": w.name, "contact": w.contact, "surface": w.surface, "skid": w.skid,
			"grounded": w.grounded, "front": w.front, "driven": w.driven, "slip": w.slip})
	return out


func _read_input() -> void:
	throttle_input = Input.get_action_strength("gas")
	brake_input = Input.get_action_strength("bremse")
	steer_input = Input.get_action_strength("rechts") - Input.get_action_strength("links")
	handbrake_input = Input.is_action_pressed("handbremse")


func _update_surface(votes: Dictionary) -> void:
	var best := current_surface
	var best_n := 0
	for s in votes:
		if votes[s] > best_n:
			best_n = votes[s]
			best = s
	if best != current_surface and best_n > 0:
		current_surface = best
		surface_changed.emit(best)


func _update_wheel_visuals(steer_angle: float, delta: float) -> void:
	for w in _wheels:
		var vis: Node3D = w.visual
		if vis == null:
			continue
		var center: Vector3 = (w.mount as Vector3) - Vector3.UP * (float(w.dist) - stats.wheel_radius)
		var wheel_speed := forward_speed
		if w.driven and w.slip > 0.3 and throttle_input > 0.0:
			wheel_speed += 8.0 * w.slip  # durchdrehende Räder
		if handbrake_input and not w.front:
			wheel_speed = 0.0
		w.spin = wrapf(float(w.spin) - wheel_speed / stats.wheel_radius * delta, -PI, PI)
		var yaw := -steer_angle if w.front else 0.0
		vis.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, w.spin), center)


## Auto an eine Stelle setzen (Start, Reset) und alle Bewegung stoppen.
func place_at(xform: Transform3D) -> void:
	global_transform = xform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_steer = 0.0
	_prev_velocity = Vector3.ZERO
	air_time = 0.0
	_impact_cooldown = 0.5
	for w in _wheels:
		w.prev_comp = 0.0
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xform)


func set_cabin_visible(v: bool) -> void:
	if cabin_node:
		cabin_node.visible = v


## Fahrzeugmodell mit Toon-Look und Lackierung bauen (auch für die Vorschau im Auswahlmenü).
static func build_model(car_stats: CarStats, livery: int) -> Node3D:
	var packed: PackedScene = load(car_stats.model_path)
	if packed == null:
		push_error("Fahrzeugmodell fehlt: " + car_stats.model_path)
		return null
	var model: Node3D = packed.instantiate()
	model.name = "Modell"
	var mats := Toon.apply_to_tree(model, 0.025)
	if not car_stats.liveries.is_empty():
		var liv: CarLivery = car_stats.liveries[clampi(livery, 0, car_stats.liveries.size() - 1)]
		for m in mats.get("Lack", []):
			m.albedo_color = liv.paint
		for m in mats.get("Akzent", []):
			m.albedo_color = liv.accent
	return model
