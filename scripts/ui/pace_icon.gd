class_name PaceIcon
extends Control
## Gezeichnetes Pace-Note-Symbol (ADR 0010): Kurvenpfeil, dessen Biegung mit der Stufe zunimmt
## (Stufe 6 leicht … Haarnadel fast umkehrend), Kuppe als Buckel, Senke als Mulde.

const WARN := Color(1.0, 0.42, 0.2)

var kind := PaceNotes.Kind.RIGHT
var grade := 4
var color := Color.WHITE
var line_width := 9.0

## Biegewinkel (Grad) je Stufe 0 (Haarnadel) … 6.
const BEND := [175.0, 125.0, 100.0, 80.0, 60.0, 42.0, 26.0]


func show_note(note: PaceNotes.Note) -> void:
	kind = note.kind
	grade = note.grade
	color = WARN if note.is_warning() else Color.WHITE
	queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var outline := Color(0, 0, 0, 0.6)
	var pts: PackedVector2Array
	if kind == PaceNotes.Kind.CREST or kind == PaceNotes.Kind.DIP:
		pts = _hump(c, s, kind == PaceNotes.Kind.CREST)
		draw_polyline(pts, outline, line_width + 5.0, true)
		draw_polyline(pts, color, line_width, true)
		# Bodenlinie als Bezug
		var y := c.y + s * (0.28 if kind == PaceNotes.Kind.CREST else -0.05)
		draw_line(Vector2(c.x - s * 0.45, y), Vector2(c.x + s * 0.45, y), Color(color, 0.35), 3.0, true)
		return
	pts = _bend(c, s)
	draw_polyline(pts, outline, line_width + 5.0, true)
	draw_polyline(pts, color, line_width, true)
	# Pfeilspitze in Richtung des letzten Segments
	var tip := pts[pts.size() - 1]
	var dir := (tip - pts[pts.size() - 2]).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var head := PackedVector2Array([tip + dir * s * 0.12, tip - dir * s * 0.06 + nrm * s * 0.14,
		tip - dir * s * 0.06 - nrm * s * 0.14])
	draw_colored_polygon(head, color)
	draw_polyline(head + PackedVector2Array([head[0]]), outline, 2.0, true)


## Gerader Anlauf von unten, dann Bogen um BEND[grade] Grad nach links/rechts.
func _bend(c: Vector2, s: float) -> PackedVector2Array:
	var sgn := 1.0 if kind == PaceNotes.Kind.RIGHT else -1.0
	var bend := deg_to_rad(BEND[clampi(grade, 0, 6)])
	var r := s * (0.16 if grade == 0 else 0.26)
	var pts := PackedVector2Array()
	var start := Vector2(c.x - sgn * r * 0.6, c.y + s * 0.42)
	var arc_start := Vector2(start.x, c.y + s * 0.02)
	pts.append(start)
	pts.append(arc_start)
	var center := arc_start + Vector2(sgn * r, 0)
	var steps := 16
	for i in range(1, steps + 1):
		var a := bend * i / steps
		# Startpunkt liegt links (bzw. rechts) vom Mittelpunkt, Drehung nach oben in Fahrtrichtung
		pts.append(center + Vector2(-sgn * cos(a), -sin(a)) * r)
	# kurzer Auslauf
	var last := pts[pts.size() - 1]
	var dir := Vector2(sgn * sin(bend), -cos(bend))
	pts.append(last + dir * s * 0.12)
	return pts


func _hump(c: Vector2, s: float, crest: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var steps := 20
	for i in steps + 1:
		var t := float(i) / steps
		var x := lerpf(-0.42, 0.42, t)
		var h := exp(-pow(x / 0.2, 2.0)) * 0.42
		pts.append(c + Vector2(x * s, (0.26 - h) * s if crest else (-0.18 + h) * s))
	return pts
