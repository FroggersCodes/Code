class_name Porter
extends Node3D
## Everything that has to be carried to a ship by hand: chests, idols and crates. They can be lying about, floating in
## the sea, on somebody's deck, or in somebody's arms.

signal appeared(burden: Burden) # you've found something new
signal asked(burden: Burden) # you want it, but a friend could be reaching for it too
signal lifted(burden: Burden) # it's in your arms now
signal set_down(burden: Burden) # out of your arms
signal gone(burden: Burden) # it's been put away or sold
signal stowed(prize: Prize) # on your shelves, on the railing, in your hold or in your satchel
signal changed # what's yours isn't the same as it was

const MOST := 48 # things lying about before the oldest ones disappear
const AHEAD := 0.95 # metres in front of you that you put things down
const DROP := 5.0 # the furthest something falls
const DECK_REACH := 1.7
const HAUL_REACH := 3.0 # how close to the hull things have to float for your crew to pull them out
const ANNOUNCED := 4000000 # numbers for each seat
const BELOW := 250.0 # anything higher up than this is in a dungeon, which is above the clouds so that it's out of the way

var burdens: Array[Burden] = []
## What's in your arms, or null.
var yours: Burden
## Says whether something can lie at a place, so that nothing ends up in the lava.
var is_safe := Callable()

var _party: Party
var _player: Player
var _fighter: Fighter
var _captain: Captain
var _hud: Hud
var _ocean: Ocean
var _count := randi() % 3900000 # somebody else could have had your seat before you
var _hauling := -1 # what your crew's pulling out of the water, so it goes straight to where it belongs
var _before: Gear # what you were holding when you picked it up
var _solid_ground := Vector3.INF # the last safe place you stood
var _knows_how := false


func set_up(party: Party, player: Player, fighter: Fighter, captain: Captain, hud: Hud, ocean: Ocean) -> void:
	_party = party
	_player = player
	_fighter = fighter
	_captain = captain
	_hud = hud
	_ocean = ocean


# --- Things that turn up --------------------------------------------------------------

## Something new, lying there for anybody to pick up, or it will be in `later` seconds.
func leave(prize: Prize, where: Transform3D, afloat := false, is_lost := false, later := 0.0) -> Burden:
	_count += 1
	var burden := add(prize, _party.seat * ANNOUNCED + _count)
	burden.lie(where, null, afloat)
	burden.is_lost = is_lost
	if later > 0.0:
		burden.wait(later)
	_tidy_up()
	appeared.emit(burden)
	return burden


## Something you've just found goes straight into your arms, or into your satchel if it's small. Returns false if you're
## already carrying something.
func hand_you(prize: Prize) -> bool:
	if prize.is_small():
		_captain.pocket(prize)
		stowed.emit(prize)
		changed.emit()
		return true
	if yours:
		_hud.say("Your arms are full. Put down what you're carrying first.", Hud.BAD)
		return false
	_count += 1
	var burden := add(prize, _party.seat * ANNOUNCED + _count)
	burden.carrier = _party.seat
	appeared.emit(burden)
	lift(burden)
	return true


## Everything that was on a ship when it went down floats up again.
func spill(prizes: Array[Prize], where: Vector3) -> void:
	for i in prizes.size():
		var out := Vector2.from_angle(i * 2.4) * (2.0 + 1.6 * sqrt(i))
		leave(prizes[i], Transform3D(Basis(Vector3.UP, i * 1.9), Vector3(where.x + out.x, 0.0, where.z + out.y)), true, true)


## Adds something that could have come from a friend's game.
func add(prize: Prize, number: int) -> Burden:
	var burden := Burden.make(prize, number)
	burden.wanted.connect(reach_for)
	burdens.append(burden)
	add_child(burden)
	return burden


func find(number: int) -> Burden:
	for burden in burdens:
		if burden.id == number:
			return burden
	return null


func remove(burden: Burden) -> void:
	if yours == burden:
		_empty_arms()
	burdens.erase(burden)
	burden.queue_free()


## Takes away everything that was left in a dungeon.
func clear_dungeon() -> void:
	for burden: Burden in burdens.duplicate():
		if burden.carrier == Burden.NOBODY and burden.global_position.y > BELOW:
			remove(burden)


## Everything of yours that hasn't got to your shelves yet. With friends about, what's on the ground is everybody's.
func belongings() -> Array[Prize]:
	var list: Array[Prize] = []
	for burden in burdens:
		if _is_yours(burden) or not Party.together and burden.carrier == Burden.NOBODY and burden.at.origin.y < BELOW:
			list.append(burden.prize)
	return list


## In your arms, or on your deck.
func _is_yours(burden: Burden) -> bool:
	return burden == yours or burden.carrier == Burden.NOBODY and burden.vessel != null and burden.vessel == _party.ship_in(_party.seat)


## You're off to play with somebody else, so everything of yours goes on your shelves.
func pack_up() -> void:
	_captain.left_behind = belongings()
	for burden: Burden in burdens.duplicate():
		remove(burden)
	_take_out_again()
	_captain.find_room()
	changed.emit()


## You've stopped playing together. What's on the ground stays in their game, and the rest gets new numbers, because you
## could have a different seat next time.
func start_over() -> void:
	for burden: Burden in burdens.duplicate():
		if not _is_yours(burden):
			remove(burden)
			continue
		_count += 1
		burden.id = _party.seat * ANNOUNCED + _count
		if burden == yours:
			burden.carrier = _party.seat


## Whatever was lying on a deck floats away when the ship goes down.
func wash_off(ship: Ship) -> void:
	for burden in burdens:
		if burden.vessel == ship and burden.carrier == Burden.NOBODY:
			burden.lie(Transform3D(Basis(Vector3.UP, burden.global_rotation.y), burden.global_position * Vector3(1.0, 0.0, 1.0)), null, true)
			burden.is_lost = true
			set_down.emit(burden)


## Too many things lying about would slow the game down.
func _tidy_up() -> void:
	var lying := burdens.filter(func(burden: Burden) -> bool: return burden.carrier == Burden.NOBODY and burden.prize.good.is_for_sale())
	for i in lying.size() - MOST:
		gone.emit(lying[i])
		remove(lying[i])


# --- Picking up and putting down ------------------------------------------------------

## You want to pick something up. With friends about, whoever's hosting decides who gets it. If it's your crew that's
## `hauling` it in, it goes straight to where it belongs.
func reach_for(burden: Burden, is_hauling := false) -> void:
	_hauling = burden.id if is_hauling else -1
	if yours and not burden.prize.is_small():
		_hud.say("Your arms are full.", Hud.BAD)
	elif Party.together:
		asked.emit(burden)
	else:
		lift(burden)


## It's in your arms now. Small things go in your satchel.
func lift(burden: Burden) -> void:
	if burden.prize.is_small():
		_captain.pocket(burden.prize)
		stowed.emit(burden.prize)
		gone.emit(burden)
		remove(burden)
		changed.emit()
		return
	if yours:
		put_down()
	if burden.id == _hauling:
		_hauling = -1
		if store(burden.prize):
			gone.emit(burden)
			remove(burden)
			stowed.emit(burden.prize)
			changed.emit()
			return
	_before = _fighter.gear
	yours = burden
	burden.go_with(_party.seat)
	burden.hide()
	_fighter.take(null)
	_player.is_laden = true
	_player.hands.carry(burden.prize.good)
	_hud.show_load(burden.prize)
	lifted.emit(burden)
	changed.emit()
	if _player.has_fallen or _player.mode in [Player.Mode.WHEEL, Player.Mode.GUN] or not _player.visible: # things have moved on since you reached for it
		put_down()
		return
	if not _knows_how:
		_knows_how = true
		_hud.explain(("Carry it to your ship. There's a place for it on the railing, above the shelves." if Totems.is_one(burden.prize.good) else "Carry it to your ship and put it on the shelves below the back deck. Villages buy what's there.") + "\nYou can't run or fight like this. E puts it down, and a click drops it and gets your weapon out.", 14.0)


## Puts down what you're carrying, just in front of you.
func put_down() -> void:
	if not yours:
		return
	var burden := yours
	_empty_arms()
	if _player.is_aboard():
		burden.lie(_place_on_deck(), _player.ship, false)
	else:
		var place := _place_ahead()
		burden.lie(place, null, _is_deep(place.origin))
	burden.show()
	set_down.emit(burden)
	changed.emit()


## Sends what you're carrying somewhere else, where it lies until you come and get it.
func send_to(where: Transform3D) -> void:
	var burden := yours
	_empty_arms()
	_take_out_again()
	burden.lie(where, null, false)
	burden.is_lost = true
	burden.show()
	set_down.emit(burden)
	changed.emit()


func _empty_arms() -> void:
	yours = null
	_player.is_laden = false
	_player.hands.carry(null)
	_hud.show_held(_fighter.gear)


## Gives you back the weapon you had before.
func _take_out_again() -> void:
	if not _fighter.gear and _before:
		_fighter.take(_before)


## In front of you, in the deck's own space.
func _place_on_deck() -> Transform3D:
	var model := _player.ship.model
	var feet := _player.ship.to_local(_player.global_position)
	var turn := deg_to_rad(_player.yaw)
	var spot := model.keep_on_deck(feet + Basis(Vector3.UP, turn) * Vector3.FORWARD * AHEAD, 0.45)
	if absf(model.floor_at(spot) - model.floor_at(feet)) > 0.5:
		spot = feet # not up or down the edge of the back deck
	spot.y = model.floor_at(spot)
	return Transform3D(Basis(Vector3.UP, turn), spot)


## In front of you on the ground, and not through a wall or into the lava.
func _place_ahead() -> Transform3D:
	var chest := _player.global_position + Vector3.UP * 1.1
	var ahead := Basis(Vector3.UP, deg_to_rad(_player.yaw)) * Vector3.FORWARD
	var far := AHEAD
	var wall := _look(chest, chest + ahead * (AHEAD + 0.4))
	if wall:
		far = maxf(chest.distance_to(wall.position) - 0.4, 0.0)
	for out: float in [far, far * 0.5, 0.0]:
		var place := _ground_below(chest + ahead * out)
		if place.origin.is_finite():
			return place
	# You're falling, or there's something under you that it mustn't touch.
	var safe := _solid_ground if _solid_ground.is_finite() else _player.global_position
	return Transform3D(Basis(Vector3.UP, deg_to_rad(_player.yaw)), safe)


## Flat on whatever's below a point. The place is infinitely far away if it can't lie there.
func _ground_below(point: Vector3) -> Transform3D:
	var turn := Basis(Vector3.UP, deg_to_rad(_player.yaw))
	var hit := _look(point, point + Vector3.DOWN * DROP)
	var water := _ocean.height_at(point)
	if not hit and point.y - DROP < water or hit and hit.position.y < water - 0.45:
		return Transform3D(turn, Vector3(point.x, water, point.z))
	if not hit or is_safe and not is_safe.call(hit.position):
		return Transform3D(turn, Vector3.INF)
	var up: Vector3 = hit.normal
	if up.y > 0.72: # lean with the slope, but don't lie on your side
		turn = Basis(Quaternion(Vector3.UP, up)) * turn
	return Transform3D(turn, hit.position)


func _is_deep(point: Vector3) -> bool:
	return is_equal_approx(point.y, _ocean.height_at(point))


func _look(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [_player.get_rid()]))


# --- On board -------------------------------------------------------------------------

## The closest thing lying on the deck you're standing on.
func on_deck() -> Burden:
	var best: Burden = null
	for burden in burdens:
		if burden.carrier != Burden.NOBODY or burden.vessel != _player.ship:
			continue
		if burden.global_position.distance_to(_player.global_position) < (DECK_REACH if not best else best.global_position.distance_to(_player.global_position)):
			best = burden
	return best


## Puts what you're carrying on your shelves, in your hold if it's a crate, or on the railing if it's a totem. Returns
## false if there's no room.
func put_away() -> bool:
	var prize := yours.prize
	if not store(prize):
		_hud.say("You've already got this one." if Totems.is_one(prize.good) else "Your hold is full. Sell some of your cargo first." if prize.good.kind == Good.Kind.CARGO else "Your shelves are full. Sell something first.", Hud.BAD, 3.0)
		return false
	let_go()
	stowed.emit(prize)
	changed.emit()
	return true


## Finds a place for something big on your ship. Returns false if there isn't any.
func store(prize: Prize) -> bool:
	if not _captain.can_take(prize.good):
		return false
	if prize.good.kind == Good.Kind.CARGO:
		return _captain.stow(prize.good)
	if Totems.is_one(prize.good):
		return _captain.set_totem(prize.good)
	return _captain.shelve(prize.duplicate() as Prize)


## It isn't in your arms any more, because it's been put away or sold. If a friend's computer says so, everybody `knows`.
func let_go(knows := false) -> void:
	var burden := yours
	if not knows:
		gone.emit(burden)
	remove(burden)
	_take_out_again()


## There's no room for it where you wanted to put it.
func refuse(why: String) -> void:
	_hud.say(why, Hud.BAD, 3.0)


# --- Every frame ----------------------------------------------------------------------

func update(mates: Array[Mate], _delta: float) -> void:
	for mate in mates:
		mate.carrying = null
	for burden: Burden in burdens.duplicate():
		if burden.vessel and not is_instance_valid(burden.vessel):
			remove(burden) # a friend's taken it home
			continue
		if burden == yours:
			burden.global_position = _player.global_position
		elif burden.carrier == Burden.NOBODY:
			burden.stay(_ocean)
		else:
			var mate := _party.mate_in(burden.carrier)
			if mate:
				mate.carrying = burden.prize.good
				burden.global_position = mate.global_position
		# On deck it isn't a spot that you press E for, and you can only pick up small things while you're carrying a big one.
		burden.spot.enabled = burden.carrier == Burden.NOBODY and burden.vessel == null and burden.visible and (yours == null or burden.prize.is_small())
	if yours and _fighter.gear: # you've got something else in your hands now
		put_down()
	if _player.mode == Player.Mode.FOOT and _player.is_on_floor() and (not is_safe or is_safe.call(_player.global_position)):
		_solid_ground = _player.global_position
	elif _player.is_aboard():
		_solid_ground = Vector3.INF


## What your crew can pull out of the water. Returns null if there isn't anything.
func in_reach_of(ship: Ship) -> Burden:
	for burden in burdens:
		if burden.is_afloat and burden.carrier == Burden.NOBODY and ship.distance_to(burden.global_position) < ship.type.beam * 0.5 + HAUL_REACH:
			return burden
	return null


## For the compass: what you can see from here, and whatever you lost at sea.
func compass_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	for burden in burdens:
		if burden.carrier != Burden.NOBODY or burden.vessel or (burden.global_position.y > BELOW) != (_player.global_position.y > BELOW):
			continue
		var away := World.flat_distance(burden.global_position, _player.global_position)
		if away > 3.0 and (away < 130.0 or burden.is_lost):
			marks.append({"at": burden.global_position, "kind": Compass.Kind.LOOT, "label": burden.prize.good.display_name})
	return marks
