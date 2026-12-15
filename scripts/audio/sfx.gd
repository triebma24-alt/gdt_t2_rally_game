class_name Sfx
extends RefCounted
## Kurze, per Code erzeugte Effektklänge (ADR 0011) als AudioStreamWAV (16 bit, mono, 22 050 Hz),
## einmal berechnet und zwischengespeichert. Keine Fremd-Assets.

const RATE := 22050
const NAMES := ["aufprall_hart", "aufprall_weich", "landung", "reset", "countdown", "los", "ziel", "bestzeit", "hinweis"]

static var _cache := {}


static func stream(sfx_name: String) -> AudioStreamWAV:
	if not _cache.has(sfx_name):
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.stereo = false
		wav.data = _to_pcm(samples(sfx_name))
		_cache[sfx_name] = wav
	return _cache[sfx_name]


## Rohdaten -1..1 (für Tests und zum Umwandeln).
static func samples(sfx_name: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sfx_name)
	match sfx_name:
		"aufprall_hart":
			return _thud(0.45, 70.0, 0.9, rng)
		"aufprall_weich":
			return _thud(0.3, 110.0, 0.45, rng)
		"landung":
			return _thud(0.35, 55.0, 0.6, rng, 0.6)
		"reset":
			return _sweep(0.45, 300.0, 1100.0, 0.5)
		"countdown":
			return _tone([660.0], 0.16, 0.45)
		"los":
			return _tone([990.0], 0.38, 0.5)
		"ziel":
			return _chord([[523.3, 0.0], [659.3, 0.12], [784.0, 0.24]], 0.9, 0.42)
		"bestzeit":
			return _chord([[523.3, 0.0], [659.3, 0.1], [784.0, 0.2], [1046.5, 0.3]], 1.1, 0.42)
		"hinweis":  # Signal vom Handy-Beifahrer (ADR 0014): kurzer Doppelton
			return _chord([[880.0, 0.0], [1318.5, 0.09]], 0.4, 0.4)
	return PackedFloat32Array()


static func _thud(dur: float, freq: float, vol: float, rng: RandomNumberGenerator, noise := 1.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := freq * (1.0 + 1.5 * exp(-t * 30.0))  # kurzer Anschlag, dann tiefer Nachklang
		ph += f / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
		var env := exp(-t * 14.0)
		var burst := exp(-t * 60.0) * noise
		out[i] = clampf((sin(TAU * ph) * env * 0.9 + lp * burst * 1.4) * vol, -1.0, 1.0)
	return out


static func _sweep(dur: float, f0: float, f1: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		ph += lerpf(f0, f1, t * t) / RATE
		var env := sin(PI * t)
		out[i] = (sin(TAU * ph) * 0.7 + sin(TAU * ph * 2.0) * 0.2) * env * vol
	return out


static func _tone(freqs: Array, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := minf(t / 0.008, 1.0) * exp(-t * 5.0) * minf((dur - t) / 0.03, 1.0)
		var s := 0.0
		for f in freqs:
			s += sin(TAU * f * t) + 0.25 * sin(TAU * f * 2.0 * t)
		out[i] = s / freqs.size() * env * vol
	return out


## Mehrere Töne nacheinander einsetzend (Arpeggio), jeweils mit Abklingen.
static func _chord(notes: Array, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for nt in notes:
			var dt: float = t - nt[1]
			if dt >= 0.0:
				var env := minf(dt / 0.01, 1.0) * exp(-dt * 3.5)
				s += (sin(TAU * nt[0] * dt) + 0.3 * sin(TAU * nt[0] * 2.0 * dt)) * env
		out[i] = s / 2.2 * vol * minf((dur - t) / 0.05, 1.0)
	return out


static func _to_pcm(data: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32767.0))
	return bytes
