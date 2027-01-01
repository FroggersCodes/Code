@tool
class_name Stones
extends Sight
## An old stone circle with glowing runes. Listen to it and the wind blows your way for a while. At night the dead talk
## to you here, if you wake them in the right order.

signal listened
signal touched(number: int)
signal page_taken

const STONE := Color("8d8f90")
const RUNE := Color("66f0e0")
const FALLEN := 4 # this one has toppled over
const HOLED := 1 # this one has a hole through it
const CROWNED := 6 # gulls have built their nest on this one
const TURNED := 8 # and this one has its back to the others
const ORDER: Array[int] = [FALLEN, HOLED, CROWNED, TURNED]
const COUNT := 9
const AWAKE := Color("d8fff4")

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


var woken := 0 # how many of them, in the right order

var _lights: Array[Node3D] = []
var _touch_spots: Array[Spot] = []
var _altar: Spot
var _page: TornPage


func _build() -> void:
	_touch_spots.clear()
	_lights.clear()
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
		if i == HOLED:
			_holed_stone()
			tall = 3.9
		else:
			_standing_stone(Vector3(1.6, tall, 0.9), i)
		if i == CROWNED:
			_nest(tall * 0.97)
		_draw_runes(_model, i, tall)
		_add_touch(i, tall, _model.place)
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
		_rune(_model, Vector3.ZERO, RUNES[i], 0.32)
	_model.place = Transform3D.IDENTITY
	_solid_pole(Vector3(0.0, -0.6, 0.0), 1.17, 1.55)
	_altar = Spot.make("Listen to the stones", Vector3.UP * 0.8, listened.emit, 3.4)
	_add(_altar, "Altar")


# --- Talking to the dead --------------------------------------------------------------

## Whether you've been asked to wake them. The stones stay stones until then.
func let_you_touch(may: bool) -> void:
	for spot in _touch_spots:
		spot.enabled = may


func is_open() -> bool:
	return woken == ORDER.size()


## You or a friend put a hand on one. Returns true if that was right.
func wake(number: int) -> bool:
	if is_open():
		return true
	if ORDER.find(number) < woken and ORDER.find(number) >= 0:
		return true # it's awake already
	if ORDER[woken] != number:
		sleep()
		return false
	_lights[number].show()
	woken += 1
	if is_open():
		_altar.enabled = false
		_page = TornPage.make(page_taken.emit, 3.4)
		_page.transform = Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0.0, 0.95, 0.0))
		_page.scale = Vector3.ONE * 1.6
		add_child(_page)
	return true


## They all go quiet.
func sleep() -> void:
	woken = 0
	for light in _lights:
		light.hide()
	if _page:
		_page.queue_free()
		_page = null
	_altar.enabled = true


## Where to put your hand, and the light that comes on when you've woken it.
func _add_touch(i: int, tall: float, where: Transform3D) -> void:
	var out := 1.0 if i == TURNED else -1.0
	var spot := Spot.make("Touch the stone", where * Vector3(0.0, 1.5 if i != FALLEN else tall * 0.5, 0.45 * out), touched.emit.bind(i), 2.9)
	spot.pull = 1.0
	spot.enabled = false
	_add(spot, "Touch%d" % i)
	_touch_spots.append(spot)
	var awake := Node3D.new()
	awake.transform = where
	var bright := MeshMaker.new()
	_draw_runes(bright, i, tall, 0.02, AWAKE)
	bright.add_to(awake, "Runes")
	var light := OmniLight3D.new()
	light.light_color = RUNE
	light.omni_range = 7.0
	light.light_energy = 2.6
	light.position = Vector3(0.0, tall * 0.5, 1.3 * out)
	awake.add_child(light)
	awake.hide()
	_add(awake, "Awake%d" % i)
	_lights.append(awake)


## Three of them, on the side that faces the middle. One stone has turned its back, so they're on the outside.
func _draw_runes(model: MeshMaker, i: int, tall: float, extra := 0.0, color := RUNE) -> void:
	var out := 1.0 if i == TURNED else -1.0
	for mark in 3:
		var foot := Vector3(0.0, tall * (0.34 + 0.17 * mark), (0.4 + extra) * out)
		if i == HOLED: # round the hole
			foot = Vector3((mark - 1) * 0.93, 1.62 + (0.72 if mark == 1 else 0.0), (0.37 + extra) * out)
		_rune(model, foot, RUNES[(i * 3 + mark) % RUNES.size()], 0.46, 0.032 + extra, color)


## A ring of stone as tall as a house, with a hole that you could climb through.
func _holed_stone() -> void:
	var stand := _model.place
	_model.place = stand * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.3), Vector3(0.0, 2.05, 0.0))
	var ring := PackedVector2Array()
	for i in 17:
		var turn := TAU * i / 16.0
		var bulge := 1.0 + 0.1 * sin(i * 2.3)
		ring.append(Vector2(1.22 + 0.62 * cos(turn) * bulge, 0.36 * signf(sin(turn)) * pow(absf(sin(turn)), 0.6) * bulge))
	_model.use(Surface.ROCK, STONE.lerp(Color("85846f"), 0.4)).lathe(Vector3.ZERO, ring, 40)
	_model.place = stand
	for lump: Vector3 in [Vector3(-0.75, 0.5, 0.05), Vector3(0.7, 0.45, -0.05), Vector3(0.05, 0.25, 0.1)]:
		_model.ball(lump, Vector3(1.5, 1.1, 1.15), 14, 0.22)
	_model.use(Surface.TURF, Color("7a8f55")).ball(Vector3(0.0, 0.55, 0.0), Vector3(3.1, 0.5, 1.9), 12, 0.15)


## Twigs that stick up all the way round, like the points of a crown, and two gulls that aren't going anywhere.
func _nest(top: float) -> void:
	_model.use(Surface.BARK, Color("7a6248"))
	for i in 26:
		var turn := Basis(Vector3.UP, i * TAU / 26.0)
		var lean := 0.12 * sin(i * 3.7)
		_model.spar(Vector3(0.0, top - 0.06, 0.0) + turn * Vector3(0.38 + 0.03 * (i % 3), 0.0, 0.0), Vector3(0.0, top + 0.34 + 0.2 * absf(sin(i * 1.9)), 0.0) + turn * Vector3(0.66, 0.0, lean), 0.03, 0.01, 5)
	for ring in 3:
		var round := PackedVector3Array()
		var thick := PackedFloat32Array()
		for i in 21:
			var turn := TAU * i / 20.0
			round.append(Vector3(cos(turn) * (0.5 + ring * 0.05), top + 0.02 + ring * 0.09 + 0.02 * sin(i * 2.1), sin(turn) * (0.5 + ring * 0.05)))
			thick.append(0.055)
		_model.use(Surface.BARK, Color("7a6248").darkened(0.12 * (ring % 2))).tube(round, thick, 6)
	for side: float in [-1.0, 1.0]:
		var gull := Vector3(0.2 * side, top + 0.24, 0.06 * side)
		_model.use(Surface.PLAIN, Color("eceae4")).ball(gull, Vector3(0.24, 0.22, 0.42), 12)
		_model.ball(gull + Vector3(0.0, 0.18, 0.15 * side), Vector3(0.14, 0.15, 0.16), 10)
		_model.use(Surface.PLAIN, Color("8d979c")).ball(gull + Vector3(0.0, 0.045, -0.03 * side), Vector3(0.255, 0.17, 0.44), 12)
		_model.use(Surface.PLAIN, Color("d99a2b")).spar(gull + Vector3(0.0, 0.17, 0.21 * side), gull + Vector3(0.0, 0.15, 0.31 * side), 0.022, 0.006, 6)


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
			var spot := Vector3(out.x, up * size.y, out.y)
			var bump := 1.0 + lumps.get_noise_3dv(spot) * 0.22 + lumps.get_noise_3dv(spot * 3.1) * 0.07
			row.append(Vector3(out.x * bump, up * size.y * (1.0 + slant * out.x / size.x * 0.3), out.y * lerpf(1.0, bump, 0.5)))
		rows.append(row)
	_model.use(Surface.ROCK, STONE.lerp(Color("85846f"), _model.random.randf())).shell(rows)
	if look != FALLEN:
		_model.use(Surface.TURF, Color("7a8f55")).ball(Vector3(0.0, 0.62, 0.0), Vector3(2.6, 0.5, 1.9), 12, 0.15)


func _rune(model: MeshMaker, foot: Vector3, strokes: Array, size: float, thick := 0.032, color := RUNE) -> void:
	model.glow = 1.0
	model.use(Surface.PLAIN, color)
	for stroke: Vector4 in strokes:
		model.spar(foot + Vector3(stroke.x, stroke.y, 0.0) * size, foot + Vector3(stroke.z, stroke.w, 0.0) * size, thick, thick, 5)
	model.glow = 0.0


func _ready() -> void:
	add_to_group("stones")
