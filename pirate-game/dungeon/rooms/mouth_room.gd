class_name MouthRoom
extends Room
## Where you come in. The iron door is behind you (or the foot of a whirlpool), and you can go back out through it any
## time. A stone says what's strange about this place today.

const DOOR_SIZE := 0.7 # of the one outside

var _stone_spot := Vector2.ZERO
var _way_out: Spot


func _design() -> void:
	if not plan.is_sea():
		Kit.draft(&"iron_door", func(part: MeshMaker) -> void: part.stamp(ForgeGate.draw_wheel(), Transform3D.IDENTITY))
	Kit.draft(StringName("omen%d" % dungeon.which_omen()), Props.rune.bind(20 + dungeon.which_omen()))
	var door := plan.doors[0]
	var side := door.way.orthogonal()
	for away: float in [3.4, -3.4, 4.2, -4.2, 5.0, -5.0]:
		_stone_spot = door.at - door.way * 3.6 + side * away
		if is_free(_stone_spot, 0.9):
			break
	take(_stone_spot, 1.0)
	model.place = _facing_the_door()
	Props.omen_stone(model)
	model.place = Transform3D.IDENTITY
	add_box(_facing_the_door().translated_local(Vector3.UP * 1.1), Vector3(1.4, 2.4, 0.6))


## The stone looks at you as you come in.
func _facing_the_door() -> Transform3D:
	var door := plan.doors[0]
	var to := (door.at - door.way * 2.2 - _stone_spot).normalized()
	return Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), on_floor(_stone_spot))


func _fill() -> void:
	var door := plan.doors[0]
	var way := Room.facing_in(door.at, door.way, door.height)
	var frame := Doorway.frame(plan.look)
	frame.transform = way
	add_child(frame)
	if plan.is_sea():
		var whirl := SeaLife.whirl(1.9)
		whirl.transform = way * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.72, 0.62))
		add_child(whirl)
		var glow := Lamp.make(way * Vector3(0.0, 1.9, 1.3), 9.0, 2.4)
		glow.light_color = Color("9ff5ea")
		add_child(glow)
		var froth := SeaLife.bubbles(26, 3.6, 1.1)
		froth.position = way * Vector3(0.0, 0.2, 0.5)
		add_child(froth)
	else:
		var wheel := Kit.part(&"iron_door", Callable())
		wheel.transform = way * Transform3D(Basis.from_scale(Vector3.ONE * DOOR_SIZE), Vector3(0.0, 1.85, 0.28))
		add_child(wheel)
	var posts := StaticBody3D.new()
	posts.transform = way
	Doorway.add_solids(posts)
	add_child(posts)
	_way_out = Spot.make("Leave %s" % dungeon.delve.place, way * Vector3(0.0, 1.0, 0.7), dungeon.leaving.emit, 3.0)
	_way_out.hold = 1.0
	add_child(_way_out)
	var rune := Props.glowing(Kit.mesh(StringName("omen%d" % dungeon.which_omen()), Callable()), dungeon.omen.color)
	rune.transform = _facing_the_door() * Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3(0.0, 1.42, 0.27))
	add_child(rune)
	add_child(Spot.make("Read the stone", _facing_the_door() * Vector3(0.0, 1.2, 0.4), _read, 2.6))


func update(delta: float) -> void:
	super(delta)
	if dungeon.is_led_by_you and not dungeon.company().is_empty():
		_way_out.prompt = "Leave, and take everyone with you"
	elif dungeon.haul.is_empty():
		_way_out.prompt = "Leave %s" % dungeon.delve.place
	elif dungeon.is_unfinished.call():
		_way_out.prompt = "Leave with what you've found"
	else:
		_way_out.prompt = "Leave with what you've found (this uses up %s)" % dungeon.delve.scroll_title.replace("The ", "the ") if dungeon.is_led_by_you else "Leave with what you've found"


func meet() -> void:
	get_tree().create_timer(2.8, false).timeout.connect(_read)


func _read() -> void:
	if dungeon.is_on:
		dungeon.say(dungeon.omen.title, dungeon.omen.color.lightened(0.3), 4.0)
		dungeon.hud.explain(dungeon.omen.note, 8.0)
