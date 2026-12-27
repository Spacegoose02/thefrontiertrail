class_name Hand
extends Node3D
## One of your own hands, closed around something, with the sleeve that goes up from it.
## The shapes come from tools/make_hands.py. What it holds runs along z through its middle.

const LINEN := Color(0.74, 0.70, 0.61)
## How far up the wrist the cuff begins.
const BARE := 0.004
## From the cuff to where the sleeve is cut off.
const LONG := 0.508

var _wrist: Vector3
var _sleeve := MeshInstance3D.new()
var _wide := 1.0
static var _skins := {}


## [param pose] is one of those in tools/make_hands.py: rod, stock, fore, pinch,
## rein_left or rein_right.
func _init(pose: String, woman: bool, cloth := LINEN) -> void:
	var who := "woman" if woman else "man"
	var flesh := MeshInstance3D.new()
	flesh.mesh = load("res://art/people/hands/%s_%s.res" % [who, pose])
	flesh.material_override = _skin(who)
	_wrist = flesh.mesh.get_meta("wrist")
	_wide = 0.90 if woman else 1.0
	_sleeve.mesh = _dyed(cloth)
	_sleeve.material_override = MeshKit.painted()
	add_child(flesh)
	add_child(_sleeve)


static func _skin(who: String) -> ShaderMaterial:
	if not _skins.has(who):
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/hand.gdshader")
		paint.set_shader_parameter("skin", load("res://art/people/hands_%s.jpg" % who))
		_skins[who] = paint
	return _skins[who]


static func _dyed(cloth: Color) -> ArrayMesh:
	var plain: ArrayMesh = preload("res://art/people/hands/sleeve.res")
	var arrays := plain.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		colors[i] = Color(colors[i].r * cloth.r, colors[i].g * cloth.g, colors[i].b * cloth.b, colors[i].a)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Your hands never cast a shadow of their own when you look out from behind them.
func unshadowed() -> Hand:
	for part: MeshInstance3D in [get_child(0), _sleeve]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return self


## Points the sleeve at the elbow, which is measured from where this hand is held.
## [param ends] is for when you can see the elbow, so that the sleeve stops there.
func reach(elbow: Vector3, ends := false) -> void:
	var fore := transform.affine_inverse() * elbow - _wrist
	var way := fore.normalized()
	var long := fore.length() / LONG if ends else 1.0
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	_sleeve.transform = Transform3D(Basis(way * long, side.cross(way) * _wide, side * _wide), _wrist + way * BARE)
