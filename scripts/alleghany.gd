class_name Alleghany
extends Builder
## The climb over Alleghany Mountain: a narrow road on a steep, wooded slope.
## The spring and the teamster are invented.

const SPRING_Z := 8.0


func _init(into: World) -> void:
	super(into)
	name = "Alleghany"
	_spring()
	_boulders()
	_left_behind()
	# Openings on the low side, so that you can see how far you have come.
	for z: float in [70.0, -50.0, -138.0]:
		world.keep_clear(land.by_road(z, -20.0), 19.0)
	var teamster := person(94.0, 4.0, {"coat": Color("4f4a3c"), "hat": Color("7a6544"), "beard": true, "hair": Color("6b4526")})
	world.spots.append(Spot.new(teamster, "Talk to the teamster", world.used.emit.bind("teamster")))


## Water runs from the bank into a hollowed log.
func _spring() -> void:
	var at := land.by_road(SPRING_Z, 5.0)
	var kit := MeshKit.new()
	kit.box(Vector3(0.75, 0.55, 3.2), Vector3(0, 0.25, 0), LOG)
	kit.box(Vector3(0.5, 0.04, 2.9), Vector3(0, 0.51, 0), Color(0.25, 0.36, 0.38))
	kit.box(Vector3(1.6, 0.1, 0.16), Vector3(0.9, 0.95, 0), BOARD, Basis(Vector3.BACK, 0.12))
	kit.box(Vector3(0.07, 0.42, 0.07), Vector3(0.12, 0.7, 0), Color(0.62, 0.72, 0.74))
	for i in 5:
		var size := 0.45 + 0.13 * (i % 3)
		kit.ball(
			Vector3(size, size * 0.8, size), Vector3(1.5 + 0.2 * (i % 2), 0.4, -1.8 + i * 0.9),
			STONE.darkened(0.06 * (i % 3)), Basis(Vector3.UP, i), 0.07
		)
	var node := kit.node()
	node.position = at
	add_child(node)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.8, 1.0, 3.2)
	wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.4))
	world.keep_clear(at, 5.0)
	world.spots.append(Spot.new(at, "Water the team at the spring", world.used.emit.bind("spring"), 4.0))


## The mountain is hard on wagons. Someone broke a wheel here, and left part of the load.
func _left_behind() -> void:
	set_things([
		["bucket", SPRING_Z + 2.4, 3.9], ["milestone", 112.0, 4.3], ["milestone", -60.0, 4.3],
		["broken_wheel", 38.0, 5.0, 0.6], ["crate", 40.6, 4.5, 0.5], ["barrel", 35.9, 4.5], ["crate", 39.4, 6.3, 1.2],
	])


## Broken rock along the uphill side of the road.
func _boulders() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = land.place.land_seed
	var kit := MeshKit.new()
	for i in 46:
		var z := rng.randf_range(-155.0, 150.0)
		if absf(z - SPRING_Z) < 6.0 or absf(z - 94.0) < 5.0:
			continue
		var size := rng.randf_range(0.4, 1.7)
		var at := land.by_road(z, rng.randf_range(5.2, 9.0) + size * 0.5)
		kit.ball(
			Vector3(size, size * 0.75, size * 0.9), at + Vector3.UP * size * 0.2,
			STONE.darkened(rng.randf_range(0.0, 0.2)), Basis(Vector3.UP, rng.randf() * TAU), 0.12
		)
		var shape := SphereShape3D.new()
		shape.radius = size * 0.85
		wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP * size * 0.2))
	add_child(kit.node())
