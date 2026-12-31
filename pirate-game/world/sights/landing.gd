@tool
class_name Landing
extends Sight
## Where smugglers come ashore: a boat pulled up on the sand, and things they'll be back for.
## The boat's bow points up the beach, along -Z.

@export var shot: Supply
@export var shot_count := 10


func _build() -> void:
	var keel := Vector3(0.0, (_ground(0.0, -1.8) + _ground(0.0, 1.8)) * 0.5, 0.0)
	var slope := (_ground(0.0, -1.8) - _ground(0.0, 1.8)) / 3.6
	var lean := Basis(Vector3.RIGHT, atan(slope)) * Basis(Vector3.BACK, 0.2)
	var bump := 0.0 # so no sand comes through the bottom
	for z: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
		bump = maxf(bump, _ground(0.0, z) - (keel.y - slope * z))
	keel.y += bump + 0.04
	_model.place = Transform3D(lean, keel)
	Buildings.rowboat(_model, Color("39424a"))
	_solid_box(keel + Vector3.UP * 0.35, Vector3(1.6, 0.8, 4.2), lean)
	_model.place = Transform3D.IDENTITY
	_model.use(Surface.ROPE, Buildings.ROPE) # tied to a stake
	var stake := Vector3(0.7, _ground(0.7, -4.4), -4.4)
	var bow := keel + lean * Vector3(0.0, 0.85, -2.1)
	_model.tube(PackedVector3Array([bow, (bow + stake) * 0.5 - Vector3.UP * 0.12, stake + Vector3.UP * 0.4]), PackedFloat32Array([0.018, 0.018, 0.018]), 6)
	_model.use(Surface.WOOD, Buildings.TIMBER).spar(stake - Vector3.UP * 0.3, stake + Vector3(0.05, 0.62, 0.05), 0.045, 0.04)

	# Their goods, under a sheet that has half blown off.
	var heap := Vector3(3.4, 0.0, -2.6)
	heap.y = _ground(heap.x, heap.z)
	var boxes: Array[Vector3] = [Vector3(-0.62, 0.0, -0.1), Vector3(0.24, 0.0, 0.05), Vector3(1.05, 0.0, -0.12), Vector3(-0.2, 0.74, -0.05)]
	const SIZE := 0.74
	for i in boxes.size():
		Buildings.crate(_model, heap + boxes[i] + Vector3.UP * SIZE * 0.5, SIZE, [0.05, -0.08, 0.3, 0.12][i])
	_solid_box(heap + Vector3(0.2, SIZE * 0.5, 0.0), Vector3(2.5, SIZE, 0.85))
	_solid_box(heap + boxes[3] + Vector3.UP * SIZE * 0.5, Vector3.ONE * SIZE)
	var folds := FastNoiseLite.new()
	folds.seed = island.shape_seed
	folds.frequency = 0.9
	var rows: Array[PackedVector3Array] = []
	for i in 29:
		var row := PackedVector3Array()
		for j in 33:
			var x := lerpf(-1.75, 0.52, j / 32.0)
			var z := lerpf(-1.25, 1.2, i / 28.0)
			var high := 0.03
			for box in boxes: # it lies on top of them and hangs down their sides
				var past := Vector2(maxf(absf(x - box.x) - SIZE * 0.5 - 0.06, 0.0), maxf(absf(z - box.z) - SIZE * 0.5 - 0.06, 0.0)).length()
				high = maxf(high, box.y + SIZE + 0.07 - 2.3 * past - 0.9 * sqrt(past) * float(past > 0.0) * 0.35)
			var hanging := smoothstep(1.5, 1.2, high) * smoothstep(0.02, 0.3, high)
			var fold := sin(atan2(z, x + 0.3) * 13.0 + folds.get_noise_2d(x * 2.0, z * 2.0) * 3.0)
			var out := Vector2(x + 0.3, z).normalized() * 0.055 * fold * hanging
			row.append(heap + Vector3(x + out.x, high + folds.get_noise_2d(x * 3.0 + 7.0, z * 3.0) * 0.05 + 0.02 * fold * smoothstep(0.3, 0.0, high), z + out.y))
		rows.append(row)
	_model.use(Surface.SAIL, Color("b9a57c")).slab(rows, 0.014)
	_model.use(Surface.ROPE, Buildings.ROPE) # one rope is still holding on
	var over := PackedVector3Array()
	var radii := PackedFloat32Array()
	for spot: Vector2 in [Vector2(-1.1, 0.02), Vector2(-0.68, 0.4), Vector2(-0.52, 0.84), Vector2(-0.51, 1.5), Vector2(-0.46, 1.6), Vector2(0.32, 1.6), Vector2(0.37, 1.5), Vector2(0.42, 0.86), Vector2(0.68, 0.5), Vector2(1.1, 0.02)]:
		over.append(heap + Vector3(-0.2 + sin(spot.x * 5.0) * 0.02, spot.y, spot.x + 0.03))
		radii.append(0.016)
	_model.tube(over, radii, 6)
	for spot: Vector3 in [Vector3(5.3, 0.0, -2.2), Vector3(5.55, 0.0, -3.05)]:
		Buildings.barrel(_model, spot + Vector3.UP * _ground(spot.x, spot.z))
		_solid_pole(spot + Vector3.UP * _ground(spot.x, spot.z), 0.95, 0.36)

	var pile := _hide_find(Find.Look.SHOT, Vector3(-2.6, _ground(-2.6, -2.4), -2.4), -0.3)
	pile.supply = shot
	pile.supply_count = shot_count

	# A cold fire.
	var ash := Vector3(1.0, _ground(1.0, -6.4), -6.4)
	_model.use(Surface.DIRT, Color("35302b")).ball(ash, Vector3(1.0, 0.12, 1.0), 12, 0.1)
	for i in 8:
		var out := Vector3(cos(i * TAU / 8.0), 0.03, sin(i * TAU / 8.0)) * 0.6
		_model.use(Surface.ROCK, Color("7d7a72")).ball(ash + out, Vector3.ONE * _model.random.randf_range(0.26, 0.36), 9, 0.2)
	for i in 3:
		_model.use(Surface.BARK, Color("2b241e")).spar(ash + Vector3(cos(i * 2.1), 0.06, sin(i * 2.1)) * 0.42, ash + Vector3(cos(i * 2.1 + PI) * 0.15, 0.16, sin(i * 2.1 + PI) * 0.15), 0.05, 0.04)
