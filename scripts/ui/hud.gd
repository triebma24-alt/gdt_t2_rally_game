class_name Hud
extends CanvasLayer
## Renn-HUD (deutsch): Zeit, Bestzeit, Zwischenzeiten, Tacho, Countdown, Pausenmenü.

signal resume_pressed
signal restart_pressed
signal quit_pressed

var _time: Label
var _best: Label
var _penalty: Label
var _center: Label
var _sub: Label
var _speed: Label
var _gear: Label
var _surface: Label
var _progress: ProgressBar
var _pause: Control
var _center_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10

	var tl := _panel(Vector2(28, 24), Vector2(360, 150))
	_time = _label(tl, "00:00.00", 54, Vector2(20, 6))
	_best = _label(tl, "Bestzeit: –", 24, Vector2(22, 78))
	_penalty = _label(tl, "", 22, Vector2(22, 110), Color(1.0, 0.55, 0.35))

	_center = _label(self, "", 120, Vector2.ZERO)
	_center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.position = Vector2(-500, 220)
	_center.size = Vector2(1000, 160)
	_sub = _label(self, "", 34, Vector2.ZERO)
	_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.position = Vector2(-600, 380)
	_sub.size = Vector2(1200, 120)

	var br := _panel(Vector2.ZERO, Vector2(300, 150))
	br.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	br.position = Vector2(-328, -178)
	br.size = Vector2(300, 150)
	_speed = _label(br, "0", 72, Vector2(20, 0))
	_label(br, "km/h", 24, Vector2(200, 40))
	_gear = _label(br, "1", 30, Vector2(22, 92))
	_surface = _label(br, "", 22, Vector2(110, 98), Color(0.85, 0.85, 0.8))

	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_progress.position = Vector2(-300, 24)
	_progress.size = Vector2(600, 14)
	_progress.max_value = 1.0
	add_child(_progress)

	var hint := _label(self, "W/S Gas/Bremse · A/D Lenken · Leertaste Handbremse · C Kamera (Cockpit: Maus = Umsehen) · R Zurücksetzen (+3 s) · Esc Pause", 18, Vector2.ZERO, Color(1, 1, 1, 0.75))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(28, -44)

	_build_pause_menu()


func _process(delta: float) -> void:
	if _center_timer > 0.0:
		_center_timer -= delta
		if _center_timer <= 0.0:
			_center.text = ""
			_sub.text = ""


func set_time(seconds: float) -> void:
	_time.text = format_time(seconds)


func set_best(seconds: float) -> void:
	_best.text = "Bestzeit: " + (format_time(seconds) if seconds > 0.0 else "–")


func set_penalty(seconds: float) -> void:
	_penalty.text = ("Strafzeit: +%d s" % roundi(seconds)) if seconds > 0.0 else ""


func set_progress(frac: float) -> void:
	_progress.value = clampf(frac, 0.0, 1.0)


func set_car_state(car: Car) -> void:
	_speed.text = str(roundi(absf(car.speed_kmh)))
	_gear.text = "R" if car.reversing else "Gang %d" % car.gear
	_surface.text = Surfaces.DATA.get(car.current_surface, {}).get("name", "")


## Große Meldung in der Bildschirmmitte; duration <= 0 -> bleibt stehen.
func show_message(text: String, sub := "", duration := 1.5) -> void:
	_center.text = text
	_sub.text = sub
	_center_timer = duration if duration > 0.0 else 0.0


func show_pause(v: bool) -> void:
	_pause.visible = v
	if v:
		(_pause.find_child("Weiter", true, false) as Button).grab_focus()


static func format_time(seconds: float) -> String:
	var neg := seconds < 0.0
	seconds = absf(seconds)
	var m := int(seconds / 60.0)
	var s := fmod(seconds, 60.0)
	return ("-" if neg else "") + "%02d:%05.2f" % [m, s]


static func format_delta(seconds: float) -> String:
	return ("+" if seconds >= 0.0 else "−") + "%.2f s" % absf(seconds)


func _panel(pos: Vector2, size: Vector2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.55)
	sb.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.position = pos
	p.size = size
	add_child(p)
	return p


func _label(parent: Node, text: String, size: int, pos: Vector2, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, size / 8)
	ls.outline_color = Color(0, 0, 0, 0.85)
	l.label_settings = ls
	l.position = pos
	parent.add_child(l)
	return l


func _build_pause_menu() -> void:
	_pause = ColorRect.new()
	(_pause as ColorRect).color = Color(0, 0, 0, 0.55)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	add_child(_pause)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.position = Vector2(-180, -150)
	box.size = Vector2(360, 300)
	box.add_theme_constant_override("separation", 18)
	_pause.add_child(box)
	var title := _label(box, "Pause", 64, Vector2.ZERO)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for entry in [["Weiter", resume_pressed], ["Neustart", restart_pressed], ["Beenden", quit_pressed]]:
		var b := Button.new()
		b.name = entry[0]
		b.text = entry[0]
		b.custom_minimum_size = Vector2(360, 64)
		b.add_theme_font_size_override("font_size", 32)
		var sig: Signal = entry[1]
		b.pressed.connect(func(): sig.emit())
		box.add_child(b)
