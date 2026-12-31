class_name FightRoom
extends Room
## A room that shuts its gates behind you, and only opens them again when you've won.

enum Stage { QUIET, FIGHTING, WON }

const INSIDE := 3.4 # metres you have to come in before it starts
const PAUSE := 2.6 # seconds between waves

var stage := Stage.QUIET
## The chest you win, and where it comes up.
var prize: Strongbox
var prize_rank := 2
var prize_spot := Vector2.ZERO
## Everyone who's going to be in this fight, so they can be drawn in good time.
var cast: Array[Foe] = []

var _coming: Array[Foe] = []
var _next_one := 0.0


# --- Getting it ready -----------------------------------------------------------------

func _design() -> void:
	Strongbox.draft(prize_rank)
	prize_spot = clearest_spot(Vector2(0.0, -2.0), 1.4)
	take(prize_spot, 1.1, false)


## The open spot closest to somewhere, with this much room round it.
func clearest_spot(near: Vector2, around: float) -> Vector2:
	for ring in 24:
		for i in 16:
			var spot := near + Vector2.from_angle(TAU * i / 16.0 + ring) * ring * 0.6
			if is_free(spot, around) and not is_near_door(spot, 4.5) and plan.room_at(spot) > around + 0.6:
				return spot
	return near


func _has_gate(door: RoomPlan.Door) -> bool:
	return door.tunnel != null and not door.tunnel.is_secret


# --- The fight ------------------------------------------------------------------------

func update(delta: float) -> void:
	super(delta)
	match stage:
		Stage.QUIET:
			if holds(dungeon.player.global_position, INSIDE):
				tell(&"begin")
		Stage.FIGHTING:
			_send_them_in(delta)
			_fight_on(delta)


## Everyone's here or on their way.
func foes_left() -> int:
	return standing().size() + _coming.size() + dungeon.rising_in(self)


func is_calm() -> bool:
	return stage != Stage.FIGHTING


## The skeletons that are up and about in this room.
func standing() -> Array[Guardian]:
	return dungeon.fight.standing().filter(func(guardian: Guardian) -> bool: return guardian.ground() == self)


func call_in(foes: Array) -> void:
	_coming.append_array(foes)


func _send_them_in(delta: float) -> void:
	_next_one -= delta
	if _coming.is_empty() or _next_one > 0.0:
		return
	_next_one = randf_range(0.3, 0.6)
	bring_in(_coming.pop_front(), somewhere(dungeon.player.global_position, 6.0))


func bring_in(foe: Foe, where: Vector3) -> Guardian:
	var guardian := dungeon.fight.add(foe, self, where)
	Burst.clods(dungeon.fight, guardian.position, Color("5d5148"))
	made_noise.emit("dig", guardian.position, 0.65)
	return guardian


func _on_told(what: StringName, value: Variant) -> void:
	super(what, value)
	match what:
		&"begin":
			if stage == Stage.QUIET:
				stage = Stage.FIGHTING
				dungeon.busy = self
				shut_gates()
				_begin()
		&"won":
			if stage == Stage.FIGHTING:
				stage = Stage.WON
				dungeon.busy = null
				dungeon.hud.show_struggle("")
				lift_gates()
				_finish()
		&"opened":
			prize.open()
			_share_out()


## What happens first.
func _begin() -> void:
	pass


## Called every frame of the fight. It calls tell(&"won") when it's over.
func _fight_on(_delta: float) -> void:
	pass


func _finish() -> void:
	for guardian in standing():
		guardian.crumble()
	dungeon.heal(40.0)
	dungeon.player.shake(0.3)
	add_prize()
	prize.rise()


func add_prize() -> void:
	prize = Strongbox.make(prize_rank, transform.affine_inverse() * facing_you(prize_spot))
	prize.opened.connect(tell.bind(&"opened"))
	add_child(prize)


## Standing at a spot and turned towards you.
func facing_you(spot: Vector2) -> Transform3D:
	var here := to_global(on_floor(spot))
	var to := (dungeon.player.global_position - here) * Vector3(1, 0, 1)
	return Transform3D(Basis(Vector3.UP, atan2(to.x, to.z)), here)


## What's in the chest.
func _share_out() -> void:
	made_noise.emit("treasure", prize.global_position, 1.0)
	dungeon.find_gold(random.randi_range(45, 75) + int(plan.depth * 70.0))
