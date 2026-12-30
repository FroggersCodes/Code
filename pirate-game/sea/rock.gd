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
	var lumps := FastNoiseLite.new()
	lumps.seed = shape_seed
	lumps.frequency = 0.55
	var random := RandomNumberGenerator.new()
	random.seed = shape_seed
	var tall := radius * random.randf_range(1.0, 1.7)
	var lean := Vector2.from_angle(random.randf() * TAU) * radius * random.randf_range(0.05, 0.3)
	const SIDES := 26
	const RINGS := 15
	var rows: Array[PackedVector3Array] = []
	for ring in RINGS + 1:
		var up := float(ring) / RINGS # from the top down
		var height := lerpf(tall, -5.0, pow(up, 1.25))
		var wide := radius * lerpf(0.0, 1.2, pow(up, 0.5))
		var row := PackedVector3Array()
		for side in SIDES + 1:
			var out := Vector2.from_angle(-TAU * (side % SIDES) / SIDES)
			var look := Vector3(out.x, height / radius * 1.4, out.y) * 1.6
			# Ledges and cracks, bigger at the bottom.
			var bump := lumps.get_noise_3dv(look) * 0.55 + absf(lumps.get_noise_3dv(look * 2.3)) * -0.4
			var reach := wide * (1.0 + bump) + 0.25 * radius * sin(minf(up, 1.0) * PI) * lumps.get_noise_2d(out.x * 2.0 + 9.0, out.y * 2.0)
			var bend := lean * (1.0 - up)
			row.append(Vector3(out.x * reach + bend.x, height + lumps.get_noise_3dv(look * 1.7) * radius * 0.35 * minf(up * 4.0, 1.0), out.y * reach + bend.y))
		rows.append(row)
	var rock := MeshMaker.new(shape_seed)
	rock.use(Surface.ROCK, Color("8b8a80").lerp(Color("7d7468"), random.randf()))
	rock.shell(rows)
	_mesh_instance.mesh = rock.build()
