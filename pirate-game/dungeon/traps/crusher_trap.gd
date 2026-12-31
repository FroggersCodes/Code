class_name CrusherTrap
extends Trap
## A row of two iron blocks that slam down in turn. While one's down, the other's up.

const EVERY := 3.6
const DROPS := 0.14 # seconds to come down
const STAYS := 0.75
const RISES := 1.1
const SHAKES := 0.5 # seconds it rattles before it drops
const UP := 3.7 # metres off the floor
const HALF_WIDE := 1.55
const HALF_DEEP := 0.85
const DAMAGE := 40.0

var _blocks: Array[AnimatableBody3D] = []
var _shapes: Array[CollisionShape3D] = []


static func draft() -> void:
	Kit.draft(&"crusher", Props.crusher)


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		var block := AnimatableBody3D.new()
		block.sync_to_physics = false
		block.position = Vector3(side * (HALF_WIDE + 0.2), UP, 0.0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(HALF_WIDE * 2.0, 1.0, HALF_DEEP * 2.0)
		shape.shape = box
		shape.position.y = 0.55
		block.add_child(shape)
		block.add_child(Kit.part(&"crusher", Props.crusher))
		add_child(block)
		_blocks.append(block)
		_shapes.append(shape)


## How high off the floor one of them is.
func _height(which: int, clock: float) -> float:
	var turn := _turn(clock, EVERY, which * EVERY * 0.5)
	if turn < SHAKES:
		return UP
	turn -= SHAKES
	if turn < DROPS:
		return UP * (1.0 - pow(turn / DROPS, 2.0))
	turn -= DROPS + STAYS
	return 0.0 if turn < 0.0 else UP * smoothstep(0.0, RISES, turn)


func hurts(spot: Vector3, clock: float) -> bool:
	for i in 2:
		var middle := (i * 2.0 - 1.0) * (HALF_WIDE + 0.2)
		if absf(spot.x - middle) < HALF_WIDE + 0.2 and absf(spot.z) < HALF_DEEP + 0.25 and _height(i, clock) < 1.7 and _height(i, clock - 0.03) > _height(i, clock):
			return true
	return false


func show_at(clock: float) -> void:
	for i in 2:
		var turn := _turn(clock, EVERY, i * EVERY * 0.5)
		var shake := 0.025 * sin(turn * 90.0) if turn < SHAKES else 0.0
		_blocks[i].position = Vector3((i * 2.0 - 1.0) * (HALF_WIDE + 0.2) + shake, _height(i, clock) + absf(shake), 0.0)


func update(dungeon: Dungeon) -> void:
	super(dungeon)
	# Only solid when you're not underneath, or it'd push you through the floor.
	var spot := to_local(dungeon.player.global_position)
	for i in 2:
		var to := spot - _blocks[i].position
		var is_under := absf(to.x) < HALF_WIDE + 0.3 and absf(to.z) < HALF_DEEP + 0.3
		_shapes[i].set_deferred("disabled", is_under and spot.y < _blocks[i].position.y + 1.0)


func _make_noise(before: float, now: float) -> void:
	for i in 2:
		if _passed(SHAKES + DROPS, before, now, EVERY, i * EVERY * 0.5):
			var where := to_global(Vector3((i * 2.0 - 1.0) * (HALF_WIDE + 0.2), 0.1, 0.0))
			made_noise.emit("clang", where, 0.55)
			if is_visible_in_tree():
				Burst.dust(self, to_local(where), Color("8a7d6f"), 0.8)
		if _passed(SHAKES + DROPS + STAYS, before, now, EVERY, i * EVERY * 0.5):
			made_noise.emit("chains", to_global(Vector3((i * 2.0 - 1.0) * HALF_WIDE, 2.0, 0.0)), 1.1)


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	if dungeon.hurt_you(DAMAGE, to_global(spot + Vector3.UP * 3.0)):
		dungeon.player.push_from(to_global(Vector3(spot.x, 0.0, -signf(spot.z) * 0.6 if absf(spot.z) > 0.1 else -0.6)), 6.0)
