class_name Growth
extends RefCounted
## Coral and other things that grow out of the walls, the floor and the roof under the sea. It picks real places on the
## rock, so everything sits right on it. Choosing them happens on another thread, like the digging.

const ROCK_PER_CLUMP := 24 # points of the cave's skin. They're about 0.7 m apart.
const DOOR_CLEAR := 3.4
const SEEN_FROM := 46.0
## What grows where: clumps of a few, and single ones. Three of each kind get drawn, and then they're used over and over.
const CLUMPS := 4
const FOOT := Color("5f5f50")
const CLOSE := 3.6 # metres off the floor. Further up they can be simpler.
const SLICES := 6
const DEEP_COLORS: Array[Color] = [Color("6d74b8"), Color("8a6cc4"), Color("4f8fae"), Color("b0609c"), Color("58a396")]
const PALE_COLORS: Array[Color] = [Coral.PALE, Coral.PINK, Coral.PALE, Coral.PURPLE, Coral.TEAL, Coral.ORANGE]

var _places: Dictionary[StringName, Array] = {}


## `room` is for rooms, so that nothing grows where something else is standing.
static func grow(hollow: Hollow, walls: Cave.Walls, luck: int, doors: Array[RoomPlan.Door], room: Room = null) -> Growth:
	var growth := Growth.new()
	var random := RandomNumberGenerator.new()
	random.seed = hash([luck, "coral"])
	var look := hollow.look
	for i in CLUMPS:
		Kit.draft(_title(look, i), _draw_clump.bind(look, i, false))
		Kit.draft(_title(look, i, true), _draw_clump.bind(look, i, true))
	Kit.draft(&"kelp", _draw_kelp)
	var wanted := walls.points.size() / ROCK_PER_CLUMP
	if look == Hollow.Look.PALACE:
		wanted = roundi(wanted * 0.55)
	for attempt in wanted * 6:
		if wanted <= 0:
			break
		var i := random.randi() % walls.points.size()
		var at := walls.points[i]
		var out := walls.normals[i]
		if doors.any(func(door: RoomPlan.Door) -> bool: return at.distance_to(door.spot) < DOOR_CLEAR):
			continue
		var column := hollow.column(at.x, at.z)
		var height := at.y - column.y
		var size := random.randf_range(0.75, 1.0) * (1.7 if random.randf() < 0.3 else 1.0)
		var title := _title(look, random.randi() % CLUMPS, room and height > CLOSE)
		if room:
			if room.plan.has_lava() and at.y < room.plan.middle.y + room.plan.lava + 0.4:
				continue
			if out.y > 0.6: # on the floor, but only where nobody walks
				var spot := room.plan.to_spot(at)
				var inside := room.plan.room_at(spot)
				if inside > 1.9 or not room.is_free(spot, 0.3):
					continue
				if look == Hollow.Look.REEF and random.randf() < 0.4:
					title = &"kelp"
				elif inside > 0.9:
					size = minf(size, 0.6)
				if size > 0.7 and title != &"kelp":
					room.take(spot, 0.5 * size)
		else: # a tunnel's narrow
			if out.y > 0.6 and absf(column.x) > 0.7:
				continue
			size = minf(size * 0.6, 0.62)
		if height > 5.5 and random.randf() < 0.75: # nobody sees it up there
			continue
		var way := out.lerp(Vector3.UP, 0.3 if out.y > -0.5 else 0.0).normalized()
		if room: # in slices like a cake, so that what's behind you doesn't get drawn
			title = StringName("%s|%d" % [title, posmod(floori(Vector2(at.x - room.plan.middle.x, at.z - room.plan.middle.z).angle() / TAU * SLICES), SLICES)])
		growth._places.get_or_add(title, []).append(Transform3D(Coral.on(Vector3.ZERO, way, random.randf() * TAU).basis.scaled(Vector3.ONE * size), at - out * 0.08))
		wanted -= 1
	return growth


## Puts it all there. The places are measured from the dungeon's entrance.
func build(parent: Node3D, from_entrance := Transform3D.IDENTITY) -> void:
	for title in _places:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = Kit.mesh(StringName(title.get_slice("|", 0)), Callable()) # it's been drawn by now
		many.instance_count = _places[title].size()
		for i in many.instance_count:
			many.set_instance_transform(i, from_entrance * (_places[title][i] as Transform3D))
		var part := MultiMeshInstance3D.new()
		part.multimesh = many
		part.visibility_range_end = SEEN_FROM
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(part)


static func _title(look: Hollow.Look, which: int, is_simple := false) -> StringName:
	return StringName("growth_%d_%d%s" % [look, which, "_far" if is_simple else ""])


static func _draw_clump(model: MeshMaker, look: Hollow.Look, which: int, is_simple: bool) -> void:
	var colors: Array[Color] = Coral.COLORS
	var shine := 0.0
	if look == Hollow.Look.PALACE:
		colors = PALE_COLORS
	elif look == Hollow.Look.ABYSS:
		colors = DEEP_COLORS
		shine = 1.0
	var wide: float = [0.5, 0.75, 0.6, 0.8][which]
	model.use(Surface.ROCK, FOOT.darkened(0.6 if shine > 0.0 else 0.0)).ball(Vector3(0.0, -0.02, 0.0), Vector3(wide * 1.35, 0.24, wide * 1.15), 7 if is_simple else 11, 0.22) # it holds on to a lump of old coral
	Coral.clump(model, Transform3D.IDENTITY, [1.0, 0.8, 0.9, 0.7][which], wide, [2, 3, 2, 4][which], shine, colors, is_simple)


static func _draw_kelp(model: MeshMaker) -> void:
	Coral.grow(model, Coral.Kind.WEED, Transform3D.IDENTITY, 2.9, Coral.WEEDS[0])
	Coral.grow(model, Coral.Kind.WEED, Transform3D(Basis.IDENTITY, Vector3(0.3, 0.0, 0.2)), 2.2, Coral.WEEDS[2])
