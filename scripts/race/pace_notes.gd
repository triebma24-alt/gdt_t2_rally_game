class_name PaceNotes
extends RefCounted
## Pace Notes aus der Mittellinie (ADR 0010): Kurven mit Richtung + Stufe, Kuppen und Senken.
## Rein visuell (HUD), keine Sprachausgabe. Stufen wie im Rallye-Aufschrieb:
## 6 = sehr schnell/leicht … 1 = sehr eng, darunter „Haarnadel“ (Stufe 0).

enum Kind { LEFT, RIGHT, CREST, DIP }

const STEP := 2.0
## Fenster (Proben je Seite) für die geglättete Krümmung (±10 m).
const SMOOTH := 5
## Ab diesem Radius (m) gilt ein Abschnitt als Kurve.
const CORNER_RADIUS := 220.0
## Kleinster Gesamtwinkel einer Kurve (Grad) – flachere Knicke werden nicht angesagt.
const MIN_ANGLE := 15.0
## Radiusgrenzen der Stufen: kleiner als RADII[i] -> Stufe i (0 = Haarnadel).
const RADII := [18.0, 30.0, 45.0, 65.0, 95.0, 150.0]
## Zusatz „lang“: Kurve länger als LONG_CORNER m (gemessen inkl. Glättung) oder Winkel ab LONG_ANGLE Grad.
const LONG_CORNER := 110.0
const LONG_ANGLE := 110.0
## Höhen-Krümmung (1/m) für Kuppe bzw. Senke, gemessen über ±VERT_SPAN m. 0,005/m ergibt bei
## 30 m/s (108 km/h) rund 4,5 m/s² Vertikalbeschleunigung – das Auto wird spürbar leicht bzw. gestaucht.
const CREST_CURV := 0.005
const DIP_CURV := 0.005
const VERT_SPAN := 8.0


class Note:
	extends RefCounted
	var kind: int
	## Streckenposition (m), an der die Note beginnt (Kurveneingang bzw. Scheitel).
	var offset := 0.0
	var length := 0.0
	## Kurvenstufe 0–6 (nur Kurven); 0 = Haarnadel.
	var grade := 6
	var long := false
	## Gesamtwinkel in Grad (Kurven, Betrag).
	var angle := 0.0
	var radius := INF
	## Stärke einer Kuppe/Senke (Betrag der Höhen-Krümmung, 1/m).
	var strength := 0.0

	func is_corner() -> bool:
		return kind == Kind.LEFT or kind == Kind.RIGHT

	func text() -> String:
		match kind:
			Kind.CREST:
				return "Kuppe"
			Kind.DIP:
				return "Senke"
		var dir := "links" if kind == Kind.LEFT else "rechts"
		if grade == 0:
			return "Haarnadel " + dir
		return "%s %d%s" % [dir.capitalize(), grade, " lang" if long else ""]

	## Eng (Stufe ≤ 2) oder Haarnadel -> im HUD als Warnung hervorgehoben.
	func is_warning() -> bool:
		return is_corner() and grade <= 2


static func grade_for_radius(r: float) -> int:
	for i in RADII.size():
		if r < RADII[i]:
			return i
	return 6


## Erzeugt die Notes für den Abschnitt [from_offset, to_offset] der Kurve (lokale Koordinaten).
static func generate(curve: Curve3D, from_offset := 0.0, to_offset := -1.0) -> Array[Note]:
	var total := curve.get_baked_length()
	if to_offset < 0.0:
		to_offset = total
	var n := int(total / STEP) + 1
	var pts := PackedVector3Array()
	pts.resize(n)
	for i in n:
		pts[i] = curve.sample_baked(minf(i * STEP, total), true)
	var notes: Array[Note] = []
	notes.append_array(_corners(pts, from_offset, to_offset))
	notes.append_array(_vertical(pts, from_offset, to_offset))
	notes.sort_custom(func(a: Note, b: Note): return a.offset < b.offset)
	return notes


## Vorzeichenbehaftete Krümmung (1/m) je Probe; positiv = links.
static func _curvature(pts: PackedVector3Array) -> PackedFloat32Array:
	var n := pts.size()
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in range(1, n - 1):
		var d1 := pts[i] - pts[i - 1]
		var d2 := pts[i + 1] - pts[i]
		d1.y = 0.0
		d2.y = 0.0
		if d1.length() < 0.001 or d2.length() < 0.001:
			continue
		var cy := d1.cross(d2).y  # rechts herum (zu +X bei -Z vorwärts) -> negativ
		raw[i] = atan2(cy, d1.dot(d2)) / STEP
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var s := 0.0
		var c := 0
		for j in range(maxi(i - SMOOTH, 0), mini(i + SMOOTH, n - 1) + 1):
			s += raw[j]
			c += 1
		out[i] = s / c
	return out


static func _corners(pts: PackedVector3Array, from_o: float, to_o: float) -> Array[Note]:
	var k := _curvature(pts)
	var thr := 1.0 / CORNER_RADIUS
	var out: Array[Note] = []
	var i := 0
	var n := k.size()
	while i < n:
		if absf(k[i]) < thr:
			i += 1
			continue
		var sgn := signf(k[i])
		var j := i
		var angle := 0.0
		var kmax := 0.0
		while j < n and signf(k[j]) == sgn and absf(k[j]) >= thr * 0.6:
			angle += k[j] * STEP
			kmax = maxf(kmax, absf(k[j]))
			j += 1
		var start := i * STEP
		if absf(rad_to_deg(angle)) >= MIN_ANGLE and start >= from_o and start <= to_o:
			var note := Note.new()
			note.kind = Kind.LEFT if sgn > 0 else Kind.RIGHT
			note.offset = start
			note.length = (j - i) * STEP
			note.angle = absf(rad_to_deg(angle))
			note.radius = 1.0 / kmax
			note.grade = grade_for_radius(note.radius)
			# Sehr enge Kehren mit großem Winkel sind Haarnadeln
			if note.grade <= 1 and note.angle >= 140.0:
				note.grade = 0
			note.long = note.grade > 0 and (note.length >= LONG_CORNER or note.angle >= LONG_ANGLE)
			out.append(note)
		i = j
	return out


static func _vertical(pts: PackedVector3Array, from_o: float, to_o: float) -> Array[Note]:
	var n := pts.size()
	var w := int(VERT_SPAN / STEP)
	var out: Array[Note] = []
	var i := w
	while i < n - w:
		var c := _vcurv(pts, i, w)
		if c > -CREST_CURV and c < DIP_CURV:
			i += 1
			continue
		var crest := c <= -CREST_CURV
		# Abschnitt mit gleicher Art suchen, Scheitel = stärkste Stelle
		var j := i
		var best := i
		var best_c := c
		while j < n - w:
			var cj := _vcurv(pts, j, w)
			if (crest and cj > -CREST_CURV * 0.6) or (not crest and cj < DIP_CURV * 0.6):
				break
			if absf(cj) > absf(best_c):
				best_c = cj
				best = j
			j += 1
		var off := best * STEP
		var last: Note = null
		for o in out:
			if o.kind == (Kind.CREST if crest else Kind.DIP):
				last = o
		if off >= from_o and off <= to_o and (last == null or off - last.offset > 40.0):
			var note := Note.new()
			note.kind = Kind.CREST if crest else Kind.DIP
			note.offset = off
			note.length = (j - i) * STEP
			note.strength = absf(best_c)
			out.append(note)
		i = j + 1
	# Jede Kuppe hat an den Flanken eine schwächere Mulde (und umgekehrt) – nur die stärkere ansagen
	var kept: Array[Note] = []
	for a in out:
		var dominated := false
		for b in out:
			if b.kind != a.kind and absf(b.offset - a.offset) < 40.0 and b.strength > a.strength:
				dominated = true
		if not dominated:
			kept.append(a)
	return kept


## Zweite Ableitung der Höhe nach der Strecke (1/m), über ±w Proben.
static func _vcurv(pts: PackedVector3Array, i: int, w: int) -> float:
	var span := w * STEP
	return (pts[i + w].y - 2.0 * pts[i].y + pts[i - w].y) / (span * span)


## Die nächsten `count` Notes ab Streckenposition `offset` (die laufende Kurve bleibt bis zu ihrer Mitte).
static func upcoming(notes: Array[Note], offset: float, count := 2) -> Array[Note]:
	var out: Array[Note] = []
	for note in notes:
		var keep_until := note.offset + (note.length * 0.5 if note.is_corner() else 0.0)
		if keep_until >= offset:
			out.append(note)
			if out.size() >= count:
				break
	return out
