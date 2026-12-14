class_name StageBuilder
extends Node3D
## Baut eine Etappe aus der Mittellinie eines Path3D (ADR 0005):
## Fahrbahn + Bankett, Gelände (Rauschen, zur Straße hin geglättet), Start/Checkpoints/Ziel,
## Bäume, Felsen und Zäune an Kurvenaußenseiten. Alles reproduzierbar über `random_seed`.

## Tor durchfahren: 0 = Start, 1..n = Checkpoints, n+1 = Ziel.
signal gate_entered(index: int, body: Node3D)

@export var stage_title := "Etappe"
@export var path_node: NodePath = ^"Mittellinie"
@export var random_seed := 1

@export_group("Fahrbahn")
@export var road_width := 7.5
@export var shoulder_width := 1.8
@export var road_surface := "schotter"
@export var road_color := Color(0.64, 0.52, 0.38)
@export var shoulder_color := Color(0.50, 0.40, 0.28)
@export var start_offset := 30.0
@export var finish_distance_from_end := 35.0
@export var checkpoint_count := 3

@export_group("Gelände")
@export var terrain_surface := "gras"
@export var terrain_margin := 170.0
@export var terrain_cell := 5.0
@export var terrain_amp := 16.0
@export var terrain_frequency := 0.0035
@export var blend_distance := 45.0
@export var terrain_color := Color(0.42, 0.50, 0.22)
@export var terrain_color_2 := Color(0.72, 0.42, 0.14)
@export var terrain_color_high := Color(0.52, 0.48, 0.36)
@export var verge_color := Color(0.45, 0.36, 0.22)

@export_group("Deko")
@export_file("*.glb") var tree_models: PackedStringArray = []
@export var tree_count := 4500
@export_file("*.glb") var rock_model := ""
@export var rock_count := 120
## Kollisionsradius eines Felsens bei Größe 1 (m) – an das Fels-Modell anpassen.
@export var rock_radius := 0.75
## Bodendecker (z. B. trockene Büsche): ohne Kollision, man fährt hindurch.
@export_file("*.glb") var shrub_models: PackedStringArray = []
@export var shrub_count := 0
@export_file("*.glb") var fence_model := ""
## Zäune an Kurven mit kleinerem Radius als diesem Wert (m).
@export var fence_radius := 75.0

var curve: Curve3D
var length := 0.0
var finish_offset := 0.0
var gate_offsets: PackedFloat32Array = []
var min_height := 0.0

const STEP := 2.0
var _samples: PackedVector3Array = []
var _tangents: PackedVector3Array = []
var _noise: FastNoiseLite
var _detail: FastNoiseLite
var _grid_origin := Vector2.ZERO
var _nx := 0
var _nz := 0
var _heights: PackedFloat32Array = []
var _road_dist: PackedFloat32Array = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	build()


func build() -> void:
	var t0 := Time.get_ticks_msec()
	var path: Path3D = get_node(path_node)
	curve = path.curve
	length = curve.get_baked_length()
	finish_offset = length - finish_distance_from_end
	_rng.seed = random_seed
	_sample_curve()
	_setup_noise()
	_build_terrain()
	_build_road()
	_build_gates()
	_build_fences()
	_scatter_trees()
	_scatter_rocks()
	_scatter_shrubs()
	print("Etappe '%s' gebaut: %.0f m, %d Tore, %d ms" % [stage_title, length, gate_offsets.size(), Time.get_ticks_msec() - t0])


# ---------------------------------------------------------------- Abfragen

## Straßen-Koordinatensystem an Kurvenlänge `offset` (Ursprung Fahrbahnmitte, -Z = Fahrtrichtung).
func transform_at(offset: float) -> Transform3D:
	offset = clampf(offset, 0.0, length)
	var p := curve.sample_baked(offset, true)
	var a := curve.sample_baked(maxf(offset - 2.0, 0.0), true)
	var b := curve.sample_baked(minf(offset + 2.0, length), true)
	var fwd := (b - a)
	fwd.y = 0.0
	fwd = fwd.normalized()
	var basis := Basis.looking_at(fwd, Vector3.UP)
	return global_transform * Transform3D(basis, p)


func closest_offset(world_pos: Vector3) -> float:
	return curve.get_closest_offset(to_local(world_pos))


## Geländehöhe (lokal) an x/z – bilinear aus dem Höhenraster.
func terrain_height(x: float, z: float) -> float:
	var gx := clampf((x - _grid_origin.x) / terrain_cell, 0.0, _nx - 1.001)
	var gz := clampf((z - _grid_origin.y) / terrain_cell, 0.0, _nz - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var h00 := _heights[iz * _nx + ix]
	var h10 := _heights[iz * _nx + ix + 1]
	var h01 := _heights[(iz + 1) * _nx + ix]
	var h11 := _heights[(iz + 1) * _nx + ix + 1]
	return lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fz)


func road_distance(x: float, z: float) -> float:
	var ix := clampi(roundi((x - _grid_origin.x) / terrain_cell), 0, _nx - 1)
	var iz := clampi(roundi((z - _grid_origin.y) / terrain_cell), 0, _nz - 1)
	return _road_dist[iz * _nx + ix]


# ---------------------------------------------------------------- Aufbau

func _sample_curve() -> void:
	var n := int(length / STEP) + 1
	_samples.resize(n)
	_tangents.resize(n)
	for i in n:
		_samples[i] = curve.sample_baked(minf(i * STEP, length), true)
	for i in n:
		var t := _samples[mini(i + 1, n - 1)] - _samples[maxi(i - 1, 0)]
		t.y = 0.0
		_tangents[i] = t.normalized()


func _setup_noise() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = random_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = terrain_frequency
	_noise.fractal_octaves = 3
	_detail = FastNoiseLite.new()
	_detail.seed = random_seed + 101
	_detail.frequency = 0.02


func _build_terrain() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in _samples:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	lo -= Vector2.ONE * terrain_margin
	hi += Vector2.ONE * terrain_margin
	_grid_origin = lo
	_nx = int((hi.x - lo.x) / terrain_cell) + 1
	_nz = int((hi.y - lo.y) / terrain_cell) + 1
	var count := _nx * _nz

	# Straßeneinfluss rastern: je Gitterpunkt Abstand zur Mittellinie + Straßenhöhe
	_road_dist.resize(count)
	_road_dist.fill(INF)
	var road_h := PackedFloat32Array()
	road_h.resize(count)
	var r_cells := int(ceil(blend_distance / terrain_cell)) + 1
	for p in _samples:
		var cx := int((p.x - lo.x) / terrain_cell)
		var cz := int((p.z - lo.y) / terrain_cell)
		for iz in range(maxi(cz - r_cells, 0), mini(cz + r_cells + 1, _nz)):
			var wz := lo.y + iz * terrain_cell
			var row := iz * _nx
			for ix in range(maxi(cx - r_cells, 0), mini(cx + r_cells + 1, _nx)):
				var dx := lo.x + ix * terrain_cell - p.x
				var dz := wz - p.z
				var d := sqrt(dx * dx + dz * dz)
				if d < _road_dist[row + ix]:
					_road_dist[row + ix] = d
					road_h[row + ix] = p.y

	_heights.resize(count)
	min_height = INF
	var inner := road_width * 0.5 + shoulder_width + 0.5
	for iz in _nz:
		var wz := lo.y + iz * terrain_cell
		for ix in _nx:
			var wx := lo.x + ix * terrain_cell
			var i := iz * _nx + ix
			var h := _noise.get_noise_2d(wx, wz) * terrain_amp + _detail.get_noise_2d(wx, wz) * 0.6
			var d := _road_dist[i]
			if d < blend_distance:
				var t := clampf((d - inner) / (blend_distance - inner), 0.0, 1.0)
				t = t * t * (3.0 - 2.0 * t)
				h = lerpf(road_h[i] - 0.5, h, t)
			_heights[i] = h
			min_height = minf(min_height, h)

	# Kachelweise Meshes + Kollision
	var chunk := 32
	var mat := Toon.material(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	var root := Node3D.new()
	root.name = "Gelaende"
	add_child(root)
	for cz0 in range(0, _nz - 1, chunk):
		for cx0 in range(0, _nx - 1, chunk):
			var mesh := _terrain_chunk(cx0, cz0, mini(cx0 + chunk, _nx - 1), mini(cz0 + chunk, _nz - 1))
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			root.add_child(mi)
			var body := StaticBody3D.new()
			body.set_meta("surface", terrain_surface)
			var cs := CollisionShape3D.new()
			cs.shape = mesh.create_trimesh_shape()
			body.add_child(cs)
			root.add_child(body)


func _terrain_chunk(x0: int, z0: int, x1: int, z1: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := x1 - x0 + 1
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var i := iz * _nx + ix
			var wx := _grid_origin.x + ix * terrain_cell
			var wz := _grid_origin.y + iz * terrain_cell
			var h := _heights[i]
			st.set_color(_terrain_color(wx, wz, h, _road_dist[i]))
			st.add_vertex(Vector3(wx, h, wz))
	for iz in range(z1 - z0):
		for ix in range(x1 - x0):
			var a := iz * w + ix
			var b := a + 1
			var c := a + w
			var d := c + 1
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_normals()
	return st.commit()


func _terrain_color(x: float, z: float, h: float, road_d: float) -> Color:
	var patch := _detail.get_noise_2d(x * 0.35, z * 0.35) * 0.5 + 0.5
	var c := terrain_color.lerp(terrain_color_2, smoothstep(0.45, 0.75, patch))
	c = c.lerp(terrain_color_high, smoothstep(terrain_amp * 0.4, terrain_amp * 0.9, h))
	if road_d < road_width * 0.5 + 6.0:
		c = c.lerp(verge_color, 1.0 - smoothstep(road_width * 0.5 + 2.0, road_width * 0.5 + 6.0, road_d))
	return c


func _build_road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := road_width * 0.5
	var outer := hw + shoulder_width
	# Querschnitt: (seitlicher Abstand, Höhe, Farbe). Außen eine Schürze 1,3 m nach unten: deckt Lücken,
	# wo das 5-m-Geländeraster eine Kuppe nicht ganz nachbildet (sonst „schwebt“ die Fahrbahn).
	var profile := [
		[-outer - 0.3, -1.3, verge_color], [-outer, -0.45, shoulder_color], [-hw, 0.04, shoulder_color], [-hw + 0.6, 0.06, road_color],
		[0.0, 0.10, road_color], [hw - 0.6, 0.06, road_color], [hw, 0.04, shoulder_color],
		[outer, -0.45, shoulder_color], [outer + 0.3, -1.3, verge_color],
	]
	var cols := profile.size()
	for i in _samples.size():
		var c := _samples[i]
		var side := _tangents[i].cross(Vector3.UP).normalized()
		var tint := 0.94 + 0.06 * sin(i * 0.7)
		for pr in profile:
			var col: Color = pr[2]
			st.set_color(Color(col.r * tint, col.g * tint, col.b * tint))
			st.add_vertex(c + side * float(pr[0]) + Vector3.UP * float(pr[1]))
	for i in _samples.size() - 1:
		for k in cols - 1:
			var a := i * cols + k
			var b := a + 1
			var cc := a + cols
			var d := cc + 1
			st.add_index(a); st.add_index(cc); st.add_index(b)
			st.add_index(b); st.add_index(cc); st.add_index(d)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Fahrbahn"
	mi.mesh = mesh
	var mat := Toon.material(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "FahrbahnKollision"
	body.set_meta("surface", road_surface)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)


func _build_gates() -> void:
	gate_offsets.clear()
	gate_offsets.append(start_offset)
	for i in checkpoint_count:
		gate_offsets.append(lerpf(start_offset, finish_offset, float(i + 1) / (checkpoint_count + 1)))
	gate_offsets.append(finish_offset)
	for gi in gate_offsets.size():
		var kind := "start" if gi == 0 else ("ziel" if gi == gate_offsets.size() - 1 else "cp")
		_make_gate(gi, gate_offsets[gi], kind)


func _make_gate(index: int, offset: float, kind: String) -> void:
	var xf := transform_at(offset)
	var gate := Node3D.new()
	gate.name = "Tor_%d" % index
	add_child(gate)
	gate.global_transform = xf

	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(road_width + shoulder_width * 2 + 8.0, 8.0, 1.5)
	cs.shape = box
	cs.position.y = 3.0
	area.add_child(cs)
	gate.add_child(area)
	area.body_entered.connect(func(b: Node3D): gate_entered.emit(index, b))

	var post_color := Color(0.95, 0.95, 0.95)
	var banner_color := Color(0.15, 0.55, 0.2) if kind == "start" else (Color(0.85, 0.12, 0.1) if kind == "ziel" else Color(0.95, 0.75, 0.1))
	var half := road_width * 0.5 + shoulder_width + 0.6
	var post_h := 5.5 if kind != "cp" else 2.2
	for sx in [-1.0, 1.0]:
		_box(gate, Vector3(sx * half, post_h * 0.5 - 0.4, 0), Vector3(0.3, post_h, 0.3), post_color, true)
		if kind == "cp":
			_box(gate, Vector3(sx * half, post_h - 0.2, 0), Vector3(0.9, 0.6, 0.06), banner_color, true)
	if kind != "cp":
		_box(gate, Vector3(0, post_h - 0.6, 0), Vector3(half * 2 + 0.3, 1.0, 0.15), banner_color, true)
		var label := Label3D.new()
		label.text = "START" if kind == "start" else "ZIEL"
		label.font_size = 160
		label.outline_size = 24
		label.pixel_size = 0.006
		label.position = Vector3(0, post_h - 0.6, 0.1)
		gate.add_child(label)
		var back: Label3D = label.duplicate()
		back.position.z = -0.1
		back.rotation.y = PI
		gate.add_child(back)
		# Querbalken am Boden
		_box(gate, Vector3(0, 0.12, 0), Vector3(road_width, 0.02, 0.5), Color(0.95, 0.95, 0.95), false)


func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, outline: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Toon.material(color, 0.03 if outline else 0.0)
	mi.position = pos
	parent.add_child(mi)


func _build_fences() -> void:
	if fence_model.is_empty():
		return
	var mesh := Toon.first_mesh(fence_model)
	if mesh == null:
		return
	mesh = Toon.toon_mesh(mesh, 0.03)
	var xforms: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "Zaeune"
	body.set_meta("surface", terrain_surface)
	body.set_meta("hindernis", "zaun")
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 1.3, 0.25)
	var win := 10  # Samples (=20 m) für Krümmungsschätzung
	var i := win
	var seg_len := 4.0
	while i < _samples.size() - win:
		var t1 := _tangents[i - win]
		var t2 := _tangents[i + win]
		var angle := t1.signed_angle_to(t2, Vector3.UP)
		var radius := (win * 2 * STEP) / maxf(absf(angle), 0.0001)
		var off := i * STEP
		if radius < fence_radius and off > start_offset + 20.0 and off < finish_offset - 10.0:
			# Rechtskurve (angle < 0) -> Außenseite links
			var out_sign := -1.0 if angle < 0.0 else 1.0
			var side := _tangents[i].cross(Vector3.UP).normalized()
			var p := _samples[i] + side * out_sign * (road_width * 0.5 + shoulder_width + 2.2)
			p.y = terrain_height(p.x, p.z) - 0.05
			# Zaun-Mesh liegt entlang X -> X-Achse = Fahrtrichtung
			var basis := Basis(_tangents[i], Vector3.UP, side)
			var xf := Transform3D(basis, p)
			xforms.append(xf)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.transform = Transform3D(basis, p + Vector3.UP * 0.6)
			body.add_child(cs)
			i += int(seg_len / STEP)
		else:
			i += 1
	_multimesh("ZaunMulti", mesh, xforms)


func _scatter_trees() -> void:
	if tree_models.is_empty():
		return
	var meshes: Array[Mesh] = []
	for p in tree_models:
		var m := Toon.first_mesh(p)
		if m:
			meshes.append(Toon.toon_mesh(m, 0.05))
	if meshes.is_empty():
		return
	var lists: Array = []
	for m in meshes:
		lists.append([] as Array[Transform3D])
	var body := StaticBody3D.new()
	body.name = "Baumstaemme"
	body.set_meta("surface", terrain_surface)
	body.set_meta("hindernis", "baum")
	add_child(body)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.4
	trunk.height = 4.0
	var w := (_nx - 1) * terrain_cell
	var d := (_nz - 1) * terrain_cell
	var keep_out := road_width * 0.5 + shoulder_width + 3.5
	var placed := 0
	var tries := 0
	while placed < tree_count and tries < tree_count * 6:
		tries += 1
		var x := _grid_origin.x + _rng.randf() * w
		var z := _grid_origin.y + _rng.randf() * d
		var rd := road_distance(x, z)
		# Rasterwert ist nur auf ~eine Zelle genau -> nahe der Straße exakt zur Mittellinie messen
		if rd < keep_out + terrain_cell:
			var cp := curve.get_closest_point(Vector3(x, 0.0, z))
			rd = Vector2(x - cp.x, z - cp.z).length()
		if rd < keep_out:
			continue
		# Waldsaum entlang der Straße dichter, freie Flächen per Rauschen
		var density := 0.9 if rd < 45.0 else 0.4
		if _detail.get_noise_2d(x * 0.15, z * 0.15) < -0.25:
			density *= 0.15
		if _rng.randf() > density:
			continue
		var kind := _rng.randi() % meshes.size()
		var s := _rng.randf_range(0.75, 1.3)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.15), s))
		var p := Vector3(x, terrain_height(x, z) - 0.2, z)
		lists[kind].append(Transform3D(basis, p))
		if rd < 40.0:
			var cs := CollisionShape3D.new()
			cs.shape = trunk
			cs.position = p + Vector3.UP * 2.0
			body.add_child(cs)
		placed += 1
	for k in meshes.size():
		_multimesh("Baeume_%d" % k, meshes[k], lists[k])


func _scatter_rocks() -> void:
	if rock_model.is_empty():
		return
	var mesh := Toon.first_mesh(rock_model)
	if mesh == null:
		return
	mesh = Toon.toon_mesh(mesh, 0.03)
	var xforms: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "Felsen"
	body.set_meta("surface", terrain_surface)
	body.set_meta("hindernis", "fels")
	add_child(body)
	for n in rock_count:
		var i := _rng.randi_range(0, _samples.size() - 1)
		var side := _tangents[i].cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
		var p := _samples[i] + side * _rng.randf_range(road_width * 0.5 + shoulder_width + 3.0, 30.0)
		p.y = terrain_height(p.x, p.z) - 0.1
		var s := _rng.randf_range(0.6, 1.6)
		xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = rock_radius * s
		cs.shape = sph
		cs.position = p + Vector3.UP * 0.3 * s
		body.add_child(cs)
	_multimesh("FelsenMulti", mesh, xforms)


func _scatter_shrubs() -> void:
	if shrub_models.is_empty() or shrub_count <= 0:
		return
	var meshes: Array[Mesh] = []
	for p in shrub_models:
		var m := Toon.first_mesh(p)
		if m:
			meshes.append(Toon.toon_mesh(m, 0.02))
	if meshes.is_empty():
		return
	var lists: Array = []
	for m in meshes:
		lists.append([] as Array[Transform3D])
	var w := (_nx - 1) * terrain_cell
	var d := (_nz - 1) * terrain_cell
	var keep_out := road_width * 0.5 + shoulder_width + 1.0
	var placed := 0
	var tries := 0
	while placed < shrub_count and tries < shrub_count * 4:
		tries += 1
		var x := _grid_origin.x + _rng.randf() * w
		var z := _grid_origin.y + _rng.randf() * d
		var rd := road_distance(x, z)
		if rd < keep_out + terrain_cell:
			var cp := curve.get_closest_point(Vector3(x, 0.0, z))
			rd = Vector2(x - cp.x, z - cp.z).length()
		if rd < keep_out:
			continue
		var kind := _rng.randi() % meshes.size()
		var s := _rng.randf_range(0.7, 1.4)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.2), s))
		lists[kind].append(Transform3D(basis, Vector3(x, terrain_height(x, z) - 0.1, z)))
		placed += 1
	for k in meshes.size():
		_multimesh("Bodendecker_%d" % k, meshes[k], lists[k])


func _multimesh(node_name: String, mesh: Mesh, xforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	add_child(mmi)
