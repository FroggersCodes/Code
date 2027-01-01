class_name RoomShapes
## Recipes for rooms. Each one picks its own sizes, so no two come out the same. You walk in from
## +Z and the way on is towards -Z, and there has to be level floor near the walls at both ends.

const Kind := RoomPlan.Kind

## What a hall is like, or what you have to get past in the other kinds of room.
enum Hall { CAVERN, PILLARS, ROTUNDA, CHANNELS, TERRACES }
enum Crossing { STONES, SLABS } # in the sea they're jellyfish and manta rays
enum Riddle { BRAZIERS, BELLS, CANNON } # in the sea they're mirrors, singing shells and a lantern fish
enum Boss { FORGEMASTER, TWINS, CAPTAIN } # in the sea they're the king, the kraken and the anglerfish

## How far to either side the way on can be, in degrees.
const BENDS := {Kind.MOUTH: 45.0, Kind.HALL: 60.0, Kind.CROSSING: 8.0, Kind.GAUNTLET: 4.0, Kind.RIDDLE: 55.0, Kind.SHRINE: 25.0,
		Kind.LAIR: 50.0, Kind.ARENA: 25.0}


static func shape(room: RoomPlan, random: RandomNumberGenerator) -> void:
	room.luck = random.randi()
	room.is_built = room.look in [Hollow.Look.FOUNDRY, Hollow.Look.PALACE]
	match room.kind:
		Kind.MOUTH: _mouth(room, random)
		Kind.HALL: _hall(room, random)
		Kind.CROSSING: _crossing(room, random)
		Kind.GAUNTLET: _gauntlet(room, random)
		Kind.RIDDLE: _riddle(room, random)
		Kind.SHRINE: _shrine(room)
		Kind.VAULT: _vault(room)
		Kind.NOOK: _nook(room, random)
		Kind.LAIR: _lair(room, random)
		Kind.ARENA: _arena(room, random)
		Kind.HOARD: _hoard(room)
	room.settle()


## How far to the side the way on can go. Some halls only have room for it at the far end.
static func bend(room: RoomPlan) -> float:
	if room.kind == Kind.HALL and room.variant in [Hall.CHANNELS, Hall.TERRACES]:
		return deg_to_rad(12.0)
	if room.kind == Kind.ARENA and room.variant == Boss.FORGEMASTER:
		return deg_to_rad(2.5) # there's only one way over the lava
	return deg_to_rad(BENDS.get(room.kind, 30.0))


static func _cave(room: RoomPlan, how_rough := 1.0) -> void:
	room.is_built = false
	room.rough = how_rough
	room.wobble = 0.4 * how_rough
	room.soft = 3.5


static func _walls(room: RoomPlan) -> void:
	if room.is_built:
		room.rough = 0.12
		room.wobble = 0.0
		room.soft = 0.7
	else:
		room.rough = 0.6
		room.wobble = 0.12
		room.soft = 2.0


static func _mouth(room: RoomPlan, random: RandomNumberGenerator) -> void:
	_cave(room)
	room.outline = [Blob.circle(Vector2.ZERO, 7.0), Blob.circle(Vector2(random.randf_range(3.5, 5.0), -2.5), 4.6), Blob.circle(Vector2(random.randf_range(-5.0, -3.5), -1.0), 4.6)]
	room.high = 4.6
	room.dome = 3.4


static func _hall(room: RoomPlan, random: RandomNumberGenerator) -> void:
	match room.variant:
		Hall.CAVERN:
			_cave(room, 1.3)
			room.outline = [Blob.circle(Vector2.ZERO, random.randf_range(10.0, 12.0))]
			for i in random.randi_range(2, 3):
				room.outline.append(Blob.circle(Vector2.from_angle(random.randf() * TAU) * random.randf_range(7.0, 9.0), random.randf_range(5.5, 7.5)))
			room.high = random.randf_range(5.2, 6.8)
			room.dome = random.randf_range(4.0, 6.0)
			for i in random.randi_range(2, 4): # rock that never got washed away
				var spot := Vector2.from_angle((i + random.randf_range(0.2, 0.8)) * TAU / 4.0) * random.randf_range(4.5, 7.0)
				if absf(spot.x) > 2.6: # not in the doorways
					room.pillars.append(Blob.circle(spot, random.randf_range(0.9, 1.5)))
		Hall.PILLARS:
			_walls(room)
			room.outline = [Blob.box(Vector2.ZERO, Vector2(random.randf_range(19.0, 23.0), random.randf_range(23.0, 28.0)), 0.6)]
			room.high = random.randf_range(6.2, 7.4)
			room.dome = 1.6
		Hall.ROTUNDA:
			_walls(room)
			var wide := random.randf_range(12.5, 14.0)
			room.outline = [Blob.circle(Vector2.ZERO, wide)]
			room.high = 5.4
			room.dome = 6.4
			room.soft = 2.5
			room.lava = -0.9
			room.add_ledge(Blob.circle(Vector2.ZERO, random.randf_range(4.2, 5.4)), -2.6, 0.9)
		Hall.CHANNELS:
			_walls(room)
			var long := random.randf_range(25.0, 29.0)
			room.outline = [Blob.box(Vector2.ZERO, Vector2(24.0, long), 0.6)]
			room.high = 6.6
			room.dome = 2.2
			room.lava = -0.8
			for side: float in [-1.0, 1.0]:
				room.add_ledge(Blob.box(Vector2(side * 6.4, 0.0), Vector2(2.6, long + 6.0), 0.2), -2.6, 0.8)
		Hall.TERRACES:
			_cave(room, 0.9)
			room.outline = [Blob.box(Vector2.ZERO, Vector2(random.randf_range(20.0, 24.0), random.randf_range(26.0, 30.0)), 6.0)]
			room.high = 7.6
			room.dome = 4.0
			var edge := -4.0
			room.add_ledge(Blob.box(Vector2(0.0, edge - 12.0), Vector2(40.0, 24.0), 0.2), 1.9, 0.5)
			var side := -1.0 if random.randf() < 0.5 else 1.0
			room.add_ramp(Vector3(side * 5.4, 0.0, edge + 5.6), Vector3(side * 5.4, 1.9, edge - 0.4), 3.4)
			if random.randf() < 0.6:
				room.add_ramp(Vector3(side * -7.4, 0.0, edge + 5.6), Vector3(side * -7.4, 1.9, edge - 0.4), 2.8)


static func _crossing(room: RoomPlan, random: RandomNumberGenerator) -> void:
	_cave(room, 1.4)
	var long := random.randf_range(34.0, 38.0) + (11.0 if room.is_sea() else 0.0) # you jump a lot further under water
	room.outline = [Blob.box(Vector2.ZERO, Vector2(random.randf_range(17.0, 21.0) + (2.5 if room.is_sea() else 0.0), long), 6.0)]
	room.high = 9.0 if room.is_sea() else 7.5
	room.dome = 6.5
	room.lava = -2.4
	room.add_ledge(Blob.box(Vector2.ZERO, Vector2(44.0, long - 17.0), 0.3), -5.4, 0.9)


static func _gauntlet(room: RoomPlan, random: RandomNumberGenerator) -> void:
	room.is_built = true # straight walls, for the traps to come out of
	_walls(room)
	room.outline = [Blob.box(Vector2.ZERO, Vector2(7.6, random.randf_range(32.0, 37.0)), 0.6)]
	room.high = 5.2
	room.dome = 1.4


static func _riddle(room: RoomPlan, random: RandomNumberGenerator) -> void:
	_walls(room)
	if room.variant == Riddle.CANNON:
		room.outline = [Blob.box(Vector2.ZERO, Vector2(18.0, 23.0), 1.2)]
	elif random.randf() < 0.5:
		room.outline = [Blob.circle(Vector2.ZERO, random.randf_range(9.0, 10.5))]
	else:
		room.outline = [Blob.box(Vector2.ZERO, Vector2(17.0, 11.0), 1.0), Blob.box(Vector2.ZERO, Vector2(11.0, 17.0), 1.0)]
		room.melt = 0.4
	room.high = 5.6
	room.dome = 3.2


static func _shrine(room: RoomPlan) -> void:
	_cave(room, 0.8)
	var side := 1.0 if room.luck % 2 == 0 else -1.0
	room.outline = [Blob.circle(Vector2.ZERO, 5.4), Blob.circle(Vector2(side * 5.0, 0.0), 5.4)]
	room.high = 4.4
	room.dome = 3.6


static func _vault(room: RoomPlan) -> void:
	_walls(room)
	room.outline = [Blob.box(Vector2.ZERO, Vector2(9.5, 9.0), 0.6)]
	room.high = 4.6
	room.dome = 1.2


static func _nook(room: RoomPlan, random: RandomNumberGenerator) -> void:
	_cave(room, 0.6)
	room.outline = [Blob.circle(Vector2.ZERO, 3.9), Blob.circle(Vector2(random.randf_range(-2.4, 2.4), -1.6), 3.0)]
	room.high = 3.3
	room.dome = 1.8


static func _lair(room: RoomPlan, random: RandomNumberGenerator) -> void:
	_cave(room, 1.1)
	room.outline = [Blob.circle(Vector2.ZERO, 9.5), Blob.circle(Vector2.from_angle(random.randf() * TAU) * 6.0, 6.5)]
	room.high = 5.4
	room.dome = 4.6


static func _arena(room: RoomPlan, random: RandomNumberGenerator) -> void:
	match room.variant:
		Boss.FORGEMASTER: # a round floor in a lake of lava
			_cave(room, 1.2)
			room.outline = [Blob.circle(Vector2.ZERO, 21.0)]
			room.high = 9.0
			room.dome = 9.0
			room.lava = -0.75 # high enough to see
			room.add_ledge(Blob.circle(Vector2.ZERO, 30.0), -4.0, 0.9)
			room.add_ledge(Blob.circle(Vector2.ZERO, 14.5), 0.0, 1.0)
			room.add_ledge(Blob.box(Vector2.ZERO, Vector2(6.0, 50.0), 0.5), 0.0, 1.0) # to the doors
		Boss.TWINS:
			room.is_built = true
			_walls(room)
			room.outline = [Blob.box(Vector2.ZERO, Vector2(26.0, 34.0), 1.0)]
			room.high = 8.6
			room.dome = 3.4
		Boss.CAPTAIN: # a cave around the wreck of a ship
			_cave(room, 1.4)
			room.outline = [Blob.box(Vector2.ZERO, Vector2(29.0, 41.0), 11.0), Blob.circle(Vector2(random.randf_range(-6.0, 6.0), 0.0), 15.0)]
			room.high = 9.0
			room.dome = 9.0


static func _hoard(room: RoomPlan) -> void:
	_cave(room, 1.0)
	room.outline = [Blob.circle(Vector2.ZERO, 8.0), Blob.circle(Vector2(0.0, -4.0), 7.0)]
	room.high = 6.0
	room.dome = 5.0
