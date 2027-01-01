class_name AnglerRoom
extends BeastRoom
## The dark with teeth in it. Its hide's thick, but it isn't clever: stand in front of a rock, and get out of the way.

const ROCKS := 5
const CELLS := 128 # a place is sent in half metres
const TURNS := 128
const LONGS := 64 # and how far it goes in metres
const QUICK := 2 # twice as fast, when it's angry

var fish := Angler.new()
var rocks: Array[Vector2] = []

var _crew: Array[Foe] = []
var _next_charge := 5.0
var _in_a_row := 0


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	beast = fish
	_name_it("Old Lantern-Jaw", 900.0)
	_crew = dungeon.crew.pick(5, 0.7, random)
	cast.append_array(_crew)


func _design() -> void:
	Angler.draft()
	var turn := random.randf() * TAU
	for i in ROCKS:
		var way := Vector2.from_angle(turn + TAU * i / ROCKS)
		var spot := clearest_spot(Vector2(way.x * 6.2, way.y * 9.0), 1.6)
		take(spot, 1.5)
		rocks.append(spot)
		model.place = Transform3D(Basis(Vector3.UP, random.randf() * TAU), on_floor(spot))
		BeastProps.tooth_rock(model)
		add_post(on_floor(spot), 1.1, 6.0)
	model.place = Transform3D.IDENTITY
	for i in 5:
		var spot := clearest_spot(Vector2.from_angle(turn + 0.6 + TAU * i / 5.0) * 11.0, 0.9)
		take(spot, 0.9, false)
		model.place = Transform3D(Basis(Vector3.UP, i * 1.3), on_floor(spot))
		if i % 2 == 0:
			AbyssProps.ribs(model)
		else:
			AbyssProps.skulls(model)
	model.place = Transform3D.IDENTITY


func _fill() -> void:
	super()
	fish.made_noise.connect(made_noise.emit)
	fish.rammed.connect(_on_rammed)
	_add_beast()


func _begin() -> void:
	super()
	shake(0.5)
	fish.arrive(dungeon.clock)
	made_noise.emit("roar", fish.global_position, 0.9)
	say("That light isn't a lamp.", Hud.BAD, 4.5)
	explain("Stand in front of a rock, and jump aside when it charges. Its hide's soft when it's stunned.", 9.0)


func _why_not() -> String:
	return "Its hide's too thick. Make it swim into a rock!"


func _on_rammed(where: Vector3) -> void:
	made_noise.emit("boom", where, 0.8)
	Burst.dust(self, to_local(where), Color("6d6a63"), 2.4)
	Burst.shards(self, to_local(where), Color("6d6a63"), 18)
	if dungeon.here == self:
		shake(0.8)
	say("It's stunned! Now!", Hud.GOLD, 2.5)


func _fight_on(delta: float) -> void:
	_watch_it()
	if beast.health <= 0.0:
		tell(&"won")
		return
	if fish.doing not in [Angler.Doing.CIRCLING, Angler.Doing.TIRED]:
		return
	_next_charge -= delta
	if _in_a_row > 0 and fish.doing == Angler.Doing.TIRED and fish._time > 0.35 or _next_charge <= 0.0 and fish.doing == Angler.Doing.CIRCLING:
		_aim()


## Works out a line that goes through somebody, and where it ends.
func _aim() -> void:
	var targets := dungeon.people_by(self, true)
	if targets.is_empty():
		_next_charge = 1.0
		return
	if _in_a_row > 0:
		_in_a_row -= 1
	elif part == 2:
		_in_a_row = 2
	_next_charge = [3.4, 2.8, 2.6][part]
	var you := spot_of(dungeon.heading(targets.pick_random(), 0.45))
	var here := Vector2(fish.position.x, fish.position.z)
	if here.distance_to(you) < 5.0: # it needs a run-up
		here = you + (here - you).normalized() * 7.0 if here.distance_to(you) > 0.5 else you + Vector2(0.0, 7.0)
	for i in 12: # somewhere it fits
		if can_stand(to_global(on_floor(here))) and rocks.all(func(rock: Vector2) -> bool: return rock.distance_to(here) > 2.6):
			break
		here = you + (here - you).rotated(0.5)
	var cell := Vector2i(((here + Vector2.ONE * CELLS * 0.25) * 2.0).round()).clampi(0, CELLS - 1)
	var from := Vector2(cell) * 0.5 - Vector2.ONE * CELLS * 0.25
	var turn := posmod(roundi(atan2(from.x - you.x, from.y - you.y) / TAU * TURNS), TURNS)
	var ahead := Vector2(0.0, -1.0).rotated(-TAU * turn / TURNS)
	var long := 3
	var hits := false
	while long < LONGS - 1:
		var nose := from + ahead * (long + 2.4)
		if rocks.any(func(rock: Vector2) -> bool: return rock.distance_to(nose) < 1.9):
			hits = true
			break
		if not holds(to_global(on_floor(nose)), 0.6):
			break
		long += 1
	var is_quick := _in_a_row > 0 or part == 2
	tell(&"guns", cell.x + CELLS * (cell.y + CELLS * (turn + TURNS * (long + LONGS * (int(hits) + QUICK * int(is_quick))))))


func knows(what: StringName, which: int) -> bool:
	return what == &"guns" and which < CELLS * CELLS * TURNS * LONGS * 4 or super(what, which)


@warning_ignore("integer_division")
func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if what != &"guns":
		return
	var spot := Vector2(value % CELLS, value / CELLS % CELLS) * 0.5 - Vector2.ONE * CELLS * 0.25
	value /= CELLS * CELLS
	var way := TAU * (value % TURNS) / TURNS
	value /= TURNS
	fish.charge(Vector3(spot.x, 0.0, spot.y), way, value % LONGS, value / LONGS % 2 == 1, 0.85 if value / LONGS >= QUICK else 1.25)


func _get_worse(which: int) -> void:
	super(which)
	heal(30.0)
	made_noise.emit("roar", ears(), 0.7)
	if which == 1:
		call_in(enough(_crew.slice(0, 3)))
		say("The little ones are coming to eat what it leaves.", Hud.BAD, 3.5)
	else:
		call_in(enough(_crew.slice(3, 5)))
		say("It's stopped being careful!", Hud.BAD, 3.5)


func _finish() -> void:
	fish.die()
	super()


func catch_up(_sum: int) -> void:
	if stage == Stage.FIGHTING:
		fish.arrive(dungeon.clock)


func update(delta: float) -> void:
	super(delta)
	fish.update(dungeon, delta)
