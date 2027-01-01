class_name Manta
extends AnimatableBody3D
## A manta ray that swims round and round in a trench and doesn't mind you standing on its back. It carries you along.

const HALF := 1.55 # how far from its middle you can stand

var reach := Vector2(3.0, 6.0) # how far it goes to the sides, and there and back. Below 0 in x goes round the other way.
var seconds := 10.0
var beat := 0.0 # how far round it starts, from 0 to 1

var _middle := Vector3.ZERO


static func make(where: Vector3, how_far: Vector2, how_long: float, start: float) -> Manta:
	var ray := Manta.new()
	ray._middle = where
	ray.reach = how_far
	ray.seconds = how_long
	ray.beat = start
	ray.position = ray.place_at(0.0)
	return ray


func _ready() -> void:
	sync_to_physics = false
	var shape := CollisionShape3D.new()
	var back := CylinderShape3D.new()
	back.radius = HALF
	back.height = 0.3
	shape.shape = back
	shape.position.y = -0.15
	add_child(shape)
	var part := Kit.part(&"manta", DrownedProps.manta)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://dungeon/manta.gdshader")
	paint.set_shader_parameter("luck", beat)
	part.material_override = paint
	part.extra_cull_margin = 2.0
	add_child(part)
	var light := OmniLight3D.new()
	light.light_color = Color("7fe9dc")
	light.light_energy = 0.7
	light.omni_range = 5.0
	light.position.y = 1.0
	add_child(light)


## Where it is at some moment. The game and the test robot both ask this.
func place_at(clock: float) -> Vector3:
	var turn := TAU * (clock / seconds + beat)
	return _middle + Vector3(sin(turn) * reach.x, 0.1 * sin(turn * 3.0), cos(turn) * reach.y)


func update(player: Player, clock: float) -> void:
	var to := place_at(clock)
	var moved := to - position
	var feet := to_local(player.global_position)
	var is_on := Vector2(feet.x, feet.z).length() < HALF + 0.25 and feet.y > -0.2 and feet.y < 0.16 and player.velocity.y <= 0.5
	position = to
	var ahead := place_at(clock + 0.1) - to
	rotation.y = atan2(-ahead.x, -ahead.z)
	if is_on:
		player.global_position += get_parent_node_3d().global_basis * moved
