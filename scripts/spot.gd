class_name Spot
extends RefCounted
## Somewhere the player can press the "interact" button.

var at: Vector3
var prompt: String
var action: Callable
var reach: float
## Makes this seem farther off than it is, so that what stands beside it is used first.
var shy := 0.0


func _init(where: Vector3, words: String, does: Callable, distance := 3.4) -> void:
	at = where
	prompt = words
	action = does
	reach = distance


## The spot within reach that the player is nearest to and looking at. What is a
## little farther off but straight ahead comes before what is close beside them.
static func nearest(spots: Array[Spot], from: Vector3, yaw: float) -> Spot:
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var best: Spot = null
	var best_score := INF
	for spot in spots:
		var to := Vector2(spot.at.x - from.x, spot.at.z - from.z)
		var distance := to.length()
		if distance > spot.reach:
			continue
		var facing := to.normalized().dot(ahead)
		if distance > 0.9 and facing < 0.35:
			continue
		var score := distance * (1.0 + 1.6 * (1.0 - facing)) + spot.shy
		if score < best_score:
			best = spot
			best_score = score
	return best
