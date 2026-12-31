class_name CrossingRoom
extends Room
## A lake of lava with no bridge. Some have stones to jump across on, and some have slabs that swing on
## chains. Somebody's usually waiting on the far side.

const GAP := 1.95 # metres between one step and the next
const NAMES := {RoomShapes.Crossing.STONES: "Jump across. The cracked stones won't hold you for long.", RoomShapes.Crossing.SLABS: "Jump when the next one swings your way."}

## Where the steps are, in order, starting from the way in.
var steps: Array[Node3D] = []
var edge := 9.0 # how far from the middle dry land starts

var _spots: Array[Dictionary] = []
var _guards: Array[Foe] = []
var _are_up := false
var _prize: Strongbox
var _prize_stone := Vector2.ZERO


# --- Getting it ready -----------------------------------------------------------------

func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	_guards = dungeon.crew.pick(2 if plan.depth < 0.6 else 3, plan.depth, random)
	Skirmish.prepare(_guards, 5.0 + plan.depth * 100.0)


func _design() -> void:
	Kit.draft(&"step_stone", Props.step_stone)
	Kit.draft(&"firm_stone", Props.firm_stone)
	Kit.draft(&"hanging_slab", Props.hanging_slab)
	Strongbox.draft(2)
	edge = plan.ledges[0].shape.half.y + plan.ledges[0].shape.round + plan.ledges[0].slope
	var from := clampf(plan.doors[0].at.x, -4.0, 4.0)
	var to := from
	for door in plan.doors:
		if is_way_on(door):
			to = clampf(door.at.x, -4.0, 4.0)
	if plan.variant == RoomShapes.Crossing.STONES:
		_lay_stones(from, to)
	else:
		_hang_slabs(from, to)


## Enough of them to get across, on a wandering line.
func _lay_stones(from: float, to: float) -> void:
	const WIDE := 1.18
	var count := maxi(ceili((edge * 2.0 - GAP) / (GAP + WIDE * 2.0)), 2)
	var gap := (edge * 2.0 - count * WIDE * 2.0) / (count + 1.0)
	var side := 1.0 if random.randf() < 0.5 else -1.0
	var lone := random.randi_range(1, count - 2) if count > 3 else 1
	for i in count:
		var z := edge - gap * (i + 1.0) - WIDE * (i * 2.0 + 1.0)
		var x := lerpf(from, to, (i + 1.0) / (count + 1.0)) + side * (0.75 if i % 2 else -0.75)
		_spots.append({"at": Vector3(x, random.randf_range(-0.22, -0.04), z), "wide": WIDE + random.randf_range(-0.08, 0.1), "sinks": i % 3 != 1})
		if i == lone: # a chest on its own, off to the side
			var away := -side if absf(x) < 1.0 else -signf(x)
			_prize_stone = Vector2(x + away * (WIDE + 2.0 + 1.35), z)


func _hang_slabs(from: float, to: float) -> void:
	var wide := HangingSlab.HALF * 2.0
	var count := maxi(ceili((edge * 2.0 - GAP) / (GAP + wide)), 2)
	var gap := (edge * 2.0 - count * wide) / (count + 1.0)
	var far := lerpf(2.0, 2.7, plan.depth)
	var side := 1.0 if random.randf() < 0.5 else -1.0
	for i in count:
		var z := edge - gap * (i + 1.0) - wide * (i + 0.5)
		var x := lerpf(from, to, (i + 1.0) / (count + 1.0))
		_spots.append({"at": Vector3(x, 0.0, z), "swing": Vector3(far * side, 0.0, 0.0), "beat": i * 0.27})
		if i == count / 2:
			_prize_stone = Vector2(x + side * (far + HangingSlab.HALF + 1.7 + 1.35), z)


func _fill() -> void:
	for spot in _spots:
		if spot.has("sinks"):
			var stone := FloatStone.make(spot.at, spot.wide, spot.sinks)
			stone.made_noise.connect(made_noise.emit)
			steps.append(stone)
			add_child(stone)
		else:
			var slab := HangingSlab.make(spot.at, spot.swing, lerpf(6.4, 5.2, plan.depth), spot.beat)
			steps.append(slab)
			add_child(slab)
	if plan.room_at(_prize_stone) > 1.2:
		add_child(FloatStone.make(Vector3(_prize_stone.x, -0.1, _prize_stone.y), 1.35, false))
		_prize = Strongbox.make(2, Transform3D(Basis(Vector3.UP, -signf(_prize_stone.x) * PI * 0.5), Vector3(_prize_stone.x + signf(_prize_stone.x) * 0.55, -0.1, _prize_stone.y)))
		_prize.opened.connect(tell.bind(&"opened"))
		add_child(_prize)


# --- While you're here ----------------------------------------------------------------

func meet() -> void:
	dungeon.explain(NAMES[plan.variant])


func update(delta: float) -> void:
	super(delta)
	for step in steps:
		if step is FloatStone:
			step.update(dungeon.player, delta)
		else:
			step.update(dungeon.player, dungeon.clock)
	if not _are_up and dungeon.here == self and spot_of(dungeon.player.global_position).y < -edge * 0.1:
		tell(&"guards")


func _on_told(what: StringName, value: Variant) -> void:
	super(what, value)
	match what:
		&"guards":
			_are_up = true
			for foe in _guards:
				var where := somewhere(dungeon.player.global_position, 7.0, Vector2(0.0, -edge - 4.0), 5.0)
				var guardian := dungeon.fight.add(foe, self, where)
				Burst.clods(dungeon.fight, guardian.position, Color("5d5148"))
				made_noise.emit("dig", guardian.position, 0.65)
		&"opened":
			_prize.open()
			made_noise.emit("treasure", _prize.global_position, 1.0)
			dungeon.find_gold(random.randi_range(25, 45) + int(plan.depth * 40.0))
			if random.randf() < 0.5:
				dungeon.find_good(PEARL)
