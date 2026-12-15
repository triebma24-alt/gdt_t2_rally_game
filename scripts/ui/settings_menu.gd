class_name SettingsMenu
extends Control
## Einstellungsmenü (Hauptmenü + Pausenmenü): Tasten per Tastendruck neu belegen (zwei Plätze je
## Aktion, Tausch bei Konflikten), Anzeige-Schalter, Lautstärken (ADR 0011), Standard wiederherstellen.
## Zweispaltig: links Steuerung, rechts Anzeige + Ton.
## Jede Änderung wird sofort in `user://settings.cfg` gespeichert.

signal closed

var _buttons := {}          # "aktion:platz" -> Button
var _listen_action := ""
var _listen_slot := -1
var _message: Label
var _help_toggle: CheckButton
var _ghost_toggle: CheckButton
var _codriver_toggle: CheckButton
var _pace_toggle: CheckButton
var _volume_sliders := {}   # "gesamt"/"motor"/"effekte" -> HSlider
var _volume_labels := {}
const VOLUMES := [["gesamt", "Gesamt"], ["motor", "Motor"], ["effekte", "Effekte (Reifen, Anprall, Signale)"]]
var _back: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(0.88, 14, 28))
	add_child(panel)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(1640, 0)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	outer.add_child(UiStyle.label("Einstellungen", 44))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	outer.add_child(columns)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	columns.add_child(col)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.12)
	sep.custom_minimum_size = Vector2(2, 0)
	columns.add_child(sep)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)

	col.add_child(UiStyle.label("Steuerung", 28, UiStyle.ACCENT))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	grid.add_child(UiStyle.label("Aktion", 20, UiStyle.TEXT_DIM))
	grid.add_child(UiStyle.label("Taste 1", 20, UiStyle.TEXT_DIM))
	grid.add_child(UiStyle.label("Taste 2", 20, UiStyle.TEXT_DIM))
	for entry in InputSetup.REBINDABLE:
		var action: String = entry[0]
		var name_label := UiStyle.label(entry[1], 24)
		name_label.custom_minimum_size = Vector2(330, 0)
		grid.add_child(name_label)
		for slot in InputSetup.SLOTS:
			var b := Button.new()
			b.name = "Taste_%s_%d" % [action, slot]
			b.custom_minimum_size = Vector2(220, 38)
			b.add_theme_font_size_override("font_size", 22)
			b.pressed.connect(_start_listen.bind(action, slot))
			b.gui_input.connect(_on_button_gui_input.bind(action, slot))
			grid.add_child(b)
			_buttons["%s:%d" % [action, slot]] = b
	grid.add_child(UiStyle.label("Pause / Menü", 24))
	grid.add_child(UiStyle.label("Esc (fest)", 22, UiStyle.TEXT_DIM))
	grid.add_child(Control.new())

	col.add_child(UiStyle.label("Klick auf eine Taste und dann die neue Taste drücken · Rechtsklick leert den Platz · Esc bricht ab", 18, UiStyle.TEXT_DIM))
	col = right

	col.add_child(UiStyle.label("Anzeige", 28, UiStyle.ACCENT))
	_help_toggle = UiStyle.switch("HilfeSchalter", "Bedienungshilfe (Seitenleiste) im Rennen")
	_help_toggle.toggled.connect(_on_help_toggled)
	col.add_child(_help_toggle)
	_pace_toggle = UiStyle.switch("PaceSchalter", "Pace Notes (Kurven, Kuppen) im Rennen")
	_pace_toggle.toggled.connect(func(on: bool):
		Settings.show_pace_notes = on
		Settings.save_settings())
	col.add_child(_pace_toggle)
	_ghost_toggle = UiStyle.switch("GeistSchalter", "Bestzeit-Geist im Rennen")
	_ghost_toggle.toggled.connect(_on_ghost_toggled)
	col.add_child(_ghost_toggle)
	_codriver_toggle = UiStyle.switch("BeifahrerSchalter", "Handy-Beifahrer (lokales WLAN)")
	_codriver_toggle.toggled.connect(_on_codriver_toggled)
	col.add_child(_codriver_toggle)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	col.add_child(gap)
	col.add_child(UiStyle.label("Ton", 28, UiStyle.ACCENT))
	var vgrid := GridContainer.new()
	vgrid.columns = 3
	vgrid.add_theme_constant_override("h_separation", 14)
	vgrid.add_theme_constant_override("v_separation", 12)
	col.add_child(vgrid)
	for v in VOLUMES:
		var l := UiStyle.label(v[1], 22)
		l.custom_minimum_size = Vector2(250, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vgrid.add_child(l)
		var sl := HSlider.new()
		sl.name = "Lautstaerke_" + v[0]
		sl.min_value = 0
		sl.max_value = 100
		sl.step = 5
		sl.custom_minimum_size = Vector2(300, 36)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.value_changed.connect(_on_volume_changed.bind(v[0]))
		vgrid.add_child(sl)
		var pct := UiStyle.label("", 22, UiStyle.TEXT_DIM)
		pct.custom_minimum_size = Vector2(70, 0)
		vgrid.add_child(pct)
		_volume_sliders[v[0]] = sl
		_volume_labels[v[0]] = pct
	col.add_child(UiStyle.label("Motor- und Effektklänge entstehen per Code (keine Audiodateien).", 18, UiStyle.TEXT_DIM))

	col = outer
	_message = UiStyle.label("", 22, UiStyle.OK_COLOR)
	_message.custom_minimum_size = Vector2(0, 34)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_message)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	var reset := Button.new()
	reset.name = "Standard"
	reset.text = "Standard wiederherstellen"
	reset.pressed.connect(_on_reset)
	row.add_child(reset)
	_back = Button.new()
	_back.name = "Zurueck"
	_back.text = "Zurück"
	_back.custom_minimum_size = Vector2(200, 0)
	_back.pressed.connect(close)
	row.add_child(_back)

	visible = false


func open() -> void:
	InputSetup.ensure()
	_cancel_listen()
	_message.text = ""
	_refresh()
	visible = true
	_back.grab_focus()


func close() -> void:
	_cancel_listen()
	visible = false
	closed.emit()


func _refresh() -> void:
	for entry in InputSetup.REBINDABLE:
		var action: String = entry[0]
		var keys := InputSetup.get_keys(action)
		for slot in InputSetup.SLOTS:
			var b: Button = _buttons["%s:%d" % [action, slot]]
			b.text = InputSetup.key_name(keys[slot])
	UiStyle.set_switch(_help_toggle, Settings.show_help)
	UiStyle.set_switch(_ghost_toggle, Settings.ghost_enabled)
	UiStyle.set_switch(_codriver_toggle, Settings.codriver_enabled)
	UiStyle.set_switch(_pace_toggle, Settings.show_pace_notes)
	for k in _volume_sliders:
		(_volume_sliders[k] as HSlider).set_value_no_signal(roundf(Settings.get_volume(k) * 100.0))
		_volume_labels[k].text = "%d %%" % roundi(Settings.get_volume(k) * 100.0)


func _start_listen(action: String, slot: int) -> void:
	_cancel_listen()
	_listen_action = action
	_listen_slot = slot
	_buttons["%s:%d" % [action, slot]].text = "… Taste drücken"
	_show("„%s“, Taste %d: neue Taste drücken (Esc = abbrechen)" % [InputSetup.display_name(action), slot + 1], UiStyle.TEXT_DIM)


func _cancel_listen() -> void:
	if _listen_action != "":
		_listen_action = ""
		_listen_slot = -1
		_refresh()


func is_listening() -> bool:
	return _listen_action != ""


func _input(event: InputEvent) -> void:
	if not visible or _listen_action == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = (event as InputEventKey).physical_keycode
		if key == KEY_NONE:
			key = (event as InputEventKey).keycode
		get_viewport().set_input_as_handled()
		if key == KEY_NONE:
			return  # Ereignis ohne Tastencode (z. B. reine Texteingabe) -> weiter warten
		var action := _listen_action
		var slot := _listen_slot
		_listen_action = ""
		_listen_slot = -1
		if key == KEY_ESCAPE:
			_show("Abgebrochen.", UiStyle.TEXT_DIM)
		else:
			var res := Settings.assign_key(action, slot, key)
			if res.ok:
				Settings.save_settings()
			_show(res.message, UiStyle.OK_COLOR if res.ok and not "getauscht" in res.message else UiStyle.WARN)
		_refresh()
	elif event is InputEventMouseButton and event.pressed and event.button_index != MOUSE_BUTTON_LEFT:
		_cancel_listen()


func _unhandled_input(event: InputEvent) -> void:
	if visible and _listen_action == "" and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()


func _on_button_gui_input(event: InputEvent, action: String, slot: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_cancel_listen()
		var res := Settings.clear_key(action, slot)
		if res.ok:
			Settings.save_settings()
		if res.message != "":
			_show(res.message, UiStyle.OK_COLOR if res.ok else UiStyle.WARN)
		_refresh()


func _on_help_toggled(on: bool) -> void:
	Settings.show_help = on
	Settings.save_settings()
	_show("Bedienungshilfe " + ("eingeblendet." if on else "ausgeblendet."), UiStyle.OK_COLOR)


func _on_volume_changed(value: float, kind: String) -> void:
	Settings.set_volume(kind, value / 100.0)
	_volume_labels[kind].text = "%d %%" % roundi(value)


func _on_ghost_toggled(on: bool) -> void:
	Settings.ghost_enabled = on
	Settings.save_settings()
	_show("Bestzeit-Geist " + ("eingeschaltet (ab dem nächsten Start)." if on else "ausgeschaltet (ab dem nächsten Start)."), UiStyle.OK_COLOR)


func _on_codriver_toggled(on: bool) -> void:
	Settings.codriver_enabled = on
	Settings.save_settings()
	var s := CoDriverServer.sync(get_tree())
	if on and s == null:
		_show("Handy-Beifahrer: kein freier Netzwerk-Port gefunden.", UiStyle.WARN)
	elif on:
		var ips := CoDriverServer.lan_addresses()
		_show("Handy-Beifahrer an: %s" % (s.url().get_slice("?", 0) if not ips.is_empty() else "kein lokales Netzwerk gefunden"), UiStyle.OK_COLOR)
	else:
		_show("Handy-Beifahrer aus (Server beendet).", UiStyle.OK_COLOR)


func _on_reset() -> void:
	_cancel_listen()
	Settings.reset_defaults()
	CoDriverServer.sync(get_tree())  # Standard: Handy-Beifahrer aus
	_refresh()
	_show("Standardbelegung wiederhergestellt.", UiStyle.OK_COLOR)


func _show(text: String, color: Color) -> void:
	_message.text = text
	_message.label_settings = UiStyle.label_settings(22, color)
