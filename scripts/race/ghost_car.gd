class_name GhostCar
extends Node3D
## Halbtransparentes Geisterfahrzeug (ADR 0009): spielt `GhostData` zur Fahrzeit ab.
## Reine Darstellung ohne Physik-Körper – keine Kollision mit dem Spieler, kein Schatten.
## In der Nähe des Spielers und der Kamera wird es durchsichtiger, damit es nicht die Sicht verdeckt.

const COLOR := Color(0.35, 0.7, 1.0)
const ALPHA_FAR := 0.48
const ALPHA_NEAR := 0.1

var data: GhostData
## Spielerauto, zu dem der Abstand für das Ausblenden gemessen wird (optional).
var player: Node3D
var playback_time := 0.0

var _material: StandardMaterial3D
var _label: Label3D


func setup(ghost: GhostData, stats: CarStats) -> void:
	data = ghost
	name = "Geist"
	var model := Car.build_model(stats, ghost.livery)
	if model:
		add_child(model)
		_material = StandardMaterial3D.new()
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.albedo_color = Color(COLOR, ALPHA_FAR)
		_material.emission_enabled = true
		_material.emission = COLOR * 0.25
		_material.disable_receive_shadows = true
		_style_tree(model)
	_label = Label3D.new()
	_label.text = "Bestzeit  " + Hud.format_time(ghost.time)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true  # gleich groß lesbar, egal wie weit voraus
	_label.pixel_size = 0.0011
	_label.font_size = 30
	_label.outline_size = 10
	_label.outline_modulate = Color(0.02, 0.08, 0.2)
	_label.modulate = Color(0.75, 0.9, 1.0)
	_label.position = Vector3(0, 1.8, 0)
	add_child(_label)
	set_time(0.0)


func _style_tree(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for si in mi.get_surface_override_material_count():
			mi.set_surface_override_material(si, null)  # Toon-Material + Kontur entfernen
		mi.material_override = _material
	for c in n.get_children():
		_style_tree(c)


func set_time(t: float) -> void:
	playback_time = t
	if data == null:
		return
	transform = data.transform_at(t)  # Elternknoten (Race) liegt im Ursprung
	# Nach dem Ziel kurz stehen lassen, dann ausblenden
	visible = t <= data.duration() + 1.5


func _process(_delta: float) -> void:
	if _material == null or player == null:
		return
	var d := global_position.distance_to(player.global_position)
	var a := lerpf(ALPHA_NEAR, ALPHA_FAR, clampf((d - 3.0) / 8.0, 0.0, 1.0))
	# Direkt vor der Kamera (Geist hinter dem Spieler) fast unsichtbar, sonst verdeckt er das Bild
	var cam := get_viewport().get_camera_3d()
	if cam:
		a *= clampf((global_position.distance_to(cam.global_position) - 2.5) / 5.0, 0.15, 1.0)
	_material.albedo_color.a = a
	_label.modulate.a = clampf(a * 2.0, 0.0, 1.0)
	_label.outline_modulate.a = _label.modulate.a


## Für Tests: Material des Geists.
func material() -> StandardMaterial3D:
	return _material
