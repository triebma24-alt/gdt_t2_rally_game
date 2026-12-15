class_name Hud
extends CanvasLayer
## Renn-HUD (deutsch): Zeit, Bestzeit, Zwischenzeiten, Tacho, Countdown, Bedienungshilfe
## (Seitenleiste, Tasten live aus der InputMap), Pausenmenü mit Einstellungen.

signal resume_pressed
signal restart_pressed
signal quit_pressed

## Zeilen der Bedienungshilfe: [Beschriftung, Aktionen (Tasten werden live gelesen)].
const HELP_ROWS := [
	["Gas", ["gas"]],
	["Bremse / Rückwärts", ["bremse"]],
	["Lenken links", ["links"]],
	["Lenken rechts", ["rechts"]],
	["Handbremse", ["handbremse"]],
	["Kamera (Verfolger/Cockpit)", ["kamera"]],
	["Zurücksetzen (+3 s)", ["zuruecksetzen"]],
	["Pause / Menü", ["pause"]],
	["Hilfe ein/aus", ["hilfe"]],
]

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
var _pause_box: Control
var _settings: SettingsMenu
var _help_panel: PanelContainer
var _help_keys := {}        # Zeilenindex -> Label
var _help_hidden_hint: Label
var _center_timer := 0.0
var _pace_panel: Panel
var _pace_icon: PaceIcon
var _pace_text: Label
var _pace_dist: Label
var _pace_next_icon: PaceIcon
var _pace_next_text: Label
## Ab dieser Entfernung (m) wird die nächste Note angezeigt.
const PACE_RANGE := 260.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10

	var tl := _panel(Vector2(28, 24), Vector2(360, 150))
	_time = _label(tl, "00:00.00", 54, Vector2(20, 6))
	_best = _label(tl, "Bestzeit: –", 24, Vector2(22, 78))
	_penalty = _label(tl, "", 22, Vector2(22, 110), Color(1.0, 0.55, 0.35))

	_center = _label(self, "", 120, Vector2.ZERO)
	_anchor(_center, Vector2(0.5, 0.0), Rect2(-700, 200, 1400, 330))
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = _label(self, "", 34, Vector2.ZERO)
	_anchor(_sub, Vector2(0.5, 0.0), Rect2(-700, 560, 1400, 120))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var br := _panel(Vector2.ZERO, Vector2(300, 150))
	_anchor(br, Vector2(1.0, 1.0), Rect2(-328, -178, 300, 150))
	_speed = _label(br, "0", 72, Vector2(20, 0))
	_label(br, "km/h", 24, Vector2(200, 40))
	_gear = _label(br, "1", 30, Vector2(22, 92))
	_surface = _label(br, "", 22, Vector2(0, 98), Color(0.85, 0.85, 0.8))
	_surface.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_surface.size = Vector2(278, 30)

	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = 1.0
	add_child(_progress)
	_anchor(_progress, Vector2(0.5, 0.0), Rect2(-300, 24, 600, 14))

	_build_pace_panel()
	_build_help_panel()
	_build_pause_menu()
	InputSetup.ensure()
	refresh_controls()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("hilfe") and not _pause.visible:
		set_help_visible(not Settings.show_help)
		Settings.save_settings()
		get_viewport().set_input_as_handled()


## Seitenleiste ein-/ausblenden (Zustand liegt in Settings.show_help).
func set_help_visible(v: bool) -> void:
	Settings.show_help = v
	refresh_controls()


func is_help_visible() -> bool:
	return _help_panel.visible


## Tasten der Seitenleiste neu aus der InputMap lesen (nach Umbelegung).
func refresh_controls() -> void:
	for i in HELP_ROWS.size():
		var parts: PackedStringArray = []
		for action in HELP_ROWS[i][1]:
			parts.append(InputSetup.keys_text(action))
		(_help_keys[i] as Label).text = " · ".join(parts)
	_help_panel.visible = Settings.show_help
	_help_hidden_hint.visible = not Settings.show_help
	_help_hidden_hint.text = "%s: Bedienungshilfe" % InputSetup.keys_text("hilfe")


## Text einer Hilfe-Zeile (für Tests).
func help_row_text(index: int) -> String:
	return (_help_keys[index] as Label).text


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
	_pause_box.visible = true
	if _settings.visible:
		_settings.close()
	if v:
		(_pause.find_child("Weiter", true, false) as Button).grab_focus()


func is_settings_open() -> bool:
	return _settings.visible


func open_settings() -> void:
	_pause_box.visible = false
	_settings.open()


func _on_settings_closed() -> void:
	refresh_controls()
	_pause_box.visible = true
	(_pause.find_child("Einstellungen", true, false) as Button).grab_focus()


static func format_time(seconds: float) -> String:
	var neg := seconds < 0.0
	seconds = absf(seconds)
	var m := int(seconds / 60.0)
	var s := fmod(seconds, 60.0)
	return ("-" if neg else "") + "%02d:%05.2f" % [m, s]


static func format_delta(seconds: float) -> String:
	return ("+" if seconds >= 0.0 else "−") + "%.2f s" % absf(seconds)


## Control an einem Ankerpunkt (0..1) mit Rechteck relativ zu diesem Punkt platzieren.
# ---------------------------------------------------------------- Pace Notes (ADR 0010)

func _build_pace_panel() -> void:
	_pace_panel = _panel(Vector2.ZERO, Vector2.ZERO)
	_pace_panel.name = "PaceNotes"
	_anchor(_pace_panel, Vector2(0.5, 0.0), Rect2(-300, 52, 600, 140))
	_pace_icon = PaceIcon.new()
	_pace_icon.position = Vector2(14, 10)
	_pace_icon.size = Vector2(120, 120)
	_pace_panel.add_child(_pace_icon)
	_pace_text = _label(_pace_panel, "", 46, Vector2(146, 14))
	_pace_dist = _label(_pace_panel, "", 28, Vector2(148, 80), Color(0.85, 0.85, 0.8))
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.15)
	sep.position = Vector2(428, 18)
	sep.size = Vector2(2, 104)
	_pace_panel.add_child(sep)
	_label(_pace_panel, "danach", 20, Vector2(446, 12), Color(0.7, 0.7, 0.68))
	_pace_next_icon = PaceIcon.new()
	_pace_next_icon.position = Vector2(470, 36)
	_pace_next_icon.size = Vector2(64, 64)
	_pace_next_icon.line_width = 6.0
	_pace_panel.add_child(_pace_next_icon)
	_pace_next_text = _label(_pace_panel, "", 22, Vector2(0, 100))
	_pace_next_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pace_next_text.position = Vector2(432, 100)
	_pace_next_text.size = Vector2(164, 30)
	_pace_panel.visible = false


## Zeigt die nächsten Notes; `notes` = PaceNotes.upcoming(...), `offset` = Streckenposition des Autos.
func set_pace_notes(notes: Array, offset: float) -> void:
	var show := Settings.show_pace_notes and not notes.is_empty()
	if show:
		var first: PaceNotes.Note = notes[0]
		show = first.offset - offset <= PACE_RANGE
	_pace_panel.visible = show
	if not show:
		return
	var n: PaceNotes.Note = notes[0]
	_pace_icon.show_note(n)
	_pace_text.text = n.text()
	_pace_text.label_settings.font_color = PaceIcon.WARN if n.is_warning() else Color.WHITE
	var d := n.offset - offset
	_pace_dist.text = "jetzt" if d <= 5.0 else "in %d m" % (roundi(d / 10.0) * 10)
	var has_next := notes.size() > 1
	_pace_next_icon.visible = has_next
	_pace_next_text.visible = has_next
	if has_next:
		var m: PaceNotes.Note = notes[1]
		_pace_next_icon.show_note(m)
		_pace_next_text.text = m.text()


## Für Tests: angezeigter Text der nächsten Note ("" wenn ausgeblendet).
func pace_text() -> String:
	return _pace_text.text if _pace_panel.visible else ""


func pace_next_text() -> String:
	return _pace_next_text.text if _pace_panel.visible and _pace_next_text.visible else ""


func pace_distance_text() -> String:
	return _pace_dist.text if _pace_panel.visible else ""


func _anchor(c: Control, anchor: Vector2, r: Rect2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.end.x
	c.offset_bottom = r.end.y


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


func _build_help_panel() -> void:
	_help_panel = PanelContainer.new()
	_help_panel.name = "Bedienungshilfe"
	_help_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(0.5, 10, 16))
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_help_panel)
	# rechts, vertikal mittig – zwischen Fortschrittsbalken (oben) und Tacho (unten rechts)
	_help_panel.anchor_left = 1.0
	_help_panel.anchor_right = 1.0
	_help_panel.anchor_top = 0.5
	_help_panel.anchor_bottom = 0.5
	_help_panel.offset_left = -28
	_help_panel.offset_right = -28
	_help_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_help_panel.custom_minimum_size = Vector2(390, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_help_panel.add_child(col)
	col.add_child(UiStyle.label("Steuerung", 24, UiStyle.ACCENT))
	for i in HELP_ROWS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_l := UiStyle.label(HELP_ROWS[i][0], 19, UiStyle.TEXT_DIM)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		var key_l := UiStyle.label("", 20)
		key_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(key_l)
		_help_keys[i] = key_l
		col.add_child(row)
	col.add_child(UiStyle.label("Cockpit: Maus = Umsehen", 18, UiStyle.TEXT_DIM))

	_help_hidden_hint = UiStyle.label("", 18, Color(1, 1, 1, 0.65))
	_help_hidden_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_help_hidden_hint)
	_anchor(_help_hidden_hint, Vector2(1.0, 0.5), Rect2(-428, -14, 400, 28))


func _build_pause_menu() -> void:
	_pause = ColorRect.new()
	(_pause as ColorRect).color = Color(0, 0, 0, 0.55)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.theme = UiStyle.theme()
	_pause.visible = false
	add_child(_pause)
	var box := VBoxContainer.new()
	_pause_box = box
	box.add_theme_constant_override("separation", 18)
	_pause.add_child(box)
	_anchor(box, Vector2(0.5, 0.5), Rect2(-200, -230, 400, 460))
	var title := _label(box, "Pause", 64, Vector2.ZERO)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for entry in [["Weiter", resume_pressed], ["Neustart", restart_pressed], ["Einstellungen", null], ["Hauptmenü", quit_pressed]]:
		var b := Button.new()
		b.name = entry[0]
		b.text = entry[0]
		b.custom_minimum_size = Vector2(400, 64)
		b.add_theme_font_size_override("font_size", 32)
		if entry[1] == null:
			b.pressed.connect(open_settings)
		else:
			var sig: Signal = entry[1]
			b.pressed.connect(func(): sig.emit())
		box.add_child(b)
	# Handy-Beifahrer (ADR 0014): QR-Code + Adresse rechts im Pausenmenü (nur wenn eingeschaltet)
	var cd := CoDriverPanel.new()
	cd.follow = _pause_box
	_pause.add_child(cd)
	_anchor(cd, Vector2(1.0, 0.5), Rect2(-330, -200, 300, 400))
	cd.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # breiter Text wächst nach links, nicht aus dem Bild
	cd.grow_vertical = Control.GROW_DIRECTION_BOTH
	_settings = SettingsMenu.new()
	_settings.name = "EinstellungsMenue"
	_settings.closed.connect(_on_settings_closed)
	_pause.add_child(_settings)
