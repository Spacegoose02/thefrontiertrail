class_name People
extends RefCounted
## Simple figures for the people you meet. They face along negative z.

const SKIN := Color(0.80, 0.61, 0.48)
const BROWN_SKIN := Color(0.38, 0.25, 0.18)


## Looks: woman, skin, coat, legs, hair, hat, apron.
static func figure(look: Dictionary) -> Node3D:
	var skin: Color = look.get("skin", SKIN)
	var coat: Color = look.get("coat", Color(0.27, 0.27, 0.32))
	var legs: Color = look.get("legs", Color(0.31, 0.26, 0.21))
	var hair: Color = look.get("hair", Color(0.24, 0.17, 0.12))
	var kit := MeshKit.new()
	if look.get("woman", false):
		kit.cone(0.44, 0.15, 1.0, 10, Vector3(0, 0.5, 0), coat)
		kit.cone(0.15, 0.19, 0.44, 8, Vector3(0, 1.2, 0), coat)
		kit.ball(Vector3(0.14, 0.16, 0.15), Vector3(0, 1.58, 0.035), look.get("hat", hair))
	else:
		for side: float in [-1.0, 1.0]:
			kit.cone(0.085, 0.10, 0.85, 7, Vector3(side * 0.11, 0.42, 0), legs)
			kit.box(Vector3(0.13, 0.1, 0.28), Vector3(side * 0.11, 0.05, -0.05), Color(0.13, 0.10, 0.08))
		kit.cone(0.21, 0.23, 0.66, 8, Vector3(0, 1.1, 0), coat)
		kit.ball(Vector3(0.12, 0.14, 0.13), Vector3(0, 1.60, 0.025), hair)
		if look.has("hat"):
			kit.cone(0.25, 0.25, 0.025, 12, Vector3(0, 1.69, 0), look["hat"])
			kit.cone(0.135, 0.115, 0.16, 10, Vector3(0, 1.78, 0), look["hat"])
	if look.has("apron"):
		kit.box(Vector3(0.26, 0.8, 0.03), Vector3(0, 0.95, -0.225), look["apron"], Basis(Vector3.RIGHT, 0.08))
	for side: float in [-1.0, 1.0]:
		var hang := Basis(Vector3.BACK, side * 0.16)
		kit.cone(0.055, 0.075, 0.58, 6, Vector3(side * 0.27, 1.10, 0), coat, hang)
		kit.ball(Vector3(0.05, 0.065, 0.05), Vector3(side * 0.32, 0.79, 0), skin)
	kit.cone(0.06, 0.055, 0.12, 7, Vector3(0, 1.45, 0), skin)
	kit.ball(Vector3(0.105, 0.135, 0.12), Vector3(0, 1.57, -0.015), skin)
	kit.ball(Vector3(0.02, 0.025, 0.025), Vector3(0, 1.565, -0.135), skin)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.012, 0.014, 0.01), Vector3(side * 0.04, 1.595, -0.125), Color(0.08, 0.06, 0.05))
	var body := Node3D.new()
	body.add_child(kit.node())
	return body
