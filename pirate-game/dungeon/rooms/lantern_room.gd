class_name LanternRoom
extends RiddleRoom
## A floor of plates, and only some of them are safe. A little fish with a lantern swims the way for you, over and
## over, until you put your foot on the first one. Then you're on your own.

const ACROSS := 5
const DEEP := 6
const APART := Vector2(2.95, 2.6) # metres
const HALF := 1.12 # of a plate
const PACE := 2.3 # metres a second, the fish
const RESTS := 1.6 # seconds before it starts again
const STING := 12.0

var path: Array[Vector2i] = []
## How many you've got right so far.
var done := 0

var _rings: Array[MeshInstance3D] = []
var _fish := Node3D.new()
var _along := 0.0 # metres
var _asked := -1 # the last one you stood on, which the leader may not have heard about yet
var _asleep := false # they've gone dark, and they won't sting again until you're back where you came in
var _sorry := 0.0 # seconds since you were thrown out


func _design() -> void:
	super()
	Kit.draft(&"plate", RiddleProps.plate)
	Kit.draft(&"plate_ring", RiddleProps.plate_ring)
	Kit.draft(&"guide", RiddleProps.guide)
	var at := Vector2i(random.randi() % ACROSS, 0)
	path.append(at)
	while true:
		var side := 1 if random.randf() < 0.5 else -1
		for i in random.randi_range(0, 2): # some steps to the side, and then one forwards
			if at.x + side >= 0 and at.x + side < ACROSS:
				at.x += side
				path.append(at)
		if at.y == DEEP - 1:
			break
		at.y += 1
		path.append(at)
	for x in ACROSS:
		for y in DEEP:
			take(middle_of(Vector2i(x, y)), 1.3, false)
	_prize_spot = clearest_spot(Vector2(0.0, -plan.outline[0].half.y + 2.4), 1.0)
	take(_prize_spot, 0.9, false)


## Where a plate is. The first row's the closest to the door you come in by.
func middle_of(plate: Vector2i) -> Vector2:
	return Vector2((plate.x - (ACROSS - 1) * 0.5) * APART.x, ((DEEP - 1) * 0.5 - plate.y) * APART.y)


func _fill() -> void:
	super()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = Kit.mesh(&"plate", RiddleProps.plate)
	many.instance_count = ACROSS * DEEP
	for i in many.instance_count:
		@warning_ignore("integer_division")
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, on_floor(middle_of(Vector2i(i % ACROSS, i / ACROSS)))))
		many.set_instance_color(i, Color.WHITE)
	var plates := MultiMeshInstance3D.new()
	plates.multimesh = many
	add_child(plates)
	for plate in path:
		var ring := Props.glowing(Kit.mesh(&"plate_ring", RiddleProps.plate_ring), Color("6ff5de"))
		ring.position = on_floor(middle_of(plate))
		ring.hide()
		_rings.append(ring)
		add_child(ring)
	_fish.add_child(Kit.part(&"guide", RiddleProps.guide))
	var light := OmniLight3D.new()
	light.light_color = Color("ffdf8a")
	light.light_energy = 2.2
	light.omni_range = 5.0
	light.position = Vector3(0.0, 0.3, -0.7)
	_fish.add_child(light)
	_fish.scale = Vector3.ONE * 1.25
	add_child(_fish)


func meet() -> void:
	dungeon.explain("Most of these plates sting. Watch where the lantern fish swims, and then walk the same way.", 9.0)


## Which plate this is on, or (-1, -1).
func plate_under(feet: Vector3) -> Vector2i:
	var spot := spot_of(feet)
	for x in ACROSS:
		for y in DEEP:
			var to := spot - middle_of(Vector2i(x, y))
			if maxf(absf(to.x), absf(to.y)) < HALF and to.length() < HALF * 1.15:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func knows(what: StringName, which: int) -> bool:
	return what == &"light" and which < path.size() or what == &"out" or super(what, which)


func allows(what: StringName, which: int) -> bool:
	match what:
		&"light": return not is_solved and which == done
		&"out": return not is_solved
	return super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	match what:
		&"light":
			done = value + 1
			_rings[value].show()
			made_noise.emit("chime", to_global(_rings[value].position), 0.75 + 0.05 * done)
			if done == path.size():
				tell(&"solved")
		&"out":
			done = 0
			_asleep = true
			_along = -PACE
			_asked = -1
			for ring in _rings:
				ring.hide()
			say("Wrong plate. They'll stay dark until you've dealt with whatever heard you.", Hud.BAD, 4.0)
			_mistake()


func sum_up() -> int:
	return done


func catch_up(sum: int) -> void:
	done = clampi(sum, 0, path.size())
	for i in _rings.size():
		_rings[i].visible = i < done


func update(delta: float) -> void:
	super(delta)
	_sorry += delta
	_swim(delta)
	var you := dungeon.player
	if is_solved or dungeon.here != self or not you.is_on_floor() or you.has_fallen:
		return
	var plate := plate_under(you.global_position)
	var is_at_start := spot_of(you.global_position).y > middle_of(Vector2i.ZERO).y + HALF
	if not standing().is_empty(): # you've got enough to worry about
		_asleep = not is_at_start
		return
	if is_at_start:
		_asleep = false
	var next := maxi(done, _asked + 1)
	if plate.x < 0 or path.slice(0, next).has(plate):
		return
	if next < path.size() and plate == path[next]:
		_asked = next
		_asleep = false # so you can't just try them all
		tell(&"light", next)
	elif _sorry > 1.0 and not _asleep:
		_sorry = 0.0
		_throw_out(you)
		tell(&"out")


## Back to the door, with a sting.
func _throw_out(you: Player) -> void:
	made_noise.emit("zap", you.global_position, 0.9)
	dungeon.hurt_you(STING, you.global_position + Vector3.DOWN)
	Burst.bubbles(self, to_local(you.global_position), Vector3.UP, 1.3)
	var door := plan.doors[0]
	var back := door.at - door.way * 2.2
	you.velocity = Vector3.ZERO
	you.global_position = to_global(on_floor(back, 0.1))


func _swim(delta: float) -> void:
	var long := 0.0
	for i in range(1, path.size()):
		long += middle_of(path[i]).distance_to(middle_of(path[i - 1]))
	if done > 0 or is_solved: # it waits at the far end
		_along = minf(_along + PACE * 2.0 * delta, long)
	else:
		_along += PACE * delta
		if _along > long + PACE * RESTS:
			_along = -PACE * 0.8
	var left := clampf(_along, 0.0, long)
	var i := 1
	while i < path.size() - 1 and left > middle_of(path[i]).distance_to(middle_of(path[i - 1])):
		left -= middle_of(path[i]).distance_to(middle_of(path[i - 1]))
		i += 1
	var from := middle_of(path[i - 1])
	var to := middle_of(path[i])
	var spot := from.move_toward(to, left)
	_fish.position = on_floor(spot, 0.95 + 0.07 * sin(dungeon.clock * 2.6))
	_fish.rotation.y = lerp_angle(_fish.rotation.y, atan2(from.x - to.x, from.y - to.y), 1.0 - exp(-7.0 * delta))
	_fish.visible = _along > -0.1 and _along < long + PACE * 0.7 or done > 0 or is_solved
