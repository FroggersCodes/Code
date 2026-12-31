class_name CaptainRoom
extends BossRoom
## Captain Ashbeard, next to what's left of his ship. She still burns, and her guns still work.

const SHIP := preload("res://ship/galleon.tres")
const SIZE := 0.92
const WARNING := 1.9 # seconds to get out of the way
const MOST_GUNS := 20

var _crew: Array[Foe] = []
var _calls := 0
var _side := 1.0 # where the ship lies
var _pose := Transform3D.IDENTITY
var _muzzles: Array[Vector3] = []
var _firing: Array[Dictionary] = [] # guns about to go off


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	boss = _cast_boss(preload("res://combat/foes/burnt_captain.tres"))
	_crew = dungeon.crew.pick(6, 0.95, random)
	cast.append_array(_crew)


func _design() -> void:
	_side = -signf(plan.outline[1].at.x) if plan.outline[1].at.x != 0.0 else 1.0
	_pose = Transform3D((Basis(Vector3.BACK, _side * 0.2) * Basis(Vector3.UP, 0.05) * Basis(Vector3.RIGHT, -0.05)).scaled(Vector3.ONE * SIZE), Vector3(_side * 12.6, -0.7, 0.5))
	for i in 9: # nobody walks through her
		take(Vector2(_side * 11.9, -10.5 + i * 2.6), 3.3)
	add_box(Transform3D(Basis(Vector3.BACK, _side * 0.2), Vector3(_side * 12.6, 2.0, 0.5)), Vector3(5.9, 6.5, 21.0))
	for i in 7: # bits of her all over the floor
		var spot := Vector2(_side * random.randf_range(4.5, 7.8), random.randf_range(-13.0, 13.0))
		if not is_free(spot, 0.7) or is_near_door(spot, 4.0):
			continue
		model.place = Transform3D(Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, 0.1), on_floor(spot))
		if i % 3 == 0:
			Buildings.barrel(model, Vector3(0.0, -0.2, 0.0), 0.8, Color("3a302a"))
			take(spot, 0.45)
			add_post(on_floor(spot), 0.35, 0.7)
		else:
			model.use(Surface.WOOD, Color("3a322d")).box(Vector3(0.0, 0.04, 0.0), Vector3(0.34, 0.1, random.randf_range(1.4, 2.8)), 0.02)
	for z: float in [-9.0, 0.0, 9.0]:
		var spot := clearest_spot(Vector2(-_side * 7.5, z), 0.9)
		model.place = Transform3D(Basis(Vector3.UP, z), on_floor(spot))
		Props.fire_bowl(model)
		add_post(on_floor(spot), 0.42, 1.25)
		add_fire(on_floor(spot, 1.3), 1.25, 1.35)
		take(spot, 0.8)
	model.place = Transform3D.IDENTITY


func _fill() -> void:
	var ship := ShipModel.new()
	add_child(ship)
	ship.build(SHIP, Color.WHITE, Color("252427"), SHIP.guns, ShipPaint.Style.CINDER)
	ship.set_sails(0.35)
	ship.set_holes(5.0)
	ship.transform = _pose
	for muzzle in ship.muzzles: # on the side that faces the room
		_muzzles.append(_pose * Vector3(muzzle.x * -_side, muzzle.y, muzzle.z))
	for spot: Vector3 in [Vector3(-_side * 1.6, 2.1, -4.0), Vector3(-_side * 1.2, 2.1, 3.0), Vector3(-_side * 1.8, 3.9, 8.6)]:
		var fire := Fire.new()
		fire.size = 1.9
		fire.strength = 0.9
		fire.position = _pose * spot
		fires.append(fire)
		add_child(fire)


func _begin() -> void:
	shake(0.6)
	made_noise.emit("horn", ears(), 0.6)
	say("Captain Ashbeard never left his ship.", Hud.BAD, 4.5)
	explain("Watch the floor when her guns run out.", 9.0)
	bring_in(boss, somewhere(9.0, Vector2(_side * 4.0, 0.0), 4.0))
	_next_storm = 8.0


func _fight_on(delta: float) -> void:
	var him := _find(boss)
	if not him:
		tell(&"won")
		return
	var left := him.health / him.most_health
	if left < 0.67 - _calls * 0.33 and _calls < 2:
		tell(&"worse", _calls + 1)
	_next_storm -= delta
	if _next_storm <= 0.0:
		_next_storm = lerpf(5.5, 8.5, left)
		tell(&"guns", _rain(5, 2.3, WARNING, 20.0, false))
	struggle = boss.title
	boss_left = left


func _get_worse(part: int) -> void:
	_calls = part
	call_in(enough(_crew.slice(part * 3 - 3, part * 3)))
	boss.speed *= 1.08
	made_noise.emit("toll", ears(), 0.9)
	_pause_for("All hands on deck!" if part == 1 else "He's calling the rest of them!")


func knows(what: StringName, which: int) -> bool:
	return what == &"guns" and which <= MOST_GUNS or super(what, which)


## Her guns run out, and go off just before it all lands.
func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if what == &"guns":
		made_noise.emit("creak", to_global(_pose.origin), 0.7)
		for i in value:
			_firing.append({"at": _muzzles[i % _muzzles.size()], "left": WARNING + i * 0.12 - 0.28})


func update(delta: float) -> void:
	super(delta)
	for i in range(_firing.size() - 1, -1, -1):
		_firing[i].left -= delta
		if _firing[i].left <= 0.0:
			var gun: Vector3 = _firing[i].at
			made_noise.emit("cannon", to_global(gun), 0.8)
			Burst.smoke(self, gun, Vector3(-_side, 0.05, 0.0), 0.8)
			_firing.remove_at(i)
