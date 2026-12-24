extends Node
## Saves pictures of the field to build/screenshots.
## Run: godot --path . --resolution 1920x1200 res://tests/screenshots.tscn

const FOLDER := "res://build/screenshots"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	var menu: PauseMenu = main.get_node("PauseMenu")
	var player: Player = main.get_node("Player")
	var land: Land = main.world.land
	menu.close()

	await _shoot("1-start")
	player.spawn(land.on_ground(-45.0, 30.0), -0.9)
	await _shoot("2-meadow")
	player.spawn(land.on_ground(land.road_x(10.0) + 3.5, 10.0), -0.35)
	await _shoot("3-fence")
	player.spawn(land.on_ground(land.road_x(-112.0), -112.0), 0.2)
	await _shoot("4-woods")
	menu.open()
	await _shoot("5-pause")
	get_tree().quit()


func _shoot(title: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [FOLDER, title])
	print("Saved ", title)
