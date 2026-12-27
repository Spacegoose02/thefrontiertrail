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
	# An ox makes do with a blanket and a rope.
	animal.wear("saddle" if horse else "blanket")
	animal.wear("bridle")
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
		var mine := Hand.new("rein_left" if side < 0.0 else "rein_right", woman, sleeve)
		mine.transform = Transform3D(Basis(Vector3.RIGHT, 1.25), hand)
		var elbow := Vector3(side * 0.30, seat + 0.16, 0.02)
		mine.reach(elbow, true)
		kit.of(MeshKit.CLOTH).limb([elbow + Vector3(side * 0.012, -0.02, 0.03), elbow.lerp(Vector3(side * 0.22, seat + 0.58, 0.14), 0.5), Vector3(side * 0.22, seat + 0.58, 0.14)], [0.060, 0.066, 0.075], sleeve, 14)
		rider.add_child(mine)
		var bit := Vector3(side * 0.056, 1.603, -1.433) if horse else Vector3(side * 0.080, 1.020, -1.353)
		# Each rein comes up through the fist and hangs down a little on its way.
		var through := mine.basis * Vector3(0, 0, 0.055)
		var neck := Vector3(side * 0.17, (hand.y + bit.y) * 0.5 - 0.10, (hand.z + bit.z) * 0.5)
		var line: Array[Vector3] = [hand - through * 1.1, hand, hand + through]
		for i in 9:
			var t := (i + 1) / 9.0
			line.append((hand + through).lerp(neck, t).lerp(neck.lerp(bit, t), t))
		var thick: Array[float] = []
		thick.resize(line.size())
		thick.fill(0.0055)
		kit.of(MeshKit.SMOOTH, 0.3).limb(line, thick, Color(0.20, 0.115, 0.065) if horse else Color(0.55, 0.46, 0.32), 5)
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


## How far the slope of the ground has moved the saddle from straight above its feet.
func seat_moved() -> Vector3:
	return (global_basis.y - Vector3.UP) * float(about("seat"))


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
