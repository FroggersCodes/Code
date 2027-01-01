class_name Angler
extends Beast
## A fish as big as a boat. It swims round and round up there, comes down, and charges in a straight line.

signal made_noise(title: String, where: Vector3, pitch: float)
signal rammed(where: Vector3)

enum Doing { AWAY, CIRCLING, AIMING, CHARGING, STUNNED, TIRED, RISING, DYING }

const LOW := 1.75 # how high its middle is when it charges
const HIGH := 4.6
const SPEED := 19.0
const STUNNED := 5.0 # seconds, after it's hit a rock
const TIRED := 1.5
const DAMAGE := 30.0
const HIDE := 0.4 # how much gets through when it isn't stunned
const WIDE := 1.45 # metres to each side of it that aren't safe
const JAW := Vector3(0.0, -0.15, -0.35)
const LURE := Vector3(0.0, 1.75, -3.5)

var doing := Doing.AWAY
var aims := 1.25 # seconds it gives you
var loop := Vector2(8.5, 13.0) # how wide it goes round

var _time := 0.0
var _clock := 0.0
var _from := Vector3.ZERO
var _from_yaw := 0.0
var _start := Vector3.ZERO
var _way := 0.0
var _long := 0.0
var _hits_rock := false
var _has_bitten := false
var _body := Node3D.new()
var _jaw := Node3D.new()
var _lure := Node3D.new()
var _light := OmniLight3D.new()
var _strip := MeshInstance3D.new()
var _glow: StandardMaterial3D
var _gape := 0.15


static func draft() -> void:
	Kit.draft(&"angler", BeastProps.angler)
	Kit.draft(&"angler_jaw", BeastProps.angler_jaw)
	Kit.draft(&"angler_lure", BeastProps.angler_lure)


func _ready() -> void:
	super()
	middle = Vector3(0.0, 0.0, -0.3)
	radius = 1.7
	softness = HIDE
	add_child(_body)
	_body.add_child(Kit.part(&"angler", BeastProps.angler))
	_jaw.position = JAW
	_jaw.add_child(Kit.part(&"angler_jaw", BeastProps.angler_jaw))
	_body.add_child(_jaw)
	_lure.position = LURE
	_lure.add_child(Kit.part(&"angler_lure", BeastProps.angler_lure))
	_light.light_color = Color("8affdc")
	_light.omni_range = 9.0
	_light.light_energy = 2.5
	_lure.add_child(_light)
	_body.add_child(_lure)
	add_bump(1.25).position = Vector3(0.0, 0.0, -1.1)
	add_bump(1.35).position = Vector3(0.0, 0.0, 0.3)
	add_bump(0.8).position = Vector3(0.0, 0.0, 1.7)
	_strip.mesh = PlaneMesh.new()
	_glow = strip_paint()
	_strip.material_override = _glow
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strip.top_level = true
	_strip.hide()
	add_child(_strip)
	collision_layer = 0
	hide()


## Where it'd be now if it had nothing to do.
func _on_loop(clock: float) -> Vector3:
	var turn := clock * 0.5
	return Vector3(sin(turn) * loop.x, HIGH + 0.5 * sin(clock * 0.9), cos(turn) * loop.y)


func _go(what: Doing) -> void:
	doing = what
	_time = 0.0
	_from = position
	_from_yaw = rotation.y
	softness = 1.0 if what == Doing.STUNNED else 0.7 if what == Doing.TIRED else HIDE


func arrive(clock: float) -> void:
	position = _on_loop(clock) + Vector3.UP * 5.0
	show()
	_go(Doing.RISING)


## It charges from here to there. Everybody gets told the same line.
func charge(from: Vector3, way: float, long: float, hits_rock: bool, seconds: float) -> void:
	_start = from
	_way = way
	_long = long
	_hits_rock = hits_rock
	_has_bitten = false
	aims = seconds
	_go(Doing.AIMING)
	made_noise.emit("roar", to_global(Vector3.ZERO), 1.25)
	var square: PlaneMesh = _strip.mesh
	square.size = Vector2(WIDE * 2.0, long)
	var line := Basis(Vector3.UP, way)
	_strip.global_transform = get_parent_node_3d().global_transform * Transform3D(line, from * Vector3(1, 0, 1) + line * Vector3(0.0, 0.08, -long * 0.5))


func is_busy() -> bool:
	return doing != Doing.CIRCLING


func die() -> void:
	smash()
	_go(Doing.DYING)
	made_noise.emit("roar", to_global(Vector3.ZERO), 0.7)


func ahead() -> Vector3:
	return Basis(Vector3.UP, _way) * Vector3.FORWARD


## Whether this is in its way. `soon` is for anybody who wants to think ahead.
func hurts(where: Vector3, soon := 0.0) -> bool:
	if doing == Doing.AIMING and _time + soon < aims or doing not in [Doing.AIMING, Doing.CHARGING]:
		return false
	var time := _time + soon - (aims if doing == Doing.AIMING else 0.0)
	var to := (get_parent_node_3d().to_local(where) - _start) * Vector3(1, 0, 1)
	var along := to.dot(ahead())
	var done := minf(time * SPEED, _long)
	return absf(along - done) < 2.9 and absf(to.dot(ahead().cross(Vector3.UP))) < WIDE and where.y - get_parent_node_3d().global_position.y < 3.2


func update(dungeon: Dungeon, delta: float) -> void:
	if doing == Doing.AWAY:
		return
	_time += delta
	_clock = dungeon.clock
	flinch = move_toward(flinch, 0.0, delta * 4.0)
	var wants_gape := 0.12 + 0.06 * sin(_clock * 1.6)
	var glow := 0.0
	var shakes := 0.0
	var roll := 0.0
	match doing:
		Doing.CIRCLING, Doing.RISING:
			var goal := _on_loop(_clock)
			var next := _on_loop(_clock + 0.1)
			var yaw := atan2(goal.x - next.x, goal.z - next.z)
			var share := 1.0 if doing == Doing.CIRCLING else smoothstep(0.0, 1.0, _time / 2.0)
			position = _from.lerp(goal, share)
			rotation.y = lerp_angle(_from_yaw, yaw, share)
			if doing == Doing.RISING and _time > 2.0:
				_go(Doing.CIRCLING)
		Doing.AIMING:
			var share := smoothstep(0.0, aims * 0.6, _time)
			position = _from.lerp(_start + Vector3.UP * LOW - ahead() * 1.2 * smoothstep(aims * 0.6, aims, _time), share)
			rotation.y = lerp_angle(_from_yaw, _way, share)
			wants_gape = 0.75
			glow = smoothstep(0.1, aims * 0.6, _time) * (0.7 + 0.3 * sin(_time * 24.0))
			if _time >= aims:
				_go(Doing.CHARGING)
				made_noise.emit("swing", global_position, 0.35)
		Doing.CHARGING:
			glow = 1.0 - smoothstep(0.0, 0.3, _time)
			wants_gape = 0.8
			position = _start + Vector3.UP * LOW + ahead() * minf(_time * SPEED - 1.2 * (1.0 - smoothstep(0.0, 0.2, _time)), _long)
			_bite(dungeon)
			if _time * SPEED >= _long:
				made_noise.emit("snap", global_position, 0.6)
				if _hits_rock:
					rammed.emit(global_position + global_basis * Vector3.FORWARD * 2.2)
				_go(Doing.STUNNED if _hits_rock else Doing.TIRED)
		Doing.STUNNED:
			position = _from - ahead() * 0.9 * smoothstep(0.0, 0.3, _time) + Vector3.DOWN * 0.35 * smoothstep(0.1, 0.6, _time)
			roll = 0.5 * smoothstep(0.0, 0.5, _time) + 0.06 * sin(_time * 5.0)
			wants_gape = 0.5 + 0.1 * sin(_time * 9.0)
			if _time > STUNNED:
				_go(Doing.RISING)
		Doing.TIRED:
			wants_gape = 0.35 + 0.15 * sin(_time * 7.0)
			if _time > TIRED:
				_go(Doing.RISING)
		Doing.DYING:
			roll = PI * smoothstep(0.0, 2.5, _time)
			position = _from.lerp(Vector3(_from.x, 0.9, _from.z), smoothstep(0.0, 2.5, _time))
			_light.light_energy = 2.5 * (1.0 - smoothstep(0.5, 2.5, _time))
	_gape = lerpf(_gape, wants_gape, 1.0 - exp(-12.0 * delta))
	_jaw.rotation.x = -_gape
	_body.rotation = Vector3(0.0, 0.1 * sin(_clock * (14.0 if doing == Doing.CHARGING else 2.6)), roll + 0.08 * flinch * sin(_clock * 50.0) + shakes)
	_lure.position = LURE + Vector3(0.12 * sin(_clock * 1.9), 0.1 * sin(_clock * 2.7), 0.0)
	if doing != Doing.DYING:
		_light.light_energy = 2.5 + (4.0 * (0.5 + 0.5 * sin(_time * 30.0)) if doing == Doing.AIMING else 0.0)
	_strip.visible = glow > 0.01
	_glow.albedo_color = Color(0.3, 1.0, 0.8, 0.85 * glow)
	collision_layer = 0 if is_broken else 3 if doing in [Doing.STUNNED, Doing.TIRED] and _time > 0.4 else 2


func _bite(dungeon: Dungeon) -> void:
	if _has_bitten or not hurts(dungeon.player.global_position):
		return
	_has_bitten = true
	if dungeon.hurt_you(DAMAGE, global_position):
		made_noise.emit("crack", global_position, 0.7)
		var side := ahead().cross(Vector3.UP)
		var off := dungeon.player.global_position - global_position
		dungeon.player.push_from(dungeon.player.global_position - get_parent_node_3d().global_basis * (side * signf(off.dot(side)) + ahead() * 0.5), 9.0)
