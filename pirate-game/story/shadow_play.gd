class_name ShadowPlay
extends Node2D
## The puppets in Ambrose Tull's shadow play. They're cut out of black card and coloured glass, and held up on sticks
## between a lantern and a sail. SailVision hangs up the sail.

const SIZE := Vector2i(1120, 700)
const FLOOR := 600.0
const CARD := Color("1b100b")
const LIGHT := Color("fff3da") # where the card's been cut away
const GLASS := Color("2b7fbe") # the sea's the only one who gets any colour
const DEEP := Color("1b5790")
const FOAM := Color("b9e6ff")
const ROSE := Color("b5382c")
const STICK := Color("3a2415")

var part := "":
	set(value):
		part = value
		time = 0.0
		_lines.clear()
var time := 0.0
var _lines: Array[float] = [] # when he started each line, so that the puppets can keep up with him


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	match part:
		"the king and the sea": _courting()
		"the wedding": _wedding()
		"the locked door": _locked_door()
		"the doorman": _doorman()
		"the three captains": _captains()


## Goes from 0 to 1 between two moments, gently.
func _from(start: float, end: float) -> float:
	return smoothstep(start, end, time)


## The same, counting from when he started the second line.
func _then(start: float, end: float) -> float:
	return smoothstep(start, end, time - _lines[1]) if _lines.size() > 1 else 0.0


func next_line() -> void:
	_lines.append(time)


# --- What happens ---------------------------------------------------------------------

func _courting() -> void:
	var on := _from(0.0, 1.6)
	_waves(FLOOR - 20.0, 0.55, 0.0)
	_pier(lerpf(-420.0, 0.0, on))
	var offer := _from(1.8, 3.0) - 0.35 * _then(0.2, 1.0)
	_king(Vector2(lerpf(-160.0, 330.0, on), FLOOR - 78.0), 1.0, lerpf(0.9, 0.05, offer) + 0.05 * sin(time * 2.0), true)
	_sea(Vector2(lerpf(1380.0, 800.0, _from(0.6, 2.6)), FLOOR + 30.0 + 8.0 * sin(time * 1.3)), 1.1, 0.5 + 0.12 * sin(time * 1.7))
	var whale := _then(1.3, 4.6)
	if whale > 0.0:
		_whale(Vector2(lerpf(1300.0, 560.0, whale), 330.0 + 40.0 * whale - 110.0 * sin(whale * PI)), lerpf(-0.5, 0.35, whale))
	for i in 5: # pearls, one every morning
		var t := clampf((time - _lines[1] - i * 0.35) * 0.9, 0.0, 1.0) if _lines.size() > 1 else 0.0
		if t > 0.0 and t < 1.0:
			var spot := Vector2(lerpf(690.0, 440.0, t), 360.0 - 190.0 * sin(t * PI))
			draw_circle(spot, 9.0, CARD)
			draw_circle(spot, 5.5, LIGHT)
	_waves(FLOOR + 32.0, 0.9, 1.7)


func _wedding() -> void:
	var sink := _then(1.2, 7.5)
	_city(Vector2(600.0, FLOOR - 10.0 + 560.0 * sink), 1.0)
	var down := 330.0 * _then(2.0, 7.5)
	var together := _from(0.3, 2.6)
	_king(Vector2(lerpf(180.0, 420.0, together), FLOOR - 30.0 + down), 0.95, 0.15 + 0.04 * sin(time * 2.0), false)
	_sea(Vector2(lerpf(1180.0, 690.0, together), FLOOR + 10.0 + down * 0.6), 1.15, 0.15 + 0.06 * sin(time * 1.6))
	_waves(FLOOR + 30.0 - 330.0 * sink, 0.72, 0.4)
	_waves(FLOOR + 60.0 - 250.0 * sink, 0.95, 2.1)
	_bubbles(sink, 9)


func _locked_door() -> void:
	_under_the_sea()
	_door(Vector2(560.0, FLOOR + 10.0), 1.0, _then(0.2, 1.1))
	var walk := _from(0.4, 3.0)
	_king(Vector2(lerpf(1240.0, 850.0, walk), FLOOR), 0.95, 0.5 - 0.5 * _then(0.0, 0.5), false, -1.0)
	var broken := _then(2.5, 3.4)
	var high := _then(0.9, 2.1)
	if high > 0.0: # the key, and then three of them
		for i in 3:
			var away := Vector2([-330.0, 0.0, 330.0][i], [-20.0, -45.0, -20.0][i]) * broken
			_key(Vector2(560.0, lerpf(420.0, 240.0, high)) + away, 1.25, [-0.5, 0.15, 0.6][i] * broken, i)
	_bubbles(0.6, 6)


func _doorman() -> void:
	_under_the_sea()
	_door(Vector2(780.0, FLOOR + 10.0), 1.0, 1.0)
	var on := _from(0.3, 2.2)
	var beat := fmod(time - _lines[1], 2.6) if _lines.size() > 1 else 2.0
	var knock := 0.0
	if beat < 1.2:
		knock = absf(sin(beat * PI / 0.4))
		for i in 3:
			var away := 16.0 + i * 15.0
			draw_arc(Vector2(632.0, FLOOR - 196.0), away, PI * 0.72, PI * 1.28, 9, Color(CARD, knock * (0.9 - i * 0.25)), 5.0)
	_servant(Vector2(lerpf(-140.0, 540.0, on), FLOOR), 1.0, lerpf(0.9, 0.12, _then(-0.2, 0.3)) + 0.32 * knock)
	_cat(Vector2(lerpf(-330.0, 320.0, _from(0.9, 3.0)), FLOOR + 4.0), 0.9)
	_bubbles(0.5, 5)


func _captains() -> void:
	draw_rect(Rect2(0, 0, SIZE.x, SIZE.y), Color(GLASS, 0.30))
	_waves(110.0 - 40.0 * _from(0.0, 3.0), 0.35, 0.0)
	for i in 3:
		var fall := _from(-2.0 + i * 0.6, 4.0 + i * 0.8)
		var spot := Vector2([240.0, 560.0, 880.0][i] + 26.0 * sin(time * 0.9 + i * 2.0), lerpf(-130.0, [470.0, 560.0, 440.0][i], fall))
		_captain(spot, 0.95, 0.16 * sin(time * 0.8 + i * 1.4) + [0.12, -0.1, 0.2][i], i)
	_bubbles(0.9, 12)
	for i in 9: # weed
		var root := Vector2(70.0 + i * 125.0 + 30.0 * sin(i * 5.0), SIZE.y)
		var line := PackedVector2Array()
		for j in 9:
			line.append(root + Vector2(16.0 * sin(j * 0.8 + time * 1.1 + i) * j / 8.0, -j * (17.0 + 5.0 * (i % 3))))
		draw_polyline(line, DEEP.darkened(0.45), 13.0, true)


# --- The puppets ----------------------------------------------------------------------

func _hold_up(at: Vector2, size: float, lean := 0.0, way := 1.0) -> void:
	draw_set_transform(at, 0.0)
	draw_line(Vector2(0.0, -40.0), Vector2(10.0, SIZE.y - at.y + 40.0), STICK, 9.0, true)
	draw_set_transform(at, lean + 0.018 * sin(time * 2.3 + at.x * 0.01), Vector2(size * way, size))


func _put_down() -> void:
	draw_set_transform(Vector2.ZERO)


func _limb(points: Array[Vector2], wide: float, color := CARD) -> void:
	draw_polyline(PackedVector2Array(points), color, wide, true)
	for point in points:
		draw_circle(point, wide * 0.5, color)


## `arm` is how far down it hangs: 0 is straight out in front and 1 is by his side.
func _king(at: Vector2, size: float, arm: float, has_flowers: bool, way := 1.0) -> void:
	_hold_up(at, size, 0.0, way)
	draw_colored_polygon(PackedVector2Array([Vector2(-28, -188), Vector2(-58, -120), Vector2(-84, -50), Vector2(-132, 0), Vector2(-40, 0)]), CARD)
	draw_colored_polygon(PackedVector2Array([Vector2(-76, 0), Vector2(-54, -90), Vector2(-38, -168), Vector2(-20, -192), Vector2(16, -192), Vector2(32, -168), Vector2(42, -90), Vector2(66, 0)]), CARD)
	draw_circle(Vector2(0, -216), 26.0, CARD)
	draw_colored_polygon(PackedVector2Array([Vector2(20, -230), Vector2(40, -211), Vector2(20, -206)]), CARD)
	draw_colored_polygon(PackedVector2Array([Vector2(26, -207), Vector2(36, -184), Vector2(24, -150), Vector2(4, -172), Vector2(-6, -198)]), CARD)
	draw_colored_polygon(PackedVector2Array([Vector2(-27, -232), Vector2(-35, -272), Vector2(-16, -254), Vector2(-1, -284), Vector2(14, -254), Vector2(32, -270), Vector2(27, -230)]), CARD)
	draw_line(Vector2(-22, -238), Vector2(23, -237), LIGHT, 3.5, true)
	draw_circle(Vector2(12, -219), 3.6, LIGHT)
	for i in 4: # cut into his robe
		var y := -150.0 + i * 40.0
		draw_colored_polygon(PackedVector2Array([Vector2(-4, y - 13), Vector2(5, y), Vector2(-4, y + 13), Vector2(-13, y)]), LIGHT)
	draw_line(Vector2(26, -140), Vector2(46, -12), LIGHT, 3.0, true)
	draw_line(Vector2(-36, -140), Vector2(-58, -12), LIGHT, 3.0, true)
	var hand := Vector2(6, -170) + Vector2(96, 0).rotated(arm * PI * 0.5)
	_limb([Vector2(6, -170), Vector2(6, -170).lerp(hand, 0.5) + Vector2(0, 12), hand], 17.0)
	if has_flowers:
		for i in 5:
			var tip := hand + Vector2(20.0 + 9.0 * (i % 2), -44.0).rotated((i - 2) * 0.36)
			draw_line(hand, tip, CARD, 4.0, true)
			for j in 5:
				draw_circle(tip + Vector2(8, 0).rotated(TAU * j / 5.0), 6.5, ROSE)
			draw_circle(tip, 4.0, LIGHT)
	_put_down()


## She's mostly water.
func _sea(at: Vector2, size: float, arm: float) -> void:
	_hold_up(at, size)
	for i in 5: # her hair
		var lock := PackedVector2Array()
		for j in 13:
			var far := j / 12.0
			lock.append(Vector2(8.0 + 190.0 * far, -292.0 + i * 15.0 + 130.0 * far * far * (0.5 + i * 0.14) + 17.0 * sin(far * 9.0 - time * 2.2 + i * 0.7) * far))
		draw_polyline(lock, DEEP if i % 2 else GLASS, 17.0 - i, true)
	var gown := PackedVector2Array([Vector2(-16, -222), Vector2(18, -222), Vector2(30, -190), Vector2(24, -152)])
	for j in 7:
		var far := (j + 1) / 7.0
		gown.append(Vector2(24.0 + 150.0 * far * far + 9.0 * sin(far * 8.0 - time * 1.9), -152.0 + 152.0 * far))
	for j in range(6, -1, -1):
		var far := (j + 1) / 7.0
		gown.append(Vector2(-20.0 - 120.0 * far * far + 9.0 * sin(far * 8.0 + time * 1.9), -152.0 + 152.0 * far))
	gown.append(Vector2(-20, -152))
	gown.append(Vector2(-28, -190))
	draw_colored_polygon(gown, GLASS)
	for i in 4: # waves, all the way down
		var line := PackedVector2Array()
		for j in 15:
			var far := j / 14.0
			var wide := 22.0 + 105.0 * pow((i + 1) / 4.0, 2.0)
			line.append(Vector2(lerpf(-wide, wide * 1.15, far), -140.0 + i * 38.0 + 7.0 * sin(far * 14.0 + time * 2.4 + i)))
		draw_polyline(line, FOAM, 4.0, true)
	draw_circle(Vector2(0, -252), 27.0, GLASS)
	draw_colored_polygon(PackedVector2Array([Vector2(-20, -266), Vector2(-40, -247), Vector2(-20, -240)]), GLASS)
	draw_arc(Vector2(-11, -254), 6.0, 0.3, PI - 0.3, 7, CARD, 3.0, true) # her eyes are shut
	for i in 5: # a comb of shells
		draw_circle(Vector2(-18.0 + i * 11.0, -279.0 - 5.0 * sin(i * PI / 4.0)), 6.0, FOAM)
	var hand := Vector2(-8, -196) + Vector2(-112, 0).rotated(-arm * PI * 0.5)
	_limb([Vector2(-8, -196), Vector2(-8, -196).lerp(hand, 0.5) + Vector2(0, 12), hand], 14.0, GLASS)
	_put_down()


func _servant(at: Vector2, size: float, arm: float) -> void:
	_hold_up(at, size)
	_limb([Vector2(-12, -94), Vector2(-16, -6), Vector2(6, -3)], 12.0)
	_limb([Vector2(10, -94), Vector2(10, -6), Vector2(32, -3)], 12.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-26, -186), Vector2(20, -186), Vector2(27, -140), Vector2(20, -88), Vector2(-14, -88), Vector2(-54, -34), Vector2(-40, -110)]), CARD)
	draw_circle(Vector2(0, -210), 21.0, CARD)
	draw_rect(Rect2(6, -204, 17, 14), CARD) # his jaw
	draw_circle(Vector2(8, -213), 5.5, LIGHT)
	for i in 3:
		draw_line(Vector2(9 + i * 5, -198), Vector2(9 + i * 5, -192), LIGHT, 2.0)
	draw_rect(Rect2(-20, -278, 40, 52), CARD)
	draw_rect(Rect2(-34, -231, 68, 9), CARD)
	draw_line(Vector2(-19, -239), Vector2(19, -239), LIGHT, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(10, -182), Vector2(24, -191), Vector2(24, -173)]), LIGHT)
	for i in 3:
		draw_circle(Vector2(12, -160 + i * 20), 3.5, LIGHT)
	var hand := Vector2(-2, -168) + Vector2(88, 0).rotated(arm * PI * 0.5 - 0.35)
	_limb([Vector2(-2, -168), Vector2(-2, -168).lerp(hand, 0.5) + Vector2(0, 14), hand], 12.0)
	_put_down()


func _cat(at: Vector2, size: float) -> void:
	_hold_up(at, size)
	var tail := PackedVector2Array()
	for j in 12:
		var far := j / 11.0
		tail.append(Vector2(-40.0 - 46.0 * sin(far * 2.4), -12.0 - 92.0 * far) + Vector2(15.0 * sin(time * 2.6 - far * 3.0) * far, 0.0))
	draw_polyline(tail, CARD, 11.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-48, 0), Vector2(-46, -34), Vector2(-20, -62), Vector2(12, -74), Vector2(28, -50), Vector2(28, 0)]), CARD)
	draw_circle(Vector2(20, -88), 20.0, CARD)
	draw_colored_polygon(PackedVector2Array([Vector2(3, -98), Vector2(3, -124), Vector2(18, -106)]), CARD)
	draw_colored_polygon(PackedVector2Array([Vector2(22, -106), Vector2(37, -124), Vector2(38, -96)]), CARD)
	draw_circle(Vector2(27, -91), 3.5, LIGHT)
	_put_down()


func _captain(at: Vector2, size: float, lean: float, which: int) -> void:
	draw_set_transform(at, lean, Vector2(size, size))
	_limb([Vector2(-10, -80), Vector2(-28, -36), Vector2(-16, 4)], 15.0)
	_limb([Vector2(10, -80), Vector2(20, -34), Vector2(38, 0)], 15.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-30, -176), Vector2(26, -176), Vector2(32, -120), Vector2(44, -70), Vector2(64, -96), Vector2(40, -50), Vector2(-34, -50), Vector2(-74, -104), Vector2(-40, -78), Vector2(-34, -120)]), CARD) # their coat floats up
	draw_circle(Vector2(0, -200), 22.0, CARD)
	if which == 1: # long hair
		for i in 3:
			_limb([Vector2(-12, -206), Vector2(-34 - i * 5, -238 - i * 12 + 6.0 * sin(time * 2.0 + i)), Vector2(-28 - i * 16, -274 - i * 8)], 9.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-46, -214), Vector2(-26, -238), Vector2(0, -246), Vector2(26, -238), Vector2(46, -214), Vector2(0, -222)]), CARD)
	draw_line(Vector2(-34, -221), Vector2(0, -230), LIGHT, 3.0, true)
	draw_line(Vector2(34, -221), Vector2(0, -230), LIGHT, 3.0, true)
	draw_line(Vector2(-3, -170), Vector2(-3, -62), LIGHT, 3.0, true)
	_limb([Vector2(-24, -166), Vector2(-60, -190), Vector2(-76, -226)], 13.0)
	_limb([Vector2(20, -166), Vector2(52, -196), Vector2(50, -240)], 13.0)
	draw_set_transform(at + Vector2(50, -262).rotated(lean) * size, lean)
	_cut_key(which, Vector2(-40.0 + 40.0 * which, 0.0) * -1.0, 0.75)
	_put_down()


func _whale(at: Vector2, lean: float) -> void:
	_hold_up(at, 1.0, lean)
	var body := PackedVector2Array()
	for i in 22:
		var turn := TAU * i / 22.0
		body.append(Vector2(-150.0 * cos(turn), (62.0 if sin(turn) > 0.0 else 78.0) * sin(turn)))
	draw_colored_polygon(body, CARD)
	draw_colored_polygon(PackedVector2Array([Vector2(120, -28), Vector2(205, -62), Vector2(250, -112), Vector2(262, -56), Vector2(300, -24), Vector2(225, -14), Vector2(130, 30)]), CARD)
	draw_arc(Vector2(-170, -60), 120.0, 0.55, 1.35, 12, LIGHT, 4.0, true)
	draw_circle(Vector2(-92, -6), 6.0, LIGHT)
	_put_down()


func _city(at: Vector2, size: float) -> void:
	_hold_up(at, size)
	const TOWERS: Array[Vector4] = [Vector4(-330, 90, 150, 0), Vector4(-250, 70, 250, 1), Vector4(-170, 110, 180, 2), Vector4(-60, 90, 330, 1), Vector4(30, 130, 240, 2), Vector4(150, 70, 290, 1), Vector4(225, 110, 170, 0), Vector4(320, 80, 220, 1)]
	for tower in TOWERS:
		var left := tower.x - tower.y * 0.5
		draw_rect(Rect2(left, -tower.z, tower.y, tower.z + 200.0), CARD)
		if tower.w == 1.0:
			draw_colored_polygon(PackedVector2Array([Vector2(left - 9, -tower.z), Vector2(tower.x, -tower.z - 92), Vector2(left + tower.y + 9, -tower.z)]), CARD)
			draw_line(Vector2(tower.x, -tower.z - 88), Vector2(tower.x, -tower.z - 122), CARD, 4.0)
			draw_colored_polygon(PackedVector2Array([Vector2(tower.x, -tower.z - 122), Vector2(tower.x + 34, -tower.z - 112 + 3.0 * sin(time * 5.0)), Vector2(tower.x, -tower.z - 102)]), CARD)
		elif tower.w == 2.0:
			draw_circle(Vector2(tower.x, -tower.z), tower.y * 0.46, CARD)
			draw_line(Vector2(tower.x, -tower.z - tower.y * 0.4), Vector2(tower.x, -tower.z - tower.y * 0.75), CARD, 5.0)
		else:
			for i in 4:
				draw_rect(Rect2(left + i * tower.y / 3.5, -tower.z - 16, tower.y / 7.0, 18), CARD)
		for row in int(tower.z / 62.0):
			for column in 2:
				var window := Vector2(tower.x + (column - 0.5) * tower.y * 0.42, -tower.z + 36.0 + row * 58.0)
				if (row * 3 + column * 5 + int(tower.y)) % 4 != 0:
					draw_rect(Rect2(window.x - 6, window.y, 12, 17), LIGHT)
					draw_circle(window, 6.0, LIGHT)
	_put_down()


## `shut` goes from 0 to 1.
func _door(at: Vector2, size: float, shut: float) -> void:
	draw_set_transform(at, 0.0, Vector2(size, size))
	var arch := func(wide: float, high: float) -> PackedVector2Array:
		var points := PackedVector2Array([Vector2(wide, 0)])
		for i in 17:
			points.append(Vector2(wide * cos(PI * i / 16.0), -high - wide * 1.15 * sin(PI * i / 16.0)))
		points.append(Vector2(-wide, 0))
		return points
	draw_colored_polygon(arch.call(190.0, 210.0), CARD)
	draw_colored_polygon(arch.call(132.0, 200.0), LIGHT)
	for side: float in [-1.0, 1.0]:
		var wide := 129.0 * lerpf(0.22, 1.0, shut)
		var leaf := PackedVector2Array([Vector2(132.0 * side, 0), Vector2((132.0 - wide) * side, 0)])
		for i in 9:
			var x := 132.0 - wide * (1.0 - i / 8.0)
			leaf.append(Vector2(x * side, -200.0 - 152.0 * sqrt(maxf(0.0, 1.0 - pow(x / 132.0, 2.0)))))
		draw_colored_polygon(leaf, CARD.lightened(0.04))
		for i in 3:
			var y := -50.0 - i * 82.0
			draw_line(Vector2(128.0 * side, y), Vector2((132.0 - wide * 0.72) * side, y), LIGHT, 4.0, true)
			draw_circle(Vector2((132.0 - wide * 0.72) * side, y), 7.0, LIGHT)
		if shut > 0.9:
			draw_arc(Vector2(26.0 * side, -128.0), 13.0, 0.0, TAU, 15, LIGHT, 4.0, true)
	for i in 7: # shells round the outside
		var turn := PI * (i + 1) / 8.0
		draw_circle(Vector2(160.0 * cos(turn), -208.0 - 182.0 * sin(turn)), 9.0, GLASS.lightened(0.3))
	_put_down()


## One of the three pieces of the Key of the Drowned, where it belongs in the whole one.
func _key(at: Vector2, size: float, lean: float, which: int) -> void:
	draw_set_transform(at, lean + 0.03 * sin(time * 1.7 + which), Vector2(size, size))
	_cut_key(which, Vector2.ZERO, 1.0)
	_put_down()


func _cut_key(which: int, shift: Vector2, size: float) -> void:
	match which:
		0:
			draw_arc(Vector2(-82, 0) * size + shift, 31.0 * size, 0.0, TAU, 25, CARD, 15.0 * size, true)
			for i in 3:
				draw_circle((Vector2(-82, 0) + Vector2(44, 0).rotated(PI * 0.5 + PI * 0.5 * i)) * size + shift, 9.0 * size, CARD)
			draw_line(Vector2(-46, 0) * size + shift, Vector2(-30, 0) * size + shift, CARD, 15.0 * size)
		1:
			draw_line(Vector2(-30, 0) * size + shift, Vector2(44, 0) * size + shift, CARD, 15.0 * size)
			draw_line(Vector2(6, -14) * size + shift, Vector2(6, 14) * size + shift, CARD, 10.0 * size)
		2:
			draw_line(Vector2(44, 0) * size + shift, Vector2(116, 0) * size + shift, CARD, 15.0 * size)
			for tooth: Vector2 in [Vector2(66, 34), Vector2(86, 24), Vector2(106, 40)]:
				draw_line(Vector2(tooth.x, 0) * size + shift, tooth * size + shift, CARD, 12.0 * size)


# --- The sea around them --------------------------------------------------------------

func _waves(height: float, strength: float, shift: float) -> void:
	var line := PackedVector2Array()
	for i in 57:
		var x := i * 20.0
		line.append(Vector2(x, height + 13.0 * sin(x * 0.021 + time * 1.5 + shift) + 6.0 * sin(x * 0.047 - time * 2.1 + shift * 2.0)))
	var water := line.duplicate()
	water.append(Vector2(SIZE.x, SIZE.y + 400.0))
	water.append(Vector2(0.0, SIZE.y + 400.0))
	draw_colored_polygon(water, Color(GLASS.lerp(DEEP, strength), clampf(strength + 0.15, 0.0, 1.0)))
	draw_polyline(line, FOAM, 5.0, true)


func _under_the_sea() -> void:
	draw_rect(Rect2(0, 0, SIZE.x, SIZE.y), Color(GLASS, 0.34))
	var sand := PackedVector2Array([Vector2(0, SIZE.y)])
	for i in 15:
		sand.append(Vector2(i * 80.0, FLOOR - 4.0 + 9.0 * sin(i * 1.7)))
	sand.append(Vector2(SIZE.x, SIZE.y))
	draw_colored_polygon(sand, CARD)


func _bubbles(strength: float, count: int) -> void:
	for i in count:
		var t := fmod(time * (0.1 + 0.02 * (i % 4)) + i * 0.37, 1.0)
		var spot := Vector2(fmod(i * 271.0, SIZE.x) + 14.0 * sin(time * 2.0 + i), lerpf(SIZE.y, 20.0, t))
		draw_arc(spot, 7.0 + 5.0 * (i % 3), 0.0, TAU, 13, Color(FOAM, strength), 3.0, true)


func _pier(shift: float) -> void:
	draw_rect(Rect2(shift - 20.0, FLOOR - 78.0, 470.0, 16.0), CARD)
	for i in 4:
		draw_rect(Rect2(shift + 50.0 + i * 120.0, FLOOR - 78.0, 15.0, 260.0), CARD)
