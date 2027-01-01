class_name DungeonMap
extends PaperScreen
## What you've seen of the dungeon so far. It fills in as you explore, with a question mark wherever
## there's a way you haven't tried.

const CHART := Rect2(28, 28, 780, 604)
const WORDS := Vector2(838, 62) # where they start
const WIDE := 314.0
const CLOSEST := 7.5 # dots on the page for each metre
const MARGIN := 50.0
const STONE: Array[Color] = [Color("d3b581"), Color("cba57a"), Color("cf9a76")] # one for each Hollow.Look

var _dungeon: Dungeon
var _you := Vector2.ZERO
var _bearing := 0.0
var _outlines: Dictionary[Room, PackedVector2Array] = {}
var _unknown: Array[Dictionary] = [] # ways you haven't tried: where they start, and where they've got to
var _middle := Vector2.ZERO # of what's on the page, in the dungeon
var _size := 1.0 # dots for each metre


func open(dungeon: Dungeon, you: Vector3, bearing: float) -> void:
	_dungeon = dungeon
	move_to(you, bearing)
	_unfold()


## The game doesn't stop while you're reading if there are friends about, so this keeps up with all of you.
func move_to(you: Vector3, bearing: float) -> void:
	_you = _flat(_dungeon.to_local(you))
	_bearing = bearing
	_look_round()
	_marks.queue_redraw()


## Works out what you know, and how big it can be on the page.
func _look_round() -> void:
	_outlines.clear()
	_unknown.clear()
	var seen := Rect2(_you, Vector2.ZERO)
	for room in _dungeon.rooms:
		if not room.is_charted:
			continue
		var outline := PackedVector2Array()
		for i in 72:
			var angle := TAU * i / 72.0
			var at := _flat(room.plan.to_place(Vector2(sin(angle), -cos(angle)) * room.plan.wall_towards(angle)))
			outline.append(at)
			seen = seen.expand(at)
		_outlines[room] = outline
		for door in room.plan.doors:
			if door.tunnel and not door.tunnel.is_secret and not _passage(door.tunnel).is_charted:
				var out := Vector2(door.out.x, door.out.z)
				_unknown.append({"from": door.flat(), "to": door.flat() + out * 5.5})
	for passage in _dungeon.passages:
		if passage.is_charted:
			for point in passage.plan.line:
				seen = seen.expand(_flat(point))
			for end: RoomPlan.Door in [passage.plan.start, passage.plan.end]:
				var beyond: RoomPlan = passage.plan.from if end == passage.plan.start else passage.plan.to
				if not _dungeon.rooms[beyond.index].is_charted:
					_unknown.append({"from": end.flat(), "to": end.flat() - Vector2(end.out.x, end.out.z) * 3.0})
	for way in _unknown:
		seen = seen.expand(way.to)
	_middle = seen.get_center()
	var space := CHART.size - Vector2.ONE * MARGIN * 2.0
	_size = minf(minf(space.x / maxf(seen.size.x, 1.0), space.y / maxf(seen.size.y, 1.0)), CLOSEST)


func _passage(plan: TunnelPlan) -> Passage:
	return _dungeon.passages[_dungeon.plan.tunnels.find(plan)]


func _flat(vector: Vector3) -> Vector2:
	return Vector2(vector.x, vector.z)


func _on_chart(spot: Vector2) -> Vector2:
	return CHART.get_center() + (spot - _middle) * _size


func _draw_paper() -> void:
	super()
	_page.draw_rect(CHART, Color(0.35, 0.22, 0.12, 0.16))
	for i in 90: # it's all rock in between
		var at := CHART.position + Vector2(fmod(i * 137.0, CHART.size.x - 40.0) + 20.0, fmod(i * 211.0, CHART.size.y - 30.0) + 15.0)
		_page.draw_polyline([at, at + Vector2(7, -5), at + Vector2(13, 1)], Color(INK, 0.16), 1.2, true)


# --- The map --------------------------------------------------------------------------

func _draw_marks() -> void:
	if not _dungeon or not _dungeon.plan:
		return
	for passage in _dungeon.passages:
		if passage.is_charted:
			_draw_tunnel(passage.plan)
	for way in _unknown:
		_marks.draw_dashed_line(_on_chart(way.from), _on_chart(way.to), Color(INK, 0.6), 2.5, 6.0, true, true)
	for room: Room in _outlines:
		_draw_room(room)
	for way in _unknown:
		_marks.draw_circle(_on_chart(way.to), 11.0, PAPER, true, -1.0, true)
		_marks.draw_circle(_on_chart(way.to), 11.0, INK, false, 1.5, true)
		_write_middle("?", _on_chart(way.to) + Vector2(0, 6), 17, RED)
	for room: Room in _outlines:
		_draw_contents(room)
	_write_names()
	for mate in _dungeon.company():
		var at := _on_chart(_flat(_dungeon.to_local(mate.global_position)))
		_marks.draw_circle(at, 6.0, BLUE, true, -1.0, true)
		_write_middle(mate.called, at + Vector2(0, -10), 15, BLUE)
	_draw_arrow(_on_chart(_you), 12.0, _bearing)
	_marks.draw_rect(CHART, INK, false, 2.0)
	_write_words()


func _draw_tunnel(plan: TunnelPlan) -> void:
	var line := PackedVector2Array()
	for point in plan.line:
		line.append(_on_chart(_flat(point)))
	_marks.draw_polyline(line, INK, TunnelPlan.HALF * 2.0 * _size + 4.0, true)
	_marks.draw_polyline(line, STONE[plan.look], TunnelPlan.HALF * 2.0 * _size, true)


func _draw_room(room: Room) -> void:
	var outline := PackedVector2Array()
	for at in _outlines[room]:
		outline.append(_on_chart(at))
	_marks.draw_colored_polygon(outline, STONE[room.plan.look])
	_marks.draw_polyline(outline + PackedVector2Array([outline[0]]), INK, 2.5, true)
	for door in room.plan.doors:
		if not door.tunnel or _passage(door.tunnel).is_charted:
			var out := Vector2(door.out.x, door.out.z)
			_marks.draw_line(_on_chart(door.flat() - out * 0.9), _on_chart(door.flat() + out * 0.9), STONE[room.plan.look], (TunnelPlan.HALF * 2.0 - 0.3) * _size)
	for pillar in room.plan.pillars:
		_marks.draw_circle(_on_chart(_flat(room.plan.to_place(pillar.at))), maxf((pillar.half.x + pillar.round) * _size, 2.0), INK, true, -1.0, true)
	if room.plan.has_lava():
		var reach := room.plan.reach()
		var step := 13.0 / _size
		for i in int(reach * 2.0 / step):
			for j in int(reach * 2.0 / step):
				var spot := Vector2(i + 0.5 + 0.5 * (j % 2), j + 0.5) * step - Vector2.ONE * reach
				if room.plan.room_at(spot) > step * 0.3 and room.plan.floor_at(spot) < room.plan.lava:
					var at := _on_chart(_flat(room.plan.to_place(spot)))
					_marks.draw_arc(at, 3.6, PI, TAU, 6, Color(RED, 0.75), 1.6, true)


## Whatever's still worth going there for.
func _draw_contents(room: Room) -> void:
	var middle := _on_chart(_flat(room.plan.middle))
	match room.plan.kind:
		RoomPlan.Kind.MOUTH: _draw_house(middle)
		RoomPlan.Kind.HOARD: _draw_cross(middle, 8.0, 4.0)
		RoomPlan.Kind.VAULT:
			if not (room as VaultRoom).is_unlocked:
				_draw_lock(middle)
		RoomPlan.Kind.SHRINE:
			if not (room as ShrineRoom).has_chosen:
				_marks.draw_colored_polygon([middle + Vector2(0, -10), middle + Vector2(4, 0), middle + Vector2(0, 10), middle + Vector2(-4, 0)], BLUE)
				_marks.draw_colored_polygon([middle + Vector2(-9, 0), middle + Vector2(0, -3), middle + Vector2(9, 0), middle + Vector2(0, 3)], BLUE)
		RoomPlan.Kind.ARENA, RoomPlan.Kind.LAIR:
			if (room as FightRoom).stage != FightRoom.Stage.WON:
				Skulls.draw_one(_marks, middle, 11.0, RED, STONE[room.plan.look])
	for box in room.chests:
		if not box.is_open:
			var at := _on_chart(_flat(_dungeon.to_local(box.global_position)))
			_marks.draw_rect(Rect2(at - Vector2(6, 5), Vector2(12, 9)), INK)
			_marks.draw_rect(Rect2(at - Vector2(1.5, 2), Vector2(3, 4)), Color("ffcc54"))


## Each room's name goes next to it, on whichever side has the most space.
func _write_names() -> void:
	const HIGH := 15
	var font := get_theme_default_font()
	var in_the_way: Array[Rect2] = [Rect2(_on_chart(_you) - Vector2.ONE * 11.0, Vector2.ONE * 22.0)]
	var spaces: Dictionary[Room, Rect2] = {}
	for room: Room in _outlines:
		var space := Rect2(_on_chart(_outlines[room][0]), Vector2.ZERO)
		for at in _outlines[room]:
			space = space.expand(_on_chart(at))
		spaces[room] = space
		in_the_way.append(space.grow(-2.0))
	for way in _unknown:
		in_the_way.append(Rect2(_on_chart(way.to) - Vector2.ONE * 12.0, Vector2.ONE * 24.0))
	for passage in _dungeon.passages:
		if passage.is_charted:
			for point in passage.plan.line:
				in_the_way.append(Rect2(_on_chart(_flat(point)) - Vector2.ONE * 5.0, Vector2.ONE * 10.0))
	for room: Room in _outlines:
		var wide := _width(room.plan.title, HIGH)
		var space := spaces[room]
		var middle := space.get_center()
		var best := Rect2()
		var least := INF
		for corner: Vector2 in [Vector2(space.end.x + 7.0, middle.y - 9.0), Vector2(space.position.x - 7.0 - wide, middle.y - 9.0), Vector2(middle.x - wide * 0.5, space.end.y + 3.0),
				Vector2(middle.x - wide * 0.5, space.position.y - 21.0), Vector2(space.end.x + 5.0, space.end.y - 12.0), Vector2(space.position.x - 5.0 - wide, space.position.y - 6.0)]:
			var place := Rect2(corner, Vector2(wide, 18.0))
			var bad := place.get_area() - place.intersection(CHART.grow(-6.0)).get_area()
			for thing in in_the_way:
				bad += place.intersection(thing).get_area()
			if bad < least:
				least = bad
				best = place
		in_the_way.append(best)
		var at := best.position + Vector2(0.0, 14.0)
		_marks.draw_string_outline(font, at, room.plan.title, HORIZONTAL_ALIGNMENT_LEFT, -1, HIGH, 5, Color(PAPER, 0.85))
		_marks.draw_string(font, at, room.plan.title, HORIZONTAL_ALIGNMENT_LEFT, -1, HIGH, INK)


func _draw_lock(at: Vector2) -> void:
	_marks.draw_arc(at + Vector2(0, -3), 5.0, PI, TAU, 10, INK, 2.5, true)
	_marks.draw_rect(Rect2(at + Vector2(-7, -3), Vector2(14, 11)), INK)
	_marks.draw_circle(at + Vector2(0, 1), 2.0, Color("ffcc54"))


# --- The words next to it -------------------------------------------------------------

func _write_words() -> void:
	var at := WORDS
	_write(_dungeon.delve.title, at, 28)
	at.y += 34.0
	_write(_dungeon.omen.title, at, 19, RED)
	at.y += 22.0
	at.y += _write_lines(_dungeon.omen.note, at, WIDE, 16) + 26.0
	if not _dungeon.brands.is_empty():
		_write("Your brands", at, 21)
		at.y += 26.0
		for brand in _dungeon.brands:
			_marks.draw_circle(at + Vector2(6, -5), 6.0, INK, true, -1.0, true)
			_marks.draw_circle(at + Vector2(6, -5), 4.0, brand.color, true, -1.0, true)
			_write(brand.title, at + Vector2(20, 0), 17)
			at.y += 19.0
			at.y += _write_lines(brand.note, at + Vector2(20, 0), WIDE - 20.0, 14, Color(INK, 0.8)) + 9.0
		at.y += 14.0
	_write("Yours once you're out", at, 21)
	at.y += 26.0
	var haul := _dungeon.haul
	if haul.describe() == "" and not _dungeon.has_key:
		_write("Nothing yet", at, 17, Color(INK, 0.8))
	else:
		if _dungeon.has_key:
			_write("The key to a vault", at, 17, RED)
			at.y += 22.0
		_write_lines(haul.describe(), at, WIDE, 17)
	_write("M to close", CHART.end + Vector2(262, 15), 14, Color(INK, 0.6))
