class_name Spot
extends RefCounted
## Somewhere the player can press the "interact" button.

var at: Vector3
var prompt: String
var action: Callable
var reach: float


func _init(where: Vector3, words: String, does: Callable, distance := 3.4) -> void:
	at = where
	prompt = words
	action = does
	reach = distance


## The closest spot that is within reach and roughly in front of the player.
static func nearest(spots: Array[Spot], from: Vector3, yaw: float) -> Spot:
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var best: Spot = null
	var best_distance := INF
	for spot in spots:
		var to := Vector2(spot.at.x - from.x, spot.at.z - from.z)
		var distance := to.length()
		if distance > spot.reach or distance >= best_distance:
			continue
		if distance > 0.9 and to.normalized().dot(ahead) < 0.35:
			continue
		best = spot
		best_distance = distance
	return best
