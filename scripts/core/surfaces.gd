class_name Surfaces
extends RefCounted
## Untergründe (ADR 0004): Kollisionskörper tragen das Metadatum `surface` mit einem dieser Namen.

const DATA := {
	"asphalt": {"grip": 1.25, "rolling": 0.012, "name": "Asphalt", "dust": Color(0.4, 0.4, 0.4, 0.0)},
	"schotter": {"grip": 0.95, "rolling": 0.025, "name": "Schotter", "dust": Color(0.62, 0.52, 0.40, 0.7)},
	"erde": {"grip": 0.90, "rolling": 0.030, "name": "Erde", "dust": Color(0.45, 0.33, 0.22, 0.6)},
	"gras": {"grip": 0.70, "rolling": 0.045, "name": "Gras", "dust": Color(0.30, 0.38, 0.18, 0.3)},
	"sand": {"grip": 0.75, "rolling": 0.070, "name": "Sand", "dust": Color(0.85, 0.72, 0.50, 0.8)},
	"schnee": {"grip": 0.60, "rolling": 0.035, "name": "Schnee", "dust": Color(0.95, 0.97, 1.0, 0.8)},
	# neben der Schneepiste (ADR 0013): weniger Halt, bremst stark, stäubt kräftig
	"tiefschnee": {"grip": 0.50, "rolling": 0.085, "name": "Tiefschnee", "dust": Color(0.97, 0.98, 1.0, 0.9)},
}
const DEFAULT := "erde"


static func of_collider(collider: Object) -> String:
	if collider and collider.has_meta("surface"):
		var s: String = collider.get_meta("surface")
		if DATA.has(s):
			return s
	return DEFAULT


static func grip(surface: String) -> float:
	return DATA.get(surface, DATA[DEFAULT])["grip"]


static func rolling(surface: String) -> float:
	return DATA.get(surface, DATA[DEFAULT])["rolling"]
