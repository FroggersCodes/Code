class_name Doorman
extends Node
## Ambrose Tull, who's been locked out of the Drowned King's palace for four hundred years. Once you've used the forge
## hammer he comes knocking on your hull, out at sea, at night. He tells you about the king in shadows on your sail, and
## then he stands next to your wheel and points at what's left of the key. What he says is in story/words.txt.

signal knocked(time: int) # the first time, the second time...
signal found(where: Vector3) # he's found one of the three captains, right under you
signal went_home # he's staying with you, for good

const WAIT := 16.0 # seconds of peace and quiet on a dark sea before he knocks
const AGAIN := 9.0 # and between one lot of knocks and the next
const DARK := 0.6
const LEAST := 430.0 # metres to wherever he's pointing
const MOST := 720.0
const ROOM := 32.0
const HERE := 62.0 # close enough
const SETTLE := 1.2 # seconds on deck before he says anything
const BY_THE_REEF := 330.0
const TEETH := 0.75 # seconds that they go on for
const KNOCK := "tull.knock"
const HOME := "tull.home"

## Plays a scene on deck. Main does that.
var play := Callable() # (title, then, guest)
var is_quiet := func() -> bool: return true # nobody's shooting at you
var dock := Callable() # he comes aboard for good

var _captain: Captain
var _ship: Ship
var _player: Player
var _quests: Quests
var _hud: Hud
var _sounds: Sounds
var _drowned: DrownedShips
var _calm := 0.0
var _knocks := 0
var _next_knock := 0.0
var _goal := Vector3.INF # where the next captain is lying
var _since_found := INF # seconds
var _wreck: SunkenWreck # or the ship they went down with, once she's up
var _next_chatter := 2.0
var _chattering := 0.0
var _on_deck := 0.0


func set_up(captain: Captain, ship: Ship, player: Player, quests: Quests, hud: Hud, sounds: Sounds, drowned: DrownedShips) -> void:
	_captain = captain
	_ship = ship
	_player = player
	_quests = quests
	_hud = hud
	_sounds = sounds
	_drowned = drowned
	drowned.rose.connect(func(wreck: SunkenWreck) -> void:
		if _goal != Vector3.INF and World.flat_distance(wreck.position, _goal) < 2.0:
			_wreck = wreck)
	drowned.went_down.connect(func(wreck: SunkenWreck) -> void:
		if wreck == _wreck: # you'll find them somewhere else
			_forget())


static func is_with(captain: Captain) -> bool:
	return Shipmate.DOORMAN in captain.crew


## He's done with pointing, so he can help with the cannons.
static func is_home(captain: Captain) -> bool:
	return HOME in captain.heard


## You need pieces of the key, either for the first time or to go back down.
func _is_looking() -> bool:
	return _quests.step(Quests.Job.KING) == "pieces" or _quests.step(Quests.Job.COURT) == "again" and _quests.pieces() < Smithing.KEY_PIECES


func update(delta: float) -> void:
	var is_aboard := _player.is_aboard() and _player.ship == _ship and _ship.hull > 0.0
	if not is_with(_captain):
		_wait_for_night(is_aboard, delta)
		return
	_knocks = 0
	_have_a_word(is_aboard, delta)
	_show_the_way(is_aboard, delta)


# --- Somebody's knocking --------------------------------------------------------------

func _wait_for_night(is_aboard: bool, delta: float) -> void:
	# If you got into the palace without him, he'll come and ask how it went.
	var is_wanted := _quests.step(Quests.Job.KING) == "knock" or _captain.has_forged and _captain.count_beaten(Quests.DROWNED) > 0
	var is_time: bool = is_wanted and is_aboard and _ship.moored_at == null and Weather.darkness > DARK and is_quiet.call()
	if not is_time:
		_calm = 0.0
		if Weather.darkness < DARK * 0.5 or not is_aboard:
			_knocks = 0
		return
	_calm += delta
	if _calm < WAIT or _player.frozen:
		return
	_next_knock -= delta
	if _next_knock > 0.0:
		return
	_next_knock = AGAIN
	_knocks += 1
	var who := Shipmate.of(Shipmate.DOORMAN)
	Person.prepare(who.kind, who.look, CoralBones.DOORMAN, Outfit.Item.NONE, 3.0)
	_sounds.play_at("knocks", _ship.to_global(at_the_ladder()), 1.3)
	knocked.emit(_knocks)
	match _knocks:
		1: _hud.say("Knock. Knock. Knock.", Hud.PLAIN, 5.0)
		2: _hud.say("It's coming from the outside of the hull.", Hud.PLAIN, 5.0)
		_: _hud.say("Somebody's at the ladder. They're still knocking.", Hud.PLAIN, 5.0)


func is_knocking() -> bool:
	return _knocks > 0


func at_the_ladder() -> Vector3:
	return _ship.model.keep_on_deck(_ship.model.gangway, 0.3)


## You've looked over the side.
func answer() -> void:
	var who := Shipmate.of(Shipmate.DOORMAN)
	var guest := Person.make(who.kind, who.look)
	guest.voice = who.id
	guest.rank = CoralBones.DOORMAN
	guest.position = at_the_ladder()
	guest.position.y = _ship.model.floor_at(guest.position)
	guest.rotation.y = PI * 0.5 * signf(guest.position.x)
	_ship.add_child(guest)
	play.call(KNOCK, func() -> void:
		_knocks = 0
		_captain.heard.append(KNOCK)
		_captain.knows_the_king = true
		_captain.hear_of(Quests.DROWNED)
		dock.call(who), guest)


# --- What he's got to say -------------------------------------------------------------

## Which scene he's waiting to have with you, or "".
func wants_to_say() -> String:
	var step := _quests.step(Quests.Job.KING)
	if _captain.count_beaten(Quests.DROWNED) > 0:
		return "" if is_home(_captain) else HOME
	var title := ""
	if step == "reef" and World.flat_distance(_ship.position, _reef()) < BY_THE_REEF:
		title = "tull.door"
	elif _quests.pieces() > 0 and step in ["pieces", "key"]:
		title = "tull.piece.%d" % mini(_quests.pieces(), Smithing.KEY_PIECES)
	return title if title not in _captain.heard else ""


func _have_a_word(is_aboard: bool, delta: float) -> void:
	var title := wants_to_say()
	var is_ready: bool = title != "" and is_aboard and _player.mode == Player.Mode.DECK and not _player.frozen and is_quiet.call()
	_on_deck = _on_deck + delta if is_ready else 0.0
	if _on_deck > SETTLE:
		_on_deck = 0.0
		play.call(title, func() -> void:
			_captain.heard.append(title)
			if title == HOME:
				went_home.emit(), null)


# --- Where he's pointing --------------------------------------------------------------

## Where he wants you to go, or Vector3.INF.
func target() -> Vector3:
	if is_instance_valid(_wreck) and _wreck.seconds_left() > 0.0:
		return _wreck.position
	if _is_looking():
		return _goal
	return _reef() if _quests.step(Quests.Job.KING) == "reef" else Vector3.INF


func _reef() -> Vector3:
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if gate.delve == Quests.DROWNED:
			return gate.global_position
	return Vector3.INF


func _forget() -> void:
	_goal = Vector3.INF
	_wreck = null


func _show_the_way(is_aboard: bool, delta: float) -> void:
	var is_looking := _is_looking()
	if is_instance_valid(_wreck) and (not _wreck.piece.enabled or _wreck.seconds_left() <= 0.0):
		_forget() # you've got what she had
	if is_looking and is_aboard and not _ship.moored_at and _goal == Vector3.INF:
		_goal = _drowned.find_a_place(_ship.position, LEAST, MOST)
	elif not is_looking and not is_instance_valid(_wreck):
		_goal = Vector3.INF
	var to := target()
	_ship.lookout = atan2(_ship.position.x - to.x, _ship.position.z - to.z) if to != Vector3.INF and not _ship.moored_at else INF
	var him := _ship.doorman()
	if him:
		_chattering -= delta
		if not him.is_acting:
			him.mouth = 0.5 + 0.5 * sin(_chattering * 75.0) if _chattering > 0.0 else -1.0
	if not is_looking or not is_aboard or to == Vector3.INF or _ship.moored_at or _player.frozen:
		return
	var away := World.flat_distance(_ship.position, to)
	_since_found += delta
	if away < HERE and not is_instance_valid(_wreck) and _since_found > 1.5: # it can take a moment when you're with friends
		_since_found = 0.0
		for wreck in _drowned.wrecks: # there's one here already
			if World.flat_distance(wreck.position, to) < DrownedShips.ROOM * 2.0 and wreck.seconds_left() > 0.0 and wreck.piece.enabled:
				_wreck = wreck
				return
		_hud.say("Tull: \"Here! Stop, please! They're right underneath us!\"", Hud.GOLD, 5.0)
		_goal = _to_one_side(to)
		found.emit(_goal)
		return
	_next_chatter -= delta
	if _next_chatter <= 0.0 and him:
		_next_chatter = TEETH + chatter_every(away)
		_chattering = TEETH
		_sounds.play_at("rattle", him.global_position + Vector3.UP * 1.6, 1.3, lerpf(1.2, 0.9, clampf(away / MOST, 0.0, 1.0)))


## She shouldn't come up right in front of you.
func _to_one_side(spot: Vector3) -> Vector3:
	var ahead := _ship.forward()
	var right := ahead.cross(Vector3.UP)
	var side := signf((spot - _ship.position).dot(right) + 0.01)
	for way: float in [side, -side]:
		var better := (_ship.position + ahead * 54.0 + right * 30.0 * way) * Vector3(1, 0, 1)
		if _drowned.has_room(better):
			return better
	return spot


## Seconds of quiet between one chatter of his teeth and the next.
static func chatter_every(away: float) -> float:
	return lerpf(0.05, 5.5, clampf((away - HERE) / (MOST - HERE), 0.0, 1.0))
