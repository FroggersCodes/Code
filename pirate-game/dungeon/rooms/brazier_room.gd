class_name BrazierRoom
extends RiddleRoom
## Six bowls in a ring, and a stone table with a map of them. Three have to burn. The map shows which,
## but somebody has turned the table round, so you have to find the door on it first.

const COUNT := 6
const RING := 5.7 # metres from the middle
const ON_TABLE := 0.44 # the same ring, on the map

var wanted: Array[int] = []

var _spots: Array[Vector2] = []
var _bowls: Array[Fire] = []
var _is_lit: Array[bool] = []
var _turned := 0.0 # the map
var _going_out := 0.0


func _design() -> void:
	super()
	Kit.draft(&"pip", _draw_pip)
	Kit.draft(&"door_mark", _draw_door_mark)
	var door := plan.doors[0].at.normalized()
	for i in COUNT:
		var spot := door.rotated(TAU * (i + 0.5) / COUNT) * RING
		_spots.append(spot)
		_is_lit.append(false)
		take(spot, 0.8)
		model.place = Transform3D(Basis.IDENTITY, on_floor(spot))
		Props.fire_bowl(model)
		add_post(on_floor(spot), 0.42, 1.25)
	# Any three, but not every other one. That'd look the same whichever way the map's turned.
	while wanted.is_empty() or wanted in [[0, 2, 4], [1, 3, 5]]:
		var all: Array[int] = [0, 1, 2, 3, 4, 5]
		wanted.clear()
		for i in 3:
			wanted.append(all.pop_at(random.randi() % all.size()))
		wanted.sort()
	_turned = random.randf_range(1.0, TAU - 1.0)
	model.place = _table()
	_draw_table()
	model.place = Transform3D.IDENTITY
	add_post(on_floor(Vector2.ZERO), 0.74, 1.05)
	take(Vector2.ZERO, 1.0)
	add_lamp(on_floor(Vector2.ZERO, 3.0), 7.0, 1.5)
	_keep_room_for_the_prize()


func _table() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _turned), on_floor(Vector2.ZERO))


func _draw_table() -> void:
	model.use(Surface.MASONRY, Color("6a625c"))
	model.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.62, 0.14), Vector2(0.4, 0.26), Vector2(0.34, 0.68), Vector2(0.68, 0.86), Vector2(0.78, 0.9), Vector2(0.78, 1.0), Vector2(0.0, 1.0)]), 20)
	model.use(Surface.MASONRY, Color("3b3634"))
	model.lathe(Vector3.UP * 0.992, PackedVector2Array([Vector2(0.7, 0.0), Vector2(0.7, 0.012), Vector2(0.0, 0.012)]), 24)
	model.use(Surface.POLISHED, Buildings.BRASS) # the walls of the room
	model.lathe(Vector3.UP * 1.0, PackedVector2Array([Vector2(0.635, 0.0), Vector2(0.665, 0.0), Vector2(0.665, 0.02), Vector2(0.635, 0.02), Vector2(0.635, 0.0)]), 36)
	model.use(Surface.IRON, Color("77716b"))
	for spot in _spots:
		var on_map := spot.normalized() * ON_TABLE
		model.lathe(Vector3(on_map.x, 1.0, on_map.y), PackedVector2Array([Vector2(0.075, 0.0), Vector2(0.085, 0.03), Vector2(0.062, 0.03), Vector2(0.05, 0.012), Vector2(0.0, 0.01)]), 12)


static func _draw_pip(part: MeshMaker) -> void:
	part.glow = 1.0
	part.use(Surface.PLAIN, Color.WHITE).ball(Vector3.UP * 0.035, Vector3(0.1, 0.07, 0.1), 10)


static func _draw_door_mark(part: MeshMaker) -> void:
	part.glow = 1.0
	part.use(Surface.PLAIN, Color.WHITE)
	for side: float in [-1.0, 1.0]:
		part.box(Vector3(side * 0.07, 0.035, 0.0), Vector3(0.03, 0.05, 0.05), 0.004)
	part.box(Vector3(0.0, 0.035, 0.02), Vector3(0.17, 0.05, 0.025), 0.004)


func _fill() -> void:
	super()
	var table := _table()
	for i in COUNT:
		var fire := Fire.new()
		fire.color = dungeon.flame
		fire.size = 0.9
		fire.strength = 1.3
		fire.position = on_floor(_spots[i], 1.3)
		fire.hide()
		_bowls.append(fire)
		add_child(fire)
		add_child(Spot.make("Light this fire", on_floor(_spots[i], 1.1), _try_to_light.bind(i), 2.4))
		if i in wanted:
			var pip := Props.glowing(Kit.mesh(&"pip", _draw_pip), Color("ff7a3c"))
			var on_map := _spots[i].normalized() * ON_TABLE
			pip.transform = table.translated_local(Vector3(on_map.x, 1.0, on_map.y))
			add_child(pip)
	var door := plan.doors[0].at.normalized()
	var mark := Props.glowing(Kit.mesh(&"door_mark", _draw_door_mark), Color("ffd34d"))
	mark.transform = table * Transform3D(Basis(Vector3.UP, atan2(door.x, door.y)), Vector3(door.x * 0.65, 1.0, door.y * 0.65))
	add_child(mark)
	add_child(Spot.make("Look at the map", on_floor(Vector2.ZERO, 1.0), _explain, 2.3))


func _explain() -> void:
	dungeon.explain("It's this room from above, but somebody's turned the table round.\nThe gold arch is the door you came in by. The red lights are the fires to light.", 11.0)


func meet() -> void:
	dungeon.explain("Light the right three fires. The table in the middle knows which.")


func _try_to_light(which: int) -> void:
	if is_solved or _is_lit[which] or _going_out > 0.0:
		return
	if not dungeon.has_torch():
		dungeon.say("Get your torch out first.")
		return
	tell(&"light", which)


func knows(what: StringName, which: int) -> bool:
	return what == &"out" or what == &"light" and which < COUNT or super(what, which)


func allows(what: StringName, which: int) -> bool:
	return not is_solved and not _is_lit[which] and _going_out <= 0.0 if what == &"light" else super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	match what:
		&"light": _light(value)
		&"out": _go_out()


func sum_up() -> int:
	var sum := 0
	for i in COUNT:
		sum |= int(_is_lit[i]) << i
	return sum


func catch_up(sum: int) -> void:
	for i in COUNT:
		_is_lit[i] = sum & 1 << i != 0
		_bowls[i].visible = _is_lit[i]


func _light(value: int) -> void:
	_is_lit[value] = true
	_bowls[value].show()
	made_noise.emit("flames", _bowls[value].global_position, 1.2)
	if value not in wanted:
		_going_out = 0.7
		return
	var right := wanted.filter(func(i: int) -> bool: return _is_lit[i]).size()
	made_noise.emit("chime", _bowls[value].global_position, 0.7 + right * 0.15)
	if right == wanted.size():
		tell(&"solved")


func update(delta: float) -> void:
	super(delta)
	if _going_out > 0.0:
		_going_out -= delta
		if _going_out <= 0.0 and dungeon.is_led_by_you:
			tell(&"out")


func _go_out() -> void:
	_going_out = 0.0
	for i in COUNT:
		if _is_lit[i]:
			_is_lit[i] = false
			_bowls[i].hide()
			Burst.dust(self, _bowls[i].position, Color("4a4543"), 0.6)
	made_noise.emit("sizzle", global_position + Vector3.UP, 0.7)
	say("Wrong one. They've all gone out, and something heard you.", Hud.BAD, 3.5)
	_mistake()
