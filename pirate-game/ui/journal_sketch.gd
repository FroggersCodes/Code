class_name JournalSketch
## The little drawings at the bottom of Captain Bell's pages.

const INK := Color(0.29, 0.2, 0.125, 0.8)


static func draw(on: CanvasItem, page: int, at: Vector2) -> void:
	match page:
		1: _knot(on, at)
		2: _crown(on, at)
		3: _box(on, at)
		4: _grin(on, at)
		5: _stones(on, at)
		6: _ship(on, at, true)
		7: _hammer(on, at)
		8: _footprints(on, at)
		9: _crown(on, at, true)
		10: _ship(on, at, false)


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


static func _hammer(on: CanvasItem, at: Vector2) -> void:
	_line(on, at, [Vector2(-58, 26), Vector2(18, -18)], 6.0)
	_line(on, at, [Vector2(4, -44), Vector2(34, 8), Vector2(56, -5), Vector2(26, -57), Vector2(4, -44)], 2.5)
	for spark: Vector2 in [Vector2(62, 14), Vector2(74, -2), Vector2(50, 24)]:
		_line(on, at, [spark, spark + (spark - Vector2(40, -6)).normalized() * 12.0], 1.8)


## They come out of the water, and they go back into it.
static func _footprints(on: CanvasItem, at: Vector2) -> void:
	for i in 7:
		var step := Vector2(-96 + i * 27, -20 + 9 * (i % 2) + 26 * sin(i * 0.52) * 0.6)
		var path := PackedVector2Array()
		for j in 13:
			path.append(at + step + (Vector2.from_angle(TAU * j / 12.0) * Vector2(8, 4)).rotated(0.25 * cos(i * 0.52)))
		on.draw_polyline(path, INK, 2.0, true)
		on.draw_circle(at + step + Vector2(-12, 0).rotated(0.25 * cos(i * 0.52)), 2.6, INK, true, -1.0, true)
	_waves(on, at + Vector2(0, 30), 110.0)
