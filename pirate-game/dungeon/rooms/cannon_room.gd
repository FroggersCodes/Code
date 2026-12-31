class_name CannonRoom
extends RiddleRoom
## The roof has come down in the doorway, and there's an old cannon pointing at it. Find the powder,
## then a ball. You need both hands to carry them, and somebody's going to object.

const FUSE := 1.7
const AWAY := 1.05 # from the middle of the cannon to its mouth

enum Step { POWDER, BALL, FIRE, LIT }

var step := Step.POWDER

var _gun := Vector2.ZERO
var _stores: Array[Vector2] = [] # where the powder and the balls are
var _carried: Node3D # by you
var _carries := Step.POWDER # what it is
var _wall: Breakable
var _gun_spot: Spot
var _left := 0.0
var _way_on: RoomPlan.Door


func _design() -> void:
	super()
	Kit.draft(&"rubble_plug", Props.rubble_plug)
	Kit.draft(&"powder_keg", Props.powder_keg)
	Kit.draft(&"cannonball", Props.cannonball)
	for door in plan.doors:
		if is_way_on(door):
			_way_on = door
	_gun = Vector2(0.0, 1.6)
	take(_gun, 1.7)
	for i in range(1, 9): # nothing in the line of fire
		take(_gun.lerp(_way_on.at, i / 9.0), 1.1, false)
	model.place = _gun_at()
	Buildings.cannon(model, Color("5c4231"))
	model.place = Transform3D.IDENTITY
	add_box(_gun_at().translated_local(Vector3(0.0, 0.5, 0.1)), Vector3(0.75, 1.0, 1.7))
	var half := plan.outline[0].half
	var corners: Array[Vector2] = []
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var spot := clearest_spot(Vector2(x * (half.x - 2.4), z * (half.y - 3.4)), 0.9)
			corners.append(spot)
	corners.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(plan.doors[0].at) > b.distance_to(plan.doors[0].at))
	_stores = [corners[0], corners[1 if random.randf() < 0.5 else 2]]
	for i in 2:
		take(_stores[i], 1.0)
		model.place = Transform3D(Basis(Vector3.UP, random.randf() * TAU), on_floor(_stores[i]))
		if i == 0:
			for spot: Vector3 in [Vector3(-0.42, 0.0, -0.3), Vector3(0.36, 0.0, -0.36), Vector3(0.02, 0.0, 0.34), Vector3(-0.02, 0.56, -0.12)]:
				Buildings.barrel(model, spot, 0.56, Color("7a4a34"))
		else:
			_stack_balls()
		model.place = Transform3D.IDENTITY
		add_post(on_floor(_stores[i]), 0.7, 0.9)
		add_lamp(on_floor(_stores[i], 2.6), 6.0, 1.6)
	_keep_room_for_the_prize()


func _stack_balls() -> void:
	model.use(Surface.WOOD, Fittings.BLACK_WOOD.lightened(0.1)).box(Vector3(0.0, 0.05, 0.0), Vector3(1.1, 0.1, 1.1), 0.02)
	var before := model.place
	for layer in 3:
		var count := 3 - layer
		for x in count:
			for z in count:
				model.place = before.translated_local(Vector3((x - (count - 1) * 0.5) * 0.27, 0.1 + layer * 0.2, (z - (count - 1) * 0.5) * 0.27))
				Props.cannonball(model)
	model.place = before


## The cannon, pointing at the doorway.
func _gun_at() -> Transform3D:
	var to := _way_on.at - _gun
	return Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), on_floor(_gun))


func _has_gate(_door: RoomPlan.Door) -> bool:
	return false


func _fill() -> void:
	super()
	_wall = Breakable.new()
	_wall.transform = Room.facing_in(_way_on.at, _way_on.way, _way_on.height)
	_wall.health = INF
	_wall.middle = Vector3(0.0, 1.5, 0.3)
	_wall.radius = 1.7
	_wall.add_child(Kit.part(&"rubble_plug", Props.rubble_plug))
	_wall.add_box(Vector3(4.2, 4.0, 1.5))
	_wall.struck.connect(func(where: Vector3) -> void:
		made_noise.emit("thud", where, 0.8)
		if not is_solved:
			dungeon.say("You'd need something a lot bigger to get through that."))
	add_child(_wall)
	add_child(Spot.make("Pick up a keg of powder", on_floor(_stores[0], 0.7), _pick_up.bind(Step.POWDER), 2.2))
	add_child(Spot.make("Pick up a cannonball", on_floor(_stores[1], 0.6), _pick_up.bind(Step.BALL), 2.2))
	_gun_spot = Spot.make("Look at the cannon", _gun_at() * Vector3(0.0, 0.9, -0.5), _use_gun, 2.4)
	add_child(_gun_spot)


func meet() -> void:
	dungeon.explain("The roof's come down in the way on, but that old cannon's pointing right at it.")


func _pick_up(what: Step) -> void:
	if is_solved or _carried or step > Step.BALL:
		return
	if what < step or what > step and dungeon.company().is_empty(): # with a friend, you can bring one each
		dungeon.say("The powder goes in first." if what == Step.BALL else "It's already got powder in it. Now it wants a ball.")
		return
	_carries = what
	_carried = Node3D.new()
	_carried.add_child(Kit.part(&"powder_keg", Props.powder_keg) if what == Step.POWDER else Kit.part(&"cannonball", Props.cannonball))
	_carried.position = Vector3(0.0, -0.86, -0.72) if what == Step.POWDER else Vector3(0.0, -0.58, -0.62)
	dungeon.player.camera.add_child(_carried)
	dungeon.fighter.take(null)
	made_noise.emit("lumber" if what == Step.POWDER else "balls", dungeon.player.global_position, 1.0)
	tell(&"taken", what)


func _drop() -> void:
	if _carried:
		_carried.queue_free()
		_carried = null


func _use_gun() -> void:
	match step:
		Step.POWDER, Step.BALL:
			if _carried and _carries != step:
				dungeon.say("The powder goes in first.")
			elif _carried:
				_drop()
				tell(&"loaded", step)
			else:
				dungeon.explain("It needs powder first, and then a ball. There's some of each in the corners." if step == Step.POWDER else "The powder's in. Now it needs a ball.")
		Step.FIRE:
			tell(&"lit_fuse")


func knows(what: StringName, which: int) -> bool:
	return what == &"lit_fuse" or what in [&"taken", &"loaded"] and which <= Step.BALL or super(what, which)


func allows(what: StringName, which: int) -> bool:
	match what:
		&"loaded": return which == step
		&"lit_fuse": return step == Step.FIRE
	return super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	match what:
		&"taken": # they only mind once for each, so you can put it down to fight
			_wake(2)
			say("They don't like you touching that!", Hud.BAD)
		&"loaded":
			step = (value + 1) as Step
			made_noise.emit("reload", to_global(on_floor(_gun, 0.8)), 1.0)
			if _carried and _carries == value:
				_drop()
				dungeon.say("Somebody's already loaded that.")
		&"lit_fuse":
			step = Step.LIT
			_left = FUSE
			made_noise.emit("sizzle", to_global(on_floor(_gun, 1.0)), 1.3)
			say("Stand back!", Hud.BAD, 1.6)


func update(delta: float) -> void:
	super(delta)
	if _carried and (dungeon.fighter.gear or dungeon.here != self):
		_drop()
		dungeon.say("You put it down to fight.")
	_gun_spot.enabled = step < Step.LIT
	_gun_spot.hold = 0.7 if step == Step.FIRE else 0.0
	_gun_spot.prompt = "Light the fuse" if step == Step.FIRE else "Look at the cannon" if not _carried else "Load the powder" if _carries == Step.POWDER else "Load the ball"
	if step == Step.LIT and not is_solved:
		_left -= delta
		if _left <= 0.0:
			tell(&"solved")


## Bang.
func _solve() -> void:
	var gun := _gun_at()
	var way := gun.basis.z
	var muzzle := gun * Vector3(0.0, 0.7, AWAY)
	made_noise.emit("cannon", to_global(muzzle), 0.9)
	Burst.smoke(self, muzzle, way, 1.0)
	_wall.is_broken = true
	_wall.collision_layer = 0
	_wall.hide()
	var door := _wall.position
	for i in 7:
		Burst.shards(self, door + Vector3((i % 3 - 1) * 0.9, 0.7 + (i / 3) * 1.1, 0.0), Color("625a55"), 11, 2.0)
	if not dungeon.is_catching_up:
		dungeon.fight.explode(to_global(door + Vector3.UP * 1.2), 3.4, 24.0, 120.0)
	shake(0.7)
	super()
