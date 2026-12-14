class_name CarCatalog
extends RefCounted
## Liste der wählbaren Fahrzeuge. Neues Auto: CarStats-Ressource mit eindeutiger `id` anlegen und
## hier eintragen (feste Liste statt Ordner-Scan, weil Ressourcen im Export umbenannt werden).

const PATHS := [
	"res://data/cars/kompakt.tres",
	"res://data/cars/turbo.tres",
]

static var _cache: Array[CarStats] = []


static func all() -> Array[CarStats]:
	if _cache.is_empty():
		for p in PATHS:
			var s: CarStats = load(p)
			if s:
				_cache.append(s)
	return _cache


static func by_id(id: String) -> CarStats:
	for s in all():
		if s.id == id:
			return s
	return null


static func index_of(id: String) -> int:
	var list := all()
	for i in list.size():
		if list[i].id == id:
			return i
	return -1


static func default_id() -> String:
	return all()[0].id
