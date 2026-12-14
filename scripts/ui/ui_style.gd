class_name UiStyle
extends RefCounted
## Gemeinsamer Look für HUD und Menüs: dunkle, halbtransparente Flächen mit runden Ecken,
## weiße Schrift mit Kontur, Akzentfarbe Herbst-Orange.

const ACCENT := Color(0.92, 0.52, 0.14)
const PANEL_BG := Color(0.05, 0.05, 0.06, 0.55)
const TEXT_DIM := Color(0.82, 0.82, 0.78)
const WARN := Color(1.0, 0.62, 0.35)
const OK_COLOR := Color(0.55, 0.9, 0.5)

static var _theme: Theme


static func panel_box(alpha := 0.55, radius := 10, pad := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(PANEL_BG, alpha)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


static func label_settings(size: int, color := Color.WHITE) -> LabelSettings:
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, size / 8)
	ls.outline_color = Color(0, 0, 0, 0.85)
	return ls


static func label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = label_settings(size, color)
	return l


## Theme für Buttons/CheckButtons in Menüs.
static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 26
	var normal := _button_box(Color(0.08, 0.08, 0.09, 0.8), Color(1, 1, 1, 0.14))
	var hover := _button_box(Color(ACCENT, 0.9), Color(1, 1, 1, 0.35))
	var pressed := _button_box(ACCENT.darkened(0.25), Color(1, 1, 1, 0.35))
	var focus := _button_box(Color(0, 0, 0, 0), Color(ACCENT, 1.0))
	focus.draw_center = false
	for cls in ["Button", "CheckButton"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("focus", cls, focus)
		t.set_stylebox("disabled", cls, normal)
		t.set_color("font_color", cls, Color.WHITE)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, Color.WHITE)
		t.set_color("font_focus_color", cls, Color.WHITE)
		t.set_color("font_outline_color", cls, Color(0, 0, 0, 0.8))
		t.set_constant("outline_size", cls, 3)
	# Schalter: eingeschaltet nicht die ganze Zeile einfärben
	t.set_stylebox("pressed", "CheckButton", normal)
	t.set_stylebox("hover_pressed", "CheckButton", hover)
	_theme = t
	return t


static func _button_box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
