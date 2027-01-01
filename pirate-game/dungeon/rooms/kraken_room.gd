class_name KrakenRoom
extends BeastRoom
## The kraken. Its head's out of the way until you've cut off enough arms. Then it slumps down for a while, and you can
## get at its eyes. Three times, and that's that.

const HOLES: Array[Vector2] = [Vector2(-7.6, 7.6), Vector2(7.6, 7.6), Vector2(-9.0, -0.5), Vector2(9.0, -0.5), Vector2(-7.2, -8.4), Vector2(7.2, -8.4)]
const ARMS: Array[int] = [3, 4, 5] # in every part
const DAZED := 9.0 # seconds
const DOWN := 64 # added to the arms that are up, when it's slumped
const TURNS := 64 # an angle's sent as one of these
const ARM := 78.0 # health

var arms: Array[Tentacle] = []
var is_down := false

var _head := Node3D.new()
var _sunk := 1.0 # 1 is under the floor
var _slump := 0.0
var _left_down := 0.0
var _next_move := 3.0
var _next_arms := 0.0
var _fell_at := 0 # which third it was in when it went down
var _has_fallen := false
var _tries := 0 # how often it's been down since it last lost a third
var _is_dead := false


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	beast = Beast.new()
	_name_it("The Kraken", 700.0)


func _design() -> void:
	Kit.draft(&"kraken", BeastProps.kraken)
	take(Vector2.ZERO, 3.0)
	BeastProps.kraken_bed(model)
	add_post(Vector3.ZERO, 2.5, 1.2)
	for hole in HOLES:
		take(hole, 1.3)
		model.place = Transform3D(Basis(Vector3.UP, hole.x), on_floor(hole))
		BeastProps.hole(model)
	model.place = Transform3D.IDENTITY
	for spot: Vector2 in [Vector2(0.0, 12.0), Vector2(0.0, -12.0)]:
		add_lamp(on_floor(spot, 5.5), 14.0, 1.7, Color("6fe8d2"))
	add_lamp(Vector3(0.0, 6.5, 2.0), 13.0, 2.2, Color("ff9a7a"))


func _fill() -> void:
	super()
	_head.add_child(Kit.part(&"kraken", BeastProps.kraken))
	beast.middle = Vector3(0.0, 1.9, 0.5)
	beast.radius = 2.1
	beast.softness = 0.0
	beast.add_child(_head)
	var bump := beast.add_bump(1.9)
	bump.position = Vector3(0.0, 1.7, 0.0)
	beast.add_bump(1.3).position = Vector3(0.0, 3.3, -0.9)
	_add_beast()
	for i in HOLES.size():
		var arm := Tentacle.make(on_floor(HOLES[i]), i * 2.1)
		arm.made_noise.connect(made_noise.emit)
		arm.landed.connect(func(where: Vector3) -> void:
			if dungeon.here == self:
				shake(clampf(1.0 - where.distance_to(dungeon.player.global_position) / 16.0, 0.1, 0.6)))
		arm.struck.connect(_feel)
		arms.append(arm)
		add_sturdy(arm)
	_place_head(0.0)


func _begin() -> void:
	super()
	shake(0.9)
	made_noise.emit("roar", ears(), 0.6)
	say("The floor's moving.", Hud.BAD, 4.5)
	explain("Cut its arms off, and it has to put its head down. Jump when one sweeps along the floor.", 9.0)
	_next_arms = 1.0


func _why_not() -> String:
	return "Its head's as hard as a hull. Cut its arms off first!"


# --- What it does, on the leader's computer -------------------------------------------

func _fight_on(delta: float) -> void:
	_watch_it()
	if beast.health <= 0.0:
		tell(&"won")
		return
	if is_down:
		_left_down -= delta
		# It never loses more than a third at a time.
		var is_through := _fell_at < 2 and beast.health < beast.most_health * (0.67 - _fell_at * 0.33)
		if _left_down <= 0.0 or is_through:
			if is_through:
				_tries = 0
			_set_arms(0, false)
			_next_arms = 1.3
		return
	var up := arms.filter(func(arm: Tentacle) -> bool: return arm.is_there())
	_next_arms -= delta
	if up.is_empty() and _next_arms <= 0.0 and _next_arms > -50.0:
		_next_arms = -100.0
		_next_move = 2.2
		_set_arms(_pick_arms(), false)
		return
	var dead := up.filter(func(arm: Tentacle) -> bool: return arm.health <= 0.0)
	if not dead.is_empty():
		var mask := 0
		for arm: Tentacle in up:
			if arm not in dead:
				mask |= 1 << arms.find(arm)
		if mask == 0:
			_left_down = DAZED
			_tries = _tries + 1 if _fell_at == _round() and _has_fallen else 1
			_has_fallen = true
			_fell_at = _round() # before it's down, or it gives the old one
		_set_arms(mask, mask == 0)
		return
	_next_move -= delta
	if _next_move <= 0.0 and not up.is_empty():
		_next_move = [1.3, 1.05, 0.85][part] + randf_range(0.0, 0.5)
		if randf() < 0.17:
			_rain(3 + part, 2.1, 1.6, 17.0, false)
		else:
			_attack(up)


func _round() -> int:
	return _fell_at if is_down else clampi(floori((1.0 - beast.health / beast.most_health) * 3.0 + 0.02), 0, 2)


func _pick_arms() -> int:
	# It hasn't got as many left if you didn't make it the first time.
	var count := mini((ARMS[part] if _tries == 0 else 2) + people().size() - 1, HOLES.size())
	var order := range(HOLES.size())
	order.shuffle()
	var mask := 0
	for i in count:
		mask |= 1 << int(order[i])
	return mask


func _set_arms(mask: int, now_down: bool) -> void:
	tell(&"swap", mask | (DOWN if now_down else 0))


## One of its arms goes for somebody.
func _attack(up: Array) -> void:
	var targets := dungeon.people_by(self, true)
	if targets.is_empty():
		return
	var you: Node3D = targets.pick_random()
	var where := dungeon.heading(you, 0.7)
	var free := up.filter(func(arm: Tentacle) -> bool: return arm.is_free())
	free.sort_custom(func(a: Tentacle, b: Tentacle) -> bool: return a.global_position.distance_squared_to(where) < b.global_position.distance_squared_to(where))
	if free.is_empty() or up.size() > 2 and up.size() - free.size() >= 2 + mini(part, 1):
		return
	var arm: Tentacle = free[0]
	var to := to_local(where) - arm.position
	var away := (to * Vector3(1, 0, 1)).length()
	if away > Tentacle.LONG + 1.0: # nobody's safe just because they're far away
		_rain(2 + part, 2.1, 1.5, 17.0, false)
		return
	var turn := atan2(to.x, to.z)
	var sweeps := randf() < (0.45 if away < 6.0 else 0.25)
	var way := randi() % 2
	if sweeps: # you're in the middle of it
		turn -= (1.0 if way == 1 else -1.0) * Tentacle.SWING * 0.5
	tell(&"guns", arms.find(arm) + HOLES.size() * (int(sweeps) + 2 * (way + 2 * posmod(roundi(turn / TAU * TURNS), TURNS))))


# --- What everybody sees --------------------------------------------------------------

func knows(what: StringName, which: int) -> bool:
	match what:
		&"guns": return which < HOLES.size() * 4 * TURNS
		&"swap": return which < DOWN * 2
	return super(what, which)


@warning_ignore("integer_division")
func on_told(what: StringName, value: int) -> void:
	super(what, value)
	match what:
		&"guns":
			var arm := arms[value % HOLES.size()]
			var rest := value / HOLES.size()
			if not arm.is_there():
				return
			var turn := TAU * (rest / 4) / TURNS
			if rest % 2 == 1:
				arm.sweep(turn, 1.0 if rest / 2 % 2 == 1 else -1.0)
			else:
				arm.slam(turn)
		&"swap":
			_show_arms(value)


func _show_arms(value: int) -> void:
	for i in arms.size():
		var wants := value >> i & 1 == 1
		if wants and not arms[i].is_there():
			arms[i].grow(ARM * (0.85 + 0.15 * part) * dungeon.omen.health * (1.0 + 0.5 * (people().size() - 1)))
		elif not wants and arms[i].is_there():
			if value & DOWN or stage != Stage.FIGHTING or arms[i].health <= 0.0:
				arms[i].cut()
			else:
				arms[i]._go(Tentacle.Doing.SHRINKING)
	var was := is_down
	is_down = value & DOWN != 0
	beast.softness = 1.0 if is_down else 0.0
	if is_down and not was:
		made_noise.emit("roar", to_global(Vector3.UP * 2.0), 0.8)
		say("Its head's down! Go for the eyes!", Hud.GOLD, 3.0)
		shake(0.6)
		Burst.dust(self, Vector3.UP * 0.5, Brawl.SAND, 2.6)
	elif was and not is_down and stage == Stage.FIGHTING:
		made_noise.emit("roar", to_global(Vector3.UP * 2.0), 1.1)
		for i in 5:
			Burst.dust(self, Vector3(sin(i * 1.3) * 2.6, 1.2, cos(i * 1.3) * 2.6), Color("150d1c"), 2.4) # ink


func sum_up() -> int:
	var mask := DOWN if is_down else 0
	for i in arms.size():
		if arms[i].is_there():
			mask |= 1 << i
	return mask


func catch_up(sum: int) -> void:
	if stage == Stage.FIGHTING:
		_show_arms(sum)


func _get_worse(which: int) -> void:
	super(which)
	heal(30.0)
	made_noise.emit("rumble", ears(), 0.65)
	say("It's got more arms than that." if which == 1 else "It's furious!", Hud.BAD, 3.5)


func _finish() -> void:
	_show_arms(0)
	_is_dead = true
	beast.softness = 0.0
	beast.smash()
	made_noise.emit("roar", to_global(Vector3.UP * 2.0), 0.5)
	for i in 7:
		Burst.dust(self, Vector3(sin(i * 0.9) * 2.4, 1.0 + i * 0.3, cos(i * 0.9) * 2.4), Color("150d1c"), 3.0)
	super()


func update(delta: float) -> void:
	super(delta)
	for arm in arms:
		arm.update(dungeon)
	_place_head(delta)


func _place_head(delta: float) -> void:
	var is_out := stage == Stage.FIGHTING
	_sunk = move_toward(_sunk, 0.0 if is_out else 1.0, delta * (0.7 if is_out else 0.22))
	_slump = move_toward(_slump, 1.0 if is_down or _is_dead else 0.0, delta * 1.6)
	beast.visible = _sunk < 1.0
	beast.collision_layer = 3 if _sunk < 0.3 and not _is_dead else 0
	beast.flinch = move_toward(beast.flinch, 0.0, delta * 4.0)
	beast.position.y = -5.2 * smoothstep(0.0, 1.0, _sunk)
	var clock := dungeon.clock
	_head.position = Vector3(0.0, -0.1 * _slump + 0.07 * sin(clock * 1.7), 0.0)
	_head.rotation.x = 0.34 * _slump + 0.035 * sin(clock * 1.1)
	_head.rotation.z = 0.07 * sin(clock * 0.8) + 0.05 * beast.flinch * sin(clock * 45.0)
	var puff := 1.0 + 0.025 * sin(clock * 1.7)
	_head.scale = Vector3(puff, 1.0 - 0.14 * _slump, puff)
	if not is_down and not _is_dead: # it keeps an eye on you
		var to := beast.to_local(dungeon.player.global_position)
		_head.rotation.y = lerp_angle(_head.rotation.y, atan2(to.x, to.z), 1.0 - exp(-1.5 * delta))
