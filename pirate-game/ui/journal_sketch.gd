class_name JournalSketch
## The little drawings in Captain Bell's log.

const INK := Color(0.29, 0.2, 0.125, 0.8)


static func draw(on: CanvasItem, page: int, at: Vector2) -> void:
	match page:
		1: _knot(on, at)
		2: rail(on, at + Vector2(-130, 14), 260.0)
		3: _box(on, at)
		4: _grin(on, at)
		5: _stones(on, at)
		6: _ship(on, at, true)
		7: totem(on, at + Vector2(0, 44), [true, true, true], false, 0, 0.85)
		8: _village(on, at)
		9: _crown(on, at, true)


static func _line(on: CanvasItem, at: Vector2, points: Array, thick := 2.0) -> void:
	var path := PackedVector2Array()
	for point: Vector2 in points:
		path.append(at + point)
	on.draw_polyline(path, INK, thick, true)


static func _curve(on: CanvasItem, at: Vector2, from: float, to: float, size: Vector2, thick := 2.0) -> void:
	var path: Array[Vector2] = []
	for i in 21:
		path.append(Vector2.from_angle(lerpf(from, to, i / 20.0)) * size)
	_line(on, at, path, thick)


static func _waves(on: CanvasItem, at: Vector2, wide: float) -> void:
	for row in 2:
		var path: Array[Vector2] = []
		for i in 33:
			path.append(Vector2(lerpf(-wide, wide, i / 32.0) + row * 9.0, row * 9.0 + 3.0 * sin(i * 0.9)))
		_line(on, at, path, 1.5)


## A knot that isn't going to hold.
static func _knot(on: CanvasItem, at: Vector2) -> void:
	_curve(on, at + Vector2(-16, 0), 0.4, 5.6, Vector2(26, 17), 3.0)
	_curve(on, at + Vector2(16, 0), 3.6, 8.9, Vector2(26, 17), 3.0)
	_line(on, at, [Vector2(-5, 9), Vector2(-40, 26), Vector2(-76, 20), Vector2(-96, 29)], 3.0)
	_line(on, at, [Vector2(5, 9), Vector2(38, 27), Vector2(70, 17)], 3.0)
	_line(on, at, [Vector2(70, 17), Vector2(80, 12)], 1.5)
	_line(on, at, [Vector2(70, 17), Vector2(82, 20)], 1.5)


static func _crown(on: CanvasItem, at: Vector2, is_drowned := false) -> void:
	_line(on, at, [Vector2(-42, 22), Vector2(-50, -20), Vector2(-25, 2), Vector2(0, -30), Vector2(25, 2), Vector2(50, -20), Vector2(42, 22), Vector2(-42, 22)], 2.5)
	_line(on, at, [Vector2(-42, 14), Vector2(42, 14)], 1.5)
	for x: float in [-50.0, 0.0, 50.0]:
		on.draw_circle(at + Vector2(x, -24.0 if x != 0.0 else -35.0), 4.0, INK, false, 2.0, true)
	_waves(on, at + Vector2(0, 2 if is_drowned else 34), 84.0)


static func _box(on: CanvasItem, at: Vector2) -> void:
	_line(on, at, [Vector2(-46, 26), Vector2(-46, -6), Vector2(46, -6), Vector2(46, 26), Vector2(-46, 26)], 2.5)
	_line(on, at, [Vector2(-46, -6), Vector2(-38, -26), Vector2(38, -26), Vector2(46, -6)], 2.5)
	on.draw_rect(Rect2(at + Vector2(-7, -10), Vector2(14, 14)), INK, false, 2.0)
	for x: float in [-28.0, 28.0]:
		_line(on, at, [Vector2(x * 0.9, -26), Vector2(x, -6), Vector2(x, 26)], 1.5)
	_line(on, at + Vector2(92, 4), [Vector2(-13, -13), Vector2(13, 13)], 4.0) # X marks the spot
	_line(on, at + Vector2(92, 4), [Vector2(13, -13), Vector2(-13, 13)], 4.0)


static func _grin(on: CanvasItem, at: Vector2) -> void:
	_curve(on, at, 2.7, 6.72, Vector2(34, 36), 2.5)
	_line(on, at, [Vector2(-31, 15), Vector2(-20, 24), Vector2(-20, 34), Vector2(20, 34), Vector2(20, 24), Vector2(31, 15)], 2.5)
	for side: float in [-1.0, 1.0]:
		on.draw_circle(at + Vector2(13 * side, -3), 8.0, INK, true, -1.0, true)
	_curve(on, at + Vector2(0, 12), 0.35, 2.79, Vector2(19, 13), 2.0)
	for x: float in [-10.0, -4.0, 2.0, 8.0]:
		_line(on, at, [Vector2(x, 20), Vector2(x + 1, 27)], 1.5)


static func _stones(on: CanvasItem, at: Vector2) -> void:
	_line(on, at, [Vector2(-130, 30), Vector2(130, 30)], 1.5)
	_line(on, at, [Vector2(-118, 30), Vector2(-112, 14), Vector2(-60, 16), Vector2(-58, 30)], 2.5) # the one who fell
	_curve(on, at + Vector2(-16, 0), 0.0, TAU, Vector2(24, 28), 2.5) # a hole through the heart
	_curve(on, at + Vector2(-16, 0), 0.0, TAU, Vector2(9, 11), 2.0)
	_line(on, at, [Vector2(30, 30), Vector2(34, -18), Vector2(58, -18), Vector2(62, 30)], 2.5) # a crown
	_line(on, at, [Vector2(32, -18), Vector2(28, -34), Vector2(38, -24), Vector2(46, -38), Vector2(54, -24), Vector2(64, -34), Vector2(60, -18)], 2.0)
	_line(on, at, [Vector2(88, 30), Vector2(90, -24), Vector2(104, -32), Vector2(116, -22), Vector2(118, 30)], 2.5) # and nothing at all on this one


static func _ship(on: CanvasItem, at: Vector2, is_burning: bool) -> void:
	_line(on, at, [Vector2(-52, 4), Vector2(-38, 24), Vector2(34, 24), Vector2(56, -2), Vector2(34, 6), Vector2(-34, 6), Vector2(-52, 4)], 2.5)
	for x: float in [-18.0, 16.0]:
		_line(on, at, [Vector2(x, 6), Vector2(x, -52)], 2.5)
		if is_burning:
			for i in 3:
				_line(on, at, [Vector2(x - 12 + i * 10, 2), Vector2(x - 16 + i * 10, -14 - i * 7), Vector2(x - 8 + i * 9, -24 - i * 5), Vector2(x - 7 + i * 10, -42 + i * 4)], 1.8)
		else:
			_line(on, at, [Vector2(x - 2, -48), Vector2(x + 17, -32), Vector2(x - 2, -10)], 2.0)
			_line(on, at, [Vector2(x, -52), Vector2(x + 12, -57)], 1.5)
	_waves(on, at + Vector2(0, 30), 88.0)


## Saltwick in her dream: every house where it should be, a moon, and no light in any of the windows.
static func _village(on: CanvasItem, at: Vector2) -> void:
	_line(on, at, [Vector2(-120, 26), Vector2(120, 26)], 1.5)
	for house: Array in [[-92.0, 40.0, 30.0], [-44.0, 34.0, 42.0], [0.0, 46.0, 28.0], [54.0, 36.0, 36.0]]:
		var x: float = house[0]
		var wide: float = house[1]
		var high: float = house[2]
		_line(on, at, [Vector2(x, 26), Vector2(x, 26 - high), Vector2(x + wide * 0.5, 8 - high), Vector2(x + wide, 26 - high), Vector2(x + wide, 26)], 2.2)
		on.draw_rect(Rect2(at + Vector2(x + wide * 0.5 - 5, 32 - high), Vector2(10, 11)), INK, true)
	_curve(on, at + Vector2(106, -32), 1.2, 5.1, Vector2(13, 13), 2.2)
	_curve(on, at + Vector2(112, -32), 1.6, 4.7, Vector2(9, 11), 1.8)
	_waves(on, at + Vector2(0, 36), 112.0)


## A railing with five places in it, from the side. `at` is its top left corner.
static func rail(on: CanvasItem, at: Vector2, wide: float) -> void:
	_line(on, at, [Vector2(0, 0), Vector2(wide, 0), Vector2(wide, 13), Vector2(0, 13), Vector2(0, 0)], 2.0)
	for i in 5:
		var middle := wide * (i + 0.5) / 5.0
		var half := minf(wide * 0.055, 15.0)
		on.draw_rect(Rect2(at + Vector2(middle - half, -1.5), Vector2(half * 2.0, 5.0)), INK, true)
		for notch in 3:
			_line(on, at, [Vector2(middle + (notch - 1) * 5.0, 6.5), Vector2(middle + (notch - 1) * 5.0, 11.0)], 1.2)
	for i in 12:
		var x := wide * (i + 0.5) / 12.0
		_line(on, at, [Vector2(x, 13), Vector2(x, 25 + 3 * sin(i * 2.0))], 1.2)


## Where one goes that she hadn't seen yet.
static func shadow(on: CanvasItem, at: Vector2) -> void:
	for i in 11:
		var turn := i / 10.0
		for side: float in [-1.0, 1.0]:
			if i % 2 == 0 and i < 10:
				on.draw_line(at + Vector2(side * 19, -2 - turn * 108), at + Vector2(side * 19, -9 - turn * 108), Color(INK, 0.4), 1.5, true)


## `at` is the middle of its foot. `awake` says which of its faces have their eyes open, from the bottom up.
static func totem(on: CanvasItem, at: Vector2, awake: Array, is_set: bool, which: int, size := 1.0) -> void:
	var ink := INK if is_set or size != 1.0 else Color(INK, 0.7)
	for level in 3:
		var middle := at + Vector2(0, -20 - 36 * level) * size
		var box := PackedVector2Array()
		for corner: Vector2 in [Vector2(-17, 16), Vector2(-20, 0), Vector2(-17, -16), Vector2(17, -16), Vector2(20, 0), Vector2(17, 16), Vector2(-17, 16)]:
			box.append(middle + corner * size)
		if is_set:
			on.draw_colored_polygon(box, Color(0.9, 0.5, 0.15, 0.22) if which == 0 else Color(0.1, 0.55, 0.5, 0.22))
		on.draw_polyline(box, ink, 2.0, true)
		for side: float in [-1.0, 1.0]:
			var eye := middle + Vector2(8 * side, -4) * size
			if awake[level]:
				on.draw_circle(eye, 4.2 * size, ink, false, 1.6, true)
				on.draw_circle(eye + Vector2(0, 1.4) * size, 1.8 * size, ink, true, -1.0, true)
			else:
				_line(on, eye, [Vector2(-5, 0) * size, Vector2(0, 2.5) * size, Vector2(5, 0) * size], 1.6)
		_line(on, middle, [Vector2(0, -3) * size, Vector2(-2.5, 4) * size, Vector2(2, 4) * size], 1.3)
		_line(on, middle, [Vector2(-8, 10) * size, Vector2(0, (8.0 if level % 2 else 11.5)) * size, Vector2(8, 10) * size], 1.5)
	var top := at + Vector2(0, -108) * size
	if which == 0: # a hat with three corners
		_line(on, top, [Vector2(-25, 2) * size, Vector2(-15, -9) * size, Vector2(0, -3) * size, Vector2(15, -9) * size, Vector2(25, 2) * size, Vector2(0, 5) * size, Vector2(-25, 2) * size], 2.0)
	else:
		_line(on, top, [Vector2(-17, 0) * size, Vector2(-19, -13) * size, Vector2(-9, -4) * size, Vector2(0, -16) * size, Vector2(9, -4) * size, Vector2(19, -13) * size, Vector2(17, 0) * size], 2.0)
