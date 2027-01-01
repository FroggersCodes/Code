@tool
class_name SkeletonShip
extends Ship
## A ship crewed by skeletons. It wanders around its patrol, and attacks you or a merchant
## that sails close.

signal noticed_you

enum Mood { PATROL, HUNT, SINK, RISE, DIVE, STOPPED } # only the Kittiwake stops before she sinks

const GUN_RANGE := 115.0
const GOOD_RANGE := 58.0 # they like to fight from about this far away
const ARC := 0.35 # radians either side of straight out
const LAST_GASP := 45.0 # how much hull she's got left then
const LOW := 0.8 # metres lower in the water by the end of that
const HASTE := 0.86 # a little slower than your ship, so you can get away

@export var sight := 230.0
@export var reload := 6.5
@export var damage := 8.0
@export var spread := 0.036

var mood := Mood.PATROL
var patrol: SkeletonPatrol
var prey: Ship # who it's after
var victim: MerchantShip # the merchant it attacked, even if it's fighting you now
var is_spared := false # cannonballs don't do anything to her, because of who's aboard

var _goal := Vector3.INF
var _loading := 0.0
var _is_chasing := false


func _ready() -> void:
	if patrol:
		hull_level = patrol.hull_level
		gun_level = patrol.gun_level
		damage *= patrol.bite
		if is_kittiwake(): # LastWatch looks after everybody on board
			_busy = true
			crew = Crew.NONE
			_busy = false
			has_helmsman = false
			sight = 320.0
	super()
	if patrol and patrol.is_burning:
		add_child(Blaze.make(type))
	if is_kittiwake():
		_light_her_up()


func is_kittiwake() -> bool:
	return patrol != null and patrol.part == Quests.KITTIWAKE


## You can see her windows from a long way off.
func _light_her_up() -> void:
	for spot: Vector3 in [Vector3(0.0, 2.6, type.length * 0.5 + 1.2), Vector3(type.beam * 0.5 + 1.0, 1.8, type.length * 0.3), Vector3(type.beam * -0.5 - 1.0, 1.8, type.length * 0.3),
			Vector3(0.0, type.deck_height + 1.9, model.bell.z - 1.6), Vector3(0.0, type.deck_height + 2.2, type.length * -0.14)]:
		var glow := OmniLight3D.new()
		glow.position = spot
		glow.light_color = Color("ffb648")
		glow.light_energy = 1.5
		glow.omni_range = 9.0
		add_child(glow)


func hurt(amount: float, by: Ship = null) -> void:
	if not (mood == Mood.STOPPED and is_spared):
		super(amount, by)


## The Kittiwake takes her time, so that you can get off.
func haste_to_sink() -> float:
	return lerpf(0.17, 0.8, smoothstep(2.5, 7.0, _sunk)) if is_kittiwake() else 1.0


## Dead in the water, and slowly filling up.
func drift(delta: float) -> void:
	_sunk = move_toward(_sunk, LOW, delta * LOW / 80.0)
	if not is_copy:
		steer(-1.0, 0.0, delta)


func _style() -> ShipPaint.Style:
	if is_kittiwake():
		return ShipPaint.Style.LAMPLIT
	return ShipPaint.Style.CINDER if patrol and patrol.is_burning else super()


## True while it's sailing about, rather than on its way up or down.
func is_afloat() -> bool:
	return visible and mood in [Mood.PATROL, Mood.HUNT, Mood.STOPPED]


## Decides what to do and does it. `targets` is everyone it could go after.
func think(targets: Array[Ship], world: World, battle: Battle, delta: float) -> void:
	_loading -= delta
	var before := prey
	prey = _pick(targets)
	var away := World.flat_distance(position, prey.position) if prey else INF
	if mood == Mood.PATROL and away < sight:
		mood = Mood.HUNT
		_loading = 2.0
		before = null
	elif mood == Mood.HUNT and (away > sight * 1.8 or World.flat_distance(position, patrol.position) > patrol.reach + 420.0):
		mood = Mood.PATROL
		_goal = Vector3.INF

	if mood == Mood.PATROL:
		victim = null
	elif prey is MerchantShip:
		victim = prey
	if mood == Mood.HUNT and prey != before and not prey is MerchantShip:
		noticed_you.emit()

	if mood == Mood.PATROL:
		if _goal == Vector3.INF or World.flat_distance(position, _goal) < 35.0:
			_goal = patrol.next_spot(position, world)
		_sail_for(_goal, 0.55, world, delta)
	elif _should_chase(away):
		# Head for where they're going, not where they are.
		_sail_for(prey.position + prey.velocity() * minf(away / 14.0, 7.0), 1.0, world, delta)
	else:
		_fight(away, world, battle, delta)


## They close in on someone who's running before they turn to shoot.
func _should_chase(away: float) -> bool:
	var running := prey.velocity().dot((prey.position - position).normalized()) > 3.0
	if away > GUN_RANGE * 0.85:
		_is_chasing = true
	elif away < GOOD_RANGE or not running:
		_is_chasing = false
	return _is_chasing


## The closest target. Merchants are easier pickings, but you look like more fun. They don't
## change their minds easily.
func _pick(targets: Array[Ship]) -> Ship:
	var best: Ship = null
	var closest := INF
	for target in targets:
		var away := World.flat_distance(position, target.position) * (1.0 if target is MerchantShip else 0.6) * (0.75 if target == prey else 1.0)
		if away < closest:
			closest = away
			best = target
	return best


## Drifts in or out to a good range while the guns are loading, then turns side-on and fires.
func _fight(away: float, world: World, battle: Battle, delta: float) -> void:
	var to := (prey.position - position) * Vector3(1, 0, 1) / maxf(away, 0.1)
	var lead := ((prey.position + prey.velocity() * away / Battle.SPEED - position) * Vector3(1, 0, 1)).normalized()
	var side_on := lead.cross(Vector3.UP)
	if side_on.dot(forward()) < 0.0:
		side_on = -side_on
	var drift := clampf((away - GOOD_RANGE) / 45.0, -0.8, 0.8) if _loading > 1.5 or away > GUN_RANGE else 0.0
	_sail_for(position + (side_on + to * drift).normalized() * 70.0, 0.8 if drift <= 0.0 else 1.0, world, delta)

	var right := forward().cross(Vector3.UP)
	var off_beam := absf(asin(clampf(lead.dot(forward()), -1.0, 1.0)))
	if _loading <= 0.0 and off_beam < ARC:
		_loading = reload * randf_range(0.9, 1.25)
		battle.broadside(self, signf(right.dot(to)), prey.position + Vector3.UP * _pick_height(), prey.velocity(), damage, spread)


## They mostly go for the hull. If you're getting away, they go for your sails to slow you down.
func _pick_height() -> float:
	var running := prey.velocity().dot((prey.position - position).normalized()) > 3.0
	if prey.sails > 0.4 and prey.torn < 3.0 and randf() < (0.5 if running else 0.2):
		return prey.type.mast_height * 0.5
	return prey.type.deck_height * 0.7


func _sail_for(goal: Vector3, how_fast: float, world: World, delta: float) -> void:
	goal = Pilot.keep_clear(goal, world)
	steer(Pilot.trim_sails(self, how_fast), Pilot.turn_towards(self, Pilot.way_around(self, goal, world)), delta)
	world.keep_afloat(self)
	world.bounce_off_rocks(self)
