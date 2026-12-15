class_name QrCode
extends RefCounted
## QR-Code-Erzeuger per Code (ADR 0014), ohne Bibliothek: Byte-Modus, Fehlerkorrektur M,
## Versionen 1–6 (bis 106 Bytes – reicht für „http://192.168.x.y:port/?t=token“).
## Ablauf nach ISO/IEC 18004: Bitstrom -> Blöcke + Reed-Solomon -> Funktionsmuster -> Daten im
## Zickzack -> beste von 8 Masken (Strafpunkte) -> Formatinformation.

## Je Version: [Codewörter gesamt, Fehlerkorrektur-Codewörter je Block, Blöcke] für Stufe M.
const VERSIONS_M := {
	1: [26, 10, 1], 2: [44, 16, 1], 3: [70, 26, 1], 4: [100, 18, 2], 5: [134, 24, 2], 6: [172, 16, 4],
}
## Mittelpunkte der Ausrichtungsmuster je Version.
const ALIGN := {1: [], 2: [6, 18], 3: [6, 22], 4: [6, 26], 5: [6, 30], 6: [6, 34]}
## Formatbits der Fehlerkorrekturstufe M.
const ECL_M := 0

var version := 0
var size := 0
var mask := -1
var _mod: Array[PackedByteArray] = []   # 1 = dunkel
var _fn: Array[PackedByteArray] = []    # 1 = Funktionsmodul (nicht maskieren)

static var _exp := PackedByteArray()
static var _log := PackedByteArray()


## Erzeugt den Code für `text` (UTF-8). Gibt null zurück, wenn der Text zu lang ist.
static func encode(text: String) -> QrCode:
	var data := text.to_utf8_buffer()
	for v in range(1, 7):
		var cap := data_codewords(v)
		# Modus (4) + Länge (8) + Daten
		if 12 + data.size() * 8 <= cap * 8:
			var q := QrCode.new()
			q._build(v, data)
			return q
	return null


static func data_codewords(v: int) -> int:
	var t: Array = VERSIONS_M[v]
	return t[0] - t[1] * t[2]


func is_dark(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < size and y < size and _mod[y][x] == 1


## Bild mit Ruhezone (4 Module), `scale` Pixel je Modul.
func to_image(scale := 8, quiet := 4) -> Image:
	var px := (size + quiet * 2) * scale
	var img := Image.create(px, px, false, Image.FORMAT_L8)
	img.fill(Color.WHITE)
	for y in size:
		for x in size:
			if _mod[y][x] == 1:
				img.fill_rect(Rect2i((x + quiet) * scale, (y + quiet) * scale, scale, scale), Color.BLACK)
	return img


## Formatinformation (15 Bit) für Stufe/Maske – für Tests öffentlich.
static func format_bits(ecl: int, msk: int) -> int:
	var d := (ecl << 3) | msk
	var rem := d
	for i in 10:
		rem = (rem << 1) ^ ((rem >> 9) * 0x537)
	return ((d << 10) | (rem & 0x3FF)) ^ 0x5412


## Reed-Solomon-Fehlerkorrektur (GF(256), Polynom 0x11D) – für Tests öffentlich.
static func rs_ecc(data: PackedByteArray, degree: int) -> PackedByteArray:
	_init_gf()
	# Generatorpolynom (x - a^0)(x - a^1)…, Koeffizienten ohne führende 1, höchster Grad zuerst
	var gen := PackedByteArray()
	gen.resize(degree)
	gen.fill(0)
	gen[degree - 1] = 1
	var root := 1
	for i in degree:
		for j in degree:
			gen[j] = _mul(gen[j], root)
			if j + 1 < degree:
				gen[j] ^= gen[j + 1]
		root = _mul(root, 2)
	var rem := PackedByteArray()
	rem.resize(degree)
	rem.fill(0)
	for b in data:
		var factor := b ^ rem[0]
		for j in degree - 1:
			rem[j] = rem[j + 1]
		rem[degree - 1] = 0
		for j in degree:
			rem[j] ^= _mul(gen[j], factor)
	return rem


static func _init_gf() -> void:
	if not _exp.is_empty():
		return
	_exp.resize(512)
	_log.resize(256)
	var x := 1
	for i in 255:
		_exp[i] = x
		_log[x] = i
		x <<= 1
		if x & 0x100:
			x ^= 0x11D
	for i in range(255, 512):
		_exp[i] = _exp[i - 255]


static func _mul(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	return _exp[_log[a] + _log[b]]


# ---------------------------------------------------------------- Aufbau

func _build(v: int, data: PackedByteArray) -> void:
	version = v
	size = 17 + 4 * v
	_mod.clear()
	_fn.clear()
	for y in size:
		var row := PackedByteArray()
		row.resize(size)
		row.fill(0)
		_mod.append(row)
		_fn.append(row.duplicate())
	_draw_function_patterns()
	var codewords := _add_ecc(_data_codewords(data))
	_draw_codewords(codewords)
	# beste Maske nach Strafpunkten
	var best := -1
	var best_pen := 1 << 30
	for m in 8:
		_apply_mask(m)
		_draw_format(m)
		var pen := penalty()
		if pen < best_pen:
			best_pen = pen
			best = m
		_apply_mask(m)  # XOR macht die Maske rückgängig
	mask = best
	_apply_mask(best)
	_draw_format(best)


func _set_fn(x: int, y: int, dark: bool) -> void:
	_mod[y][x] = 1 if dark else 0
	_fn[y][x] = 1


func _draw_function_patterns() -> void:
	for i in size:
		_set_fn(6, i, i % 2 == 0)
		_set_fn(i, 6, i % 2 == 0)
	_draw_finder(3, 3)
	_draw_finder(size - 4, 3)
	_draw_finder(3, size - 4)
	var pos: Array = ALIGN[version]
	for i in pos.size():
		for j in pos.size():
			var corner := (i == 0 and j == 0) or (i == 0 and j == pos.size() - 1) or (i == pos.size() - 1 and j == 0)
			if not corner:
				_draw_alignment(pos[i], pos[j])
	_draw_format(0)  # reserviert die Formatbereiche (Werte werden später gesetzt)


func _draw_finder(cx: int, cy: int) -> void:
	for dy in range(-4, 5):
		for dx in range(-4, 5):
			var x := cx + dx
			var y := cy + dy
			if x < 0 or y < 0 or x >= size or y >= size:
				continue
			var d := maxi(absi(dx), absi(dy))
			_set_fn(x, y, d != 2 and d != 4)


func _draw_alignment(cx: int, cy: int) -> void:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			_set_fn(cx + dx, cy + dy, maxi(absi(dx), absi(dy)) != 1)


func _draw_format(m: int) -> void:
	var bits := format_bits(ECL_M, m)
	var bit := func(i: int) -> bool: return (bits >> i) & 1 == 1
	# erste Kopie um den Finder oben links
	for i in 6:
		_set_fn(8, i, bit.call(i))
	_set_fn(8, 7, bit.call(6))
	_set_fn(8, 8, bit.call(7))
	_set_fn(7, 8, bit.call(8))
	for i in range(9, 15):
		_set_fn(14 - i, 8, bit.call(i))
	# zweite Kopie unten links / oben rechts
	for i in 8:
		_set_fn(size - 1 - i, 8, bit.call(i))
	for i in range(8, 15):
		_set_fn(8, size - 15 + i, bit.call(i))
	_set_fn(8, size - 8, true)  # immer dunkles Modul


func _data_codewords(data: PackedByteArray) -> PackedByteArray:
	var cap := data_codewords(version)
	var bits: Array[int] = []
	var put := func(val: int, n: int) -> void:
		for i in range(n - 1, -1, -1):
			bits.append((val >> i) & 1)
	put.call(0b0100, 4)
	put.call(data.size(), 8)
	for b in data:
		put.call(b, 8)
	put.call(0, mini(4, cap * 8 - bits.size()))
	while bits.size() % 8 != 0:
		bits.append(0)
	var out := PackedByteArray()
	for i in range(0, bits.size(), 8):
		var b := 0
		for k in 8:
			b = (b << 1) | bits[i + k]
		out.append(b)
	var pad := [0xEC, 0x11]
	var p := 0
	while out.size() < cap:
		out.append(pad[p % 2])
		p += 1
	return out


func _add_ecc(data: PackedByteArray) -> PackedByteArray:
	var t: Array = VERSIONS_M[version]
	var ec_len: int = t[1]
	var blocks: int = t[2]
	var per := data.size() / blocks  # Versionen 1–6 (M): alle Blöcke gleich lang
	var dblocks: Array[PackedByteArray] = []
	var eblocks: Array[PackedByteArray] = []
	for b in blocks:
		var d := data.slice(b * per, (b + 1) * per)
		dblocks.append(d)
		eblocks.append(rs_ecc(d, ec_len))
	var out := PackedByteArray()
	for i in per:
		for b in blocks:
			out.append(dblocks[b][i])
	for i in ec_len:
		for b in blocks:
			out.append(eblocks[b][i])
	return out


func _draw_codewords(cw: PackedByteArray) -> void:
	var i := 0
	var total := cw.size() * 8
	var right := size - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in size:
			for j in 2:
				var x := right - j
				var upward := ((right + 1) & 2) == 0
				var y := size - 1 - vert if upward else vert
				if _fn[y][x] == 0 and i < total:
					_mod[y][x] = (cw[i >> 3] >> (7 - (i & 7))) & 1
					i += 1
		right -= 2


func _apply_mask(m: int) -> void:
	for y in size:
		for x in size:
			if _fn[y][x] == 1:
				continue
			var inv := false
			match m:
				0: inv = (x + y) % 2 == 0
				1: inv = y % 2 == 0
				2: inv = x % 3 == 0
				3: inv = (x + y) % 3 == 0
				4: inv = (x / 3 + y / 2) % 2 == 0
				5: inv = x * y % 2 + x * y % 3 == 0
				6: inv = (x * y % 2 + x * y % 3) % 2 == 0
				7: inv = ((x + y) % 2 + x * y % 3) % 2 == 0
			if inv:
				_mod[y][x] ^= 1


## Strafpunkte nach ISO (Läufe, 2×2-Blöcke, Finder-ähnliche Muster, Hell/Dunkel-Verhältnis).
func penalty() -> int:
	var pen := 0
	var dark := 0
	for pass_ in 2:
		for a in size:
			var run := 1
			var line := PackedByteArray()
			line.resize(size)
			for b in size:
				line[b] = _mod[a][b] if pass_ == 0 else _mod[b][a]
			for b in range(1, size):
				if line[b] == line[b - 1]:
					run += 1
				else:
					if run >= 5:
						pen += 3 + run - 5
					run = 1
			if run >= 5:
				pen += 3 + run - 5
			# 1:1:3:1:1 mit 4 hellen Modulen davor oder danach
			for b in range(0, size - 6):
				if line[b] == 1 and line[b + 1] == 0 and line[b + 2] == 1 and line[b + 3] == 1 \
						and line[b + 4] == 1 and line[b + 5] == 0 and line[b + 6] == 1:
					if _light(line, b - 4, b - 1) or _light(line, b + 7, b + 10):
						pen += 40
	for y in size - 1:
		for x in size - 1:
			var c := _mod[y][x]
			if c == _mod[y][x + 1] and c == _mod[y + 1][x] and c == _mod[y + 1][x + 1]:
				pen += 3
	for y in size:
		for x in size:
			dark += _mod[y][x]
	var total := size * size
	var k := int(ceil(absf(dark * 20.0 - total * 10.0) / total)) - 1
	pen += maxi(k, 0) * 10
	return pen


## Alle Module in [from, to] hell (außerhalb des Codes zählt als hell).
static func _light(line: PackedByteArray, from: int, to: int) -> bool:
	for i in range(from, to + 1):
		if i >= 0 and i < line.size() and line[i] == 1:
			return false
	return true
