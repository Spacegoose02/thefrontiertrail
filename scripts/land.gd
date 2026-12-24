class_name Land
extends RefCounted
## The shape of the ground. The same place always gives the same land.

## Half the width of the finely detailed square in the middle.
const INNER := 240.0
const STEP := 2.0
## Level ground on the far bank, between the water and the ridge.
const BENCH := 17.0
## Past this distance the wagon road fades into the woods.
const ROAD_END := 420.0

## Where the ford lies, in meters to the right of the road.
const FORD := 40.0
## Height of the bridge deck above the water.
const DECK := 3.25
## How far you can go from the road in a long stretch of country.
const ROAM := 80.0

var place: Place

var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()


func _init(where: Place) -> void:
	place = where
	_hills.seed = place.land_seed
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 0.0075
	_hills.fractal_octaves = 2
	_bumps.seed = place.land_seed + 1
	_bumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bumps.frequency = 0.045
	_bumps.fractal_octaves = 2
	_ridges.seed = place.land_seed + 2
	_ridges.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridges.frequency = 0.0016
	_ridges.fractal_octaves = 3


## How far a spot is from the middle of a round place, or from the road in a
## long stretch of country.
func away(x: float, z: float) -> float:
	if place.long == 0.0:
		return sqrt(x * x + z * z)
	return Vector2(x - road_x(z), maxf(absf(z) - place.long, 0.0)).length()


## How far past the edge of where you can walk a spot is. Below 0 is inside.
func outside(x: float, z: float) -> float:
	if place.long == 0.0:
		return sqrt(x * x + z * z) - World.WALK_RADIUS
	return maxf(absf(x - road_x(z)) - ROAM, absf(z) - place.long)


## The way out of the place from here.
func outward(x: float, z: float) -> Vector3:
	if place.long == 0.0:
		return Vector3(x, 0.0, z).normalized()
	var beside := x - road_x(z)
	if absf(beside) - ROAM > absf(z) - place.long:
		return Vector3(signf(beside), 0.0, 0.0)
	return Vector3(0.0, 0.0, signf(z))


## How far from the middle, or from the road, the open ground ends.
func forest_edge(z: float) -> float:
	return place.forest_start + place.glades.x * sin(z * place.glades.y + place.glades.z)


## The lie of the hills, before the road, the rivers and the ridges change it.
func lie(x: float, z: float) -> float:
	var way := -1.0 if place.turned else 1.0
	return _hills.get_noise_2d(x * way, z * way) * 6.5 * place.hills


func height(x: float, z: float) -> float:
	var ground := lie(x, z)
	var smoothness := smoothstep(2.0, 9.0, absf(x - road_x(z)))
	var way := -1.0 if place.turned else 1.0
	ground += _bumps.get_noise_2d(x * way, z * way) * 0.55 * smoothness * minf(place.hills * 2.0, 1.0)
	if place.climb != 0.0:
		# It levels off at the top.
		ground -= place.climb * clampf(z, -122.0, INNER)
		# The road is a shelf cut into the hillside.
		var beside := x - road_x(z)
		ground += place.side_slope * signf(beside) * clampf(absf(beside) - 4.0, 0.0, 75.0)
	var far := away(x, z)
	var rise := 0.0
	if far > 130.0:
		rise = smoothstep(130.0, 1050.0, far) * (135.0 + _ridges.get_noise_2d(x * way, z * way) * 190.0)
	if place.river_crosses:
		return _across_the_road(x, z, ground, rise)
	if place.river_offset == 0.0:
		return ground + rise

	# The river cuts through the ridges, so its valley stays low all the way out.
	var side := signf(place.river_offset)
	var across := (x - river_x(z)) * side
	var from_water := absf(across) - place.river_width * 0.5
	ground += rise * smoothstep(25.0, 200.0, from_water)
	var level_until := 6.0
	if across > 0.0:
		ground += place.gorge * smoothstep(BENCH, 140.0, from_water)
		level_until = BENCH
	else:
		var beside := (road_x(z) - x) * side
		ground += place.near_ridge * smoothstep(place.ridge_start, 150.0, beside)
	ground = lerpf(
		place.river_level + 1.7, ground, smoothstep(level_until, level_until + 28.0, from_water)
	)
	return lerpf(place.river_level - place.river_depth, ground, smoothstep(-6.0, 5.0, from_water))


## A wide river across the road, with a raised approach to the bridge and a
## shallow bar to one side of it.
func _across_the_road(x: float, z: float, ground: float, rise: float) -> float:
	var from_water := absf(z - river_z(x)) - place.river_width * 0.5
	var beside := x - road_x(z)
	ground += rise * smoothstep(25.0, 220.0, from_water)
	if not place.bridged:
		# A creek runs shallow where the road goes through, and deeper to either side.
		var banks := lerpf(place.river_level + 1.1, ground, smoothstep(6.0, 40.0, from_water))
		var depth := lerpf(place.ford_depth, place.river_depth, smoothstep(5.0, 14.0, absf(beside)))
		return lerpf(place.river_level - depth, banks, smoothstep(-2.6, 3.2, from_water))
	var bank := place.river_level + lerpf(DECK - 0.05, 1.7, smoothstep(6.0, 22.0, absf(beside)))
	ground = lerpf(bank, ground, smoothstep(8.0, 48.0, from_water))
	var shallow := 1.0 - smoothstep(7.0, 13.0, absf(beside - FORD))
	var bed := place.river_level - lerpf(2.6, place.ford_depth, shallow)
	return lerpf(bed, ground, smoothstep(-9.0, 4.0, from_water))


func road_x(z: float) -> float:
	var waves := place.road_waves
	return waves.x * sin(z * waves.y) + waves.z * sin(z * waves.w)


## The middle of a river that lies across the road.
func river_z(x: float) -> float:
	return place.river_at + 9.0 * sin(x * 0.009)


## What a wagon stands on: the ground, or the bridge where there is one.
func surface(x: float, z: float) -> float:
	var ground := height(x, z)
	if place.river_crosses and place.bridged and absf(x - road_x(z)) < 2.8 and absf(z) < bridge_half():
		return maxf(ground, place.river_level + DECK)
	return ground


func bridge_half() -> float:
	return place.river_width * 0.5 + 6.0


## Which way the road runs here, as a turn around the vertical.
func heading(z: float) -> float:
	return atan2(road_x(z + 1.0) - road_x(z - 1.0), 2.0)


## The river keeps an even distance from the road.
func river_x(z: float) -> float:
	return road_x(z) + place.river_offset


func water_depth(x: float, z: float) -> float:
	if place.river_crosses:
		if absf(z - river_z(x)) > place.river_width * 0.5 + 4.0:
			return 0.0
	elif place.river_offset == 0.0 or absf(x - river_x(z)) > place.river_width:
		return 0.0
	return maxf(place.river_level - height(x, z), 0.0)


## Which way the water runs here, as a level direction. Rivers beside the road
## run on past you, and one across the road runs to the left.
func current(x: float, z: float) -> Vector3:
	if place.river_crosses:
		return Vector3(-1.0, 0.0, river_z(x) - river_z(x + 1.0)).normalized()
	return Vector3(river_x(z - 1.0) - river_x(z), 0.0, -1.0).normalized()


func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)


## A spot on the ground [param aside] meters to the right of the road, for
## someone walking away from the start. Negative is to the left.
func by_road(z: float, aside: float) -> Vector3:
	return on_ground(road_x(z) + aside, z)
