class_name Passage
extends Node3D
## A tunnel from one room to the next, with the doorways at both ends. Like a Room, it gets drawn on
## another thread first.

const SET_GAP := 4.2 # metres between timbers or arches

var plan: TunnelPlan
var dungeon: Dungeon
var is_built := false
var is_known := false # to you
var is_charted := false # by you or a friend

var _walls: Cave.Walls
var _still: SurfaceTool
var _flames: Array[Dictionary] = []
var _lights := PackedVector3Array() # under the sea there aren't any flames
var _growth: Growth


static func make(with_plan: TunnelPlan, in_dungeon: Dungeon) -> Passage:
	var passage := Passage.new()
	passage.plan = with_plan
	passage.dungeon = in_dungeon
	return passage


func draft() -> void:
	_walls = Cave.dig(plan)
	var model := MeshMaker.new(plan.from.luck + plan.to.index)
	var count := maxi(roundi((plan.length - 4.0) / SET_GAP) - 1, 0)
	for i in count:
		var share := lerpf(2.6, plan.length - 2.6, (i + 1.0) / (count + 1.0)) / plan.length
		var way := plan.way(share)
		model.place = Transform3D(Basis(Vector3.UP.cross(way), Vector3.UP, way), plan.at(share))
		match plan.look:
			Hollow.Look.MINE: _timber(model)
			Hollow.Look.FOUNDRY: _arch(model)
			Hollow.Look.HEART: _ribs(model)
			Hollow.Look.REEF: pass # coral does the job there
			Hollow.Look.PALACE: PalaceProps.arch(model)
			Hollow.Look.ABYSS: AbyssProps.ribs(model)
	model.place = Transform3D.IDENTITY
	if not plan.is_secret:
		var lamps := 1 if plan.length < 17.0 else 2
		for i in lamps:
			var share := (i + 1.0) / (lamps + 1.0)
			var side := plan.way(share).cross(Vector3.UP) * (1.0 if (plan.to.index + i) % 2 else -1.0)
			var wall := plan.at(share) + side * 1.62 + Vector3.UP * 1.95
			model.place = Transform3D(Basis(Vector3.UP.cross(-side), Vector3.UP, -side), wall)
			if plan.is_sea():
				_lights.append(SeaLamps.on_wall(model, plan.look, dungeon.flame))
			else:
				Fittings.sconce(model)
				_flames.append({"at": wall - side * 0.34 + Vector3.UP * 0.2, "size": 0.6, "strength": 1.7})
			model.place = Transform3D.IDENTITY
	if not model.is_empty():
		_still = model.prepare()
	if plan.is_sea():
		_growth = Growth.grow(plan, _walls, plan.from.luck + plan.to.index, [plan.start, plan.end] as Array[RoomPlan.Door])


func build() -> void:
	is_built = true
	for mesh in _walls.meshes():
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = Cave.paint(plan.look)
		add_child(part)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = _walls.shape()
	body.add_child(shape)
	add_child(body)
	if _still:
		var furniture := MeshInstance3D.new()
		furniture.mesh = _still.commit()
		add_child(furniture)
	for door: RoomPlan.Door in [plan.start, plan.end]:
		var frame := Doorway.frame(plan.look)
		frame.transform = Room.facing_in(Vector2(door.spot.x, door.spot.z), Vector2(door.out.x, door.out.z), door.spot.y)
		add_child(frame)
		var posts := StaticBody3D.new()
		posts.transform = frame.transform
		Doorway.add_solids(posts)
		add_child(posts)
	for flame in _flames:
		var fire := Fire.new()
		fire.size = flame.size
		fire.strength = flame.strength
		fire.color = dungeon.flame
		fire.position = flame.at
		add_child(fire)
	for where in _lights:
		var light := Lamp.make(where, 12.0, 2.3)
		light.light_color = dungeon.flame.lerp(Color.WHITE, 0.5)
		add_child(light)
	if _growth:
		_growth.build(self)
	_growth = null
	_walls = null
	_still = null


## True if a point is in the tunnel, and not in one of the rooms.
func holds(point: Vector3) -> bool:
	var here := to_local(point)
	return plan.covers(here.x, here.z) and here.y > plan.box.position.y and here.y < plan.box.end.y and plan.column(here.x, here.z).x < 0.6


# --- What's in it ---------------------------------------------------------------------

static func _timber(model: MeshMaker) -> void:
	var random := model.random
	for side: float in [-1.0, 1.0]:
		model.use(Surface.WOOD, MineProps.OLD_WOOD.darkened(random.randf() * 0.2))
		model.spar(Vector3(side * 1.72, -0.3, 0.0), Vector3(side * 1.5, 3.05, 0.0), 0.17, 0.14, 8)
		model.spar(Vector3(side * 1.55, 2.45, 0.0), Vector3(side * 1.0, 3.0, 0.0), 0.07, 0.07, 6)
	model.use(Surface.WOOD, MineProps.OLD_WOOD.lightened(random.randf() * 0.06))
	model.spar(Vector3(-1.95, 3.12 + random.randf_range(-0.04, 0.04), 0.0), Vector3(1.95, 3.12 + random.randf_range(-0.04, 0.04), 0.0), 0.16, 0.16, 8)
	for i in 5: # boards over it, holding the roof up
		model.use(Surface.WOOD, MineProps.OLD_WOOD.darkened(random.randf() * 0.25))
		model.box(Vector3((i - 2) * 0.52, 3.31, random.randf_range(-0.2, 0.2)), Vector3(0.46, 0.05, random.randf_range(1.6, 2.6)), 0.01)


static func _arch(model: MeshMaker) -> void:
	const STONE := Color("665d56")
	for side: float in [-1.0, 1.0]:
		for i in 3:
			model.use(Surface.MASONRY, STONE.darkened(model.random.randf() * 0.15))
			model.box(Vector3(side * 1.86, 0.3 + i * 0.68, 0.0), Vector3(0.5, 0.67, 0.6), 0.03)
	for i in 9:
		var angle := PI * (i + 0.5) / 9.0
		var here := Vector3(cos(angle) * 1.82, 2.0 + sin(angle) * 1.82, 0.0)
		var before := model.place
		model.place = before * Transform3D(Basis(Vector3.BACK, angle - PI * 0.5), here)
		model.use(Surface.MASONRY, STONE.darkened(model.random.randf() * 0.18))
		model.box(Vector3.ZERO, Vector3(0.7, 0.46, 0.56), 0.03)
		model.place = before


static func _ribs(model: MeshMaker) -> void:
	var bone := Bones.OLD_BONE.darkened(0.16)
	for side: float in [-1.0, 1.0]:
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 10:
			var share := i / 9.0
			path.append(Vector3(side * 1.8 * cos(share * 1.5), -0.2 + 3.9 * sin(share * 1.55), 0.12 * sin(share * 3.0) * side))
			radii.append(lerpf(0.15, 0.07, share))
		model.use(Surface.BONE, bone).tube(path, radii, 8)
	model.use(Surface.BONE, bone).ball(Vector3(0.0, 3.72, 0.0), Vector3(0.42, 0.34, 0.5), 9, 0.08)
	if model.random.randf() < 0.6:
		HeartProps.candle(model, Vector3(1.35 * (1.0 if model.random.randf() < 0.5 else -1.0), 0.0, 0.4), 0.22)
