class_name GhostData
extends RefCounted
## Aufzeichnung einer Fahrt für den Bestzeit-Geist (ADR 0009).
## Feste Abtastrate (Standard 10 Hz): je Probe Position (x, y, z) + Ausrichtung als Quaternion
## (x, y, z, w) = 7 Floats. Zeitbasis ist die reine Fahrzeit (ohne Strafsekunden); die Wiedergabe
## interpoliert linear (Position) bzw. sphärisch (Ausrichtung).

const VERSION := 1
const STRIDE := 7
## Dateikennung „RGST“ vor den Daten – fremde/beschädigte Dateien werden ohne Lesefehler abgelehnt.
const MAGIC := 0x54534752

var interval := 0.1
## Endzeit des Laufs inkl. Strafzeit (= Bestzeit, zu der dieser Geist gehört).
var time := 0.0
var car_id := ""
var livery := 0
var samples := PackedFloat32Array()


func sample_count() -> int:
	return samples.size() / STRIDE


## Dauer der Aufzeichnung in Fahrzeit-Sekunden.
func duration() -> float:
	return maxf(sample_count() - 1, 0) * interval


func clear() -> void:
	samples.clear()


## Während der Fahrt jeden Physik-Schritt aufrufen; legt fehlende Proben bis `t` an.
func record(t: float, xf: Transform3D) -> void:
	var q := xf.basis.get_rotation_quaternion()
	while sample_count() * interval <= t + 0.0001:
		samples.append_array([xf.origin.x, xf.origin.y, xf.origin.z, q.x, q.y, q.z, q.w])


func _sample(i: int) -> Array:
	var o := i * STRIDE
	return [Vector3(samples[o], samples[o + 1], samples[o + 2]),
		Quaternion(samples[o + 3], samples[o + 4], samples[o + 5], samples[o + 6]).normalized()]


## Interpolierte Lage zur Fahrzeit `t` (vor Beginn = erste, nach Ende = letzte Probe).
func transform_at(t: float) -> Transform3D:
	var n := sample_count()
	if n == 0:
		return Transform3D.IDENTITY
	var f := clampf(t / interval, 0.0, n - 1)
	var i0 := int(f)
	var i1 := mini(i0 + 1, n - 1)
	var a := _sample(i0)
	var b := _sample(i1)
	var w := f - i0
	var q: Quaternion = (a[1] as Quaternion).slerp(b[1], w)
	return Transform3D(Basis(q), (a[0] as Vector3).lerp(b[0], w))


func to_dict() -> Dictionary:
	return {"version": VERSION, "interval": interval, "time": time, "car": car_id,
		"livery": livery, "data": samples}


static func from_dict(d: Variant) -> GhostData:
	if not d is Dictionary or d.get("version", -1) != VERSION:
		return null
	var data = d.get("data")
	var iv = d.get("interval")
	if not data is PackedFloat32Array or data.size() < STRIDE * 2 or data.size() % STRIDE != 0:
		return null
	if not (iv is float and iv > 0.0):
		return null
	var g := GhostData.new()
	g.interval = iv
	g.time = float(d.get("time", 0.0))
	g.car_id = str(d.get("car", ""))
	g.livery = int(d.get("livery", 0))
	g.samples = data
	return g


func save(path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_32(MAGIC)
	f.store_var(to_dict())
	f.close()
	return OK


## Lädt einen Geist; null bei fehlender, beschädigter oder veralteter Datei.
static func load_file(path: String) -> GhostData:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8 or f.get_32() != MAGIC:
		return null
	var d = f.get_var(false)
	f.close()
	return from_dict(d)
