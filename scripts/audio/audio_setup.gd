class_name AudioSetup
extends RefCounted
## Audio-Busse (ADR 0011): „Motor“ und „Effekte“ senden in „Master“; Lautstärken aus `Settings`
## (0..1, 0 = stumm). Busse werden zur Laufzeit angelegt (keine Bus-Layout-Datei nötig).

const BUS_ENGINE := "Motor"
const BUS_EFFECTS := "Effekte"


static func ensure_buses() -> void:
	for bus in [BUS_ENGINE, BUS_EFFECTS]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, "Master")


## Lautstärken aus den Einstellungen auf die Busse übertragen.
static func apply() -> void:
	ensure_buses()
	_set_bus("Master", Settings.volume_master)
	_set_bus(BUS_ENGINE, Settings.volume_engine)
	_set_bus(BUS_EFFECTS, Settings.volume_effects)


static func _set_bus(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


## Aktuelle Bus-Lautstärke (linear) – für Tests.
static func bus_linear(bus: String) -> float:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0 or AudioServer.is_bus_mute(idx):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(idx))
