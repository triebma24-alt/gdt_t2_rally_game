class_name CarSelectMenu
extends Control
## Fahrzeug- und Lackierungsauswahl vor dem Start (ADR 0008): drehende 3D-Vorschau, Fahreigenschaften,
## Lackierungs-Felder. Die Auswahl wird sofort in Settings gespeichert und vom Rennen übernommen.

signal start_pressed
signal closed

const RATINGS := [
	["Tempo", "rating_speed"],
	["Beschleunigung", "rating_acceleration"],
	["Handling", "rating_handling"],
	["Drift", "rating_drift"],
]

var car_index := 0
var livery_index := 0

var _pivot: Node3D
var _model: Node3D
var _name: Label
var _count: Label
var _facts: Label
var _desc: Label
var _rating_bars := {}       # Eigenschaft -> Array[Panel]
var _swatches: HBoxContainer
var _livery_name: Label
var _ghost_toggle: CheckButton
var _start: Button


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var title := UiStyle.label("Fahrzeug wählen", 56)
	_place(title, Rect2(80, 50, 900, 80))

	# --- Vorschau links
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", UiStyle.panel_box(0.45, 14))
	_place(frame, Rect2(80, 150, 1020, 760))
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(svc, Rect2(90, 160, 1000, 740))
	svc.add_child(_build_preview())

	# --- Daten rechts
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(0.7, 14, 28))
	_place(panel, Rect2(1140, 150, 700, 760))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)

	var sel := HBoxContainer.new()
	sel.add_theme_constant_override("separation", 12)
	col.add_child(sel)
	var prev := Button.new()
	prev.name = "VorherigesAuto"
	prev.text = "◀"
	prev.custom_minimum_size = Vector2(64, 60)
	prev.pressed.connect(func(): select_car(car_index - 1))
	sel.add_child(prev)
	_name = UiStyle.label("", 40)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel.add_child(_name)
	var next := Button.new()
	next.name = "NaechstesAuto"
	next.text = "▶"
	next.custom_minimum_size = Vector2(64, 60)
	next.pressed.connect(func(): select_car(car_index + 1))
	sel.add_child(next)
	_count = UiStyle.label("", 18, UiStyle.TEXT_DIM)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_count)

	_facts = UiStyle.label("", 22, UiStyle.ACCENT)
	col.add_child(_facts)
	_desc = UiStyle.label("", 21, UiStyle.TEXT_DIM)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(640, 110)
	col.add_child(_desc)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	for r in RATINGS:
		var l := UiStyle.label(r[0], 24)
		l.custom_minimum_size = Vector2(220, 0)
		grid.add_child(l)
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 6)
		var segs: Array[Panel] = []
		for i in 5:
			var seg := Panel.new()
			seg.custom_minimum_size = Vector2(64, 22)
			bar.add_child(seg)
			segs.append(seg)
		grid.add_child(bar)
		_rating_bars[r[1]] = segs

	col.add_child(Control.new())
	col.add_child(UiStyle.label("Lackierung", 30, UiStyle.ACCENT))
	_swatches = HBoxContainer.new()
	_swatches.add_theme_constant_override("separation", 14)
	col.add_child(_swatches)
	_livery_name = UiStyle.label("", 24)
	col.add_child(_livery_name)
	col.add_child(Control.new())
	_ghost_toggle = CheckButton.new()
	_ghost_toggle.name = "GeistSchalterAuswahl"
	_ghost_toggle.text = "Bestzeit-Geist mitfahren lassen"
	_ghost_toggle.add_theme_font_size_override("font_size", 24)
	_ghost_toggle.toggled.connect(func(on: bool):
		Settings.ghost_enabled = on
		Settings.save_settings())
	col.add_child(_ghost_toggle)

	# --- Buttons unten
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_END
	_place(row, Rect2(1140, 940, 700, 80))
	var back := Button.new()
	back.name = "Zurueck"
	back.text = "Zurück"
	back.custom_minimum_size = Vector2(220, 72)
	back.add_theme_font_size_override("font_size", 30)
	back.pressed.connect(close)
	row.add_child(back)
	_start = Button.new()
	_start.name = "EtappeStarten"
	_start.text = "Etappe starten"
	_start.custom_minimum_size = Vector2(320, 72)
	_start.add_theme_font_size_override("font_size", 30)
	_start.pressed.connect(func(): start_pressed.emit())
	row.add_child(_start)

	visible = false


func _place(c: Control, r: Rect2) -> void:
	add_child(c)
	c.position = r.position
	c.size = r.size


func _build_preview() -> SubViewport:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(1000, 740)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.8, 0.75)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.85
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.rotation = Vector3(-0.9, 0.7, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(5.2, 2.2, 5.2), Vector3(0, 0.55, 0))
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 3.3
	disc.bottom_radius = 3.3
	disc.height = 0.06
	disc.radial_segments = 48
	ground.mesh = disc
	ground.material_override = Toon.material(Color(0.32, 0.27, 0.21))
	ground.position.y = -0.03
	_pivot.add_child(ground)
	return vp


func _process(delta: float) -> void:
	if visible and _pivot:
		_pivot.rotate_y(delta * 0.45)


## Menü öffnen und die gespeicherte Auswahl anzeigen.
func open() -> void:
	InputSetup.ensure()
	var stats := Settings.selected_stats()
	car_index = maxi(CarCatalog.index_of(stats.id), 0)
	livery_index = Settings.selected_livery
	_ghost_toggle.set_pressed_no_signal(Settings.ghost_enabled)
	_refresh()
	visible = true
	_start.grab_focus()


func close() -> void:
	visible = false
	closed.emit()


func current_stats() -> CarStats:
	return CarCatalog.all()[car_index]


## Fahrzeug wählen (zyklisch); Lackierung springt auf die erste.
func select_car(index: int) -> void:
	var n := CarCatalog.all().size()
	car_index = posmod(index, n)
	livery_index = 0
	_refresh()


func select_livery(index: int) -> void:
	livery_index = clampi(index, 0, maxi(current_stats().liveries.size() - 1, 0))
	_refresh()


func _refresh() -> void:
	var s := current_stats()
	Settings.select_car(s.id, livery_index)
	livery_index = Settings.selected_livery
	_name.text = s.display_name
	_count.text = "Fahrzeug %d von %d" % [car_index + 1, CarCatalog.all().size()]
	_facts.text = "%s · bis %d km/h · %d kg" % [s.drive_name(), roundi(s.top_speed_kmh), roundi(s.mass)]
	_desc.text = s.description
	for r in RATINGS:
		var value: int = s.get(r[1])
		var segs: Array = _rating_bars[r[1]]
		for i in segs.size():
			var sb := StyleBoxFlat.new()
			sb.bg_color = UiStyle.ACCENT if i < value else Color(1, 1, 1, 0.12)
			sb.set_corner_radius_all(4)
			(segs[i] as Panel).add_theme_stylebox_override("panel", sb)
	_build_swatches(s)
	_update_model(s)


func _build_swatches(s: CarStats) -> void:
	for c in _swatches.get_children():
		_swatches.remove_child(c)
		c.queue_free()
	for i in s.liveries.size():
		var liv: CarLivery = s.liveries[i]
		var chosen := i == livery_index
		# Rahmen = Auswahl-Markierung, Inhalt = Lack (oben) + Akzent (Streifen unten)
		var frame := PanelContainer.new()
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0, 0, 0, 0)
		fsb.border_color = UiStyle.ACCENT if chosen else Color(1, 1, 1, 0.15)
		fsb.set_border_width_all(5 if chosen else 2)
		fsb.set_corner_radius_all(12)
		fsb.set_content_margin_all(5)
		frame.add_theme_stylebox_override("panel", fsb)
		var b := Button.new()
		b.name = "Lackierung_%d" % i
		b.custom_minimum_size = Vector2(100, 64)
		b.tooltip_text = liv.display_name
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = liv.paint
			sb.set_corner_radius_all(7)
			sb.border_color = liv.accent
			sb.border_width_bottom = 18
			if st == "hover" or st == "focus":
				sb.border_color = liv.accent.lightened(0.25)
				sb.bg_color = liv.paint.lightened(0.12)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(select_livery.bind(i))
		frame.add_child(b)
		_swatches.add_child(frame)
	var liv_name: String = s.liveries[livery_index].display_name if not s.liveries.is_empty() else "Standard"
	_livery_name.text = "Gewählt: %s  (%d/%d)" % [liv_name, livery_index + 1, maxi(s.liveries.size(), 1)]


func _update_model(s: CarStats) -> void:
	if _model:
		_model.queue_free()
	_model = Car.build_model(s, livery_index)
	if _model:
		_model.position.y = 0.54  # Räder auf der Bodenscheibe
		_pivot.add_child(_model)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
