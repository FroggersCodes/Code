@tool
class_name Sight
extends Node3D
## Something worth exploring on an island. Put one under an Island and drag it where you want
## it, then click the island's Rebuild button. Each kind of sight fills in _build().

## Nothing grows within this many metres.
@export var clearing := 9.0
## Flattens the ground within this many metres.
@export var level := 0.0
## Shown on treasure maps as a landmark.
@export var on_maps := true

var island: Island

var _model: MeshMaker
var _leaves: MeshMaker


## Called by the island before anything is built on it.
func shape_land(on_island: Island) -> void:
	if level > 0.0:
		on_island.make_level(position.x, position.z, level)


func build_on(on_island: Island) -> void:
	island = on_island
	for child in get_children():
		if child.has_meta("made_by_island"):
			child.free()
	position.y = island.ground(position.x, position.z)
	island.keep_clear(position.x, position.z, clearing)
	_model = MeshMaker.new(island.shape_seed)
	_leaves = MeshMaker.new(island.shape_seed)
	_build()
	for piece in _model.pieces(): # only for sights that spread out a long way
		_add(piece, "Piece")
	var mesh := _leaves.build(_model.build(), MeshMaker.LEAVES)
	if mesh.get_surface_count() > 0:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		_add(part, "Model")


func _build() -> void:
	pass


# --- Helpers. Every place is measured from the sight itself. --------------------------

## The height of the ground at a spot.
func _ground(x: float, z: float) -> float:
	var spot := transform * Vector3(x, 0.0, z)
	return island.ground(spot.x, spot.z) - position.y


func _add(node: Node3D, node_name: String) -> void:
	node.name = node_name
	node.set_meta("made_by_island", true)
	add_child(node, true)


func _solid(shape: Shape3D, where: Transform3D) -> void:
	island.add_solid(shape, transform * where)


func _solid_box(center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_solid(box, Transform3D(turn, center))


func _solid_pole(foot: Vector3, height: float, radius: float) -> void:
	var pole := CylinderShape3D.new()
	pole.height = height
	pole.radius = radius
	_solid(pole, Transform3D(Basis.IDENTITY, foot + Vector3.UP * height * 0.5))


## A slope you can walk up. It's a slab `thick` metres deep between two points.
func _solid_ramp(from: Vector3, to: Vector3, width: float, thick := 0.5) -> void:
	var along := to - from
	var turn := Basis.looking_at(along)
	_solid_box((from + to) * 0.5 - turn.y * thick * 0.5, Vector3(width, thick, along.length()), turn)


func _hide_find(look: Find.Look, where: Vector3, turn := 0.0, good: Good = null) -> Find:
	var find := Find.new()
	find.look = look
	find.good = good
	find.position = where
	find.rotation.y = turn
	_add(find, "Find")
	return find


## A flickering fire with a light.
func _add_fire(where: Vector3, size: float) -> void:
	var fire := Fire.new()
	fire.size = size
	fire.position = where
	_add(fire, "Fire")
