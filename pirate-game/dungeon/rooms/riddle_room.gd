class_name RiddleRoom
extends Room
## A room with a puzzle in it. The way on stays shut until you've worked it out, and every mistake
## wakes somebody up.

var is_solved := false

var _mistakes := 0
var _sleepers: Array[Foe] = []
var _prize_spot := Vector2.ZERO


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	_sleepers = dungeon.crew.pick(4, plan.depth * 0.9, random)
	Skirmish.prepare(_sleepers, 5.0 + plan.depth * 100.0)


func _design() -> void:
	Strongbox.draft(2)


## Call this last in _design(), when everything else has its place.
func _keep_room_for_the_prize() -> void:
	_prize_spot = clearest_spot(Vector2(0.0, 1.0), 1.0)
	take(_prize_spot, 0.9, false)


func _has_gate(door: RoomPlan.Door) -> bool:
	return is_way_on(door)


func _fill() -> void:
	shut_gates(true)


func _wake(count: int) -> void:
	made_noise.emit("toll", global_position + Vector3.UP * 3.0, 0.7)
	for i in count:
		var foe: Foe = _sleepers.pop_front()
		_sleepers.append(foe)
		bring_in(foe, somewhere(dungeon.player.global_position, 4.5))


## You got it wrong.
func _mistake() -> void:
	_mistakes += 1
	dungeon.player.shake(0.3)
	if standing().size() < 4:
		_wake(2)


func _on_told(what: StringName, value: Variant) -> void:
	super(what, value)
	if what == &"solved" and not is_solved:
		is_solved = true
		_solve()


func _solve() -> void:
	lift_gates()
	made_noise.emit("power", dungeon.player.global_position, 1.0)
	dungeon.say("That's it! The way's open.", Hud.GOOD, 3.5)
	add_chest(2, facing_you(_prize_spot)).rise()
