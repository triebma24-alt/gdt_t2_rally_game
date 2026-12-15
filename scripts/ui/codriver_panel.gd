class_name CoDriverPanel
extends PanelContainer
## Anzeige des Handy-Beifahrers (ADR 0014): QR-Code + Adresse + Verbindungsstatus.
## Nur sichtbar, solange der Server läuft (Einstellung „Handy-Beifahrer“ an).

const QR_SCALE := 6

## Nur zeigen, solange dieses Menü sichtbar ist (nicht über Einstellungen/Fahrzeugwahl legen).
var follow: CanvasItem

var _qr: TextureRect
var _url: Label
var _state: Label
var _shown_url := ""
var _timer := 0.0


func _ready() -> void:
	name = "BeifahrerAnzeige"
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", UiStyle.panel_box(0.7, 12, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(UiStyle.label("Handy-Beifahrer", 24, UiStyle.ACCENT))
	_qr = TextureRect.new()
	_qr.name = "QrCode"
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(_qr)
	_url = UiStyle.label("", 18)
	_url.name = "Adresse"
	box.add_child(_url)
	_state = UiStyle.label("", 18, UiStyle.TEXT_DIM)
	_state.name = "Status"
	box.add_child(_state)
	refresh()


func _process(delta: float) -> void:
	_timer -= delta
	if follow and visible != (follow.visible and _shown_url != ""):
		_timer = 0.0
	if _timer <= 0.0:
		_timer = 0.5
		refresh()


func refresh() -> void:
	var s := CoDriverServer.current
	var on := s != null and is_instance_valid(s) and s.is_running()
	visible = on and (follow == null or follow.visible)
	if not on:
		_shown_url = ""
		return
	var u := s.url()
	if u != _shown_url:
		_shown_url = u
		var q := QrCode.encode(u)
		_qr.texture = ImageTexture.create_from_image(q.to_image(QR_SCALE, 3)) if q else null
		_url.text = u.get_slice("?", 0)
	if s.is_connected_phone():
		_state.text = "Handy verbunden"
		_state.add_theme_color_override("font_color", UiStyle.OK_COLOR)
	else:
		_state.text = "Mit dem Handy scannen (gleiches WLAN)"
		_state.add_theme_color_override("font_color", UiStyle.TEXT_DIM)


func url_text() -> String:
	return _url.text


func qr_texture() -> Texture2D:
	return _qr.texture
