@tool
class_name LowPoly
extends RefCounted
## Builds models out of flat triangles. Ships, houses, trees and people are all made with it:
## add boxes, poles and so on, then call add_to() to put the result in the game.

const PAINT := preload("res://models/painted.tres")

# Pass one of these to draw planks. They point across the planks, and their length is how
# many planks fit in a metre.
const NO_PLANKS := Vector3.ZERO
const PLANKS_X := Vector3(3.0, 0.0, 0.0)
const PLANKS_Y := Vector3(0.0, 3.0, 0.0)
const PLANKS_Z := Vector3(0.0, 0.0, 3.0)

## Everything you add is moved, turned and scaled by this first.
var place := Transform3D.IDENTITY
## How dark the gaps between planks are.
var gaps := 0.35
## How brightly parts shine at night, from 0 to 1. For lamps and windows.
var glow := 0.0
## How far parts swing in the wind, in metres. For leaves and flags.
var sway := 0.0
## Used for uneven shapes. The same seed always gives the same model.
var random := RandomNumberGenerator.new()

var _surface := SurfaceTool.new()


func _init(random_seed := 1) -> void:
	random.seed = random_seed
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func build() -> ArrayMesh:
	return _surface.commit()


## Finishes the model as a node, ready to add to the game.
func part() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = build()
	node.material_override = PAINT
	return node


## Finishes the model and puts it in the game.
func add_to(parent: Node3D, part_name: String) -> MeshInstance3D:
	var node := part()
	node.name = part_name
	parent.add_child(node, true)
	return node


## A triangle that faces roughly towards `out`.
func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, out: Vector3, planks := NO_PLANKS) -> void:
	var uv := [Vector2(a.dot(planks), gaps), Vector2(b.dot(planks), gaps), Vector2(c.dot(planks), gaps)]
	if planks == NO_PLANKS:
		uv = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var corners := [place * a, place * b, place * c]
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	if normal.is_zero_approx():
		return
	var order := [0, 1, 2]
	if normal.dot(place.basis * out) < 0.0:
		normal = -normal
		order = [0, 2, 1]
	_surface.set_normal(normal)
	_surface.set_color(color)
	_surface.set_uv2(Vector2(sway, glow))
	for i: int in order:
		_surface.set_uv(uv[i])
		_surface.add_vertex(corners[i])


## A flat four-sided shape that faces roughly towards `out`.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, out: Vector3, planks := NO_PLANKS) -> void:
	triangle(a, b, c, color, out, planks)
	triangle(a, c, d, color, out, planks)


## A pole between two points. Make one end 0 wide for a cone.
func spar(from: Vector3, to: Vector3, from_radius: float, to_radius: float, color: Color, sides := 8) -> void:
	var axis := (to - from).normalized()
	var right := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var up := axis.cross(right)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var out_a := right * cos(a) + up * sin(a)
		var out_b := right * cos(b) + up * sin(b)
		quad(from + out_a * from_radius, to + out_a * to_radius, to + out_b * to_radius, from + out_b * from_radius,
				color, out_a + out_b + axis * 0.01)
		if to_radius > 0.05:
			triangle(to, to + out_a * to_radius, to + out_b * to_radius, color, axis)


func box(center: Vector3, size: Vector3, color: Color, planks := NO_PLANKS) -> void:
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = half[(axis + 1) % 3]
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = half[(axis + 2) % 3]
			var middle := center + out * half[axis]
			quad(middle - u - v, middle + u - v, middle + u + v, middle - u + v, color, out, planks)


## A rounded lump. `rough` makes it uneven, for boulders and bushes.
func ball(center: Vector3, size: Vector3, color: Color, sides := 7, rough := 0.0) -> void:
	var rings := maxi(3, sides / 2 + 1)
	var points: Array[Vector3] = []
	for ring in rings + 1:
		var tilt := PI * ring / rings
		var at_pole := ring == 0 or ring == rings
		for side in sides:
			var turn := TAU * (side + 0.5 * (ring % 2)) / sides
			var out := Vector3(sin(tilt) * cos(turn), cos(tilt), sin(tilt) * sin(turn))
			points.append(center + out * size * 0.5 * (1.0 if at_pole else 1.0 + random.randf_range(-rough, rough)))
	for ring in rings:
		for side in sides:
			var a := points[ring * sides + side]
			var b := points[ring * sides + (side + 1) % sides]
			var c := points[(ring + 1) * sides + side]
			var d := points[(ring + 1) * sides + (side + 1) % sides]
			var corners := [a, b, d, a, d, c] if ring % 2 == 1 else [a, b, c, b, d, c]
			for i: int in [0, 3]:
				var middle: Vector3 = (corners[i] + corners[i + 1] + corners[i + 2]) / 3.0
				triangle(corners[i], corners[i + 1], corners[i + 2], color, middle - center)


## A pitched roof. The ridge runs along x.
func roof(base: Vector3, size: Vector3, color: Color, gable: Color) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var ridge := Vector3(0.0, size.y, 0.0)
	for side: float in [-1.0, 1.0]:
		quad(base + Vector3(-x, 0, z * side), base + Vector3(x, 0, z * side), base + ridge + Vector3(x, 0, 0),
				base + ridge - Vector3(x, 0, 0), color, Vector3(0, z, side * size.y), PLANKS_Y)
		triangle(base + Vector3(x * side * 0.92, 0, -z * 0.9), base + Vector3(x * side * 0.92, 0, z * 0.9),
				base + ridge * 0.93 + Vector3(x * side * 0.92, 0, 0), gable, Vector3(side, 0, 0), PLANKS_Z)
