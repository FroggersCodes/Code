@tool
class_name Stones
extends Sight
## An old stone circle with glowing runes. Listen to it and the wind blows your way for a while.

signal listened

const STONE := Color("8d8f90")
const RUNE := Color("66f0e0")
const FALLEN := 4 # this one has toppled over

## Each rune is a few strokes: from x, y to x, y.
const RUNES: Array[Array] = [
	[Vector4(0, 0, 0, 1), Vector4(0, 1, 0.45, 0.7), Vector4(0, 0.65, 0.45, 0.35)],
	[Vector4(-0.3, 0, 0, 1), Vector4(0.3, 0, 0, 1), Vector4(-0.18, 0.4, 0.18, 0.4)],
	[Vector4(0, 0, 0, 1), Vector4(0, 0.6, -0.35, 1), Vector4(0, 0.6, 0.35, 1)],
	[Vector4(-0.25, 0, -0.25, 1), Vector4(0.25, 0, 0.25, 1), Vector4(-0.25, 0.65, 0.25, 0.35)],
	[Vector4(-0.3, 0, 0.3, 1), Vector4(0.3, 0, -0.3, 1)],
	[Vector4(0, 0, 0, 1), Vector4(-0.3, 0.7, 0, 1), Vector4(0.3, 0.7, 0, 1)],
	[Vector4(-0.3, 0.5, 0, 1), Vector4(0, 1, 0.3, 0.5), Vector4(0.3, 0.5, 0, 0), Vector4(0, 0, -0.3, 0.5)],
]


func _build() -> void:
	const COUNT := 9
	for i in COUNT:
		var angle := TAU * i / COUNT
		var foot := Vector3(sin(angle) * 9.0, 0.0, cos(angle) * 9.0)
		foot.y = _ground(foot.x, foot.z) - 0.6
		var tall := _model.random.randf_range(3.4, 5.0)
		if i == FALLEN:
			_model.place = Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, 1.45), foot + Vector3.UP * 0.9)
			_solid_box(foot + Vector3(0.0, 1.0, tall * 0.5), Vector3(1.4, 1.0, tall), Basis(Vector3.UP, angle))
		else:
			_model.place = Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.BACK, _model.random.randf_range(-0.07, 0.07)), foot)
			_solid_box(foot + Vector3.UP * tall * 0.5, Vector3(1.5, tall, 0.85), Basis(Vector3.UP, angle))
		_standing_stone(Vector3(1.6, tall, 0.9), i)
		for mark in 3: # runes on the side facing the middle
			_rune(Vector3(0.0, tall * (0.34 + 0.17 * mark), -0.4), RUNES[(i * 3 + mark) % RUNES.size()], 0.46)
	_model.place = Transform3D.IDENTITY

	# The altar.
	_model.use(Surface.ROCK, STONE.darkened(0.05))
	_model.lathe(Vector3(0.0, -0.6, 0.0), PackedVector2Array([Vector2(1.85, 0.0), Vector2(1.75, 0.75), Vector2(1.5, 0.82), Vector2(1.42, 0.95), Vector2(1.46, 1.1), Vector2(1.38, 1.17), Vector2(0.0, 1.17)]), 28)
	_model.glow = 1.0
	_model.use(Surface.PLAIN, RUNE.darkened(0.15))
	for ring: float in [1.16, 0.62]:
		_model.lathe(Vector3(0.0, 0.571, 0.0), PackedVector2Array([Vector2(ring + 0.035, 0.0), Vector2(ring, 0.012), Vector2(ring - 0.035, 0.0)]), 32)
	_model.glow = 0.0
	for i in 7:
		var turn := Basis(Vector3.UP, TAU * i / 7.0)
		_model.place = Transform3D(turn * Basis(Vector3.RIGHT, -PI * 0.5), turn * Vector3(0.0, 0.575, -0.72))
		_rune(Vector3.ZERO, RUNES[i], 0.32)
	_model.place = Transform3D.IDENTITY
	_solid_pole(Vector3(0.0, -0.6, 0.0), 1.17, 1.55)
	var spot := Spot.make("Listen to the stones", Vector3.UP * 0.8, listened.emit, 3.4)
	_add(spot, "Altar")


## A tall slab of rough stone standing on the brush.
func _standing_stone(size: Vector3, look: int) -> void:
	const SIDES := 22
	const RINGS := 14
	var lumps := FastNoiseLite.new()
	lumps.seed = look + 40
	lumps.frequency = 0.5
	var slant := lumps.get_noise_1d(9.0) * 0.6
	var rows: Array[PackedVector3Array] = []
	for ring in RINGS + 1:
		var up := 1.0 - pow(float(ring) / RINGS, 1.35)
		var narrow := lerpf(1.0, 0.76, up) * pow(maxf(1.0 - pow(up, 9.0), 0.0), 0.4)
		var row := PackedVector3Array()
		for side in SIDES + 1:
			var around := Vector2.from_angle(-TAU * (side % SIDES) / SIDES)
			var out := Vector2(signf(around.x) * pow(absf(around.x), 0.55) * size.x, signf(around.y) * pow(absf(around.y), 0.55) * size.z) * 0.5 * narrow
			var look_at := Vector3(out.x, up * size.y, out.y)
			var bump := 1.0 + lumps.get_noise_3dv(look_at) * 0.22 + lumps.get_noise_3dv(look_at * 3.1) * 0.07
			row.append(Vector3(out.x * bump, up * size.y * (1.0 + slant * out.x / size.x * 0.3), out.y * lerpf(1.0, bump, 0.5)))
		rows.append(row)
	_model.use(Surface.ROCK, STONE.lerp(Color("85846f"), _model.random.randf())).shell(rows)
	if look != FALLEN:
		_model.use(Surface.TURF, Color("7a8f55")).ball(Vector3(0.0, 0.62, 0.0), Vector3(2.6, 0.5, 1.9), 12, 0.15)


func _rune(foot: Vector3, strokes: Array, size: float) -> void:
	_model.glow = 1.0
	_model.use(Surface.PLAIN, RUNE)
	for stroke: Vector4 in strokes:
		_model.spar(foot + Vector3(stroke.x, stroke.y, 0.0) * size, foot + Vector3(stroke.z, stroke.w, 0.0) * size, 0.032, 0.032, 5)
	_model.glow = 0.0


func _ready() -> void:
	add_to_group("stones")
