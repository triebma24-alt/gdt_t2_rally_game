class_name EngineSynth
extends RefCounted
## Synthetischer Motorklang (ADR 0011): Zündfrequenz eines Vierzylinders (Drehzahl/60·2) mit
## Obertönen; Last (Gas) betont die oberen Obertöne und hebt die Lautstärke, dazu ein leises
## Ansaugrauschen. Drehzahl und Last werden je Abtastwert geglättet (keine Sprünge/Knackser).

const IDLE_RPM := 900.0
const MAX_RPM := 7200.0
## Relative Lautstärke der Obertöne 1..6 ohne / mit Last.
const HARM_IDLE := [1.0, 0.55, 0.32, 0.18, 0.10, 0.06]
const HARM_LOAD := [1.0, 0.75, 0.60, 0.45, 0.32, 0.22]

var mix_rate := 22050.0
## Zielwerte (von außen gesetzt)
var target_rpm := IDLE_RPM
var target_load := 0.0
## Geglättete Werte
var rpm := IDLE_RPM
var cur_load := 0.0

var _phase := 0.0
var _sub_phase := 0.0
var _noise_lp := 0.0
var _rng := RandomNumberGenerator.new()


func _init(rate := 22050.0) -> void:
	mix_rate = rate
	_rng.seed = 7


## Zündfrequenz (Hz) zur Drehzahl.
static func firing_hz(at_rpm: float) -> float:
	return at_rpm / 60.0 * 2.0


func render(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	var k_rpm := 1.0 - exp(-1.0 / (mix_rate * 0.06))   # ~60 ms Trägheit
	var k_load := 1.0 - exp(-1.0 / (mix_rate * 0.03))
	var tr := clampf(target_rpm, IDLE_RPM * 0.8, MAX_RPM)
	var tl := clampf(target_load, 0.0, 1.0)
	for i in frames:
		rpm += (tr - rpm) * k_rpm
		cur_load += (tl - cur_load) * k_load
		var f := firing_hz(rpm)
		_phase = fmod(_phase + f / mix_rate, 1.0)
		_sub_phase = fmod(_sub_phase + f * 0.5 / mix_rate, 1.0)
		var s := 0.0
		for h in 6:
			var a := lerpf(HARM_IDLE[h], HARM_LOAD[h], cur_load)
			s += sin(TAU * _phase * (h + 1)) * a
		s *= 0.28
		s += sin(TAU * _sub_phase) * 0.22  # unruhiges Brummeln (halbe Ordnung)
		_noise_lp += (_rng.randf_range(-1.0, 1.0) - _noise_lp) * 0.25
		s += _noise_lp * (0.05 + 0.18 * cur_load)
		var r := (rpm - IDLE_RPM) / (MAX_RPM - IDLE_RPM)
		var amp := 0.32 + 0.38 * cur_load + 0.2 * r
		var v := tanh(s * amp * 1.6) * 0.8  # weiches Begrenzen
		out[i] = Vector2(v, v)
	return out
