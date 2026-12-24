class_name Land
extends RefCounted
## The shape of the ground. The same seed always gives the same land.

## Half the width of the finely detailed square in the middle.
const INNER := 240.0
const STEP := 2.0
## The road is two sine waves: size and frequency of each.
const ROAD_WAVES := Vector4(13.0, 0.017, 5.0, 0.043)
## Past this distance the wagon road fades into the woods.
const ROAD_END := 420.0

var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()
var _ridges := FastNoiseLite.new()


func _init(land_seed: int) -> void:
	_hills.seed = land_seed
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 0.0075
	_hills.fractal_octaves = 2
	_bumps.seed = land_seed + 1
	_bumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bumps.frequency = 0.045
	_bumps.fractal_octaves = 2
	_ridges.seed = land_seed + 2
	_ridges.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridges.frequency = 0.0016
	_ridges.fractal_octaves = 3


func height(x: float, z: float) -> float:
	var ground := _hills.get_noise_2d(x, z) * 6.5
	var smoothness := smoothstep(2.0, 9.0, absf(x - road_x(z)))
	ground += _bumps.get_noise_2d(x, z) * 0.55 * smoothness
	var away := sqrt(x * x + z * z)
	if away > 130.0:
		var rise := smoothstep(130.0, 1050.0, away)
		ground += rise * (135.0 + _ridges.get_noise_2d(x, z) * 190.0)
	return ground


func road_x(z: float) -> float:
	return (
		ROAD_WAVES.x * sin(z * ROAD_WAVES.y) + ROAD_WAVES.z * sin(z * ROAD_WAVES.w)
	)


func on_ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)
