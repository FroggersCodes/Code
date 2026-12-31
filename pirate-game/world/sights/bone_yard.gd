@tool
class_name BoneYard
extends Sight
## Where the dead build their ships: a half-finished one on a slipway, all bones and black timber.
## +Z points at the sea, and the ship's bow points up the beach.

signal ledger_read

@export var type: ShipType
@export var wood: Supply
@export var shot: Supply

const BLACK := Color("2b2a2d")
const TILT := Basis(Vector3.RIGHT, 0.075) # the slope of the slipway

var _shape: ShipShape
var _ship: Transform3D


## An even slope down into the water.
func shape_land(on_island: Island) -> void:
	var inwards := Transform3D(basis, Vector3(position.x, 0.0, position.z)).affine_inverse()
	on_island.reshape(Vector2(position.x, position.z), 34.0, func(spot: Vector2, now: float) -> float:
		var at := inwards * Vector3(spot.x, 0.0, spot.y)
		var past := Vector2(maxf(absf(at.x) - 9.5, 0.0), maxf(-15.0 - at.z, at.z - 13.0) if at.z < -15.0 or at.z > 13.0 else 0.0).length()
		return lerpf(1.0 - at.z * 0.075, now, smoothstep(0.0, 11.0, past)))


func _build() -> void:
	_model.area = 30.0
	_shape = ShipShape.new(type)
	_ship = Transform3D(TILT, Vector3(0.0, 0.0, -1.0))
	var lift := 0.0 # so the keel is clear of the sand
	for i in 9:
		var spot := _ship * Vector3(0.0, 0.0, (i / 8.0 - 0.5) * type.length)
		lift = maxf(lift, _ground(spot.x, spot.z) - spot.y)
	_ship.origin.y = lift + type.draft() + 0.5
	_add_slipway()
	_add_hull()
	_add_scaffold()
	_add_crane()
	_add_clutter()
	_add_desk()
	for z: float in [-9.0, 0.0, 9.0]:
		var under := transform * Vector3(0.0, 0.0, z)
		island.keep_clear(under.x, under.z, 9.5)
	island.add_rock(position.x, position.z, 13.0)


## Two greased beams that run down into the sea.
func _add_slipway() -> void:
	var under := -type.draft() - 0.3
	for side: float in [-1.0, 1.0]:
		var top := _ship * Vector3(side * 0.95, under, -type.length * 0.5 - 1.5)
		var bottom := _ship * Vector3(side * 0.95, under, type.length * 0.5 + 9.0)
		_model.place = Transform3D(Basis.looking_at(bottom - top), (top + bottom) * 0.5)
		_model.use(Surface.WOOD, BLACK.lightened(0.05)).box(Vector3.ZERO, Vector3(0.34, 0.3, top.distance_to(bottom)))
	for i in 11:
		var spot := _ship * Vector3(0.0, under - 0.2, (i / 10.0 - 0.42) * (type.length + 9.0))
		_model.place = Transform3D(TILT, spot)
		_model.use(Surface.WOOD, Buildings.GREY_WOOD.darkened(0.45)).box(Vector3.ZERO, Vector3(3.6, 0.28, 0.32))
	for i in 5: # blocks under the keel
		_model.place = _ship * Transform3D(Basis.IDENTITY, Vector3(0.0, -type.draft() - 0.14, (i / 4.0 - 0.5) * type.length * 0.72))
		_model.use(Surface.WOOD, Buildings.TIMBER.darkened(0.5)).box(Vector3.ZERO, Vector3(0.8, 0.3, 0.42))
	_model.place = Transform3D.IDENTITY


## A keel of black timber with ribs of bone, and the first few planks.
func _add_hull() -> void:
	_model.place = _ship
	var keel := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in 13:
		var t := i / 12.0 * 0.96
		keel.append(Vector3(0.0, _shape.keel_y(t), _shape.z(t, 0.0)))
		thick.append(0.17)
	for y: float in [0.3, 0.6, 0.85, 1.12]: # up the bow
		var high := lerpf(_shape.keel_y(0.98), _shape.rail_y(1.0) + 0.5, y)
		keel.append(Vector3(0.0, high, _shape.z(1.0, high)))
		thick.append(0.17 - 0.04 * y)
	_model.use(Surface.WOOD, BLACK).tube(keel, thick, 8)
	_model.spar(Vector3(0.0, _shape.keel_y(0.0), _shape.z(0.0, 0.0)), Vector3(0.0, _shape.rail_y(0.0, true) - 0.7, _shape.z(0.0, 3.0)), 0.17, 0.13, 8)
	for i in 15:
		var t := 0.035 + i * 0.067
		var top := _shape.rail_y(t, t < ShipShape.STERN_DECK) + 0.15 * sin(i * 2.4)
		if i in [9, 12]: # not cut to length yet
			top = _shape.deck_y(t) * 0.7
		for side: float in [-1.0, 1.0]:
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			for j in 9:
				var up := j / 8.0
				var y := lerpf(_shape.keel_y(t) + 0.04, top, pow(up, 1.25))
				path.append((_shape.side(t, y) - Vector3(0.09, 0.0, 0.0)) * Vector3(side, 1.0, 1.0))
				radii.append(lerpf(0.13, 0.055, up) * (1.12 if j % 4 == 0 else 1.0))
			if i % 4 == 3:
				_model.use(Surface.WOOD, BLACK.lightened(0.06))
			else:
				_model.use(Surface.BONE, Bones.OLD_BONE.darkened(0.05 * (i % 3)))
			_model.tube(path, radii, 9)
	# Planks, from the keel up. There are more of them on the far side.
	for side: float in [-1.0, 1.0]:
		for i in 11:
			var from := 0.02 + 0.05 * fmod(i * 0.618, 1.0) + (0.18 if i > 6 else 0.0)
			var to := 0.97 - 0.1 * fmod(i * 0.382, 1.0) - (0.3 if i > 4 else 0.0) - (0.2 if i > 7 else 0.0)
			if (side > 0.0 and i > 5) or (i == 4 and side > 0.0):
				continue
			var rows: Array[PackedVector3Array] = []
			for edge in 2:
				var row := PackedVector3Array()
				for j in 19:
					var t := lerpf(from, to, j / 18.0 if side > 0.0 else 1.0 - j / 18.0)
					var share := (i + 1.0 - edge * 0.94) / 13.0
					var y := lerpf(_shape.keel_y(t), _shape.deck_y(t), pow(share, 0.8))
					row.append((_shape.side(t, y) + _shape.out(t, y) * 0.05) * Vector3(side, 1.0, 1.0))
				rows.append(row)
			_model.use(Surface.CHARRED if i % 4 == 1 else Surface.PLANKS, BLACK.lightened(0.03 * (i % 3))).slab(rows, 0.07)
	# A few deck beams, and a skull waiting to go on the bow.
	for i in 6:
		var t := 0.3 + i * 0.1
		var half := _shape.half_width(t) - 0.12
		_model.use(Surface.WOOD, BLACK.lightened(0.1)).box(Vector3(0.0, _shape.deck_y(t) - 0.14, _shape.z(t, 1.0)), Vector3(half * 2.0, 0.17, 0.2))
	_model.place = Transform3D.IDENTITY
	_solid_box(_ship * Vector3(0.0, 0.2, 0.0), Vector3(type.beam * 0.8, type.deck_height + type.draft() + 1.0, type.length * 0.8), TILT)
	_solid_box(_ship * Vector3(0.0, 0.6, -type.length * 0.45), Vector3(1.2, 4.5, 3.0), TILT)
	for side: float in [-1.0, 1.0]: # props that hold it upright
		for i in 5:
			var t := 0.16 + i * 0.17
			var against := _ship * (_shape.side(t, _shape.deck_y(t) * 0.62) * Vector3(side, 1.0, 1.0))
			var foot := against + Vector3(side * 2.0, 0.0, 0.0)
			foot.y = _ground(foot.x, foot.z) - 0.2
			_model.use(Surface.BARK, Buildings.GREY_WOOD.darkened(0.35)).spar(foot, against, 0.1, 0.08)


## Poles and boards along one side, to work from.
func _add_scaffold() -> void:
	var side := -type.beam * 0.5 - 0.7
	var poles: Array[Vector3] = []
	for i in 5:
		for out: float in [0.0, -1.5]:
			var foot := _ship * Vector3(side + out, 0.0, 0.0)
			foot.z = -7.0 + i * 3.2
			foot.y = _ground(foot.x, foot.z)
			poles.append(foot)
			_model.use(Surface.BARK, Buildings.GREY_WOOD.darkened(0.3)).spar(foot - Vector3.UP * 0.4, foot + Vector3(0.0, 5.2 + 0.3 * sin(i * 3.0 + out), 0.0), 0.085, 0.06)
			_solid_pole(foot, 5.0, 0.12)
	for level: float in [1.9, 3.7]:
		for i in 5:
			var y := poles[0].y + level
			_model.use(Surface.BARK, Buildings.GREY_WOOD.darkened(0.25)).spar(Vector3(poles[i * 2].x + 0.3, y - 0.08, poles[i * 2].z), Vector3(poles[i * 2 + 1].x - 0.3, y - 0.05, poles[i * 2].z), 0.06, 0.055)
			_model.use(Surface.ROPE, Buildings.ROPE.darkened(0.3)).spar(Vector3(poles[i * 2].x, y - 0.16, poles[i * 2].z), Vector3(poles[i * 2].x, y + 0.04, poles[i * 2].z), 0.1, 0.1, 8)
		for j in 3:
			for i in 2:
				_model.use(Surface.WOOD, Buildings.GREY_WOOD.darkened(0.2 + 0.08 * ((i + j) % 3)))
				_model.box(Vector3(poles[0].x - 0.35 - j * 0.42, poles[0].y + level + 0.02, -3.7 + i * 6.3 + 0.2 * j), Vector3(0.38, 0.06, 6.6))
	var ladder := poles[9] + Vector3(-0.2, 0.0, 0.7)
	for x: float in [-0.24, 0.24]:
		_model.use(Surface.WOOD, Buildings.GREY_WOOD.darkened(0.2)).spar(ladder + Vector3(x, -0.1, 0.8), ladder + Vector3(x, 4.4, -0.35), 0.045, 0.04)
	for i in 12:
		_model.spar(ladder + Vector3(-0.24, 0.25 + i * 0.34, 0.7 - i * 0.087), ladder + Vector3(0.24, 0.25 + i * 0.34, 0.7 - i * 0.087), 0.025, 0.025)


## Two poles that lean together, with an anchor hanging from them.
func _add_crane() -> void:
	var top := Vector3(1.2, 7.6, -12.6)
	for foot: Vector3 in [Vector3(-2.6, 0.0, -13.6), Vector3(5.0, 0.0, -13.6)]:
		foot.y = _ground(foot.x, foot.z)
		_model.use(Surface.BARK, BLACK.lightened(0.12)).spar(foot - Vector3.UP * 0.4, top + (top - foot).normalized() * 0.6, 0.17, 0.11)
		_solid_pole(foot, 3.0, 0.25)
	_model.use(Surface.ROPE, Buildings.ROPE.darkened(0.35))
	for i in 4:
		_model.spar(top - Vector3(0.12, 0.05 + 0.06 * i, 0.0), top + Vector3(0.12, 0.05 - 0.06 * i, 0.0), 0.15, 0.15, 9)
	var stay := Vector3(1.5, 0.0, -20.0)
	stay.y = _ground(stay.x, stay.z) + 0.2
	_model.spar(top, stay, 0.03, 0.03, 6)
	_model.use(Surface.WOOD, BLACK).spar(stay - Vector3.UP * 0.6, stay + Vector3(0.0, 0.5, -0.2), 0.11, 0.09)
	Fittings.chain(_model, top - Vector3.UP * 0.2, Vector3(top.x, 3.75, top.z), 0.24)
	_model.place = Transform3D(Basis(Vector3.UP, 0.7), Vector3(top.x, 0.95, top.z))
	Fittings.anchor(_model, 2.9)
	_model.place = Transform3D.IDENTITY
	_solid_box(Vector3(top.x, 1.6, top.z), Vector3(1.8, 2.6, 1.8))


func _add_clutter() -> void:
	var random := _model.random
	# The skull for the bow, on two trestles.
	var skull := Vector3(6.6, 0.0, -8.4)
	skull.y = _ground(skull.x, skull.z)
	for x: float in [-0.75, 0.75]:
		_trestle(skull + Vector3(x, 0.0, 0.0), 0.8, 1.7, PI * 0.5)
	_model.place = Transform3D(Basis(Vector3.UP, -1.0), skull + Vector3(0.0, 1.62, 0.0))
	Bones.skull(_model, 1.7, Bones.OLD_BONE, 1.4, 0.6)
	_model.place = Transform3D.IDENTITY
	_solid_box(skull + Vector3.UP, Vector3(2.2, 2.4, 1.9))
	# Black boards, stacked with gaps so they dry.
	var stack := Vector3(7.6, 0.0, -1.6)
	stack.y = _ground(stack.x, stack.z)
	for i in 5:
		for j in 5:
			_model.place = Transform3D(Basis(Vector3.UP, random.randf_range(-0.03, 0.03)), stack + Vector3((j - 2) * 0.36, 0.2 + i * 0.17, random.randf_range(-0.25, 0.25)))
			_model.use(Surface.WOOD, BLACK.lightened(random.randf() * 0.09)).box(Vector3.ZERO, Vector3(0.32, 0.09, 4.8))
		for z: float in [-1.6, 1.6]:
			_model.place = Transform3D(Basis.IDENTITY, stack + Vector3(0.0, 0.11 + i * 0.17, z))
			_model.use(Surface.WOOD, Buildings.GREY_WOOD).box(Vector3.ZERO, Vector3(1.9, 0.07, 0.1))
	_model.place = Transform3D.IDENTITY
	_solid_box(stack + Vector3.UP * 0.5, Vector3(1.9, 1.0, 5.0))
	# A cauldron of tar over a fire.
	var pot := Vector3(6.4, 0.0, 5.0)
	pot.y = _ground(pot.x, pot.z)
	_model.use(Surface.IRON, Fittings.IRON)
	_model.lathe(pot + Vector3.UP * 0.62, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.4, 0.05), Vector2(0.62, 0.3), Vector2(0.66, 0.62), Vector2(0.6, 0.78), Vector2(0.7, 0.86), Vector2(0.68, 0.92), Vector2(0.56, 0.86), Vector2(0.56, 0.7)]), 20)
	_model.use(Surface.HORN, Color("0d0c0d")).lathe(pot + Vector3.UP * 1.32, PackedVector2Array([Vector2(0.57, 0.0), Vector2(0.0, 0.01)]), 20)
	for i in 3:
		var leg := Vector3(cos(i * TAU / 3.0 + 0.4), 0.0, sin(i * TAU / 3.0 + 0.4))
		_model.use(Surface.IRON, Fittings.IRON).spar(pot + leg * 0.75, pot + leg * 0.5 + Vector3.UP * 0.85, 0.05, 0.05)
	for i in 5:
		var out := Vector3(cos(i * 1.3), 0.0, sin(i * 1.3))
		_model.use(Surface.BARK, Color("2b241e")).spar(pot + out * 0.7 + Vector3.UP * 0.06, pot - out * 0.1 + Vector3.UP * 0.25, 0.07, 0.05)
	_solid_pole(pot, 1.5, 0.75)
	_add_fire(pot + Vector3.UP * 0.12, 0.8)
	for spot: Vector3 in [Vector3(7.9, 0.0, 4.1), Vector3(8.3, 0.0, 5.0), Vector3(-7.2, 0.0, 4.6), Vector3(-7.9, 0.0, 3.8)]:
		spot.y = _ground(spot.x, spot.z)
		Buildings.barrel(_model, spot, 1.05, BLACK.lightened(0.05))
		_solid_pole(spot, 1.0, 0.38)
	# Somebody's half-sawn plank, and what they left behind.
	var saw := Vector3(-8.0, 0.0, -2.4)
	saw.y = _ground(saw.x, saw.z)
	for z: float in [-0.9, 0.9]:
		_trestle(saw + Vector3(0.0, 0.0, z), 0.75, 0.9, 0.0)
	_model.place = Transform3D(Basis(Vector3.UP, 0.05), saw + Vector3(0.0, 0.82, 0.3))
	_model.use(Surface.WOOD, BLACK.lightened(0.1)).box(Vector3.ZERO, Vector3(0.42, 0.1, 3.6))
	_model.use(Surface.IRON, Color("77787a")).box(Vector3(0.0, 0.12, -1.7), Vector3(0.75, 0.16, 0.006), 0.0)
	_model.use(Surface.WOOD, Buildings.PLANK).box(Vector3(0.46, 0.15, -1.7), Vector3(0.18, 0.18, 0.035))
	_model.place = Transform3D.IDENTITY
	_solid_box(saw + Vector3.UP * 0.4, Vector3(0.9, 0.9, 2.4))
	Buildings.coil(_model, Vector3(-6.4, _ground(-6.4, 7.0), 7.0))
	for i in 2:
		var side := 1.0 if i else -1.0
		var foot := Vector3(side * 5.4, 0.0, 11.0)
		foot.y = _ground(foot.x, foot.z)
		_model.place = Transform3D(Basis(Vector3.UP, side * 0.4), foot)
		Fittings.skull_post(_model, 2.6)
	_model.place = Transform3D.IDENTITY

	var pile := _hide_find(Find.Look.SHOT, Vector3(8.4, _ground(8.4, 8.0), 8.0), 0.6)
	pile.supply = shot
	pile.supply_count = 14
	var planks := _hide_find(Find.Look.DRIFTWOOD, Vector3(-7.4, _ground(-7.4, 8.6), 8.6), 0.3)
	planks.supply = wood
	planks.supply_count = 5


func _trestle(foot: Vector3, high: float, wide: float, turned: float) -> void:
	_model.place = Transform3D(Basis(Vector3.UP, turned), foot)
	_model.use(Surface.WOOD, Buildings.GREY_WOOD.darkened(0.25)).box(Vector3(0.0, high, 0.0), Vector3(wide, 0.1, 0.12))
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.22, 0.22]:
			_model.spar(Vector3(x * wide, -0.1, z), Vector3(x * wide, high, 0.0), 0.04, 0.035)
	_model.place = Transform3D.IDENTITY


## The shipwright's desk, with a candle stuck in a skull and a book that says too much.
func _add_desk() -> void:
	var foot := Vector3(6.2, 0.0, -13.2)
	foot.y = _ground(foot.x, foot.z)
	var turn := Basis(Vector3.UP, -0.55)
	var home := Transform3D(turn, foot)
	_model.place = home
	_model.use(Surface.WOOD, BLACK.lightened(0.09)).box(Vector3(0.0, 0.92, 0.0), Vector3(1.7, 0.08, 0.9))
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.32, 0.32]:
			_model.spar(Vector3(x, -0.1, z), Vector3(x, 0.9, z), 0.05, 0.045)
	for page: float in [-1.0, 1.0]: # an open book
		_model.place = home * Transform3D(Basis(Vector3.BACK, -page * 0.1), Vector3(page * 0.16, 1.0, 0.1))
		_model.use(Surface.CLOTH, Color("cbb98f")).box(Vector3.ZERO, Vector3(0.31, 0.05, 0.42), 0.01)
		_model.use(Surface.PLAIN, Color("4a3b2c"))
		for line in 7:
			_model.box(Vector3(0.0, 0.027, -0.15 + line * 0.045), Vector3(0.22 - 0.05 * fmod(line * 0.7, 1.0), 0.003, 0.012), 0.0)
	_model.place = home * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.97, 0.1))
	_model.use(Surface.LEATHER, Color("3a2019")).box(Vector3.ZERO, Vector3(0.7, 0.02, 0.48), 0.005)
	_model.place = home * Transform3D(Basis(Vector3.UP, 2.6), Vector3(-0.6, 1.12, -0.15))
	Bones.skull(_model, 0.27, Bones.OLD_BONE, 0.8)
	_model.place = home
	_model.use(Surface.HORN, Color("d9cfae")).spar(Vector3(-0.6, 1.22, -0.15), Vector3(-0.6, 1.36, -0.15), 0.035, 0.03)
	_model.use(Surface.WOOD, BLACK).box(Vector3(0.0, 0.48, 1.1), Vector3(0.5, 0.05, 0.42)) # a stool
	for i in 3:
		var leg := Vector3(cos(i * TAU / 3.0), 0.0, sin(i * TAU / 3.0)) * 0.18
		_model.spar(Vector3(leg.x * 1.3, -0.1, 1.1 + leg.z * 1.3), Vector3(leg.x, 0.46, 1.1 + leg.z), 0.03, 0.03)
	_model.place = Transform3D.IDENTITY
	_solid_box(foot + Vector3.UP * 0.5, Vector3(1.8, 1.0, 1.0), turn)
	var flame := Fire.new()
	flame.size = 0.16
	flame.position = home * Vector3(-0.6, 1.36, -0.15)
	_add(flame, "Candle")
	_add(Spot.make("Read the shipwright's ledger", home * Vector3(0.0, 1.1, 0.4), ledger_read.emit, 2.8), "Ledger")


func _ready() -> void:
	add_to_group("bone_yards")
