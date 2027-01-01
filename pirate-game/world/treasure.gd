class_name Treasure
extends Node3D
## Where a scroll says to dig: a red X on some fresh soil, and a chest underneath. There's a
## skull on a stake for each threat level. The hole gets bigger as you dig, and stays when you stop.

signal dug(treasure: Treasure, progress: float) # you're digging, or you've just stopped
signal disturbed(treasure: Treasure) # you've woken its guardians
signal hit_chest(where: Vector3) # the shovel has reached the lid
signal opened(treasure: Treasure) # by you
signal dug_up(treasure: Treasure) # by anybody

const DIG_SECONDS := 2.6
const WAKES_THEM := 0.3 # how far you get before the guardians notice, from 0 to 1
const SOIL := Color("94785a")
const STRIKES_WOOD := 0.55 # how far you get before you see the chest
const LID_OPEN := -1.9 # radians
const PACKED := 1.9 # seconds until the chest's shut again and ready to be carried off

## The bottom of the hole and the soil you've thrown out of it, from the middle outwards: how
## far from the middle, and how high.
const PIT: Array[Vector2] = [Vector2(0.0, 0.05), Vector2(0.3, 0.05), Vector2(0.62, 0.05), Vector2(0.98, 0.05)]
const HEAP: Array[Vector2] = [Vector2(0.8, 0.02), Vector2(0.92, 0.15), Vector2(1.06, 0.27), Vector2(1.22, 0.31), Vector2(1.42, 0.22), Vector2(1.62, 0.08), Vector2(1.82, -0.12)]

var scroll: Scroll
var island: Island
## The seat of the friend whose scroll it is, or Skirmish.YOU.
var whose := Skirmish.YOU
## True once you've beaten everyone who's guarding it.
var is_safe := false:
	set(value):
		is_safe = value
		_spot.enabled = true
		_spot.prompt = "Hold to dig" if is_safe else "Hold to dig (threat level %d)" % scroll.level

var _depth := 0.0 # how much has been dug, from 0 to 1
var _mound: MeshInstance3D
var _boards: Array[MeshInstance3D] = []
var _hole: MeshInstance3D
var _chest: MeshInstance3D
var _lid: MeshInstance3D
var _dirt: CPUParticles3D
var _spot: Spot
var _throw: Tween


func _ready() -> void:
	add_to_group("treasures")
	var mound := MeshMaker.new(5)
	mound.use(Surface.DIRT, SOIL).ball(Vector3(0.0, -0.16, 0.0), Vector3(2.5, 0.62, 2.2), 20, 0.09)
	_mound = mound.add_to(self, "Mound")
	for i in 2:
		var board := MeshMaker.new(6 + i)
		board.use(Surface.WOOD, Color("a83228")).box(Vector3.ZERO, Vector3(1.9, 0.06, 0.26))
		_boards.append(board.add_to(self, "Board%d" % (i + 1)))
	_cross_boards()
	_hole = _draw_hole()
	_hole.hide()

	var chest := MeshMaker.new()
	Riches.chest_box(chest, true, scroll.level)
	_chest = chest.add_to(self, "Chest")
	_chest.scale = Vector3.ONE * Wares.CHEST_SIZE # the same as when you carry it
	_chest.hide()
	var lid := MeshMaker.new()
	Riches.chest_lid(lid, scroll.level)
	_lid = lid.add_to(_chest, "Lid")
	_lid.position = Riches.HINGE

	var clod := MeshMaker.new(2)
	clod.use(Surface.DIRT, SOIL).ball(Vector3.ZERO, Vector3.ONE * 0.11, 7, 0.25)
	_dirt = CPUParticles3D.new()
	_dirt.mesh = clod.build()
	_dirt.emitting = false
	_dirt.amount = 40
	_dirt.lifetime = 0.8
	_dirt.direction = Vector3.UP
	_dirt.spread = 30.0
	_dirt.initial_velocity_min = 2.5
	_dirt.initial_velocity_max = 4.5
	_dirt.scale_amount_min = 0.3
	_dirt.position.y = 0.2
	add_child(_dirt)

	_spot = Spot.make("", Vector3.UP * 0.4, _open, 2.8)
	_spot.hold = DIG_SECONDS
	_spot.shovel = true
	_spot.held.connect(_on_held)
	add_child(_spot)
	is_safe = false
	_put_up_skulls()


func _exit_tree() -> void:
	if _depth > 0.0:
		_clear_grass(0.0)


func _on_held(progress: float) -> void:
	dig(progress)
	dug.emit(self, progress)
	if progress >= WAKES_THEM and not is_safe:
		disturbed.emit(self)


## Somebody's digging here, or they've stopped if `progress` is 0.
func dig(progress: float) -> void:
	_dirt.emitting = progress > 0.0
	if progress > _depth:
		_dig_to(progress)


## Its guardians are awake, so nobody can carry on until they've been beaten.
func wake() -> void:
	_dirt.emitting = false
	_spot.enabled = false


## The guardians have gone back to sleep, so it's all buried again.
func rest_again() -> void:
	is_safe = false
	_depth = 0.0
	if _throw:
		_throw.kill()
	_cross_boards()
	_clear_grass(0.0)
	_mound.position.y = 0.0
	_hole.hide()
	_chest.hide()


# --- Digging --------------------------------------------------------------------------

## The boards go first, then the mound turns into a hole, and near the end you hit the chest.
func _dig_to(depth: float) -> void:
	if _depth == 0.0:
		_throw_boards_aside()
	_depth = depth
	_mound.position.y = -0.5 * smoothstep(0.0, 0.35, depth)
	var wide := lerpf(0.35, 1.0, depth)
	_hole.show()
	_hole.scale = Vector3.ONE * wide
	_clear_grass(1.55 * wide)
	if depth > STRIKES_WOOD:
		if not _chest.visible:
			var you := _way_to_you()
			_chest.basis = Basis(Vector3.UP, atan2(you.x, you.z)).scaled(Vector3.ONE * Wares.CHEST_SIZE) # so you can see the gold
			_chest.show()
			hit_chest.emit(global_position)
		_chest.position.y = remap(depth, STRIKES_WOOD, 1.0, -0.64, -0.38)


func _open() -> void:
	open()
	opened.emit(self)


## Where the chest ends up, next to the hole if there's more than one thing.
func resting_place(aside := 0.0) -> Transform3D:
	var turn := Basis(Vector3.UP, _chest.rotation.y)
	if aside == 0.0:
		return global_transform.orthonormalized() * Transform3D(turn, Vector3(0.0, 0.02, 0.0))
	var spot := to_global(turn * Vector3(aside, 0.0, 0.0))
	var there := island.to_local(spot)
	return Transform3D(global_basis.orthonormalized() * turn, (island.global_transform * island.lying_at(there.x, there.z)).origin)


## Up comes the chest. You see what's inside, and then it's shut again so you can carry it.
func open() -> void:
	remove_from_group("treasures")
	_spot.queue_free()
	_dirt.emitting = false
	_dig_to(1.0)
	dug_up.emit(self)
	var rise := create_tween()
	rise.tween_property(_chest, "position:y", 0.02, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	rise.parallel().tween_property(_lid, "rotation:x", LID_OPEN, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK).set_delay(0.2)
	rise.parallel().tween_callback(func() -> void: Burst.glitter(get_parent(), position + Vector3.UP * 0.5, Color("ffd36b"), 0.5 + 0.1 * scroll.level)).set_delay(0.35)
	rise.tween_interval(PACKED - 0.75 - 0.3)
	rise.tween_property(_lid, "rotation:x", 0.0, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	rise.tween_interval(0.25) # a friend's game could be a moment behind
	rise.tween_callback(_chest.hide)
	rise.tween_interval(40.0)
	rise.tween_property(self, "scale", Vector3.ONE * 0.01, 1.0)
	rise.tween_callback(queue_free)


## X marks the spot.
func _cross_boards() -> void:
	for i in 2:
		var turn := PI / 4.0 if i == 0 else -PI / 4.0
		_boards[i].transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, turn * 0.05), Vector3(0.0, 0.17 + turn * 0.02, 0.0))


## One board to each side of you.
func _throw_boards_aside() -> void:
	var you := _way_to_you()
	_throw = create_tween().set_parallel()
	for i in 2:
		var board := _boards[i]
		var side := you.cross(Vector3.UP) * (1.0 if i == 0 else -1.0)
		var from := board.transform
		var to := _lying_at(side * 2.3 + you * randf_range(-0.4, 0.2), you.rotated(Vector3.UP, randf_range(-0.5, 0.5)))
		_throw.tween_method(func(t: float) -> void:
			board.transform = from.interpolate_with(to, t).translated(Vector3.UP * sin(t * PI) * 0.6), 0.0, 1.0, 0.55).set_delay(0.12 * i)


## Where a board ends up when it's flat on the ground there, pointing along `way`.
func _lying_at(spot: Vector3, way: Vector3) -> Transform3D:
	var there := island.to_local(to_global(spot))
	var ground := global_transform.affine_inverse() * island.global_transform * island.lying_at(there.x, there.z)
	var up := ground.basis.y
	var across := way.cross(up).normalized()
	return Transform3D(Basis(up.cross(across), up, across), ground.origin + up * 0.04)


## The direction you're in, along the ground.
func _way_to_you() -> Vector3:
	var you := (get_viewport().get_camera_3d().global_position - global_position) * Vector3(1, 0, 1)
	var way := (global_basis.inverse() * you) * Vector3(1, 0, 1)
	return way.normalized() if way.length() > 0.01 else Vector3.BACK


## Stops grass growing in the hole.
func _clear_grass(size: float) -> void:
	RenderingServer.global_shader_parameter_set("dug", Vector3(global_position.x, global_position.z, size))


# --- What it looks like ---------------------------------------------------------------

## A ring of loose soil around a dark pit, shaped to fit the ground.
func _draw_hole() -> MeshInstance3D:
	var hole := MeshMaker.new(6)
	hole.use(Surface.DIRT, SOIL.darkened(0.72)).shell(_rings(PIT.slice(0, 3), 0.0))
	hole.use(Surface.DIRT, SOIL.darkened(0.5)).shell(_rings(PIT.slice(2), 0.0))
	hole.use(Surface.DIRT, SOIL).shell(_rings(HEAP, 1.0))
	for i in 16: # clods that rolled down the side
		var out := Vector2.from_angle(i * 2.4) * hole.random.randf_range(1.0, 1.75)
		var high := 0.28 if out.length() < 1.4 else 0.05
		hole.ball(_above_ground(Vector3(out.x, high, out.y)), Vector3(0.2, 0.15, 0.17) * hole.random.randf_range(0.5, 1.1), 8, 0.3)
	return hole.add_to(self, "Hole")


## Circles that follow the ground, one for each step of the outline. `rough` makes them uneven.
func _rings(outline: Array[Vector2], rough: float) -> Array[PackedVector3Array]:
	const SIDES := 30
	var lumps := FastNoiseLite.new()
	lumps.seed = scroll.level
	lumps.frequency = 0.9
	var rows: Array[PackedVector3Array] = []
	for step in outline:
		var row := PackedVector3Array()
		for i in SIDES + 1:
			var way := Vector3(cos(TAU * i / SIDES), 0.0, -sin(TAU * i / SIDES))
			var bump := lumps.get_noise_3d(way.x, way.z, step.x * 1.4) * rough
			var high := step.y * (1.0 + 0.9 * bump) if step.y > 0.0 else step.y
			row.append(_above_ground(way * step.x * (1.0 + 0.16 * bump) + Vector3.UP * high))
		rows.append(row)
	return rows


## Turns a height above a flat floor into a height above the real ground.
func _above_ground(spot: Vector3) -> Vector3:
	var floor_there := to_global(spot * Vector3(1, 0, 1))
	return spot + Vector3.UP * (island.height_at(floor_there) - floor_there.y) * global_basis.y.y


func _put_up_skulls() -> void:
	var stakes := MeshMaker.new(scroll.level)
	for i in scroll.level:
		var angle := (i - (scroll.level - 1) * 0.5) * 0.62
		var high := 0.75 + 0.22 * fposmod(i * 0.618, 1.0)
		var foot := Vector3(sin(angle), 0.0, -cos(angle)) * 1.75
		var top := foot + Vector3(0.05 * sin(i * 3.0), high, 0.06 * cos(i * 5.0))
		stakes.use(Surface.WOOD, Color("6b5540")).spar(foot + Vector3.DOWN * 0.3, top, 0.035, 0.024, 7)
		stakes.place = Transform3D(Basis(Vector3.UP, PI - angle + 0.35 * sin(i * 2.0)) * Basis(Vector3.RIGHT, 0.12), top + Vector3.UP * 0.07)
		Bones.skull(stakes, 0.24, Bones.OLD_BONE, 0.6)
		Bones.eyes(stakes, 0.24, Threat.color(scroll.level))
		stakes.place = Transform3D.IDENTITY
	stakes.add_to(self, "Skulls")
