class_name CarAudio
extends Node
## Ton des Spielerautos (ADR 0011): Motor (`EngineSynth`, Bus „Motor“) und Reifen (`TireSynth`,
## Bus „Effekte“) werden laufend per AudioStreamGenerator erzeugt; Einmal-Effekte (`Sfx`) für
## Anprall, Landung, Reset, Countdown und Ziel. Alles synthetisch, keine Audiodateien.

const MIX_RATE := 22050.0
const SHIFT_CUT := 0.14   # Gaswegnahme beim Hochschalten (s)

var car: Car
var engine := EngineSynth.new(MIX_RATE)
var tires := TireSynth.new(MIX_RATE)
## Zuletzt gespielte Effekte (für Tests, max. 16).
var played: PackedStringArray = []

var _engine_player: AudioStreamPlayer
var _tire_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _last_gear := 1
var _shift_timer := 0.0


func setup(target: Car) -> void:
	car = target
	name = "Ton"
	AudioSetup.apply()
	_engine_player = _generator_player("MotorTon", AudioSetup.BUS_ENGINE)
	_tire_player = _generator_player("ReifenTon", AudioSetup.BUS_EFFECTS)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.name = "Effekt_%d" % i
		p.bus = AudioSetup.BUS_EFFECTS
		add_child(p)
		_sfx_players.append(p)
	car.impact.connect(_on_impact)
	car.landed.connect(_on_landed)


func _generator_player(node_name: String, bus: String) -> AudioStreamPlayer:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.15
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.stream = gen
	p.bus = bus
	p.autoplay = true  # startet, sobald der Knoten im Szenenbaum ist
	add_child(p)
	return p


## Zieldrehzahl (U/min) aus dem Fahrzustand – Automatik-Gang, Drehzahl im Gang, Gas, Rutschen.
static func engine_rpm(c: Car) -> float:
	var idle := EngineSynth.IDLE_RPM
	var v := absf(c.forward_speed)
	var throttle := c.throttle_input if not c.reversing else c.brake_input
	var r: float
	if c.reversing:
		r = lerpf(1200.0, 4500.0, c.rpm)
	elif v < 2.0:
		r = lerpf(idle, 4200.0, throttle)  # im Stand hochdrehen
	else:
		r = lerpf(1900.0 if c.gear > 1 else 1100.0, 6600.0, c.rpm)
	if c.grounded_wheels == 0:
		r += 900.0 * throttle  # in der Luft dreht der Motor frei hoch
	r += c.slip_amount * throttle * 1500.0  # durchdrehende Räder
	return clampf(r, idle, EngineSynth.MAX_RPM)


## Reifengeräusch-Stärke 0..1: Rutschen der Räder am Boden mal Tempo, dazu leises Abrollen auf losem Grund.
static func tire_amount(c: Car) -> float:
	var v := absf(c.forward_speed)
	if c.grounded_wheels == 0:
		return 0.0
	var skid := 0.0
	for st in c.wheel_states():
		if st.grounded:
			skid += float(st.skid)
	skid /= 4.0
	var roll := 0.0
	if TireSynth.kind_for(c.current_surface) == TireSynth.Kind.LOOSE:
		roll = clampf(v / 25.0, 0.0, 1.0) * 0.12
	return clampf(skid * clampf(v / 6.0, 0.0, 1.0) * 1.3 + roll, 0.0, 1.0)


## Zielwerte für die Synthesizer aus dem Auto ableiten (jedes Bild; für Tests direkt aufrufbar).
func update_targets(delta: float) -> void:
	if car == null:
		return
	if car.gear > _last_gear and not car.reversing:
		_shift_timer = SHIFT_CUT
	_last_gear = car.gear
	_shift_timer = maxf(_shift_timer - delta, 0.0)
	engine.target_rpm = engine_rpm(car)
	var throttle := car.throttle_input if not car.reversing else car.brake_input
	engine.target_load = 0.0 if _shift_timer > 0.0 else throttle
	tires.kind = TireSynth.kind_for(car.current_surface)
	tires.target_amount = tire_amount(car)


func is_shifting() -> bool:
	return _shift_timer > 0.0


func _process(delta: float) -> void:
	update_targets(delta)
	_fill(_engine_player, engine)
	_fill(_tire_player, tires)


func _fill(player: AudioStreamPlayer, synth: RefCounted) -> void:
	if player == null or not player.playing:
		return
	var pb := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var n := pb.get_frames_available()
	if n > 0:
		pb.push_buffer(synth.render(n))


## Einmal-Effekt abspielen (Lautstärke 0..1).
func play(sfx_name: String, volume := 1.0) -> void:
	played.append(sfx_name)
	if played.size() > 16:
		played.remove_at(0)
	if _sfx_players.is_empty():
		return
	var p := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	p.stream = Sfx.stream(sfx_name)
	p.volume_db = linear_to_db(clampf(volume, 0.01, 1.0))
	p.play()


func _on_impact(strength: float, _kind: String) -> void:
	play("aufprall_hart" if strength > 0.4 else "aufprall_weich", 0.45 + 0.55 * strength)


func _on_landed(strength: float) -> void:
	if strength > 0.2:
		play("landung", 0.35 + 0.65 * strength)
