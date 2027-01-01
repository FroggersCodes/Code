class_name KingRoom
extends BossRoom
## The Drowned King, in front of his throne. He makes the water go round, so that it pulls you in, and then it goes off.

const PULLS := 3.4 # seconds
const PULL := 4.9 # metres a second, when you're close
const BURST := 5.6 # metres
const CELLS := 64 # a place on the floor is sent as one number

var _guards: Array[Foe] = []
var _part := 0
var _next_whirl := 11.0
var _whirl := Vector3.ZERO
var _whirl_left := 0.0
var _swirl: Node3D


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	boss = _cast_boss(preload("res://combat/foes/drowned_king.tres"))
	for i in 2:
		_guards.append(dungeon.crew.change(preload("res://combat/foes/tide_guard.tres")))
	_guards.append(dungeon.crew.change(preload("res://combat/foes/harpooner.tres")))
	cast.append_array(_guards)


func _design() -> void:
	for i in 6:
		var spot := Vector2.from_angle(PI * 0.5 + TAU * (i + 0.5) / 6.0) * 12.4
		take(spot, 0.8)
		model.place = Transform3D(Basis(Vector3.UP, i * 1.1), on_floor(spot))
		DrownedProps.pearl_light(model, Vector3.ZERO, 1.15)
		add_post(on_floor(spot), 0.42, 1.25)
		add_lamp(on_floor(spot, 1.9), 8.0, 1.5, dungeon.flame)
	var side := 1.0 if random.randf() < 0.5 else -1.0
	var there := Vector2(side * 7.6, -7.6)
	model.place = Transform3D(Basis(Vector3.UP, -side * 0.75), on_floor(there))
	BeastProps.throne(model)
	model.place = Transform3D.IDENTITY
	add_post(on_floor(there), 1.5, 3.0)
	take(there, 2.1)


func _fill() -> void:
	super()
	_swirl = SeaLife.whirl(BURST)
	_swirl.rotation.x = -PI * 0.5
	_swirl.hide()
	add_child(_swirl)


func _begin() -> void:
	shake(0.7)
	made_noise.emit("conch", ears(), 0.45)
	say("The Drowned King gets up from his throne.", Hud.BAD, 4.5)
	explain("Jump over the rings. When the water starts to go round, run away from the middle.", 9.0)
	bring_in(boss, to_global(on_floor(Vector2(0.0, -3.0))))
	_next_storm = 8.0


func _fight_on(delta: float) -> void:
	var him := _find(boss)
	if not him:
		tell(&"won")
		return
	var left := him.health / him.most_health
	if left < 0.66 - _part * 0.33 and _part < 2:
		tell(&"worse", _part + 1)
	_next_storm -= delta
	if _next_storm <= 0.0:
		_next_storm = [9.5, 8.0, 6.5][_part]
		_rain(4 + _part, 2.2, 1.6, 18.0, false)
	_next_whirl -= delta
	if _next_whirl <= 0.0:
		_next_whirl = [16.0, 13.0, 10.5][_part]
		var spot := spot_of(him.global_position).limit_length(9.0)
		var cell := Vector2i(((spot + Vector2.ONE * 16.0) * 2.0).round()).clampi(0, CELLS - 1)
		tell(&"guns", cell.x + cell.y * CELLS)
		dungeon.fight.add_blast(to_global(on_floor(_cell_at(cell.x + cell.y * CELLS))), self, BURST, PULLS, 30.0, 0.0)
	struggle = boss.title
	boss_left = left


@warning_ignore("integer_division")
func _cell_at(cell: int) -> Vector2:
	return Vector2(cell % CELLS, cell / CELLS) * 0.5 - Vector2.ONE * 16.0


func _get_worse(part: int) -> void:
	_part = part
	boss.speed *= 1.08
	if part == 1:
		call_in(enough(_guards))
		_pause_for("\"Guards!\"")
	else:
		boss.wind_up *= 0.9
		boss.slams = 0.55
		boss.quakes_twice = true
		_next_whirl = 3.0
		_pause_for("The whole sea's listening to him now.")


func knows(what: StringName, which: int) -> bool:
	return what == &"guns" and which < CELLS * CELLS or super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if what == &"guns":
		_whirl = on_floor(_cell_at(value))
		_whirl_left = PULLS
		made_noise.emit("splash", to_global(_whirl), 0.5)
		made_noise.emit("conch", to_global(_whirl), 0.6)


func update(delta: float) -> void:
	super(delta)
	_whirl_left = maxf(_whirl_left - delta, 0.0)
	_swirl.visible = _whirl_left > 0.0
	if _whirl_left <= 0.0 or stage != Stage.FIGHTING:
		return
	_swirl.position = _whirl + Vector3.UP * 0.25
	var to := (to_global(_whirl) - dungeon.player.global_position) * Vector3(1, 0, 1)
	if dungeon.here == self and to.length() > 0.6:
		var strong := PULL * clampf(1.25 - to.length() / 16.0, 0.0, 1.0) * smoothstep(0.0, 0.6, PULLS - _whirl_left)
		dungeon.player.drift += (to.normalized() + to.normalized().cross(Vector3.UP) * 0.35) * strong
