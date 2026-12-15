class_name MainMenu
extends Control
## Start-/Hauptmenü: Etappenwahl (◀/▶, ADR 0012), Etappe starten (-> Fahrzeugwahl), Einstellungen, Beenden.

const RACE_SCENE := "res://scenes/race.tscn"

var _settings: SettingsMenu
var _car_select: CarSelectMenu
var _menu: Control
var _bg_gradient: Gradient
var _stage_name: Label
var _stage_info: Label
var _stage_desc: Label


func _ready() -> void:
	InputSetup.ensure()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Hintergrund: warmer Herbst-Verlauf
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.20, 0.30))
	grad.set_color(1, Color(0.80, 0.46, 0.18))
	grad.add_point(0.62, Color(0.55, 0.36, 0.26))
	_bg_gradient = grad
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 16
	tex.height = 256
	bg.texture = tex
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 20)
	add_child(_menu)
	_menu.anchor_left = 0.5
	_menu.anchor_right = 0.5
	_menu.anchor_top = 0.5
	_menu.anchor_bottom = 0.5
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH

	var title := UiStyle.label("Rallye Spiel", 110)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(title)
	var sub := UiStyle.label("Einzeletappe auf Zeit", 28, UiStyle.TEXT_DIM)
	sub.name = "Untertitel"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(sub)
	_menu.add_child(_build_stage_picker())

	for entry in [["Etappe starten", _open_car_select], ["Einstellungen", _open_settings], ["Beenden", _quit]]:
		var b := Button.new()
		b.name = entry[0].replace(" ", "")
		b.text = entry[0]
		b.custom_minimum_size = Vector2(460, 70)
		b.add_theme_font_size_override("font_size", 34)
		b.pressed.connect(entry[1])
		_menu.add_child(b)

	var footer := UiStyle.label("Arbeitstitel · Version %s" % ProjectSettings.get_setting("application/config/version", "0.0"), 18, Color(1, 1, 1, 0.6))
	add_child(footer)
	footer.anchor_left = 0.0
	footer.anchor_top = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_left = 28
	footer.offset_top = -44

	_settings = SettingsMenu.new()
	_settings.name = "EinstellungsMenue"
	_settings.closed.connect(_on_settings_closed)
	add_child(_settings)

	_car_select = CarSelectMenu.new()
	_car_select.name = "Fahrzeugauswahl"
	_car_select.closed.connect(_on_car_select_closed)
	_car_select.start_pressed.connect(_start_race)
	add_child(_car_select)

	# Handy-Beifahrer (ADR 0014): Server passend zur Einstellung, QR-Code unten rechts
	CoDriverServer.sync(get_tree())
	var cd := CoDriverPanel.new()
	cd.follow = _menu
	add_child(cd)
	cd.anchor_left = 1.0
	cd.anchor_right = 1.0
	cd.anchor_top = 1.0
	cd.anchor_bottom = 1.0
	cd.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cd.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cd.offset_right = -28
	cd.offset_bottom = -28

	_update_subtitle()
	(_menu.find_child("Etappestarten", false, false) as Button).grab_focus()


func _build_stage_picker() -> Control:
	var panel := PanelContainer.new()
	panel.name = "Etappenwahl"
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(0.5, 12, 18))
	panel.custom_minimum_size = Vector2(900, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	var prev := Button.new()
	prev.name = "VorherigeEtappe"
	prev.text = "◀"
	prev.custom_minimum_size = Vector2(70, 70)
	prev.pressed.connect(func(): select_stage(StageCatalog.index_of(Settings.selected_stage) - 1))
	row.add_child(prev)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 4)
	row.add_child(mid)
	_stage_name = UiStyle.label("", 40)
	_stage_name.name = "EtappenName"
	_stage_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_stage_name)
	_stage_info = UiStyle.label("", 22, UiStyle.ACCENT)
	_stage_info.name = "EtappenInfo"
	_stage_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_stage_info)
	_stage_desc = UiStyle.label("", 20, UiStyle.TEXT_DIM)
	_stage_desc.name = "EtappenBeschreibung"
	_stage_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stage_desc.custom_minimum_size = Vector2(700, 0)
	mid.add_child(_stage_desc)
	var next := Button.new()
	next.name = "NaechsteEtappe"
	next.text = "▶"
	next.custom_minimum_size = Vector2(70, 70)
	next.pressed.connect(func(): select_stage(StageCatalog.index_of(Settings.selected_stage) + 1))
	row.add_child(next)
	return panel


## Etappe nach Index wählen (zyklisch), speichern und Anzeige aktualisieren.
func select_stage(index: int) -> void:
	var n := StageCatalog.all().size()
	Settings.select_stage(StageCatalog.all()[posmod(index, n)].id)
	_update_subtitle()


func _update_subtitle() -> void:
	var s := Settings.selected_stats()
	var liv: String = s.liveries[Settings.selected_livery].display_name if not s.liveries.is_empty() else ""
	(_menu.find_child("Untertitel", false, false) as Label).text = \
		"Einzeletappe auf Zeit · %s (%s)" % [s.display_name, liv]
	var st := Settings.selected_stage_info()
	var i := StageCatalog.index_of(st.id)
	_stage_name.text = st.title
	var best := StageCatalog.best_time(st.id, s)
	_stage_info.text = "%s · %.1f km · Etappe %d von %d · Bestzeit %s" % [st.environment,
		StageCatalog.length_of(st.id) / 1000.0, i + 1, StageCatalog.all().size(),
		Hud.format_time(best) if best > 0.0 else "–"]
	_stage_desc.text = st.description
	var cols: Array = st.menu_colors
	_bg_gradient.set_color(0, cols[0])
	_bg_gradient.set_color(1, cols[1])
	_bg_gradient.set_color(2, cols[2])


func _open_car_select() -> void:
	_menu.visible = false
	_car_select.open()


func _on_car_select_closed() -> void:
	_menu.visible = true
	_update_subtitle()
	(_menu.find_child("Etappestarten", false, false) as Button).grab_focus()


func _start_race() -> void:
	get_tree().change_scene_to_file(RACE_SCENE)


func _open_settings() -> void:
	_menu.visible = false
	_settings.open()


func _on_settings_closed() -> void:
	_menu.visible = true
	(_menu.find_child("Einstellungen", false, false) as Button).grab_focus()


func _quit() -> void:
	CoDriverServer.shutdown()
	get_tree().quit()


## Für Sichtprüfungen/Tests: Beifahrer nur auf 127.0.0.1 starten (keine Firewall-Abfrage, nichts
## gespeichert). Im normalen Spiel startet der Server über die Einstellung (alle lokalen Adressen).
func codriver_preview_local(port := 18810) -> bool:
	Settings.codriver_enabled = true
	return CoDriverServer.sync(get_tree(), "127.0.0.1", port) != null
