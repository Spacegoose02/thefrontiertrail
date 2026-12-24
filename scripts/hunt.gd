class_name Hunt
extends Node3D
## A hunt in the woods: the animals about today, the rifle, tracks in the
## snow, and what you bring down.

signal said(words: String)
## Something is dressed out and ready to carry: its kind and the pounds of meat.
signal got(kind: String, pounds: int)

const MEAT := {"turkey": 12, "rabbit": 2}
const DOE := 75
const BUCK := 100

var player: Player
var world: World
var rifle: Rifle
var animals: Array[Animal] = []
var sky := "clear"

var _kills: Array[Spot] = []


## [param plenty] is how much game is left, from 0 to 1.
func _init(who: Player, where: World, whose: Journey, sounds: Sounds, plenty: float, snow: float) -> void:
	name = "Hunt"
	player = who
	world = where
	var luck := Almanac._luck(whose.land_seed, whose.day, 12)
	for i in clampi(roundi(plenty * 5.0 + luck.randf_range(-0.6, 0.6)), 1, 6):
		var at := _somewhere(luck, 45.0, 135.0)
		_add("deer", at, luck)
		if snow > 0.2:
			_lay_tracks(at, luck)
	if luck.randf() < 0.35 + 0.4 * plenty:
		var flock := _somewhere(luck, 40.0, 110.0)
		for i in luck.randi_range(3, 6):
			_add("turkey", flock + Vector3(luck.randf_range(-4.0, 4.0), 0, luck.randf_range(-4.0, 4.0)), luck)
	for i in 1 + int(plenty * 3.0):
		_add("rabbit", _somewhere(luck, 25.0, 100.0), luck)
	rifle = Rifle.new()
	rifle.player = who
	rifle.journey = whose
	rifle.sounds = sounds
	rifle.fired.connect(_on_fired)
	rifle.snapped.connect(func() -> void: said.emit("The powder is damp. It only snaps."))


func _ready() -> void:
	player.camera.add_child(rifle)


func _exit_tree() -> void:
	if is_instance_valid(rifle):
		rifle.queue_free()


func _somewhere(luck: RandomNumberGenerator, near: float, far: float) -> Vector3:
	var start := world.spawn_point()
	for i in 60:
		var angle := luck.randf() * TAU
		var out := luck.randf_range(0.0, World.WALK_RADIUS - 15.0)
		var at := world.land.on_ground(cos(angle) * out, sin(angle) * out)
		var away := at.distance_to(start)
		if away > near and away < far:
			return at
	return world.land.on_ground(0.0, 0.0)


func _add(kind: String, at: Vector3, luck: RandomNumberGenerator) -> void:
	var one := Animal.new(kind, world.land, luck.randi())
	one.position = world.land.on_ground(at.x, at.z)
	one.fell.connect(_on_fell)
	animals.append(one)
	add_child(one)


## Prints that wander in from the way you came and end near the deer.
func _lay_tracks(to: Vector3, luck: RandomNumberGenerator) -> void:
	var marks := MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	var kit := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.022, 0.012, 0.045), Vector3(side * 0.024, 0, 0), Color(0.42, 0.46, 0.55))
	marks.mesh = kit.build(MeshKit.painted())
	marks.instance_count = 170
	var at := to
	var way := (world.spawn_point() - to).normalized().rotated(Vector3.UP, luck.randf_range(-0.7, 0.7))
	for i in marks.instance_count:
		way = way.rotated(Vector3.UP, luck.randf_range(-0.16, 0.16))
		at += way * 0.42
		var aside := way.cross(Vector3.UP) * (0.09 if i % 2 == 0 else -0.09)
		var on := world.land.on_ground(at.x + aside.x, at.z + aside.z) + Vector3.UP * 0.015
		marks.set_instance_transform(i, Transform3D(Basis.looking_at(-way, Vector3.UP), on))
	var node := MultiMeshInstance3D.new()
	node.multimesh = marks
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _physics_process(delta: float) -> void:
	rifle.sky = sky
	var deaf: float = {"rain": 0.5, "downpour": 0.9, "thunder": 0.9, "blizzard": 1.0, "snow": 0.4}.get(sky, 0.0)
	var noise := player.noise()
	for one in animals:
		one.live(delta, player.global_position, noise, deaf)


func _on_fired(from: Vector3, toward: Vector3) -> void:
	var ray := PhysicsRayQueryParameters3D.create(from, from + toward * 220.0)
	ray.exclude = [player.get_rid()]
	var stopped := get_world_3d().direct_space_state.intersect_ray(ray)
	var reach := 220.0 if stopped.is_empty() else from.distance_to(stopped["position"]) + 0.3
	var struck: Animal = null
	var how := Vector2.ZERO
	for one in animals:
		var hit := one.hit_by(from, toward)
		if hit.x > 0.0 and hit.y < reach and (struck == null or hit.y < how.y):
			struck = one
			how = hit
	for one in animals:
		if one != struck and one.global_position.distance_to(from) < 110.0:
			one.scare(from)
	if struck != null:
		struck.wound(how.x > 1.5)
		if how.x < 1.5:
			said.emit("Hit, but not cleanly. Watch where it runs.")


func _on_fell(one: Animal) -> void:
	said.emit("The %s goes down." % ("buck" if one.buck else ("doe" if one.kind == "deer" else one.kind)))
	var spot := Spot.new(one.global_position, "Dress the deer" if one.kind == "deer" else "Pick up the %s" % one.kind, Callable(), 2.8)
	spot.action = func() -> void:
		world.spots.erase(spot)
		_kills.erase(spot)
		animals.erase(one)
		one.queue_free()
		got.emit(one.kind, (BUCK if one.buck else DOE) if one.kind == "deer" else int(MEAT[one.kind]))
	_kills.append(spot)
	world.spots.append(spot)


## True while something you brought down is still lying out there.
func left_lying() -> bool:
	return not _kills.is_empty()
