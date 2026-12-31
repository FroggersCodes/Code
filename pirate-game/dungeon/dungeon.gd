class_name Dungeon
extends Node3D
## A trip into the mountain. Every trip has its own rooms, worked out from a number: the same
## number always gives the same dungeon. It gets dug out on other threads while the iron door opens.

signal made_noise(title: String, where: Vector3, pitch: float)

const LAMP_COLORS: Array[Color] = [Color("ff8c2a"), Color("ff8c2a"), Color("5dffb0"), Color("6fb0ff"), Color("ff5a3c"), Color("c98bff")]

## Rooms and tunnels, in the order you come to them.
var rooms: Array[Room] = []
var passages: Array[Passage] = []
var plan: DungeonPlan
## You're inside.
var is_on := false
## The room or tunnel you're in.
var here: Node3D
## The colour of its fires.
var flame := LAMP_COLORS[0]
## Seconds since you came in. All the traps go by this.
var clock := 0.0

var _tasks: Dictionary[Node3D, int] = {} # what's still being drawn
var _weather: Weather
var _player: Player
var _hud: Hud


func set_up(weather: Weather, player: Player, hud: Hud) -> void:
	_weather = weather
	_player = player
	_hud = hud


# --- Digging it -----------------------------------------------------------------------

## Starts digging. It's ready to go into a second or two later.
func prepare(with_seed: int) -> void:
	clear()
	Crags.bump(Vector3.ZERO) # everybody shares this, so it has to be there before the threads start
	plan = DungeonPlan.make(with_seed)
	var random := RandomNumberGenerator.new()
	random.seed = hash([with_seed, "colours"])
	flame = LAMP_COLORS[random.randi() % LAMP_COLORS.size()]
	for each in plan.rooms:
		rooms.append(Room.make(each, self))
	for each in plan.tunnels:
		passages.append(Passage.make(each, self))
	var all: Array[Node3D] = []
	all.append_array(rooms)
	all.append_array(passages)
	for each in all:
		each.hide()
		if each is Room:
			each.made_noise.connect(made_noise.emit)
		add_child(each)
		_tasks[each] = WorkerThreadPool.add_task(each.draft, true, "Digging")


## True when you could go in without seeing any gaps.
func is_ready() -> bool:
	return not rooms.is_empty() and around(rooms[0]).all(func(each: Node3D) -> bool: return each.is_built)


## Turns drawings into rooms, a bit every frame. The closest ones go first.
func dig(at_once := 1) -> void:
	for each: Node3D in _tasks.keys():
		if at_once <= 0:
			return
		if WorkerThreadPool.is_task_completed(_tasks[each]):
			WorkerThreadPool.wait_for_task_completion(_tasks[each])
			_tasks.erase(each)
			each.build()
			at_once -= 1


## Finishes everything right now.
func finish() -> void:
	for each: Node3D in _tasks.keys():
		WorkerThreadPool.wait_for_task_completion(_tasks[each])
		each.build()
	_tasks.clear()


func clear() -> void:
	for each: Node3D in _tasks.keys():
		WorkerThreadPool.wait_for_task_completion(_tasks[each])
	_tasks.clear()
	for each: Node3D in rooms:
		each.queue_free()
	for each: Node3D in passages:
		each.queue_free()
	rooms.clear()
	passages.clear()
	here = null
	plan = null
	is_on = false
	if _weather:
		_weather.gloom = null


# --- Being in it ----------------------------------------------------------------------

func enter() -> void:
	is_on = true
	clock = 0.0
	_go_to(rooms[0])
	_weather.gloom = _gloom()
	var door := rooms[0].plan.doors[0]
	_player.go_ashore(to_global(door.spot - door.out * 2.2 + Vector3.UP * 0.1), rad_to_deg(atan2(door.out.x, door.out.z)))


## Called once a frame, after you've moved.
func update(delta: float) -> void:
	dig()
	if not is_on:
		return
	clock += delta
	var now := _whats_at(_player.global_position)
	if now and now != here:
		_go_to(now)
	_weather.gloom = _weather.gloom.mix(_gloom(), 1.0 - exp(-1.3 * delta))
	for each in around(here):
		if each is Room and each.is_built:
			each.update(delta)


func _whats_at(point: Vector3) -> Node3D:
	if here and here.holds(point):
		return here
	for each in around(here):
		if each.holds(point):
			return each
	return null


## Shows what you can see from here, and hides the rest.
func _go_to(where: Node3D) -> void:
	here = where
	var seen := around(here)
	for each: Node3D in rooms:
		each.visible = each in seen
	for each: Node3D in passages:
		each.visible = each in seen
	if not here.is_known:
		here.is_known = true
		if here is Room:
			here.meet()
			if here.plan.title != "":
				_hud.say(here.plan.title, Hud.GOLD, 2.6)


## Somewhere, and everything you could see from there: the tunnels, and the rooms at their other ends.
func around(where: Node3D) -> Array[Node3D]:
	var list: Array[Node3D] = [where]
	for step in 2:
		for each: Node3D in list.duplicate():
			for next: Hollow in each.plan.neighbours:
				var node: Node3D = rooms[next.index] if next is RoomPlan else passages[plan.tunnels.find(next)]
				if node not in list:
					list.append(node)
	return list


## What the light's like here.
func _gloom() -> Weather.Gloom:
	var look: Hollow.Look = here.plan.look
	match look:
		Hollow.Look.MINE: return Weather.Gloom.new(Color(0.45, 0.46, 0.49), Color(0.42, 0.36, 0.31), Color(0.085, 0.085, 0.09), 80.0)
		Hollow.Look.FOUNDRY: return Weather.Gloom.new(Color(0.49, 0.45, 0.42), Color(0.51, 0.39, 0.30), Color(0.13, 0.09, 0.07), 85.0)
	return Weather.Gloom.new(Color(0.49, 0.42, 0.44), Color(0.58, 0.36, 0.26), Color(0.15, 0.065, 0.05), 80.0)
