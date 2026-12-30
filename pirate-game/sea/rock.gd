@tool
class_name Rock
extends Node3D
## A jagged rock. Its shape is random, but the same seed always gives the same rock.

@export_range(1.5, 9.0) var radius := 4.0:
	set(value):
		radius = value
		_rebuild()
@export var shape_seed := 1:
	set(value):
		shape_seed = value
		_rebuild()

@onready var _mesh_instance: MeshInstance3D = $Mesh


func _ready() -> void:
	_rebuild()


## Rises out of the sea so it doesn't pop into view.
func surface() -> void:
	_mesh_instance.position.y = -radius * 2.5
	create_tween().tween_property(_mesh_instance, "position:y", 0.0, 2.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _rebuild() -> void:
	if not is_node_ready():
		return
	var random := RandomNumberGenerator.new()
	random.seed = shape_seed
	var tall := radius * random.randf_range(1.0, 1.7)
	# Each ring is: height, how wide, colour.
	var rings: Array[Array] = [
		[-5.0, 1.2, Color("2f3b3f")],
		[0.9, 1.0, Color("5d6563")],
		[tall * 0.5, 0.72, Color("858b83")],
		[tall * 0.82, 0.4, Color("a3a698")],
	]
	const SIDES := 8
	var points: Array[Vector3] = []
	for ring in rings:
		for i in SIDES:
			var angle := TAU * (i + random.randf_range(-0.25, 0.25)) / SIDES
			var out: float = radius * ring[1] * random.randf_range(0.82, 1.08)
			points.append(Vector3(cos(angle) * out, ring[0] + random.randf_range(-0.12, 0.12) * tall, sin(angle) * out))
	var tip := Vector3(random.randf_range(-0.2, 0.2) * radius, tall, random.randf_range(-0.2, 0.2) * radius)

	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_smooth_group(-1)
	for ring in rings.size():
		builder.set_color(rings[ring][2])
		for i in SIDES:
			var a := points[ring * SIDES + i]
			var b := points[ring * SIDES + (i + 1) % SIDES]
			var top := ring == rings.size() - 1
			var c := tip if top else points[(ring + 1) * SIDES + (i + 1) % SIDES]
			for corner: Vector3 in [a, b, c]:
				builder.add_vertex(corner)
			if not top:
				for corner: Vector3 in [a, c, points[(ring + 1) * SIDES + i]]:
					builder.add_vertex(corner)
	builder.generate_normals()
	_mesh_instance.mesh = builder.commit()
