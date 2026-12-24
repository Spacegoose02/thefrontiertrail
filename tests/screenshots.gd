extends Node
## Saves pictures of the game to build/screenshots, and small copies to
## build/small that GitHub prints into its log.
## Run: godot --path . --resolution 1920x1200 res://tests/screenshots.tscn

const FOLDER := "res://build/screenshots"
const SMALL := "res://build/small"

var _main: Node3D
var _player: Player


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.make_dir_recursive_absolute(SMALL)
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	_player = _main.get_node("Player")
	var menu: PauseMenu = _main.get_node("PauseMenu")
	var screens: Screens = _main.get_node("Screens")
	menu.close()

	await _shoot("01-new-journey")
	screens.close()
	await _shoot("02-salem-street")
	await _from(46.0, 0.0, -0.75, "03-store")
	await _from(6.0, -3.0, -0.95, "04-courthouse")
	await _from(-17.0, 3.0, 0.9, "05-livery")
	for i in 2:
		_main.journey.buy("oxen", "livery")
	for i in 5:
		_main.journey.buy("flour", "store")
	await _from(-44.0, 4.5, 0.35, "06-wagon")
	await _from(-70.0, 1.0, -0.45, "07-signpost")
	_main.use("store")
	await _shoot("08-trade")
	screens.close()

	_main.enter("clifton_forge")
	await _shoot("09-clifton-forge")
	await _from(50.0, 1.0, -1.0, "10-river-flat")
	await _from(12.0, 2.0, 0.55, "11-furnace")
	await _from(-4.0, 4.0, -0.75, "12-forge")
	await _from(-10.0, 3.0, -1.35, "13-rainbow-rock")
	_main.use("hammerman")
	await _shoot("14-hammerman")
	screens.close()

	_main.enter("great_road")
	await _from(52.0, 3.5, 3.35, "15-wagon-on-the-road")
	await _from(10.0, 3.5, -0.35, "16-great-road")
	menu.open()
	await _shoot("17-pause")
	get_tree().quit()


## Takes a picture from a point beside the road, turned [param yaw] from west.
func _from(z: float, aside: float, yaw: float, title: String) -> void:
	_player.spawn(_main.world.land.by_road(z, aside), yaw)
	await _shoot(title)


func _shoot(title: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	picture.save_png("%s/%s.png" % [FOLDER, title])
	picture.resize(800, 500, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGB8)
	picture.save_jpg("%s/%s.jpg" % [SMALL, title], 0.62)
	print("Saved ", title)
