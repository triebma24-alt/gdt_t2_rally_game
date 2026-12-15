class_name TireSynth
extends RefCounted
## Synthetisches Reifengeräusch (ADR 0011) aus gefiltertem Rauschen:
## lose Untergründe (Schotter, Erde, Sand) knirschen (tiefes Rauschen + Knackser), weiche (Gras,
## Schnee) rascheln (leises, dumpfes Rauschen), Asphalt quietscht (schmalbandiger Ton um 900 Hz).
## Stärke = Rutschen · Tempo, plus leises Abrollen auf losem Grund.

enum Kind { NONE, LOOSE, SOFT, SQUEAL }

var mix_rate := 22050.0
var target_amount := 0.0
var kind := Kind.NONE
var amount := 0.0

var _lp := 0.0
var _lp2 := 0.0
var _hp_prev := 0.0
var _squeal_phase := 0.0
var _rng := RandomNumberGenerator.new()


func _init(rate := 22050.0) -> void:
	mix_rate = rate
	_rng.seed = 11


static func kind_for(surface: String) -> int:
	match surface:
		"schotter", "erde", "sand":
			return Kind.LOOSE
		"gras", "schnee", "tiefschnee":
			return Kind.SOFT
		"asphalt":
			return Kind.SQUEAL
	return Kind.NONE


func render(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	var k := 1.0 - exp(-1.0 / (mix_rate * 0.05))
	var ta := clampf(target_amount, 0.0, 1.0) if kind != Kind.NONE else 0.0
	for i in frames:
		amount += (ta - amount) * k
		if amount < 0.0005:
			out[i] = Vector2.ZERO
			continue
		var n := _rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			Kind.LOOSE:
				_lp += (n - _lp) * 0.35
				var crackle := (_rng.randf_range(-1.0, 1.0) if _rng.randf() < 0.012 * (0.4 + amount) else 0.0)
				v = _lp * 0.9 + crackle * 0.8
			Kind.SOFT:
				_lp += (n - _lp) * 0.12
				_lp2 += (_lp - _lp2) * 0.3
				v = _lp2 * 1.4
			Kind.SQUEAL:
				_squeal_phase = fmod(_squeal_phase + (880.0 + n * 40.0) / mix_rate, 1.0)
				_lp += (n - _lp) * 0.05
				v = sin(TAU * _squeal_phase) * (0.6 + _lp * 2.0) * 0.5
			_:
				v = 0.0
		out[i] = Vector2(v, v) * amount * 0.7
	return out
