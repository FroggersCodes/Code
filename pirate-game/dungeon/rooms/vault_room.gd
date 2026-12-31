class_name VaultRoom
extends Room
## Where the purser kept the pay. It's locked, and somebody on the way down has the key.

var is_unlocked := false

var _lock: Spot
var _places: Array[Transform3D] = []


func _design() -> void:
	for rank: int in [2, 3, 4]:
		Strongbox.draft(rank)
		Kit.draft("pile%d" % (rank - 1), Room.draw_pile.bind(rank - 1))
	var door := plan.doors[0]
	var ahead := -door.way
	var side := ahead.orthogonal()
	for i in 3: # chests along the far wall
		var spot := door.at + ahead * 7.4 + side * (i - 1.0) * 2.5
		if plan.room_at(spot) < 0.6:
			spot = clearest_spot(spot, 0.7)
		take(spot, 1.0)
		_places.append(Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.y)), on_floor(spot)))
	add_lamp(on_floor(door.at + ahead * 5.0, 3.0), 8.0, 1.9, Color("ffd98a"))


func _has_gate(_door: RoomPlan.Door) -> bool:
	return true


func _fill() -> void:
	shut_gates(true)
	var ranks: Array[int] = [2, 4, 3]
	for i in 3:
		add_chest(ranks[i], _places[i])
	var door := plan.doors[0]
	var side := door.way.orthogonal()
	for i in 4:
		var spot := door.at - door.way * (3.2 + (i % 2) * 1.9) + side * (3.0 if i < 2 else -3.0)
		add_pile(on_floor(spot), 1 + i % 3)
	_lock = Spot.make("Unlock the vault", Vector3(door.at.x + door.way.x * 0.7, door.height + 1.2, door.at.y + door.way.y * 0.7), _try_key, 3.0)
	add_child(_lock)


func _try_key() -> void:
	if dungeon.has_key:
		tell(&"unlocked")
	else:
		made_noise.emit("chains", _lock.global_position, 1.4)
		dungeon.say("Locked. Somebody on the way down must have the key.")


func knows(what: StringName, which: int) -> bool:
	return what == &"unlocked" or super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if what == &"unlocked":
		is_unlocked = true
		_lock.enabled = false
		lift_gates()
		made_noise.emit("chime", _lock.global_position, 1.2)


func _share_out(box: Strongbox) -> void:
	super(box)
	if box.rank == 4:
		dungeon.find_good(preload("res://loot/goods/idol.tres"))
	elif box.rank == 3:
		dungeon.find_good(preload("res://loot/goods/ruby.tres"))
