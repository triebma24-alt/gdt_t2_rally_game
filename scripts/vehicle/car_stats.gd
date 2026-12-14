class_name CarStats
extends Resource
## Fahrzeugdaten (ADR 0004): Autos unterscheiden sich nur über diese Werte + Modell.

## Kennung zum Speichern der Auswahl (siehe CarCatalog / Settings).
@export var id := ""
@export var display_name := "Auto"
@export_multiline var description := ""
@export_file("*.glb") var model_path := ""
@export var liveries: Array[CarLivery] = []

@export_group("Bewertung (Auswahlmenü, 1–5)")
@export_range(1, 5) var rating_speed := 3
@export_range(1, 5) var rating_acceleration := 3
@export_range(1, 5) var rating_handling := 3
@export_range(1, 5) var rating_drift := 3

@export_group("Masse & Karosserie")
@export var mass := 1100.0
## Schwerpunkt relativ zum Fahrzeugursprung (tiefer = stabiler).
@export var center_of_mass := Vector3(0, -0.25, 0)
@export var body_size := Vector3(1.7, 0.6, 3.8)
@export var body_offset := Vector3(0, 0.08, 0)

@export_group("Räder & Federung")
@export var wheel_radius := 0.33
## Radmitten im Ruhezustand des Modells (VL, VR, HL, HR); y = Aufhängungspunkt.
@export var wheel_front_z := -1.22
@export var wheel_rear_z := 1.22
@export var wheel_half_track := 0.74
@export var wheel_mount_y := 0.0
@export var suspension_rest := 0.36
@export var spring_strength := 20000.0
@export var spring_damping := 2200.0

@export_group("Antrieb")
## 0 = Frontantrieb, 1 = Heckantrieb, 2 = Allrad
@export_enum("Front", "Heck", "Allrad") var drive := 0
@export var engine_force := 5200.0
@export var top_speed_kmh := 165.0
@export var reverse_speed_kmh := 30.0
@export var brake_force := 9000.0
@export var gear_count := 5

@export_group("Lenkung & Grip")
@export var max_steer_deg := 32.0
@export var high_speed_steer_deg := 9.0
@export var steer_speed := 3.2
@export var grip_front := 1.10
@export var grip_rear := 1.00
## Wie schnell seitliches Rutschen abgebaut wird (1/s, „Bissigkeit“ der Reifen).
@export var lateral_stiffness := 9.0
@export var handbrake_rear_grip := 0.32
@export var downforce := 1.6
@export var air_drag := 0.42


const DRIVE_NAMES := ["Frontantrieb", "Heckantrieb", "Allrad"]


func drive_name() -> String:
	return DRIVE_NAMES[clampi(drive, 0, DRIVE_NAMES.size() - 1)]
