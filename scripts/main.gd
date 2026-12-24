extends Node3D
## Puts the player in the field once the land exists.

@onready var world: World = $World
@onready var player: Player = $Player
@onready var hud: Hud = $Hud


func _ready() -> void:
	player.edge_radius = World.WALK_RADIUS
	player.reached_edge.connect(hud.show_edge_message)
	player.spawn(world.spawn_point(), world.spawn_yaw())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
