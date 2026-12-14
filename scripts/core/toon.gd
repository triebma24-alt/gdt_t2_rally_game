class_name Toon
extends RefCounted
## Toon-Look (ADR 0006): stufige Beleuchtung + schwarze Kontur per Inverted Hull.

static var _outline_cache := {}


## Kontur-Material als next_pass (vergrößerte Rückseiten, unbeleuchtet).
static func outline_material(width: float) -> StandardMaterial3D:
	var key := snappedf(width, 0.001)
	if _outline_cache.has(key):
		return _outline_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	m.albedo_color = Color(0.05, 0.04, 0.04)
	m.grow = true
	m.grow_amount = width
	m.disable_receive_shadows = true
	_outline_cache[key] = m
	return m


## Neues Toon-Material mit Grundfarbe.
static func material(color: Color, outline := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.9
	if outline > 0.0:
		m.next_pass = outline_material(outline)
	return m


## Wandelt ein (importiertes) Material in eine Toon-Kopie um.
static func to_toon(src: Material, outline := 0.0) -> Material:
	if not src is BaseMaterial3D:
		return src
	var m: BaseMaterial3D = src.duplicate()
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.metallic = minf(m.metallic, 0.3)
	if outline > 0.0 and not m.emission_enabled:
		m.next_pass = outline_material(outline)
	return m


## Wendet den Toon-Look auf alle MeshInstance3D unterhalb von root an.
## Gibt ein Dictionary Materialname -> Liste der neuen Materialien zurück (für Lackierungen).
static func apply_to_tree(root: Node, outline := 0.0) -> Dictionary:
	var by_name := {}
	for mi in _mesh_instances(root):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var src := mi.get_active_material(s)
			if src == null:
				continue
			var conv := to_toon(src, outline)
			mi.set_surface_override_material(s, conv)
			var n := src.resource_name
			if not by_name.has(n):
				by_name[n] = []
			by_name[n].append(conv)
	return by_name


## Mesh mit Toon-Materialien (für MultiMesh-Streuung, Materialien direkt im Mesh).
static func toon_mesh(mesh: Mesh, outline := 0.0) -> Mesh:
	var copy: Mesh = mesh.duplicate()
	for s in copy.get_surface_count():
		var src := copy.surface_get_material(s)
		if src:
			copy.surface_set_material(s, to_toon(src, outline))
	return copy


static func _mesh_instances(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		out.append(root)
	for c in root.get_children():
		out.append_array(_mesh_instances(c))
	return out


## Erstes Mesh einer importierten Szene (z. B. Deko-GLB) laden.
static func first_mesh(scene_path: String) -> Mesh:
	var packed: PackedScene = load(scene_path)
	if packed == null:
		push_error("Modell fehlt: " + scene_path)
		return null
	var inst := packed.instantiate()
	var list := _mesh_instances(inst)
	var mesh: Mesh = list[0].mesh if not list.is_empty() else null
	inst.free()
	return mesh
