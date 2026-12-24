class_name Animal
extends Node3D
## One wild animal: how it looks, how it grazes, and how it notices you. They
## face along negative z.

signal fell(which: Animal)

enum Mood { GRAZING, WALKING, ALERT, RUNNING, DOWN }

const KINDS := {
	"deer": {"name": "deer", "speed": 9.5, "walk": 0.9, "sharp": 1.0, "tall": 0.95, "thick": 0.25, "long": 0.55},
	"turkey": {"name": "turkey", "speed": 6.0, "walk": 0.6, "sharp": 1.1, "tall": 0.42, "thick": 0.21, "long": 0.2},
	"rabbit": {"name": "rabbit", "speed": 7.5, "walk": 0.8, "sharp": 0.6, "tall": 0.13, "thick": 0.12, "long": 0.12},
}

var kind := "deer"
var buck := false
var mood := Mood.GRAZING
## From 0 for easy to 1 for gone.
var wary := 0.0
var land: Land
## Hit, but still on its feet for a few seconds.
var bleeding := 0.0

var _time := 0.0
var _until := 0.0
var _turn_to := 0.0
var _phase := 0.0
var _dodge := 0.0
var _body := Node3D.new()
var _neck := Node3D.new()
var _legs: Array[Node3D] = []
var _tail := Node3D.new()
var _luck := RandomNumberGenerator.new()


func _init(what: String, where: Land, land_luck: int) -> void:
	kind = what
	land = where
	_luck.seed = land_luck
	buck = kind == "deer" and _luck.randf() < 0.45
	add_child(_body)
	match kind:
		"deer":
			_make_deer()
		"turkey":
			_make_turkey()
		_:
			_make_rabbit()
	rotation.y = _luck.randf() * TAU
	_turn_to = rotation.y
	_until = _luck.randf_range(2.0, 9.0)
	_time = _luck.randf() * 20.0


## Lets it live for a moment. [param noise] is how loud you are, 0 when still
## and 1 at a run, and [param deaf] is how much the weather covers.
func live(delta: float, you: Vector3, noise: float, deaf: float) -> void:
	if mood == Mood.DOWN:
		return
	_time += delta
	var to := you - global_position
	to.y = 0.0
	var away := to.length()
	if mood != Mood.RUNNING:
		var reach := (13.0 + 44.0 * noise) * float(KINDS[kind]["sharp"]) * (1.0 - 0.45 * deaf)
		if to.normalized().dot(-global_basis.z) < -0.3:
			reach *= 0.6
		if away < reach:
			wary += delta * (0.25 + 1.4 * (1.0 - away / reach))
		else:
			wary = maxf(wary - delta * 0.12, 0.0)
		if wary >= 1.0:
			scare(you)
		elif wary > 0.35 and mood != Mood.ALERT:
			mood = Mood.ALERT
			_turn_to = atan2(-to.x, -to.z)
		elif wary < 0.2 and mood == Mood.ALERT:
			mood = Mood.GRAZING
			_until = 4.0
	_until -= delta
	var speed := 0.0
	match mood:
		Mood.GRAZING:
			if _until <= 0.0:
				mood = Mood.WALKING
				_until = _luck.randf_range(2.0, 6.0)
				_turn_to = rotation.y + _luck.randf_range(-1.4, 1.4)
		Mood.WALKING:
			speed = KINDS[kind]["walk"]
			if _until <= 0.0:
				mood = Mood.GRAZING
				_until = _luck.randf_range(4.0, 14.0)
		Mood.RUNNING:
			speed = float(KINDS[kind]["speed"]) * (0.6 if bleeding > 0.0 else 1.0)
			_dodge -= delta
			if _dodge <= 0.0:
				_dodge = _luck.randf_range(0.5, 1.2)
				if away < 90.0:
					_turn_to = atan2(to.x, to.z) + _luck.randf_range(-0.55, 0.55)
				_look_ahead()
			if bleeding > 0.0:
				bleeding -= delta
				if bleeding <= 0.0:
					_go_down()
					return
			elif _until <= 0.0 and away > 70.0:
				mood = Mood.GRAZING
				wary = 0.3
				_until = 6.0
	if speed > 0.0:
		_stay_in()
		var step := -global_basis.z * speed * delta
		var next := global_position + Vector3(step.x, 0.0, step.z)
		if land.water_depth(next.x, next.z) > 0.5:
			_turn_to = rotation.y + 1.8
		else:
			global_position = next
	rotation.y = lerp_angle(rotation.y, _turn_to, 1.0 - exp(-(7.0 if mood == Mood.RUNNING else 1.8) * delta))
	global_position.y = land.height(global_position.x, global_position.z)
	_move_limbs(delta, speed)


## Turns aside from tree trunks.
func _look_ahead() -> void:
	var from := global_position + Vector3.UP * 0.6
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var way := Vector3.FORWARD.rotated(Vector3.UP, _turn_to + turn)
		var ray := PhysicsRayQueryParameters3D.create(from, from + way * 6.0 + Vector3.UP * 0.8)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			_turn_to += turn
			return


func _stay_in() -> void:
	if land.outside(global_position.x, global_position.z) > -8.0:
		var out := land.outward(global_position.x, global_position.z)
		_turn_to = atan2(out.x, out.z) + _luck.randf_range(-0.7, 0.7)


func scare(from: Vector3) -> void:
	if mood == Mood.DOWN:
		return
	mood = Mood.RUNNING
	wary = 1.0
	_until = 7.0
	_dodge = 0.0
	var to := from - global_position
	_turn_to = atan2(to.x, to.z)


## Whether a shot passes through it: 0 for a miss, 1 for a wound, and 2 for a
## clean kill. Also returns how far along the shot that was.
func hit_by(from: Vector3, toward: Vector3) -> Vector2:
	if mood == Mood.DOWN:
		return Vector2.ZERO
	var about: Dictionary = KINDS[kind]
	var middle := global_position + Vector3.UP * float(about["tall"])
	var ahead := -global_basis.z
	var best := Vector2.ZERO
	# Down its length from nose to tail. The heart and lungs are toward the front.
	for i in 7:
		var part := 1.0 - i / 3.0
		var at := middle + ahead * part * float(about["long"])
		var along := (at - from).dot(toward)
		if along <= 0.0:
			continue
		var miss := (from + toward * along).distance_to(at)
		if miss < float(about["thick"]):
			var clean := kind != "deer" or (part > 0.1 and miss < 0.21)
			if clean:
				return Vector2(2.0, along)
			best = Vector2(1.0, along)
	return best


func wound(clean: bool) -> void:
	if clean:
		_go_down()
	else:
		scare(global_position - Vector3.FORWARD.rotated(Vector3.UP, rotation.y))
		bleeding = _luck.randf_range(3.0, 6.0)


## Laid on its side at once, for one that somebody else has shot.
func lie_dead() -> void:
	mood = Mood.DOWN
	_body.rotation.z = PI * 0.5
	_body.position.y = float(KINDS[kind]["thick"]) * 0.8
	_neck.rotation.x = -0.3


func _go_down() -> void:
	mood = Mood.DOWN
	var tween := create_tween()
	tween.tween_property(_body, "rotation:z", PI * 0.5, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(_body, "position:y", float(KINDS[kind]["thick"]) * 0.8, 0.5)
	_neck.rotation.x = -0.3
	fell.emit(self)


func _move_limbs(delta: float, speed: float) -> void:
	_phase += delta * (3.0 + speed * 1.5) * (1.0 if speed > 0.0 else 0.0)
	var running := mood == Mood.RUNNING
	var head := 0.0
	match mood:
		Mood.GRAZING:
			head = -1.75 if fmod(_time, 11.0) < 8.0 else -0.3
		Mood.WALKING:
			head = -0.35
	_neck.rotation.x = lerpf(_neck.rotation.x, head * (1.0 if kind == "deer" else 0.7), 1.0 - exp(-4.0 * delta))
	for i in _legs.size():
		var swing := 0.0
		if speed > 0.0:
			# At a run the front pair and the back pair bound together.
			var beat := _phase + (PI * (i / 2) if running else PI * ((i + i / 2) % 2))
			swing = sin(beat) * (0.75 if running else 0.35)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing, 1.0 - exp(-14.0 * delta))
	_body.position.y = absf(sin(_phase * 0.5)) * (0.28 if running and kind != "turkey" else 0.0)
	_tail.rotation.x = lerpf(_tail.rotation.x, 1.9 if running else 0.0, 1.0 - exp(-8.0 * delta))


func _hinge(at: Vector3, kit: MeshKit, under: Node3D = _body) -> Node3D:
	var hinge := Node3D.new()
	hinge.position = at
	hinge.add_child(kit.node())
	under.add_child(hinge)
	return hinge


func _make_deer() -> void:
	# Gray-brown, the winter coat they wear from fall on.
	var coat := Color(0.44, 0.34, 0.25)
	var pale := Color(0.80, 0.76, 0.68)
	var dark := Color(0.16, 0.12, 0.10)
	var big := 1.08 if buck else 0.95
	scale = Vector3.ONE * big
	var kit := MeshKit.new()
	kit.surface = MeshKit.SMOOTH
	var hide := func(at: Vector3) -> Color:
		# White below, with a darker stripe down the back.
		var under := coat.lerp(pale, smoothstep(0.86, 0.78, at.y + absf(at.x) * 0.25) * 0.85)
		return under.darkened(0.30 * smoothstep(1.13, 1.20, at.y))
	kit.body([
		Vector3(0, 1.05, 0.66), Vector3(0, 1.03, 0.58), Vector3(0, 1.01, 0.42), Vector3(0, 0.99, 0.20), Vector3(0, 0.96, -0.05),
		Vector3(0, 0.95, -0.28), Vector3(0, 0.99, -0.46), Vector3(0, 1.03, -0.58),
	] as Array[Vector3], [
		Vector2(0.06, 0.08), Vector2(0.12, 0.15), Vector2(0.155, 0.195), Vector2(0.15, 0.19), Vector2(0.165, 0.21),
		Vector2(0.155, 0.225), Vector2(0.13, 0.19), Vector2(0.08, 0.12),
	] as Array[Vector2], coat, 16, hide)
	_body.add_child(kit.node())
	for i in 4:
		var x := 0.10 if i % 2 == 0 else -0.10
		var front := i < 2
		var leg := MeshKit.new()
		leg.surface = MeshKit.SMOOTH
		var points: Array[Vector3] = [Vector3(0, 0.08, 0.02), Vector3(0, -0.14, 0.01), Vector3(0, -0.36, 0.0), Vector3(0, -0.42, 0.0), Vector3(0, -0.72, 0.015), Vector3(0, -0.77, 0.0), Vector3(0, -0.83, -0.015)]
		var sizes: Array[Vector2] = [Vector2(0.055, 0.105), Vector2(0.045, 0.065), Vector2(0.027, 0.033), Vector2(0.027, 0.031), Vector2(0.017, 0.022), Vector2(0.021, 0.026), Vector2(0.018, 0.020)]
		if not front:
			points = [Vector3(0, 0.12, 0.0), Vector3(0, -0.10, -0.03), Vector3(0, -0.34, 0.09), Vector3(0, -0.42, 0.12), Vector3(0, -0.74, 0.06), Vector3(0, -0.79, 0.045), Vector3(0, -0.85, 0.03)]
			sizes = [Vector2(0.070, 0.165), Vector2(0.065, 0.120), Vector2(0.030, 0.046), Vector2(0.026, 0.038), Vector2(0.019, 0.024), Vector2(0.022, 0.028), Vector2(0.019, 0.021)]
		leg.body(points, sizes, coat, 10, func(at: Vector3) -> Color: return coat.lerp(coat.lightened(0.12), smoothstep(-0.3, -0.6, at.y)))
		for toe: float in [-1.0, 1.0]:
			leg.ball(Vector3(0.012, 0.030, 0.028), Vector3(toe * 0.011, points[-1].y - 0.025, points[-1].z - 0.008), dark)
		_legs.append(_hinge(Vector3(x, 0.89 if front else 0.91, -0.38 if front else 0.42), leg))
	var neck := MeshKit.new()
	neck.surface = MeshKit.SMOOTH
	neck.body([Vector3(0, -0.10, 0.10), Vector3(0, 0.08, -0.04), Vector3(0, 0.26, -0.13), Vector3(0, 0.43, -0.19)] as Array[Vector3],
		[Vector2(0.10, 0.17), Vector2(0.075, 0.125), Vector2(0.058, 0.088), Vector2(0.05, 0.066)] as Array[Vector2], coat, 14)
	neck.body([
		Vector3(0, 0.48, -0.15), Vector3(0, 0.485, -0.23), Vector3(0, 0.455, -0.33), Vector3(0, 0.425, -0.43), Vector3(0, 0.405, -0.50), Vector3(0, 0.40, -0.525),
	] as Array[Vector3], [
		Vector2(0.050, 0.052), Vector2(0.066, 0.075), Vector2(0.050, 0.060), Vector2(0.032, 0.040), Vector2(0.028, 0.032), Vector2(0.020, 0.022),
	] as Array[Vector2], coat, 14, func(at: Vector3) -> Color:
		var color := coat.lerp(pale, smoothstep(0.435, 0.40, at.y + (at.z + 0.45) * 0.25) * 0.8)
		return color.lerp(dark, smoothstep(-0.505, -0.525, at.z)))
	for side: float in [-1.0, 1.0]:
		neck.of(MeshKit.SMOOTH, 0.9).ball(Vector3(0.010, 0.015, 0.017), Vector3(side * 0.057, 0.492, -0.285), Color(0.03, 0.02, 0.015))
		neck.of(MeshKit.SMOOTH)
		var ear := Basis(Vector3.BACK, -side * 1.0) * Basis(Vector3.RIGHT, 0.25)
		neck.ball(Vector3(0.036, 0.095, 0.014), Vector3(side * 0.12, 0.57, -0.17), coat.darkened(0.1), ear)
		if buck:
			var bone := Color(0.66, 0.56, 0.42)
			neck.limb([Vector3(side * 0.03, 0.53, -0.20), Vector3(side * 0.13, 0.70, -0.12), Vector3(side * 0.24, 0.84, -0.20), Vector3(side * 0.22, 0.94, -0.38)] as Array[Vector3],
				[0.016, 0.014, 0.011, 0.005] as Array[float], bone, 6)
			for tine: Array in [[0.13, 0.70, -0.12, 0.17], [0.20, 0.79, -0.16, 0.19], [0.24, 0.86, -0.24, 0.14]]:
				neck.cone(0.010, 0.002, tine[3], 5, Vector3(side * float(tine[0]), float(tine[1]) + float(tine[3]) * 0.45, tine[2]), bone)
	_neck.position = Vector3(0, 1.06, -0.50)
	_neck.add_child(neck.node())
	_body.add_child(_neck)
	var tail := MeshKit.new()
	tail.ball(Vector3(0.045, 0.13, 0.022), Vector3(0, -0.10, 0.015), coat)
	tail.ball(Vector3(0.052, 0.125, 0.020), Vector3(0, -0.10, -0.002), Color(0.93, 0.92, 0.88))
	_tail.position = Vector3(0, 1.08, 0.66)
	_tail.add_child(tail.node())
	_body.add_child(_tail)


func _make_turkey() -> void:
	var bronze := Color(0.13, 0.095, 0.07)
	var kit := MeshKit.new()
	kit.of(MeshKit.STRAW, 0.25)
	kit.limb([Vector3(0, 0.46, 0.24), Vector3(0, 0.44, 0.10), Vector3(0, 0.44, -0.10), Vector3(0, 0.50, -0.22)] as Array[Vector3], [0.08, 0.165, 0.17, 0.09] as Array[float], bronze, 18)
	for i in 7:
		var lean := Basis(Vector3.UP, (i - 3) * 0.09) * Basis(Vector3.RIGHT, 1.85)
		kit.box(Vector3(0.055, 0.42, 0.01), Vector3((i - 3) * 0.018, 0.43, 0.26) + lean.y * 0.18, Color(0.30, 0.19, 0.12).lightened(0.05 * (i % 2)), lean)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.035, 0.10, 0.19), Vector3(side * 0.155, 0.46, 0.03), Color(0.28, 0.20, 0.14))
	_body.add_child(kit.node())
	for side: float in [-1.0, 1.0]:
		var leg := MeshKit.new()
		leg.limb([Vector3(0, 0.02, 0), Vector3(0, -0.13, 0.02), Vector3(0, -0.31, 0)] as Array[Vector3], [0.045, 0.014, 0.011] as Array[float], Color(0.50, 0.30, 0.27), 6)
		leg.box(Vector3(0.07, 0.012, 0.11), Vector3(0, -0.325, -0.03), Color(0.45, 0.27, 0.25))
		_legs.append(_hinge(Vector3(side * 0.07, 0.34, 0.0), leg))
	var neck := MeshKit.new()
	neck.limb([Vector3(0, -0.03, 0.04), Vector3(0, 0.14, -0.03), Vector3(0, 0.29, -0.03)] as Array[Vector3], [0.065, 0.030, 0.022] as Array[float], Color(0.36, 0.22, 0.21), 12)
	neck.ball(Vector3(0.026, 0.030, 0.038), Vector3(0, 0.32, -0.045), Color(0.46, 0.42, 0.50))
	neck.cone(0.010, 0.003, 0.045, 5, Vector3(0, 0.312, -0.095), Color(0.62, 0.52, 0.36), Basis(Vector3.RIGHT, -PI / 2.0))
	neck.ball(Vector3(0.012, 0.034, 0.012), Vector3(0, 0.27, -0.072), Color(0.62, 0.14, 0.12))
	_neck.position = Vector3(0, 0.53, -0.24)
	_neck.add_child(neck.node())
	_body.add_child(_neck)


func _make_rabbit() -> void:
	var fur := Color(0.44, 0.36, 0.28)
	var kit := MeshKit.new()
	kit.surface = MeshKit.SMOOTH
	kit.limb([Vector3(0, 0.11, 0.13), Vector3(0, 0.13, 0.05), Vector3(0, 0.12, -0.06), Vector3(0, 0.12, -0.12)] as Array[Vector3], [0.06, 0.082, 0.066, 0.045] as Array[float], fur, 16)
	kit.ball(Vector3(0.030, 0.030, 0.028), Vector3(0, 0.12, 0.19), Color(0.92, 0.90, 0.86))
	_body.add_child(kit.node())
	for i in 4:
		var leg := MeshKit.new()
		var front := i < 2
		leg.limb([Vector3.ZERO, Vector3(0, -0.05, 0.0), Vector3(0, -0.075, -0.035)] as Array[Vector3], [0.022 if front else 0.042, 0.016, 0.014] as Array[float], fur.darkened(0.06), 6)
		_legs.append(_hinge(Vector3(0.04 if i % 2 == 0 else -0.04, 0.09, -0.08 if front else 0.09), leg))
	var neck := MeshKit.new()
	neck.surface = MeshKit.SMOOTH
	neck.ball(Vector3(0.042, 0.044, 0.056), Vector3(0, 0.05, -0.05), fur)
	for side: float in [-1.0, 1.0]:
		neck.of(MeshKit.SMOOTH, 0.9).ball(Vector3(0.007, 0.008, 0.008), Vector3(side * 0.038, 0.06, -0.07), Color(0.03, 0.02, 0.015))
		neck.of(MeshKit.SMOOTH)
		neck.ball(Vector3(0.015, 0.055, 0.010), Vector3(side * 0.022, 0.13, -0.02), fur.lightened(0.05), Basis(Vector3.BACK, -side * 0.18) * Basis(Vector3.RIGHT, 0.35))
	_neck.position = Vector3(0, 0.13, -0.12)
	_neck.add_child(neck.node())
	_body.add_child(_neck)
