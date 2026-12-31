@tool
class_name MerchantShip
extends Ship
## A friendly ship carrying cargo from village to village. Its crew waves when you pass, and
## calls for help when skeletons attack.

signal hailed
signal called_for_help

const PACE := 0.62 # they're in no hurry
const RUN := 0.72 # a full hold is heavy, so they can't get away on their own
const WAVE_FROM := 65.0
const SHOT_DAMAGE := 3.0

var from_village: Village
var to_village: Village
var hunter: Ship # who's after them

var _waiting := 0.0 # seconds left at anchor
var _hailed := 0.0
var _loading := 0.0


## Only skeletons can hurt them, so you can't sink one by mistake.
func hurt(amount: float, by: Ship = null) -> void:
	if by and by.crew == Crew.SKELETONS:
		super(amount, by)


## Calls for help if somebody has just started chasing them, unless that's old news.
func notice(chased_by: Ship, is_news := false) -> void:
	if chased_by and not hunter and not is_news:
		called_for_help.emit()
	hunter = chased_by


func think(chased_by: Ship, world: World, battle: Battle, delta: float) -> void:
	_loading -= delta
	if chased_by and not hunter:
		_waiting = 0.0
		anchored = false
	notice(chased_by)
	if hunter:
		_fight_back(battle)
	elif _waiting > 0.0:
		_waiting -= delta
		anchored = _waiting > 0.0
		steer(Pilot.trim_sails(self, 0.0), 0.0, delta)
		return

	var goal := roads(to_village)
	var away := World.flat_distance(position, goal)
	steer(Pilot.trim_sails(self, 1.0 if hunter else 0.85 if away > 70.0 else 0.35),
			Pilot.turn_towards(self, Pilot.way_around(self, goal, world)), delta)
	world.keep_afloat(self)
	world.bounce_off_rocks(self)
	if away < 16.0:
		_waiting = randf_range(30.0, 70.0)
		hull = max_hull()
		torn = 0.0
		var next := get_tree().get_nodes_in_group("villages").filter(func(village: Village) -> bool:
			return village != to_village and village != from_village)
		from_village = to_village
		to_village = next.pick_random()


## Where they drop anchor: near the pier, but out of your way.
static func roads(village: Village) -> Vector3:
	return village.to_global(Vector3(-34.0, 0.0, village.pier_end + 38.0))


func _fight_back(battle: Battle) -> void:
	var to := (hunter.position - position) * Vector3(1, 0, 1)
	var is_side_on := absf(to.normalized().dot(forward())) < 0.45
	if _loading > 0.0 or to.length() > 95.0 or not is_side_on:
		return
	_loading = randf_range(8.0, 11.0)
	battle.broadside(self, signf(forward().cross(Vector3.UP).dot(to)), hunter.position + Vector3.UP * 1.5, hunter.velocity(), SHOT_DAMAGE, 0.05)


func wave_at(player_ship: Ship, delta: float) -> void:
	_hailed -= delta
	var is_close := player_ship != null and distance_to(player_ship.position) < WAVE_FROM
	for person in people:
		person.is_watching = is_close
		if is_close:
			person.watching = player_ship.position + Vector3.UP * 3.0
		if person.pose != Person.Pose.STEER:
			person.pose = Person.Pose.WAVE if is_close and not hunter else Person.Pose.STAND
	if is_close and not hunter and _hailed <= 0.0:
		_hailed = 90.0
		hailed.emit()
