@tool
class_name ForgeGate
extends Sight
## The way into the mountain: a black galleon that the rock has swallowed, with a great iron door
## under its bow. +Z points away from the mountain. A trail leads up to it from the beach.

signal knocked # you pressed E at the door
signal entered # you've walked in

const HIGH := 25.0 # how far the cliff sticks up
const FACE := -7.0 # where the cliff is
const DOOR := Vector3(0.0, 2.35, -7.6)
const DOOR_SIZE := 2.7
const SHIP_SIZE := 1.65
const ROCK := Color("4b4644")

## The dungeon behind the door.
@export var delve: Delve
@export var type: ShipType
## How high up the mountain it is.
@export var height := 32.0
## Which way the trail down to the beach leaves the middle of the island, in degrees. 90 is +Z.
@export var beach := 151.0

var is_open := false

var _door: Node3D
var _spot: Spot
var _glow: OmniLight3D
var _embers: CPUParticles3D
var _line := PackedVector3Array() # the trail
var _arrivals := PackedVector3Array() # measured from the middle of the island
var _arrivals_face := 0.0


func shape_land(on_island: Island) -> void:
	# A shelf cut into the mountain with a cliff behind it, and a slot in the cliff for the tunnel.
	var inwards := Transform3D(basis, Vector3(position.x, 0.0, position.z)).affine_inverse()
	on_island.reshape(Vector2(position.x, position.z), 66.0, func(spot: Vector2, now: float) -> float:
		var at := inwards * Vector3(spot.x, 0.0, spot.y)
		if at.z > FACE - 5.4 or (absf(at.x) < 7.5 and at.z > FACE - 23.0):
			var hole := 9.0 if at.z < FACE - 6.4 and absf(at.x) < 7.5 else 0.0 # the tunnel goes down
			return lerpf(height, now, smoothstep(18.0, 33.0, Vector2(at.x, maxf(at.z - 4.0, 0.0) * 1.05).length())) - hole
		var deep := FACE - at.z
		var share := smoothstep(35.0, 18.0, absf(at.x)) * smoothstep(44.0, 22.0, deep)
		return maxf(now, lerpf(now, height + HIGH + deep * 0.3 + 2.0 * sin(at.x * 0.35), share)))
	_find_trail(on_island)
	on_island.make_shelf(_line, 4.4, 5.0)


## Finds an easy way up. It climbs steadily, and at every step it goes wherever the mountain is just
## as high as it should be by then.
func _find_trail(on_island: Island) -> void:
	var start := deg_to_rad(beach)
	var end := Vector2(position.x, position.z) + Vector2(-basis.x.x, -basis.x.z) * 17.0 # the side of the terrace it arrives at
	var turn := angle_difference(start, end.angle())
	var steps := int(absf(turn) * end.length() / 5.0)
	var aways := PackedFloat32Array()
	for i in steps + 1:
		var share := float(i) / steps
		var way := Vector2.from_angle(start + turn * share)
		var away := on_island.radius * 1.3
		while away > 20.0 and on_island.ground(way.x * away, way.y * away) < lerpf(0.9, height, share):
			away -= 1.0
		aways.append(away)
	aways[steps] = end.length()
	for again in 5: # no sharp corners
		var before := aways.duplicate()
		for i in range(1, steps):
			aways[i] = (before[i - 1] + before[i] * 2.0 + before[i + 1]) * 0.25
	_line.clear()
	for i in steps + 1:
		var spot := Vector2.from_angle(start + turn * i / steps) * aways[i]
		_line.append(Vector3(spot.x, lerpf(0.9, height, float(i) / steps), spot.y))
	for step: float in [0.35, 0.7, 1.0]: # over to the door
		var spot := end.lerp(Vector2(position.x, position.z) - Vector2(basis.z.x, basis.z.z) * 2.0, step)
		_line.append(Vector3(spot.x, height, spot.y))


func _build() -> void:
	is_open = false
	_model.area = 40.0
	_add_cliff()
	_add_portal()
	_add_tunnel()
	_add_ship()
	_add_door()
	_add_trail()
	for side: float in [-1.0, 1.0]:
		var bowl := Vector3(5.9 * side, 0.0, -1.2)
		_model.place = Transform3D(Basis.IDENTITY, bowl)
		Buildings.brazier(_model)
		_model.place = Transform3D(Basis(Vector3.UP, side * 0.5) * Basis(Vector3.RIGHT, -0.1), Vector3(9.6 * side, -0.35, FACE + 2.3))
		Fittings.anchor(_model, 5.6)
		_model.place = Transform3D.IDENTITY
		_solid_pole(bowl, 1.0, 0.4)
		_solid_box(Vector3(9.6 * side, 2.0, FACE + 1.7), Vector3(4.6, 5.0, 1.6))
		var fire := Fire.new()
		fire.size = 1.25
		fire.strength = 1.9
		fire.position = bowl + Vector3.UP * 0.95
		_add(fire, "Fire")


## A sheet of rock in front of the steep part of the land, with a hole in it for the door.
func _add_cliff() -> void:
	const HOLE := 4.4
	var face := func(x: float, y: float) -> Vector3: # it curves back into the mountain at the top and the sides
		var over := maxf(y - HIGH + 3.0, 0.0)
		var past := maxf(absf(x) - 17.0, 0.0)
		return Vector3(x, minf(y, HIGH - 0.5 + over * 0.2), FACE - 0.3 - y * 0.05 - over * 1.9 - past * 0.7 - past * past * 0.17)
	var calm := func(point: Vector3) -> float: # flat where the portal is built against it
		return clampf(maxf(absf(point.x) - 4.6, point.y - 7.4) * 0.5, 0.06, 1.0)
	_model.shade_by = func(point: Vector3) -> float: return Crags.shade(point) * lerpf(0.62, 1.0, smoothstep(-0.5, 5.0, point.y))
	_model.use(Surface.ROCK, ROCK)
	for part: Array in [[-29.0, -HOLE, -1.5, HIGH + 6.0, 22], [HOLE, 29.0, -1.5, HIGH + 6.0, 22], [-HOLE, HOLE, 7.6, HIGH + 6.0, 8]]:
		var rows: Array[PackedVector3Array] = []
		var down := 28 if part[2] < 0.0 else 20
		for i in down + 1:
			var row := PackedVector3Array()
			for j in part[4] + 1:
				row.append(face.call(lerpf(part[0], part[1], float(j) / part[4]), lerpf(part[3], part[2], float(i) / down)))
			rows.append(row)
		_model.sheet(Crags.rough(rows, 1.7, calm))
	_model.shade_by = Callable()
	for side: float in [-1.0, 1.0]:
		_solid_box(Vector3(17.2 * side, HIGH * 0.5 - 1.0, FACE - 1.4), Vector3(27.0, HIGH, 2.2))
	var random := _model.random
	for side: float in [-1.0, 1.0]: # where the cliff runs into the mountain
		for i in 7:
			var size := random.randf_range(4.0, 7.5)
			var spot := Vector3(side * random.randf_range(19.0, 24.0), 0.0, FACE - random.randf_range(2.5, 8.0))
			_model.use(Surface.ROCK, ROCK.lightened(random.randf() * 0.05)).ball(spot + Vector3.UP * i * 3.4, Vector3(size, size * 0.9, size), 12, 0.24)
	for i in 26: # fallen from above
		var x := random.randf_range(6.5, 24.0) * (1.0 if i % 2 else -1.0)
		var size := random.randf_range(0.7, 2.6)
		var spot := Vector3(x, 0.0, FACE + random.randf_range(0.2, 1.6 + size))
		spot.y = _ground(spot.x, spot.z)
		_model.use(Surface.ROCK, ROCK.lightened(random.randf() * 0.08)).ball(spot + Vector3.UP * size * 0.12, Vector3(size, size * 0.75, size * 0.9), 10, 0.24)


## Black stone blocks round the opening.
func _add_portal() -> void:
	var random := _model.random
	const RING := 3.5
	for i in 22: # wedges in a circle
		var angle := TAU * (i + 0.5) / 22.0
		var out := Vector3(cos(angle), sin(angle), 0.0)
		var middle := Vector3(0.0, DOOR.y, FACE + 0.75) + out * (RING - 0.38)
		if middle.y < -0.2:
			continue
		_model.place = Transform3D(Basis(Vector3.BACK, angle), middle)
		_model.use(Surface.MASONRY, Fittings.BASALT.lightened(random.randf() * 0.07))
		_model.box(Vector3.ZERO, Vector3(0.92, TAU * RING / 22.0 * 0.95, 1.55 + 0.1 * (i % 2)), 0.05)
	_model.place = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]: # pillars with a face of iron
		for i in 6:
			var y := 0.65 + i * 1.3
			_model.use(Surface.MASONRY, Fittings.BASALT.darkened(0.06 * (i % 2)).lightened(random.randf() * 0.05))
			_model.box(Vector3(4.55 * side, y, FACE + 0.55), Vector3(1.7 - 0.04 * i, 1.28, 2.3 - 0.05 * i), 0.07)
		_model.use(Surface.IRON, Fittings.IRON)
		for y: float in [0.5, 3.0, 5.6]:
			_model.box(Vector3(4.55 * side, y, FACE + 0.6), Vector3(1.84, 0.3, 2.44), 0.03)
			for x: float in [-0.6, 0.0, 0.6]:
				_model.ball(Vector3(4.55 * side + x, y, FACE + 1.84), Vector3(0.16, 0.16, 0.1), 8)
		_solid_box(Vector3(4.6 * side, 4.0, FACE + 0.55), Vector3(1.9, 9.0, 2.4))
		for i in 5: # the corners between the ring and the pillars
			var y := [0.3, 1.6, 4.0, 5.3, 6.5][i] as float
			var from := sqrt(maxf(RING * RING - pow(y - DOOR.y, 2.0), 0.0))
			_model.use(Surface.MASONRY, Fittings.BASALT.darkened(random.randf() * 0.1))
			_model.box(Vector3((from + 3.9) * 0.5 * side, y, FACE + 0.3), Vector3(maxf(4.1 - from, 0.2) + 0.5, 1.32, 1.5), 0.05)
	_model.use(Surface.MASONRY, Fittings.BASALT.lightened(0.05))
	_model.box(Vector3(0.0, 7.05, FACE + 0.45), Vector3(9.6, 1.5, 2.1), 0.08)
	_model.box(Vector3(0.0, 8.0, FACE + 0.55), Vector3(11.4, 0.6, 2.7), 0.08)
	_solid_box(Vector3(0.0, 7.4, FACE + 0.45), Vector3(11.0, 1.9, 2.4))
	for i in 5: # a row of skulls over the door
		_model.place = Transform3D(Basis(Vector3.UP, PI), Vector3((i - 2) * 1.75, 7.02, FACE + 1.62))
		Bones.skull(_model, 0.98 if i == 2 else 0.78, Color("8f8878"), 0.8, 0.8)
		Bones.eyes(_model, 0.98 if i == 2 else 0.78, Fittings.EMBER)
	_model.place = Transform3D.IDENTITY
	_model.use(Surface.COBBLES, Fittings.BASALT)
	_model.box(Vector3(0.0, -0.1, FACE + 2.6), Vector3(8.0, 0.34, 6.6), 0.05)


## A short tunnel behind the door that goes down towards the light of a fire. You're somewhere else
## before you get to the end of it.
func _add_tunnel() -> void:
	const LONG := 18.0
	const LEVEL := 6.6 # how far in it starts to go down
	var down := func(z: float) -> float: # steps
		var deep := maxf(FACE - LEVEL - z, 0.0)
		return -0.3 * ceilf(deep / 0.42)
	var rows: Array[PackedVector3Array] = []
	for i in 17:
		var z := FACE + 0.2 - LONG * i / 16.0
		var row := PackedVector3Array()
		for j in 15:
			var angle := PI * (1.21 - 1.42 * j / 14.0)
			var share := inverse_lerp(sin(PI * -0.21), 1.0, sin(angle)) # how far up the wall it is
			row.append(Vector3(cos(angle) * 3.3, lerpf(down.call(z) - 0.1, 5.15 - 0.4 * maxf(FACE - LEVEL + 1.0 - z, 0.0), share), z))
		rows.append(row)
	_model.shade_by = func(point: Vector3) -> float: return lerpf(0.05, 0.75, smoothstep(FACE - 13.0, FACE, point.z)) * Crags.shade(point)
	_model.use(Surface.ROCK, ROCK.darkened(0.1))
	_model.sheet(Crags.rough(rows, 0.5))
	_model.use(Surface.COBBLES, ROCK).quad(Vector3(-3.6, 0.02, FACE + 0.4), Vector3(3.6, 0.02, FACE + 0.4), Vector3(3.6, 0.02, FACE - LEVEL), Vector3(-3.6, 0.02, FACE - LEVEL))
	for i in 26:
		var z := FACE - LEVEL - 0.42 * i
		_model.use(Surface.MASONRY, Fittings.BASALT.lightened(_model.random.randf() * 0.05)).box(Vector3(0.0, down.call(z - 0.2) - 0.4, z - 0.26), Vector3(7.0, 0.8, 0.52), 0.03)
	_model.shade_by = Callable()
	var far := MeshInstance3D.new()
	var wall := QuadMesh.new()
	wall.size = Vector2(9.0, 9.0)
	far.mesh = wall
	far.material_override = ShaderMaterial.new()
	(far.material_override as ShaderMaterial).shader = preload("res://world/sights/firelight.gdshader")
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.position = Vector3(0.0, -3.7, FACE - LONG + 0.6)
	_add(far, "Firelight")
	for side: float in [-1.0, 1.0]:
		_solid_box(Vector3(3.5 * side, 1.0, FACE - LONG * 0.5), Vector3(1.0, 11.0, LONG))
	_solid_box(Vector3(0.0, -0.48, FACE - 3.0), Vector3(8.0, 1.0, 7.4))
	_solid_box(Vector3(0.0, 1.0, FACE - LEVEL - 0.6), Vector3(8.0, 11.0, 1.0)) # you're inside before you get to the steps, or waiting for a friend
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff7a34")
	_glow.light_energy = 0.0
	_glow.omni_range = 19.0
	_glow.position = Vector3(0.0, -1.7, FACE - 12.0)
	_add(_glow, "Glow")
	_embers = Lava.embers(Vector2(2.2, 1.6), 26, 1.1)
	_embers.position = Vector3(0.0, -3.4, FACE - 11.0)
	_embers.emitting = false
	_add(_embers, "Embers")


func _add_ship() -> void:
	var ship := ShipModel.new()
	_add(ship, "Ship")
	ship.build(type, Color.WHITE, Color("252427"), type.guns, ShipPaint.Style.CINDER)
	ship.set_sails(0.86)
	ship.set_holes(4.0)
	ship.transform = Transform3D((Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.16) * Basis(Vector3.BACK, 0.05)).scaled(Vector3.ONE * SHIP_SIZE), Vector3(0.0, 11.0, -17.0))
	var random := _model.random
	for i in 34: # the rock has closed round it
		var side := 1.0 if i % 2 else -1.0
		var z := FACE - 1.0 - (i / 2) * 1.5
		var size := random.randf_range(3.0, 5.0)
		var wide := lerpf(4.4, 6.6, clampf((FACE - z) / 12.0, 0.0, 1.0))
		_model.use(Surface.ROCK, ROCK.lightened(random.randf() * 0.06))
		_model.ball(Vector3(side * (wide + size * 0.3), HIGH - 5.5 + random.randf_range(-1.0, 1.4) + (FACE - z) * 0.32, z), Vector3(size, size * 0.9, size), 12, 0.22)
	for i in 5: # chains that hold the door's weight
		if i != 2:
			Fittings.chain(_model, Vector3((i - 2) * 1.9, 8.2, FACE + 1.3), Vector3((i - 2) * 1.05, 13.6, FACE + 3.6 - absf(i - 2) * 1.1), 0.5)


## An iron wheel made of old cannons, with a skull in the middle. It rolls out of the way.
func _add_door() -> void:
	_door = Node3D.new()
	_door.position = DOOR
	_add(_door, "Door")
	draw_wheel().add_to(_door, "Wheel")
	_spot = Spot.make("Knock on the iron door", Vector3(0.0, 1.0, FACE + 1.6), knocked.emit, 4.2)
	_add(_spot, "Knock")
	var shape := CylinderShape3D.new()
	shape.height = 0.7
	shape.radius = DOOR_SIZE + 0.4
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.rotation.x = PI * 0.5
	body.add_child(collider)
	_door.add_child(body)


static func draw_wheel() -> MeshMaker:
	var wheel := MeshMaker.new(8)
	wheel.place = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO) # upright, facing +Z
	wheel.use(Surface.IRON, Color("2d2c30"))
	wheel.lathe(Vector3(0.0, -0.3, 0.0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(DOOR_SIZE, 0.0), Vector2(DOOR_SIZE, 0.3), Vector2(DOOR_SIZE - 0.4, 0.3), Vector2(DOOR_SIZE - 0.4, 0.2), Vector2(0.0, 0.2)]), 40)
	wheel.use(Surface.IRON, Color("4a4240"))
	wheel.lathe(Vector3.ZERO, PackedVector2Array([Vector2(DOOR_SIZE - 0.5, -0.05), Vector2(DOOR_SIZE - 0.46, 0.16), Vector2(DOOR_SIZE - 0.08, 0.16), Vector2(DOOR_SIZE, 0.05), Vector2(DOOR_SIZE, -0.2)]), 40)
	wheel.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.12, -0.08), Vector2(1.08, 0.3), Vector2(0.86, 0.38), Vector2(0.0, 0.38)]), 28)
	wheel.place = Transform3D.IDENTITY
	for i in 24:
		wheel.ball(Vector3(cos(TAU * i / 24.0), sin(TAU * i / 24.0), 0.0) * (DOOR_SIZE - 0.27) + Vector3(0.0, 0.0, 0.17), Vector3(0.17, 0.17, 0.12), 8)
	for i in 8:
		var turn := Basis(Vector3.BACK, TAU * (i + 0.5) / 8.0)
		wheel.place = Transform3D(turn * Basis.from_scale(Vector3(1.25, 0.98, 1.25)), turn * Vector3(0.0, 0.95, 0.0))
		wheel.use(Surface.IRON, Color("35353a"))
		wheel.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.2, 0.08), Vector2(0.185, 0.1), Vector2(0.175, 0.62), Vector2(0.19, 0.63), Vector2(0.19, 0.69), Vector2(0.165, 0.7), Vector2(0.13, 1.18), Vector2(0.165, 1.25), Vector2(0.165, 1.33), Vector2(0.0, 1.33)]), 14)
		wheel.place = Transform3D(Basis(Vector3.BACK, TAU * i / 8.0), Vector3.ZERO)
		wheel.use(Surface.MAGMA, Color("3a302c")).box(Vector3(0.0, 1.66, -0.12), Vector3(0.62, 1.05, 0.12), 0.02) # it's hot on the other side
	wheel.place = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.12, 0.42))
	Bones.skull(wheel, 1.75, Color("77706a"), 1.4, 0.6)
	Bones.eyes(wheel, 1.75, Color("7a2c12"))
	wheel.place = Transform3D.IDENTITY
	return wheel


## Posts along the way up, and a bridge where it crosses the lava.
func _add_trail() -> void:
	island.add_rock(position.x, position.z, 25.0)
	for i in _line.size() - 1:
		island.add_path(Vector2(_line[i].x, _line[i].z), Vector2(_line[i + 1].x, _line[i + 1].z), 3.4)
		if i % 3 == 0:
			island.keep_clear(_line[i].x, _line[i].z, 4.0)
	var home := transform.affine_inverse()
	for i in range(2, _line.size() - 5, 5):
		var way := (_line[i + 1] - _line[i]).normalized()
		var side := way.cross(Vector3.UP).normalized() * (2.7 if i % 2 else -2.7)
		var foot := _line[i] + side
		foot.y = island.ground(foot.x, foot.z)
		if foot.y < _line[i].y - 1.6: # over the lava
			continue
		_model.place = home * Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), foot)
		Fittings.skull_post(_model, 1.9 + 0.4 * _model.random.randf())
	_model.place = Transform3D.IDENTITY
	_add_cart()
	for volcano in island.get_children():
		if volcano is Volcano and volcano.stream.size() > 1:
			_bridge(volcano.stream)


## An ore cart next to the start of the trail, and a bit of sand that's kept clear for what comes down in it.
func _add_cart() -> void:
	var out := Vector3(_line[0].x, 0.0, _line[0].z).normalized()
	var along := out.cross(Vector3.UP)
	var foot := _line[0] + along * 5.4 - out * 0.5
	_arrivals_face = atan2(out.x, out.z)
	_arrivals.clear()
	for i in 10:
		var spot := foot + along * (3.4 + 1.5 * (i / 2)) + out * (1.2 - 1.7 * (i % 2))
		for step in 20: # the beach curves, and the tide shouldn't get it
			if island.ground(spot.x, spot.z) > 0.8:
				break
			spot -= out * 0.5
		spot.y = island.ground(spot.x, spot.z)
		_arrivals.append(spot)
		island.keep_clear(spot.x, spot.z, 1.6)
	island.keep_clear(foot.x, foot.z, 2.6)
	foot.y = minf(island.ground(foot.x - along.x, foot.z - along.z), island.ground(foot.x + along.x, foot.z + along.z))
	var home := transform.affine_inverse()
	var stand := home * Transform3D(Basis(Vector3.UP, _arrivals_face), foot)
	_model.place = stand
	MineProps.cart(_model)
	_model.place = Transform3D.IDENTITY
	_solid_box(stand * Vector3(0.0, 0.6, 0.85), Vector3(1.7, 1.2, 1.2), stand.basis)


func _bridge(stream: PackedVector3Array) -> void:
	for i in _line.size() - 1:
		for j in stream.size() - 1:
			var crossing: Variant = Geometry2D.segment_intersects_segment(Vector2(_line[i].x, _line[i].z), Vector2(_line[i + 1].x, _line[i + 1].z), Vector2(stream[j].x, stream[j].z), Vector2(stream[j + 1].x, stream[j + 1].z))
			if crossing == null:
				continue
			var way := (_line[mini(i + 2, _line.size() - 1)] - _line[maxi(i - 1, 0)]).normalized()
			var middle := Vector3(crossing.x, _line[i].y, crossing.y)
			_draw_bridge(transform.affine_inverse() * middle, transform.basis.inverse() * way)
			return


## Ribs, black boards and chains.
func _draw_bridge(middle: Vector3, way: Vector3) -> void:
	const LONG := 17.0
	const RISE := 0.7
	var random := _model.random
	var flat := (way * Vector3(1.0, 0.0, 1.0)).normalized()
	var slope := way.y / Vector2(way.x, way.z).length()
	var turn := Basis(flat.cross(Vector3.UP), Vector3.UP, -flat)
	var on_deck := func(t: float, x: float, up := 0.0) -> Vector3: # t is from -1 to 1
		return middle + turn * Vector3(x, 0.0, 0.0) + flat * t * LONG * 0.5 + Vector3.UP * (slope * t * LONG * 0.5 + RISE * (1.0 - t * t) + up + 0.16)
	for side: float in [-1.0, 1.0]:
		var beam := PackedVector3Array()
		for i in 13:
			beam.append(on_deck.call(i / 6.0 - 1.0, side * 1.25, -0.26))
		_model.use(Surface.WOOD, Fittings.BLACK_WOOD.darkened(0.2)).tube(beam, Fittings._same(0.17, 13), 8)
		for i in 5:
			var t := i / 2.0 - 1.0
			var foot: Vector3 = on_deck.call(t, side * 1.62, -0.7)
			var top: Vector3 = on_deck.call(t, side * 1.72, 1.12)
			_model.use(Surface.BONE, Bones.OLD_BONE.darkened(0.08 * (i % 2)))
			_model.tube(PackedVector3Array([foot, foot.lerp(top, 0.5) + turn.x * side * 0.16, top, top + turn.x * -side * 0.2 + Vector3.UP * 0.25]), PackedFloat32Array([0.15, 0.13, 0.09, 0.03]), 9)
			if i > 0:
				Fittings.chain(_model, on_deck.call(t - 0.5, side * 1.72, 1.02), top - Vector3.UP * 0.1, 0.2, 0.32)
	for i in 46:
		var t := (i + 0.5) / 23.0 - 1.0
		if i in [9, 30]: # one's missing here and there
			continue
		_model.place = Transform3D(turn * Basis(Vector3.UP, random.randf_range(-0.05, 0.05)), on_deck.call(t, random.randf_range(-0.06, 0.06)))
		_model.use(Surface.WOOD, Fittings.BLACK_WOOD.lightened(random.randf() * 0.1)).box(Vector3(0.0, -0.04, 0.0), Vector3(3.1, 0.09, LONG / 46.0 * 0.9), 0.012)
	_model.place = Transform3D.IDENTITY
	for i in 8: # bumpy enough without stepping over every board
		_solid_ramp(on_deck.call(i / 4.0 - 1.0, 0.0), on_deck.call((i + 1) / 4.0 - 1.0, 0.0), 3.1, 0.3)
	for side: float in [-1.0, 1.0]:
		_solid_box(middle + turn * Vector3(side * 1.75, 0.9, 0.0) , Vector3(0.12, 2.6, LONG * 0.94), Basis.looking_at(way))


## The way up from the beach, measured from the middle of the island.
func trail() -> PackedVector3Array:
	return _line


## Where things end up that somebody has sent up out of the mountain: in a row on the sand where the trail starts.
func arrival(which: int) -> Transform3D:
	var spot := _arrivals[which % _arrivals.size()]
	return Transform3D(Basis(Vector3.UP, _arrivals_face), island.to_global(spot))


## Rolls the door aside.
func open() -> void:
	if is_open:
		return
	is_open = true
	_spot.enabled = false
	var roll := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	roll.tween_property(_door, "position:x", DOOR_SIZE * 2.3, 4.5)
	roll.tween_property(_door, "rotation:z", -2.3, 4.5)
	roll.tween_property(_glow, "light_energy", 9.0, 2.5)
	_embers.emitting = true


## Shuts it again without any fuss, for when nobody is looking.
func close() -> void:
	is_open = false
	_spot.enabled = true
	_door.position = DOOR
	_door.rotation = Vector3.ZERO
	_glow.light_energy = 0.0
	_embers.emitting = false


## Tells you when someone has walked in.
func check(who: Vector3) -> void:
	if is_open and to_local(who).z < FACE - 5.5 and is_in_tunnel(who):
		entered.emit()


## True for anywhere behind the door.
func is_in_tunnel(point: Vector3) -> bool:
	var spot := to_local(point)
	return absf(spot.x) < 3.4 and spot.z < FACE + 0.6 and spot.z > FACE - 16.0 and absf(spot.y) < 4.0


func _ready() -> void:
	add_to_group("gates")
