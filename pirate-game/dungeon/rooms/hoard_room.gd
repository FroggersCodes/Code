class_name HoardRoom
extends Room
## Everything they ever took. A lift goes straight up the old chimney and out.

## What the one you've just beaten was holding. The Twins' gun fell to pieces, but one of them still works.
const WEAPONS: Dictionary[RoomShapes.Boss, Gear] = {
	RoomShapes.Boss.FORGEMASTER: preload("res://combat/gear/forge_hammer.tres"),
	RoomShapes.Boss.CAPTAIN: preload("res://combat/gear/cinder_cutlass.tres"),
}

## And in the sea: the king's own trident, something that was stuck in the kraken, and the fish's light.
const SEA_WEAPONS: Dictionary[RoomShapes.Boss, Gear] = {
	RoomShapes.Boss.FORGEMASTER: preload("res://combat/gear/trident.tres"),
	RoomShapes.Boss.TWINS: preload("res://combat/gear/tidecutter.tres"),
}

var weapon: Gear
var relic: Stuff # instead of a weapon

var _lift := Vector2.ZERO
var _stand := Transform3D.IDENTITY
var _boxes: Array[Transform3D] = []
var _heaps: Array[Vector2] = []
var _shown: Node3D
var _take_spot: Spot
var _way_up: Spot
var _ride := ""
var _hoist_spot := Vector2.ZERO
var _is_laid_out := false
var _page_spot := Vector2.ZERO


func _design() -> void:
	for rank in [1, 2, 3]:
		Kit.draft("pile%d" % rank, Room.draw_pile.bind(rank))
	draft_hoist()
	if plan.is_sea():
		Kit.draft(&"bell_lift", DrownedProps.bell_lift)
	for room in dungeon.plan.rooms:
		if room.kind == RoomPlan.Kind.ARENA:
			weapon = (SEA_WEAPONS if plan.is_sea() else WEAPONS).get(room.variant as RoomShapes.Boss)
			if not weapon:
				relic = Smithing.DEEP_LIGHT if plan.is_sea() else Smithing.TWIN_LOCK
	Kit.draft(_prize_title(), _draw_prize)
	var door := plan.doors[0]
	var ahead := -door.way
	var side := ahead.orthogonal()
	_lift = clearest_spot(door.at + ahead * 12.5, 1.9)
	take(_lift, 2.0, false)
	_hoist_spot = clearest_spot(_lift + side * 3.4, 1.1)
	take(_hoist_spot, 1.1, false)
	_page_spot = clearest_spot(_lift - side * 2.9, 0.7)
	take(_page_spot, 0.7, false)
	model.place = Transform3D(Basis(Vector3.UP, atan2(-ahead.x, -ahead.y)), on_floor(door.at + ahead * 7.4))
	_stand = model.place
	if plan.is_sea():
		DrownedProps.pedestal(model)
	else:
		Props.pedestal(model)
	model.place = Transform3D.IDENTITY
	add_post(_stand.origin, 0.5, 1.1)
	take(door.at + ahead * 7.4, 0.9)
	for away: float in [-1.0, 1.0]:
		var spot := clearest_spot(door.at + ahead * 8.6 + side * away * 3.8, 0.9)
		take(spot, 1.0)
		var to := door.at + ahead * 5.0 - spot
		_boxes.append(Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), on_floor(spot)))
	for i in 5:
		var spot := clearest_spot(Vector2.from_angle(i * 2.1 + 0.4) * 4.6, 0.8)
		take(spot, 0.9, false)
		_heaps.append(spot)
	for i in 5: # and more that's just for show, right up against the walls
		var angle := random.randf() * TAU
		var spot := Vector2(sin(angle), -cos(angle)) * (plan.wall_towards(angle) - 1.3)
		if not is_near_door(spot, 3.0) and is_free(spot, 0.6):
			model.place = Transform3D(Basis(Vector3.UP, angle), on_floor(spot))
			Riches.heap(model, Vector2(2.1, 1.7), 1.0, 3)
			take(spot, 1.0)
	model.place = Transform3D.IDENTITY
	add_lamp(on_floor(Vector2.ZERO, 4.0), 12.0, 2.4, Color("ffd98a"))


func _fill() -> void:
	add_hoist(_hoist_spot)
	if dungeon.wants_page.call():
		_pin_up_page()
	for i in _heaps.size():
		add_pile(on_floor(_heaps[i]), 1 + i % 3)
	_shown = Node3D.new()
	_shown.transform = _stand.translated_local(Vector3.UP * 1.7)
	var part := Kit.part(_prize_title(), _draw_prize)
	part.rotation = Vector3(0.0, 0.0, -0.9 if weapon else 0.0)
	part.scale = Vector3.ONE * (1.15 if weapon else 1.6)
	_shown.add_child(part)
	var light := OmniLight3D.new()
	light.light_color = Color("8fe8d8") if plan.is_sea() else Color("ffb35a")
	light.omni_range = 5.0
	light.light_energy = 2.0
	light.position = Vector3(0.0, 0.5, 0.8)
	_shown.add_child(light)
	add_child(_shown)
	var title := weapon.title if weapon else "its light" if plan.is_sea() else "what's left of the Twins' pistol"
	_take_spot = Spot.make(("Take %s" if "'s " in title or relic else "Take the %s") % title, _stand * Vector3(0.0, 1.4, 0.4), _take, 2.3)
	add_child(_take_spot)
	var lift := Node3D.new()
	lift.position = on_floor(_lift)
	lift.add_child(Kit.part(&"bell_lift", DrownedProps.bell_lift) if plan.is_sea() else Kit.part(&"lift", Props.lift))
	if plan.is_sea():
		lift.add_child(SeaLife.bubbles(30, 9.0, 1.1))
	lift.add_child(Props.beam(11.0, 1.7, Color("bcd9ff")))
	var sky := OmniLight3D.new()
	sky.light_color = Color("cfe4ff")
	sky.light_energy = 2.2
	sky.omni_range = 9.0
	sky.position.y = 3.6
	lift.add_child(sky)
	add_child(lift)
	_ride = "Ride the diving bell back up" if plan.is_sea() else "Ride the lift back up"
	_way_up = Spot.make(_ride, on_floor(_lift, 1.1), dungeon.leaving.emit, 2.2)
	_way_up.hold = 1.0
	add_child(_way_up)


## Captain Bell was here before you.
func _pin_up_page() -> void:
	var post := MeshMaker.new()
	TornPage.draw_post(post, Color("54453a"))
	var stand := Node3D.new()
	var to := plan.doors[0].at - _page_spot
	stand.transform = Transform3D(Basis(Vector3.UP, atan2(to.x, to.y)), on_floor(_page_spot))
	post.add_to(stand, "Post")
	var page := TornPage.make(func() -> void:
		stand.get_node("Page").queue_free()
		dungeon.page_taken.emit())
	page.name = "Page"
	page.position = Vector3(0.0, 1.32, 0.02)
	stand.add_child(page)
	add_child(stand)


func _prize_title() -> StringName:
	return StringName("weapon%d" % weapon.item) if weapon else StringName("relic%d" % relic.look)


func _draw_prize(part: MeshMaker) -> void:
	if weapon:
		ItemMaker.draw(part, weapon.item)
	else:
		OreMaker.draw(part, relic.look)


func meet() -> void:
	made_noise.emit("treasure", dungeon.player.global_position, 0.8)
	if plan.is_sea():
		dungeon.explain("Take everything you can carry. The barrels float treasure up to the reef,\nand the diving bell goes straight back up to daylight.", 9.0)
	else:
		dungeon.explain("Take everything you can carry. The little hoist takes treasure up to the beach,\nand the big one goes straight back up to daylight.", 9.0)


## Everybody gets one, so it's only up to you.
func _take() -> void:
	_shown.hide()
	_take_spot.enabled = false
	Burst.glitter(self, _shown.position, Color("ffb35a"), 1.4)
	made_noise.emit("power", _shown.global_position, 1.1)
	if relic:
		dungeon.find_stuff({relic: 1} as Dictionary[Stuff, int])
		dungeon.say("It's still shining. On a smith's anvil, this could be the front end of something." if plan.is_sea() else "The Twins' lock. A smith's anvil could turn this back into a pistol.", Hud.GOLD, 6.0)
	elif weapon in dungeon.fighter.owned():
		dungeon.find_stuff({dungeon.delve.steel: 2, dungeon.delve.heart: 1} as Dictionary[Stuff, int])
		dungeon.say("You've got one of those, so you break this one up. +2 %s, 1 %s" % [dungeon.delve.steel.title.to_lower(), dungeon.delve.heart.title.to_lower()], Hud.GOLD, 5.0)
	else:
		dungeon.find_gear(weapon)


## Two chests, and an idol in between. They're worth carrying.
func _lay_out() -> void:
	_is_laid_out = true
	for i in 2:
		var luck := _luck_of(&"chest", i)
		dungeon.unearth(Prize.chest(snappedi(roundi(luck.randf_range(300.0, 440.0) * dungeon.omen.gold * dungeon.left_over), 5)), global_transform * _boxes[i])
	var idol := _boxes[0].interpolate_with(_boxes[1], 0.5)
	dungeon.unearth(Prize.make(Wares.IDOL), global_transform * Transform3D(idol.basis, on_floor(Vector2(idol.origin.x, idol.origin.z))))


func update(delta: float) -> void:
	super(delta)
	if not _is_laid_out and dungeon.is_led_by_you:
		_lay_out()
	_way_up.prompt = _ride + ", and take everyone with you" if dungeon.is_led_by_you and not dungeon.company().is_empty() else _ride
	_shown.rotation.y += delta * 0.7
