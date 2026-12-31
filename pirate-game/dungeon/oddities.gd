class_name Oddities
extends Node3D
## Makes the day's omen happen: fire out of the floor, bones that get back up, and whatever it is
## that's following you.

const VENT_ROOMS: Array[RoomPlan.Kind] = [RoomPlan.Kind.HALL, RoomPlan.Kind.LAIR, RoomPlan.Kind.RIDDLE, RoomPlan.Kind.ARENA]
const REST := 2.4 # seconds a restless skeleton lies there

var _dungeon: Dungeon
var _next_vent := 3.0
var _rising: Array[Dictionary] = [] # skeletons that are about to get up again
var _has_risen: Dictionary[Guardian, bool] = {}
var _ghost: Ghost


func set_up(dungeon: Dungeon) -> void:
	_dungeon = dungeon
	if dungeon.omen.is_restless:
		dungeon.fight.broke.connect(_on_broke)


func update(delta: float) -> void:
	var omen := _dungeon.omen
	if omen.vents > 0.0:
		_breathe(delta)
	if omen.is_haunted:
		if not _ghost and _dungeon.clock > 25.0:
			_ghost = Ghost.new()
			_ghost.dungeon = _dungeon
			add_child(_ghost)
		if _ghost:
			_ghost.update(delta)
	for i in range(_rising.size() - 1, -1, -1):
		_rising[i].left -= delta
		if _rising[i].left <= 0.0:
			_get_up(_rising[i])
			_rising.remove_at(i)


## How many skeletons in this room only look finished.
func rising_in(room: Room) -> int:
	return _rising.filter(func(each: Dictionary) -> bool: return each.ground == room).size()


## Jets of fire, near you and anywhere.
func _breathe(delta: float) -> void:
	var room := _dungeon.here as Room
	if not room or room.plan.kind not in VENT_ROOMS or room.is_calm():
		return
	_next_vent -= delta
	if _next_vent > 0.0:
		return
	_next_vent = _dungeon.omen.vents * randf_range(0.8, 1.2)
	var you := _dungeon.player.global_position
	for i in 3:
		var where := you + _dungeon.player.velocity * 0.5 if i == 0 else room.somewhere(you, 2.5)
		if room.can_stand(where):
			_dungeon.fight.add_blast(where, room, 1.9, 1.35, 18.0, 30.0, true)


func _on_broke(guardian: Guardian) -> void:
	if guardian.fire or guardian.is_melted or guardian.foe.is_boss or guardian in _has_risen or guardian.ground() is not Room:
		return
	_rising.append({"foe": guardian.foe, "ground": guardian.ground(), "at": guardian.position, "left": REST})


func _get_up(who: Dictionary) -> void:
	var room: Room = who.ground
	if room.is_calm():
		return # it's over already
	var where: Vector3 = who.at
	if not room.can_stand(where):
		where = room.somewhere(_dungeon.player.global_position, 4.0)
	where.y = room.height_at(where)
	var again := _dungeon.fight.add(who.foe, room, where)
	again.health *= 0.5
	_has_risen[again] = true
	_dungeon.made_noise.emit("rattle", where + Vector3.UP * 0.5, 0.7)
	Burst.glitter(_dungeon.fight, where + Vector3.UP * 0.4, Color("5dffb0"), 0.9)
