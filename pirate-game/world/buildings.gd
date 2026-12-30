@tool
class_name Buildings
## Draws houses, stalls and everything else a village is made of. Each one stands at the
## LowPoly's `place`, with its front facing +Z.

const STONE := Color("9b958a")
const TIMBER := Color("5c4028")
const PLANK := Color("93704a")
const GLASS := Color("ffd98a")
const IRON := Color("2f3237")


static func house(model: LowPoly, size: Vector3, wall: Color, roof: Color, shutter: Color) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	model.box(Vector3(0.0, -0.1, 0.0), Vector3(size.x + 0.4, 1.0, size.z + 0.4), STONE)
	model.box(Vector3(0.0, 0.4 + size.y * 0.5, 0.0), Vector3(size.x, size.y, size.z), wall)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		model.box(Vector3(corner.x * x, 0.4 + size.y * 0.5, corner.y * z), Vector3(0.24, size.y, 0.24), TIMBER)
	for y: float in [0.5, 0.35 + size.y]:
		model.box(Vector3(0.0, y, 0.0), Vector3(size.x + 0.14, 0.2, size.z + 0.14), TIMBER)
	model.roof(Vector3(0.0, 0.4 + size.y, 0.0), Vector3(size.x + 1.0, size.z * 0.62, size.z + 1.3), roof, wall.darkened(0.08))
	model.box(Vector3(x * 0.55, size.y + size.z * 0.42, -z * 0.45), Vector3(0.7, size.z * 0.62, 0.7), STONE.darkened(0.15))

	var door_x := -x * 0.45
	model.box(Vector3(door_x, 1.4, z), Vector3(1.2, 2.15, 0.16), TIMBER)
	model.box(Vector3(door_x, 1.35, z + 0.04), Vector3(0.95, 1.95, 0.16), shutter, LowPoly.PLANKS_X)
	model.box(Vector3(door_x + 0.32, 1.35, z + 0.14), Vector3(0.08, 0.08, 0.08), Color("d6a23e"))
	model.box(Vector3(door_x, 0.12, z + 0.55), Vector3(1.5, 0.3, 0.8), STONE)
	_window(model, Vector3(x * 0.42, 1.75, z), Vector3.BACK, shutter)
	for side: float in [-1.0, 1.0]:
		_window(model, Vector3(x * side, 1.75, 0.0), Vector3(side, 0.0, 0.0), shutter)


static func _window(model: LowPoly, where: Vector3, out: Vector3, shutter: Color) -> void:
	var before := model.place
	model.place = before * Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), where)
	model.box(Vector3.ZERO, Vector3(1.15, 1.15, 0.12), TIMBER)
	model.glow = 1.0
	model.box(Vector3.ZERO, Vector3(0.95, 0.95, 0.18), GLASS)
	model.glow = 0.0
	model.box(Vector3(0.0, 0.0, 0.08), Vector3(0.07, 0.95, 0.08), TIMBER)
	model.box(Vector3(0.0, 0.0, 0.08), Vector3(0.95, 0.07, 0.08), TIMBER)
	for side: float in [-1.0, 1.0]:
		model.box(Vector3(side * 0.82, 0.0, 0.05), Vector3(0.45, 1.1, 0.08), shutter, LowPoly.PLANKS_Y)
	model.place = before


## A market stall with a striped awning. The shopkeeper stands behind the counter.
static func stall(model: LowPoly, stripe: Color, goods: Array[Color]) -> void:
	for x: float in [-1.8, 1.8]:
		model.spar(Vector3(x, -0.3, 0.7), Vector3(x, 2.3, 0.7), 0.07, 0.07, TIMBER, 6)
		model.spar(Vector3(x, -0.3, -1.3), Vector3(x, 3.0, -1.3), 0.07, 0.07, TIMBER, 6)
	const STRIPES := 8
	for i in STRIPES:
		var a := lerpf(-2.1, 2.1, float(i) / STRIPES)
		var b := lerpf(-2.1, 2.1, float(i + 1) / STRIPES)
		var color := stripe if i % 2 == 0 else Color("f3ead6")
		model.quad(Vector3(a, 3.05, -1.5), Vector3(b, 3.05, -1.5), Vector3(b, 2.25, 1.2), Vector3(a, 2.25, 1.2), color, Vector3.UP)
		model.sway = 0.03
		model.triangle(Vector3(a, 2.25, 1.2), Vector3(b, 2.25, 1.2), Vector3((a + b) * 0.5, 1.95, 1.22), color, Vector3.BACK)
		model.sway = 0.0
	model.box(Vector3(0.0, 0.45, 0.55), Vector3(3.6, 0.95, 0.75), PLANK, LowPoly.PLANKS_X)
	model.box(Vector3(0.0, 0.96, 0.55), Vector3(3.8, 0.08, 0.95), TIMBER)
	for i in goods.size():
		var spot := Vector3(lerpf(-1.5, 1.5, float(i) / maxi(goods.size() - 1, 1)), 1.0, 0.6)
		model.box(spot + Vector3(0.0, 0.08, 0.0), Vector3(0.6, 0.18, 0.55), PLANK)
		for j in 5:
			model.ball(spot + Vector3(0.15 * cos(j * 2.4), 0.22, 0.14 * sin(j * 2.4)), Vector3.ONE * 0.2, goods[i], 5)


## A shed open at the front, for the shipwright.
static func workshop(model: LowPoly, roof: Color) -> void:
	for x: float in [-2.6, 2.6]:
		for z: float in [-1.8, 1.8]:
			model.box(Vector3(x, 1.3, z), Vector3(0.26, 3.2, 0.26), TIMBER)
	model.box(Vector3(0.0, 1.4, -1.85), Vector3(5.4, 2.9, 0.14), PLANK, LowPoly.PLANKS_X)
	model.roof(Vector3(0.0, 2.9, 0.0), Vector3(6.4, 1.7, 5.0), roof, PLANK)
	model.box(Vector3(1.0, 0.45, -0.9), Vector3(2.6, 0.12, 0.8), TIMBER)
	for x: float in [-0.1, 2.1]:
		model.box(Vector3(x, 0.1, -0.9), Vector3(0.14, 0.7, 0.6), TIMBER)
	for i in 5:
		model.box(Vector3(-1.7, 0.1 + i * 0.13, -0.9 + 0.04 * (i % 2)), Vector3(1.6, 0.11, 0.9), PLANK.lightened(0.1 * (i % 3)))
	# Tools on the back wall.
	for i in 4:
		var x := -0.6 + i * 0.6
		model.spar(Vector3(x, 1.5, -1.74), Vector3(x, 2.1, -1.74), 0.03, 0.03, PLANK.lightened(0.2), 5)
		model.box(Vector3(x, 2.1, -1.72), Vector3(0.26, 0.13, 0.06), IRON)


static func lighthouse(model: LowPoly) -> void:
	const BANDS := 5
	for i in BANDS:
		var a := float(i) / BANDS
		var b := float(i + 1) / BANDS
		var color := Color("f2ede0") if i % 2 == 0 else Color("c2473a")
		model.spar(Vector3.UP * a * 13.0, Vector3.UP * b * 13.0, lerpf(2.4, 1.5, a), lerpf(2.4, 1.5, b), color, 12)
	model.spar(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.5, 0.0), 3.0, 2.8, STONE, 12)
	model.spar(Vector3(0.0, 13.0, 0.0), Vector3(0.0, 13.3, 0.0), 2.3, 2.3, TIMBER, 12)
	for i in 12:
		var out := Vector3(cos(TAU * i / 12.0), 0.0, sin(TAU * i / 12.0)) * 2.15
		var next := Vector3(cos(TAU * (i + 1) / 12.0), 0.0, sin(TAU * (i + 1) / 12.0)) * 2.15
		model.spar(out + Vector3.UP * 13.3, out + Vector3.UP * 14.2, 0.04, 0.04, IRON, 4)
		model.spar(out + Vector3.UP * 14.2, next + Vector3.UP * 14.2, 0.05, 0.05, IRON, 4)
	model.glow = 1.0
	model.spar(Vector3(0.0, 13.3, 0.0), Vector3(0.0, 15.3, 0.0), 1.1, 1.1, GLASS, 8)
	model.glow = 0.0
	model.spar(Vector3(0.0, 15.3, 0.0), Vector3(0.0, 16.8, 0.0), 1.6, 0.0, Color("c2473a"), 12)
	model.box(Vector3(0.0, 1.45, 2.3), Vector3(1.1, 2.1, 0.5), TIMBER)
	for i in 3:
		model.glow = 1.0
		model.box(Vector3(0.0, 4.8 + i * 3.0, lerpf(2.2, 1.6, (i + 1) / 4.0)), Vector3(0.5, 0.8, 0.35), GLASS)
		model.glow = 0.0


## The tower only. The blades are separate so they can turn.
static func windmill(model: LowPoly, wall: Color, roof: Color) -> void:
	model.spar(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.8, 0.0), 3.1, 2.9, STONE, 10)
	model.spar(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 8.5, 0.0), 2.8, 1.9, wall, 10)
	model.spar(Vector3(0.0, 8.5, 0.0), Vector3(0.0, 11.0, 0.0), 2.3, 0.2, roof, 10)
	model.box(Vector3(0.0, 1.8, 2.7), Vector3(1.1, 2.1, 0.4), TIMBER)
	model.spar(Vector3(0.0, 8.7, 0.0), Vector3(0.0, 8.9, 3.0), 0.2, 0.16, TIMBER, 6)
	for i in 2:
		_window(model, Vector3(0.0, 4.6 + i * 2.2, 2.35 - i * 0.28), Vector3.BACK, roof)


static func windmill_blades(model: LowPoly) -> void:
	for i in 4:
		model.place = Transform3D(Basis(Vector3.BACK, TAU * i / 4.0), Vector3.ZERO)
		model.spar(Vector3.ZERO, Vector3(0.0, 6.2, 0.0), 0.13, 0.06, TIMBER, 5)
		model.quad(Vector3(0.1, 1.2, 0.02), Vector3(1.4, 1.2, 0.12), Vector3(1.3, 6.0, 0.12), Vector3(0.05, 6.0, 0.02), Color("efe6d0"), Vector3.BACK)
		for j in 6:
			model.spar(Vector3(0.0, 1.4 + j * 0.9, 0.05), Vector3(1.35, 1.4 + j * 0.9, 0.14), 0.035, 0.03, TIMBER, 4)
	model.place = Transform3D.IDENTITY
	model.ball(Vector3.ZERO, Vector3.ONE * 0.7, TIMBER, 6)


static func watchtower(model: LowPoly, roof: Color) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		model.spar(Vector3(corner.x * 2.2, -1.0, corner.y * 2.2), Vector3(corner.x * 1.5, 9.0, corner.y * 1.5), 0.2, 0.16, TIMBER, 6)
		model.spar(Vector3(corner.x * 1.5, 9.0, corner.y * 1.5), Vector3(corner.x * 1.5, 11.6, corner.y * 1.5), 0.12, 0.12, TIMBER, 6)
	for side in 4:
		var turn := Basis(Vector3.UP, TAU * side / 4.0)
		for level in 3:
			var low := lerpf(2.2, 1.5, level / 3.0)
			var high := lerpf(2.2, 1.5, (level + 1) / 3.0)
			model.spar(turn * Vector3(-low, level * 3.0, low), turn * Vector3(high, level * 3.0 + 3.0, high), 0.08, 0.08, PLANK, 5)
		model.spar(turn * Vector3(-1.7, 10.1, 1.7), turn * Vector3(1.7, 10.1, 1.7), 0.07, 0.07, PLANK, 5)
	model.box(Vector3(0.0, 9.0, 0.0), Vector3(4.0, 0.25, 4.0), PLANK, LowPoly.PLANKS_X)
	model.roof(Vector3(0.0, 11.5, 0.0), Vector3(4.6, 1.9, 4.8), roof, PLANK)
	model.glow = 1.0
	model.box(Vector3(0.0, 10.6, 0.0), Vector3(0.4, 0.6, 0.4), GLASS)
	model.glow = 0.0
	for rung in 16:
		model.box(Vector3(0.0, 0.3 + rung * 0.55, lerpf(2.25, 1.65, rung / 16.0)), Vector3(0.7, 0.07, 0.07), PLANK)


static func well(model: LowPoly) -> void:
	model.spar(Vector3(0.0, -0.3, 0.0), Vector3(0.0, 0.85, 0.0), 1.05, 1.0, STONE, 10)
	model.spar(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.87, 0.0), 0.75, 0.75, Color("1f4a57"), 10)
	for x: float in [-0.95, 0.95]:
		model.box(Vector3(x, 1.35, 0.0), Vector3(0.14, 1.8, 0.14), TIMBER)
	model.spar(Vector3(-0.95, 1.8, 0.0), Vector3(0.95, 1.8, 0.0), 0.08, 0.08, PLANK, 6)
	model.spar(Vector3(0.0, 1.8, 0.0), Vector3(0.0, 1.2, 0.0), 0.02, 0.02, TIMBER, 4)
	model.spar(Vector3(0.0, 0.95, 0.0), Vector3(0.0, 1.25, 0.0), 0.13, 0.17, PLANK, 7)
	model.roof(Vector3(0.0, 2.2, 0.0), Vector3(2.7, 0.8, 1.9), TIMBER.lightened(0.1), PLANK)


static func lamp_post(model: LowPoly) -> void:
	model.spar(Vector3(0.0, -0.4, 0.0), Vector3(0.0, 2.5, 0.0), 0.08, 0.06, TIMBER, 6)
	model.spar(Vector3(0.0, 2.4, 0.0), Vector3(0.0, 2.5, 0.5), 0.04, 0.04, IRON, 5)
	model.glow = 1.0
	model.box(Vector3(0.0, 2.2, 0.5), Vector3(0.22, 0.32, 0.22), GLASS)
	model.glow = 0.0
	model.box(Vector3(0.0, 2.39, 0.5), Vector3(0.3, 0.06, 0.3), IRON)


static func barrel(model: LowPoly, foot: Vector3) -> void:
	model.spar(foot, foot + Vector3.UP * 0.45, 0.28, 0.35, PLANK, 8)
	model.spar(foot + Vector3.UP * 0.45, foot + Vector3.UP * 0.9, 0.35, 0.28, PLANK, 8)
	for y: float in [0.18, 0.68]:
		model.spar(foot + Vector3.UP * y, foot + Vector3.UP * (y + 0.07), 0.35, 0.35, IRON, 8)


static func crate(model: LowPoly, center: Vector3, size: float) -> void:
	model.box(center, Vector3.ONE * size, PLANK, LowPoly.PLANKS_Y)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			model.box(center + Vector3(x, 0.0, z) * size * 0.96, Vector3(0.1, size * 1.03, 0.1), TIMBER)


## An open rowing boat about 4 m long.
static func rowboat(model: LowPoly, paint: Color) -> void:
	const PARTS := 6
	for i in PARTS:
		var ribs: Array[Array] = []
		for t: float in [float(i) / PARTS, float(i + 1) / PARTS]:
			var width := 0.75 * (1.0 - pow(absf(t * 2.0 - 1.0), 2.6) * (1.0 if t > 0.5 else 0.45))
			var rise := 0.22 * pow(absf(t * 2.0 - 1.0), 2.0)
			var z := (0.5 - t) * 4.2
			ribs.append([Vector3(width, 0.55 + rise, z), Vector3(width * 0.6, 0.0 + rise * 0.5, z), Vector3(0.0, -0.05 + rise * 0.5, z)])
		for side: float in [-1.0, 1.0]:
			var flip := Vector3(side, 1.0, 1.0)
			for row in 2:
				model.quad(ribs[0][row] * flip, ribs[1][row] * flip, ribs[1][row + 1] * flip, ribs[0][row + 1] * flip,
						paint if row == 0 else TIMBER, Vector3(side, -0.4, 0.0), LowPoly.PLANKS_Y)
			model.spar(ribs[0][0] * flip, ribs[1][0] * flip, 0.05, 0.05, TIMBER, 4)
	for z: float in [-0.9, 0.3, 1.3]:
		model.box(Vector3(0.0, 0.4, z), Vector3(1.25, 0.06, 0.28), PLANK)
	model.quad(Vector3(-0.55, 0.55, 2.1), Vector3(0.55, 0.55, 2.1), Vector3(0.33, 0.1, 2.1), Vector3(-0.33, 0.1, 2.1), paint, Vector3.BACK)
	for side: float in [-1.0, 1.0]:
		model.spar(Vector3(side * 0.45, 0.55, 1.4), Vector3(side * 0.6, 0.62, -1.2), 0.03, 0.03, PLANK, 5)


## Fish hung up to dry.
static func fish_rack(model: LowPoly) -> void:
	for x: float in [-1.4, 1.4]:
		model.spar(Vector3(x, -0.3, 0.3), Vector3(x, 1.8, 0.0), 0.05, 0.05, TIMBER, 5)
		model.spar(Vector3(x, -0.3, -0.3), Vector3(x, 1.8, 0.0), 0.05, 0.05, TIMBER, 5)
	model.spar(Vector3(-1.6, 1.75, 0.0), Vector3(1.6, 1.75, 0.0), 0.05, 0.05, TIMBER, 5)
	model.sway = 0.04
	for i in 6:
		var x := -1.2 + i * 0.48
		model.ball(Vector3(x, 1.4, 0.0), Vector3(0.1, 0.5, 0.2), Color("a9bcc4"), 5)
		model.triangle(Vector3(x, 1.18, 0.0), Vector3(x, 1.0, 0.1), Vector3(x, 1.0, -0.1), Color("8fa4ad"), Vector3.RIGHT)
	model.sway = 0.0


static func fence(model: LowPoly, from: Vector3, to: Vector3) -> void:
	var posts := maxi(2, int(from.distance_to(to) / 1.4))
	for i in posts + 1:
		var foot := from.lerp(to, float(i) / posts)
		model.spar(foot - Vector3.UP * 0.3, foot + Vector3.UP * 0.95, 0.06, 0.05, PLANK.darkened(0.1), 5)
	for y: float in [0.4, 0.75]:
		model.spar(from + Vector3.UP * y, to + Vector3.UP * y, 0.04, 0.04, PLANK, 4)
