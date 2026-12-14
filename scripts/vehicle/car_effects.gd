class_name CarEffects
extends Node3D
## Staub-/Untergrund-Partikel am Auto (ADR 0011): je Rad ein Emitter in Weltkoordinaten, Farbe und
## Deckkraft aus `Surfaces.DATA[...]["dust"]` (Asphalt: keiner). Stärke aus Rutschen/Driften und Tempo;
## Landungen nach Sprüngen werfen einen kurzen Staubstoß auf. Nahe der Kamera blenden die Partikel aus,
## damit sie die Sicht nicht verdecken.

## Höchste Deckkraft eines Partikels (zusätzlich zur Untergrund-Deckkraft).
const MAX_ALPHA := 0.5
## Ab diesem Tempo (m/s) wirbeln lose Untergründe auch ohne Rutschen leicht auf.
const ROLL_DUST_SPEED := 6.0

var car: Car
var _emitters: Array[GPUParticles3D] = []
var _intensity: PackedFloat32Array = []
var _surfaces: PackedStringArray = []
var _landing: GPUParticles3D
var _landing_count := 0
static var _puff_texture: Texture2D


func setup(target: Car) -> void:
	car = target
	name = "Staub"
	for i in 4:
		var e := _make_emitter(48, 1.1, false)
		e.name = "Staub_%d" % i
		add_child(e)
		_emitters.append(e)
	_intensity.resize(4)
	_surfaces.resize(4)
	_landing = _make_emitter(60, 1.3, true)
	_landing.name = "Landestaub"
	add_child(_landing)
	car.landed.connect(_on_landed)


func _make_emitter(amount: int, lifetime: float, burst: bool) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	e.amount = amount
	e.lifetime = lifetime
	e.local_coords = false
	e.emitting = false
	e.one_shot = burst
	e.explosiveness = 0.9 if burst else 0.0
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 8, 16))
	var pm := ParticleProcessMaterial.new()
	if burst:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = 1.4
		pm.emission_ring_inner_radius = 0.6
		pm.emission_ring_height = 0.1
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 70.0
		pm.initial_velocity_min = 1.5
		pm.initial_velocity_max = 4.0
	else:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.25
		pm.direction = Vector3(0, 0.55, 1)  # nach hinten-oben (Fahrtrichtung = -Z)
		pm.spread = 30.0
		pm.initial_velocity_min = 1.0
		pm.initial_velocity_max = 3.0
		pm.inherit_velocity_ratio = 0.25
	pm.gravity = Vector3(0, -0.8, 0)
	pm.damping_min = 1.5
	pm.damping_max = 2.5
	pm.scale_min = 0.6
	pm.scale_max = 1.1
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 2.6))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.15, Color(1, 1, 1, 1))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	e.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = puff_texture()
	mat.disable_receive_shadows = true
	# Nahe der Kamera ausblenden (Verfolger ~6 m hinter dem Auto, Cockpit direkt darüber)
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 2.5
	mat.distance_fade_max_distance = 6.5
	quad.material = mat
	e.draw_pass_1 = quad
	return e


## Weiche, runde Staubwolke (radialer Verlauf, keine Bilddatei nötig).
static func puff_texture() -> Texture2D:
	if _puff_texture == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.5, Color(1, 1, 1, 0.45))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_puff_texture = t
	return _puff_texture


## Staubstärke 0..1 für ein Rad (rein rechnerisch, für Tests nutzbar).
static func dust_intensity(state: Dictionary, speed: float, throttle: float) -> float:
	if not state.grounded:
		return 0.0
	var dust: Color = Surfaces.DATA.get(state.surface, Surfaces.DATA[Surfaces.DEFAULT])["dust"]
	if dust.a <= 0.0:
		return 0.0
	var v := absf(speed)
	var roll := clampf((v - ROLL_DUST_SPEED) / 25.0, 0.0, 1.0) * (0.25 if state.front else 0.4)
	var slide := float(state.skid) * clampf(v / 5.0, 0.0, 1.0)
	var spin := float(state.slip) * throttle if state.driven else 0.0  # durchdrehende Antriebsräder
	return clampf(maxf(roll, maxf(slide, spin)) * (0.6 + dust.a * 0.6), 0.0, 1.0)


func _physics_process(_delta: float) -> void:
	if car == null:
		return
	var states := car.wheel_states()
	var b := car.global_basis
	for i in mini(states.size(), _emitters.size()):
		var st: Dictionary = states[i]
		var e := _emitters[i]
		var k := dust_intensity(st, car.forward_speed, car.throttle_input)
		_intensity[i] = k
		if k > 0.02:
			e.global_transform = Transform3D(b, (st.contact as Vector3) + b.y * 0.15)
			if _surfaces[i] != st.surface:
				_surfaces[i] = st.surface
				_apply_color(e, st.surface)
			e.amount_ratio = k
			e.emitting = true
		else:
			e.emitting = false


func _apply_color(e: GPUParticles3D, surface: String) -> void:
	var dust: Color = Surfaces.DATA.get(surface, Surfaces.DATA[Surfaces.DEFAULT])["dust"]
	(e.process_material as ParticleProcessMaterial).color = Color(dust.r, dust.g, dust.b, dust.a * MAX_ALPHA / 0.8)


func _on_landed(strength: float) -> void:
	var dust: Color = Surfaces.DATA.get(car.current_surface, Surfaces.DATA[Surfaces.DEFAULT])["dust"]
	if dust.a <= 0.0:
		return
	_landing.global_position = car.global_position - car.global_basis.y * 0.3
	_apply_color(_landing, car.current_surface)
	_landing.amount_ratio = clampf(0.3 + strength, 0.0, 1.0)
	_landing.restart()
	_landing.emitting = true
	_landing_count += 1


# ---------------------------------------------------------------- für Tests

func intensity(i: int) -> float:
	return _intensity[i]


func emitter(i: int) -> GPUParticles3D:
	return _emitters[i]


func landing_count() -> int:
	return _landing_count


func dust_color(i: int) -> Color:
	return (_emitters[i].process_material as ParticleProcessMaterial).color
