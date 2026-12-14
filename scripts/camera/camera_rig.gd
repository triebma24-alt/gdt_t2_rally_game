class_name CameraRig
extends Camera3D
## Zwei Kamerastufen (ADR 0003), umschaltbar mit `C`:
## 0 = 3rd-Person-Verfolger, 1 = Cockpit/Motorhaube (Umsehen mit der Maus).

enum Mode { CHASE, COCKPIT }

@export var chase_distance := 6.5
@export var chase_height := 2.3
@export var chase_look_height := 1.0
@export var follow_sharpness := 6.0
@export var base_fov := 68.0
@export var speed_fov := 14.0
@export var mouse_sensitivity := 0.0025

var target: Car
var mode := Mode.CHASE

var _heading := Vector3.FORWARD
var _look_yaw := 0.0
var _look_pitch := 0.0
var _mouse_idle := 0.0


func _ready() -> void:
	far = 1600.0
	near = 0.08
	fov = base_fov


func snap() -> void:
	if target == null:
		return
	var fwd := -target.global_basis.z
	fwd.y = 0.0
	_heading = fwd.normalized()
	global_position = _chase_position()
	look_at(target.global_position + Vector3.UP * chase_look_height, Vector3.UP)


func toggle_mode() -> void:
	mode = Mode.COCKPIT if mode == Mode.CHASE else Mode.CHASE
	_look_yaw = 0.0
	_look_pitch = 0.0
	if target:
		target.set_cabin_visible(mode == Mode.CHASE)
	update_mouse_mode(false)
	if mode == Mode.CHASE:
		snap()


## Im Cockpit wird die Maus zum Umsehen gefangen; im Menü/Pause und in der Verfolgerkamera frei.
func update_mouse_mode(paused: bool) -> void:
	var capture := mode == Mode.COCKPIT and not paused and DisplayServer.get_name() != "headless"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("kamera"):
		toggle_mode()
	elif event is InputEventMouseMotion and mode == Mode.COCKPIT:
		var mm := event as InputEventMouseMotion
		_look_yaw = clampf(_look_yaw - mm.relative.x * mouse_sensitivity, -1.9, 1.9)
		_look_pitch = clampf(_look_pitch - mm.relative.y * mouse_sensitivity, -0.6, 0.5)
		_mouse_idle = 0.0


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var speed := absf(target.forward_speed)
	fov = lerpf(fov, base_fov + speed_fov * clampf(speed / 45.0, 0.0, 1.0), 1.0 - exp(-3.0 * delta))
	if mode == Mode.CHASE:
		_update_chase(delta)
	else:
		_update_cockpit(delta)


func _update_chase(delta: float) -> void:
	var fwd := -target.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.01:
		fwd = fwd.normalized()
		# Bei Rückwärtsfahrt nicht umdrehen, bei Drifts leicht in Fahrtrichtung schauen
		var vel := target.linear_velocity
		vel.y = 0.0
		if vel.length() > 4.0 and target.forward_speed > 0.0:
			fwd = fwd.lerp(vel.normalized(), 0.35).normalized()
		_heading = _heading.slerp(fwd, 1.0 - exp(-follow_sharpness * 0.5 * delta)).normalized()
	var desired := _chase_position()
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_sharpness * 2.0 * delta))
	# Nicht in Gelände/Hindernisse fahren
	var space := get_world_3d().direct_space_state
	var from := target.global_position + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, global_position, 1, [target.get_rid()])
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit.position + (from - hit.position).normalized() * 0.4
	look_at(target.global_position + Vector3.UP * chase_look_height + _heading * 2.0, Vector3.UP)


func _chase_position() -> Vector3:
	return target.global_position - _heading * chase_distance + Vector3.UP * chase_height


func _update_cockpit(delta: float) -> void:
	_mouse_idle += delta
	if _mouse_idle > 1.5:
		_look_yaw = lerpf(_look_yaw, 0.0, 1.0 - exp(-2.5 * delta))
		_look_pitch = lerpf(_look_pitch, 0.0, 1.0 - exp(-2.5 * delta))
	var anchor := target.cockpit_anchor.global_transform
	var look := Basis(Vector3.UP, _look_yaw) * Basis(Vector3.RIGHT, _look_pitch)
	global_transform = Transform3D(anchor.basis * look, anchor.origin)
