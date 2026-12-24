class_name Steed
extends Node3D
## An animal with a rider's gear on: your saddle horse, or one of your own team.
## While you ride, [Player] moves it. The rest of the time it stands and waits.

## A foot came down: how hard, from 0 to 1.
signal stepped(loud: float)

## Paces in meters a second, how fast it turns, how high it jumps, how high you
## sit, and how many seconds it can keep up its fastest pace.
const KINDS := {
	"saddle_horse": {"name": "horse", "walk": 1.8, "trot": 4.0, "run": 8.6, "turn": 2.7, "jump": 5.7, "seat": 1.63, "lasts": 55.0},
	"horses": {"name": "horse", "walk": 1.7, "trot": 3.6, "run": 6.6, "turn": 2.2, "jump": 4.8, "seat": 1.60, "lasts": 40.0},
	"oxen": {"name": "ox", "walk": 1.3, "trot": 2.5, "run": 3.9, "turn": 1.6, "jump": 0.0, "seat": 1.52, "lasts": 25.0},
}
## Water this deep stops you when you ride.
const WADES := 1.35

var kind: String
## The breath it has left for running, from 0 to 1.
var wind := 1.0
## True after it has run itself out, until it has some breath again.
var blown := false
var heading := 0.0
var speed := 0.0
## Shown only while you are on its back.
var rider := Node3D.new()

var _land: Land
var _legs: Array = []
var _stride := 0.0
var _beat := 0
var _tilt := 0.0
var _box := StaticBody3D.new()
var _body := Node3D.new()


func _init(what: String, land: Land, woman := false) -> void:
	kind = what
	name = "Steed"
	_land = land
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_body)
	var horse := kind != "oxen"
	var animal := Wagon.beast(horse, 1 if kind == "saddle_horse" else 0)
	_legs = animal.get_meta("legs")
	_body.add_child(animal)
	_body.add_child(_tack(horse))
	_make_rider(woman)
	rider.visible = false
	_body.add_child(rider)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 1.7, 2.3)
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position.y = 0.9
	_box.add_child(holder)
	add_child(_box)


func about(what: String) -> Variant:
	return KINDS[kind][what]


## A saddle, a bridle and reins. An ox makes do with a blanket and a rope.
func _tack(horse: bool) -> Node3D:
	var kit := MeshKit.new()
	var leather := Color(0.20, 0.115, 0.065)
	var top := 1.22 + 0.33 if horse else 1.08 + 0.37
	kit.of(MeshKit.CLOTH).ball(Vector3(0.345, 0.27, 0.40), Vector3(0, top - 0.235, 0.05), Color(0.33, 0.13, 0.11) if horse else Color(0.42, 0.37, 0.27))
	if horse:
		kit.of(MeshKit.SMOOTH, 0.3)
		kit.ball(Vector3(0.21, 0.075, 0.27), Vector3(0, top + 0.03, 0.05), leather)
		# The rise in front, and the back of the seat.
		kit.limb([Vector3(-0.12, top + 0.03, -0.17), Vector3(0, top + 0.14, -0.21), Vector3(0.12, top + 0.03, -0.17)], [0.035, 0.032, 0.035], leather, 8)
		kit.limb([Vector3(-0.16, top + 0.04, 0.27), Vector3(0, top + 0.13, 0.33), Vector3(0.16, top + 0.04, 0.27)], [0.03, 0.035, 0.03], leather, 8)
		for side: float in [-1.0, 1.0]:
			kit.limb([Vector3(side * 0.20, top - 0.02, 0.0), Vector3(side * 0.345, top - 0.36, -0.03), Vector3(side * 0.355, top - 0.74, -0.04)], [0.028, 0.014, 0.014], leather, 6)
			kit.of(MeshKit.SMOOTH, 0.6).box(Vector3(0.09, 0.02, 0.13), Vector3(side * 0.36, top - 0.80, -0.04), Color(0.2, 0.19, 0.18))
			kit.of(MeshKit.SMOOTH, 0.3)
		# The bridle: a band over the nose, one behind the ears, and the cheeks.
		var up := Vector3.UP * 1.22
		kit.limb([up + Vector3(-0.075, 0.68, -1.42), up + Vector3(0, 0.80, -1.44), up + Vector3(0.075, 0.68, -1.42)], [0.012, 0.012, 0.012], leather, 5)
		kit.limb([up + Vector3(-0.085, 0.88, -1.17), up + Vector3(0, 1.0, -1.15), up + Vector3(0.085, 0.88, -1.17)], [0.012, 0.012, 0.012], leather, 5)
		for side: float in [-1.0, 1.0]:
			kit.limb([up + Vector3(side * 0.088, 0.90, -1.17), up + Vector3(side * 0.085, 0.70, -1.40), up + Vector3(side * 0.066, 0.53, -1.55)], [0.010, 0.010, 0.010], leather, 5)
	return kit.node()


## All you can see of yourself from up here: your knees, your hands and the reins.
func _make_rider(woman: bool) -> void:
	var horse := kind != "oxen"
	var seat := float(about("seat"))
	var cloth := Color(0.24, 0.20, 0.22) if woman else Color(0.27, 0.23, 0.17)
	var sleeve := Color(0.36, 0.30, 0.33) if woman else Color(0.45, 0.40, 0.31)
	var kit := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		var wide := 1.35 if woman else 1.0
		kit.of(MeshKit.CLOTH).limb([Vector3(side * 0.11, seat + 0.07, 0.12), Vector3(side * 0.30, seat + 0.02, -0.16), Vector3(side * 0.385, seat - 0.12, -0.30)],
			[0.105 * wide, 0.095 * wide, 0.075 * wide], cloth, 12)
		kit.limb([Vector3(side * 0.385, seat - 0.11, -0.30), Vector3(side * 0.40, seat - 0.45, -0.16), Vector3(side * 0.39, seat - 0.66, -0.10)],
			[0.075 * wide, 0.062 * wide, 0.052 * wide], cloth, 12)
		kit.of(MeshKit.SMOOTH, 0.2).ball(Vector3(0.048, 0.05, 0.14), Vector3(side * 0.385, seat - 0.74, -0.14), People.LEATHER)
		var hand := Vector3(side * 0.075, seat + 0.27, -0.40)
		kit.of(MeshKit.CLOTH).limb([Vector3(side * 0.27, seat + 0.40, -0.02), Vector3(side * 0.20, seat + 0.29, -0.20), hand + Vector3(side * 0.02, 0, 0.055)], [0.058, 0.050, 0.040], sleeve, 10)
		kit.of(MeshKit.SMOOTH).ball(Vector3(0.036, 0.045, 0.048), hand, People.SKIN)
		for finger in 4:
			kit.ball(Vector3(0.016, 0.012, 0.022), hand + Vector3(-side * 0.012, 0.028 - 0.019 * finger, -0.036), People.SKIN.darkened(0.04 * (finger % 2)))
		var bit := Vector3(side * 0.066, 1.22 + 0.53, -1.55) if horse else Vector3(side * 0.12, 1.08 + 0.20, -1.36)
		var neck := Vector3(side * 0.15, (hand.y + bit.y) * 0.5 - 0.02, (hand.z + bit.z) * 0.5)
		kit.of(MeshKit.SMOOTH, 0.3).limb([hand, neck, bit], [0.007, 0.007, 0.007], Color(0.20, 0.115, 0.065) if horse else Color(0.55, 0.46, 0.32), 5)
	rider.add_child(kit.node())


## Puts it somewhere and lets it stand there.
func park(at: Vector3, facing: float) -> void:
	heading = facing
	speed = 0.0
	rider.visible = false
	_box.process_mode = Node.PROCESS_MODE_INHERIT
	place(_land.on_ground(at.x, at.z), 1000.0)


func take_rider() -> void:
	rider.visible = true
	# You stand where its box is, so the box has to go while you ride.
	_box.process_mode = Node.PROCESS_MODE_DISABLED


## Stands or moves at a spot, tilted with the ground under it.
func place(at: Vector3, delta: float) -> void:
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var rise := _land.surface(at.x + ahead.x * 0.8, at.z + ahead.z * 0.8) - _land.surface(at.x - ahead.x * 0.8, at.z - ahead.z * 0.8)
	_tilt = lerpf(_tilt, clampf(atan2(rise, 1.6), -0.5, 0.5), 1.0 - exp(-8.0 * delta))
	global_transform = Transform3D(Basis.from_euler(Vector3(_tilt, heading, 0.0)), at)


## Uses up breath and wins it back.
func breathe(running: bool, delta: float) -> void:
	wind = clampf(wind + (-delta / float(about("lasts")) if running else delta / (45.0 if speed > float(about("walk")) + 0.5 else 18.0)), 0.0, 1.0)
	if wind <= 0.0:
		blown = true
	elif wind > 0.35:
		blown = false


## Swings the legs for the ground just covered. Returns how far the back rises.
func step(delta: float) -> float:
	var running := speed > float(about("trot")) + 0.8
	var trotting := speed > float(about("walk")) + 0.5
	# Longer strides as it goes faster.
	var long := 3.4 if running else (2.1 if trotting else 1.55)
	_stride += speed * delta / long * TAU
	var reach := (0.62 if running else (0.46 if trotting else 0.34)) * clampf(speed / 0.8, 0.0, 1.0)
	for i in _legs.size():
		var beat := 0.0
		if running:
			# The hind pair strikes, then the front pair, each a little apart.
			beat = PI * (0.0 if i < 2 else 0.85) + (0.45 if i % 2 == 0 else 0.0)
		elif trotting:
			beat = PI if i in [0, 3] else 0.0
		else:
			beat = [0.0, PI, PI * 1.5, PI * 0.5][i]
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, sin(_stride + beat) * reach, 1.0 - exp(-16.0 * delta))
	var beats := 3 if running else (2 if trotting else 4)
	var now := int(_stride / TAU * beats)
	if now != _beat:
		_beat = now
		if speed > 0.4:
			stepped.emit(clampf(0.16 + speed * 0.055, 0.0, 0.62))
	_body.rotation.x = sin(_stride) * (0.045 if running else 0.0)
	return sin(_stride * (1.0 if running else 2.0)) * (0.075 if running else (0.035 if trotting else 0.014)) * clampf(speed, 0.0, 1.0)
