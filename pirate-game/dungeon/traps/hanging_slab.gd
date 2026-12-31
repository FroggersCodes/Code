class_name HangingSlab
extends AnimatableBody3D
## A platform on chains that swings from side to side over the lava, always to the same beat. It carries
## you along with it.

const HALF := 1.06 # of its width

var swing := Vector3.ZERO # how far it goes to one side
var seconds := 6.0
var beat := 0.0 # how far into its swing it starts, from 0 to 1

var _middle := Vector3.ZERO


static func make(where: Vector3, how_far: Vector3, how_long: float, start: float) -> HangingSlab:
	var slab := HangingSlab.new()
	slab.position = where
	slab.swing = how_far
	slab.seconds = how_long
	slab.beat = start
	slab._middle = where
	return slab


func _ready() -> void:
	sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF * 2.0, 0.24, HALF * 2.0)
	shape.shape = box
	shape.position.y = -0.12
	add_child(shape)
	add_child(Kit.part(&"hanging_slab", Props.hanging_slab))


## Where it is at some moment. The game and the test robot both ask this.
func place_at(clock: float) -> Vector3:
	var turn := sin(TAU * (clock / seconds + beat))
	return _middle + swing * turn + Vector3.UP * 0.12 * turn * turn


func update(player: Player, clock: float) -> void:
	var to := place_at(clock)
	var moved := to - position
	var feet := player.global_position - global_position
	var is_on := absf(feet.x * global_basis.x.x + feet.z * global_basis.x.z) < HALF + 0.25 and absf(feet.x * global_basis.z.x + feet.z * global_basis.z.z) < HALF + 0.25 and feet.y > -0.2 and feet.y < 0.16 and player.velocity.y <= 0.5
	position = to
	if is_on:
		player.global_position += get_parent_node_3d().global_basis * moved
