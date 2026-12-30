@tool
class_name Skull
extends Sight
## A giant skull with a chest in its mouth, half buried in a cliff. The face looks towards +Z.

const BONE := Color("c4bca2")
const CLIFF := Color("5f5d59")
const GHOST := Color("5dffb0")
const SIZE := 18.0
const OPEN := 0.52 # how far the jaw hangs open, in radians


func _build() -> void:
	# The jaw lies in the ground with only its teeth sticking out, and holds up the rest.
	_model.place = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, SIZE * 0.68, 0.0))
	var head := _model.place
	Bones.skull(_model, SIZE, BONE, 1.5, 0.6)
	Bones.eyes(_model, SIZE, GHOST)
	_model.place = head * Transform3D(Basis(Vector3.RIGHT, -OPEN), Bones.hinge() * SIZE)
	_model.grain = 5.0
	Bones.jaw(_model, SIZE, BONE.darkened(0.06), [4, 5, 6, 7])
	_model.grain = 1.0
	_model.place = Transform3D.IDENTITY
	for rock: Array in [[Vector3(0.0, 4.0, -11.5), Vector3(27.0, 23.0, 17.0)], [Vector3(-8.5, 1.0, -7.0), Vector3(9.0, 10.0, 9.0)], [Vector3(9.0, 0.5, -7.5), Vector3(10.0, 8.0, 10.0)], [Vector3(-3.0, 0.5, -5.5), Vector3(7.0, 9.0, 5.0)], [Vector3(3.5, 0.5, -5.8), Vector3(7.0, 8.0, 5.0)]]:
		_model.use(Surface.ROCK, CLIFF.lightened(_model.random.randf_range(0.0, 0.08))).ball(rock[0], rock[1], 26, 0.24)
	_solid(_model.solid_shape(), Transform3D.IDENTITY)

	var chest := _hide_find(Find.Look.CHEST, Vector3(0.0, _ground(0.0, -1.2) + 0.02, -1.2))
	chest.gold_min = 60
	chest.gold_max = 110

	# Ribs over the way in, and ghostly fires.
	for i in 3:
		for side: float in [-1.0, 1.0]:
			var z := 13.5 + i * 4.6
			var foot := Vector3(5.4 * side, _ground(5.4 * side, z) - 0.8, z)
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			var tall := 7.4 - i * 0.9
			for step in 11:
				var t := step / 10.0
				var angle := lerpf(-0.35, 2.05 + 0.12 * sin(i * 3.0 + side), t)
				path.append(foot + Vector3(side * (cos(angle) - 0.94) * tall * 0.72, (sin(angle) + 0.34) * tall * 0.76, 0.5 * sin(t * 3.0)))
				radii.append(lerpf(0.5, 0.13, pow(t, 0.8)) * (1.0 - i * 0.08))
			_model.use(Surface.BONE, BONE.lightened(0.04))
			_model.grain = 5.0
			_model.tube(path, radii, 12)
			_model.grain = 1.0
			_solid_pole(foot, 4.0, 0.55)
	for side: float in [-1.0, 1.0]:
		var spot := Vector3(4.4 * side, _ground(4.4 * side, 10.2), 10.2)
		_model.place = Transform3D(Basis.IDENTITY, spot)
		Buildings.brazier(_model)
		_ghost_fire(spot + Vector3.UP * 0.92, 1.0, true)
	_model.place = Transform3D.IDENTITY
	_ghost_fire(Vector3(-2.6, _ground(-2.6, -2.2), -2.2), 0.7, false)
	_ghost_fire(Vector3(2.7, _ground(2.7, -2.4), -2.4), 0.7, false)
	var light := OmniLight3D.new() # so you can see the chest
	light.light_color = GHOST
	light.light_energy = 1.6
	light.omni_range = 11.0
	light.position = Vector3(0.0, 3.0, 0.5)
	_add(light, "Glow")

	for i in 10: # graves on both sides of the way in
		var spot := Vector3((8.6 + 2.6 * (i % 3)) * (1.0 if i < 5 else -1.0), 0.0, 5.5 + 3.0 * (i % 5) * 0.8)
		spot.y = _ground(spot.x, spot.z)
		_model.place = Transform3D(Basis(Vector3.UP, 0.15 * sin(i * 4.0)) * Basis(Vector3.BACK, 0.12 * sin(i * 2.7)), spot)
		var mound := _model.place * Vector3(0.0, 0.0, 0.95)
		_model.use(Surface.DIRT, Color("6d5c48")).ball(Vector3(0.0, _ground(mound.x, mound.z) - mound.y - 0.05, 0.95), Vector3(1.0, 0.5, 2.0), 12, 0.1)
		if i % 3 == 0:
			_model.use(Surface.MASONRY, Color("83837c"))
			_model.box(Vector3(0.0, 0.42, 0.0), Vector3(0.74, 1.2, 0.18), 0.06)
			_model.place *= Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.68, 0.1))
			Bones.skull(_model, 0.26, Color("9b978a"), 0.6)
		else:
			_model.use(Surface.WOOD, Buildings.GREY_WOOD)
			_model.box(Vector3(0.0, 0.5, 0.0), Vector3(0.14, 1.5, 0.09))
			_model.box(Vector3(0.0, 0.8, 0.02), Vector3(0.78, 0.14, 0.09))
	_model.place = Transform3D.IDENTITY


func _ghost_fire(where: Vector3, size: float, has_light: bool) -> void:
	var fire := Fire.new()
	fire.color = GHOST
	fire.size = size
	fire.has_light = has_light
	fire.position = where
	_add(fire, "GhostFire")
