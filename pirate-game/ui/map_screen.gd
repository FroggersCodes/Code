class_name MapScreen
extends PaperScreen
## Your sea chart, with the scrolls you're carrying next to it.

const PAGE := Vector2(1180, 660)
const CHART := Rect2(28, 28, 604, 604)
const CARD := Rect2(660, 28, 492, 192)
const GAP := 14.0 # between cards
const SMALL := 0.66 # cards lower than this share of a whole one have to be short
const MOST_CARDS := 7 # every dungeon, your own scrolls and Captain Bell's map, with one to spare
const EMBER := Color("b4440f") # the burning ship

var party: Party # so that your friends are on it too

var _world: World
var _captain: Captain
var _you := Vector3.ZERO
var _your_bearing := 0.0 # degrees clockwise from north
var _your_ship := Vector3.ZERO
var _aboard := false
var _night := "" # how long until it's dark, or light
var _delves: Array[Delve] = [] # the dungeons you've heard of. Their cards come first.

@onready var _land: ColorRect = %Land # the big chart


func _ready() -> void:
	super()
	for i in MOST_CARDS: # one little map for each card
		var land: ColorRect = _land.duplicate()
		land.material = _land.material.duplicate()
		land.name = "ScrollLand%d" % i
		_page.add_child(land)
		_page.move_child(land, 1 + i)


func open(world: World, captain: Captain, you: Vector3, bearing: float, ship: Vector3, aboard: bool, night := "") -> void:
	_world = world
	_captain = captain
	_you = you
	_your_bearing = bearing
	_your_ship = ship
	_aboard = aboard
	_night = night
	_delves = captain.heard_of.filter(func(delve: Delve) -> bool: return world.island_named(delve.island) != null)
	_show_land(_land, CHART, Vector3.ZERO, World.EDGE * 2.0)
	for i in MOST_CARDS:
		var land: ColorRect = _page.get_node("ScrollLand%d" % i)
		land.visible = i < _delves.size() + captain.scrolls.size()
		if land.visible:
			var island := world.island_named(_delves[i].island if i < _delves.size() else captain.scrolls[i - _delves.size()].island)
			_show_land(land, _card_map(_card(i)), island.position, island.chart_width())
	_unfold()


## The game doesn't stop while you're reading if there are friends about, so this keeps up with it.
func move_to(you: Vector3, bearing: float, ship: Vector3, aboard: bool) -> void:
	_you = you
	_your_bearing = bearing
	_your_ship = ship
	_aboard = aboard
	_marks.queue_redraw()


func _show_land(land: ColorRect, where: Rect2, center: Vector3, width: float) -> void:
	land.position = where.position
	land.size = where.size
	var ink: ShaderMaterial = land.material
	ink.set_shader_parameter("seabed", _world.seabed)
	ink.set_shader_parameter("seabed_size", World.SIZE)
	ink.set_shader_parameter("center", Vector2(center.x, center.z))
	ink.set_shader_parameter("width", width)


func _card(i: int) -> Rect2:
	var count := maxi(_delves.size() + _captain.scrolls.size(), 1)
	var high := minf(CARD.size.y, (PAGE.y - CARD.position.y * 2.0 + GAP) / count - GAP)
	return Rect2(CARD.position + Vector2(0, i * (high + GAP)), Vector2(CARD.size.x, high))


## Where the little map sits on a card.
func _card_map(card: Rect2) -> Rect2:
	return Rect2(card.position + Vector2(8, 6), Vector2.ONE * (card.size.y - 12.0))


func _draw_paper() -> void:
	super()
	_page.draw_rect(CHART, Color(0.42, 0.56, 0.56, 0.2))
	for i in range(1, 6):
		var step := CHART.size.x * i / 6.0
		_page.draw_line(CHART.position + Vector2(step, 0), CHART.position + Vector2(step, CHART.size.y), Color(INK, 0.12), 1.0)
		_page.draw_line(CHART.position + Vector2(0, step), CHART.position + Vector2(CHART.size.x, step), Color(INK, 0.12), 1.0)
	for i in 24: # little waves
		var at := CHART.position + Vector2(fmod(i * 137.0, 560.0) + 20.0, fmod(i * 211.0, 560.0) + 20.0)
		_page.draw_arc(at, 5.0, PI, TAU, 8, FAINT, 1.2, true)
		_page.draw_arc(at + Vector2(10, 0), 5.0, PI, TAU, 8, FAINT, 1.2, true)


# --- On top of the land ---------------------------------------------------------------

func _draw_marks() -> void:
	if _captain == null:
		return
	_marks.draw_rect(CHART, INK, false, 2.0)
	for rock in _world.rocks:
		_marks.draw_circle(_on_chart(rock.position), 1.4, FAINT)
	for island in _world.islands:
		var at := _on_chart(island.position)
		var is_village := island.harbor
		_write_middle(island.display_name, at + Vector2(0, island.radius * CHART.size.x / (World.EDGE * 2.0) + 20.0), 16 if is_village else 14, INK)
		if is_village:
			_draw_house(at)

	# A compass rose in the corner.
	var rose := CHART.position + Vector2(48, 548)
	for i in 8:
		var out := Vector2.from_angle(TAU * i / 8.0) * (26.0 if i % 2 == 0 else 15.0)
		_marks.draw_colored_polygon([rose, rose + out.rotated(0.35) * 0.32, rose + out], INK if i % 2 == 0 else FAINT)
	_write_middle("N", rose + Vector2(0, -32), 16, INK)

	for treasure: Treasure in get_tree().get_nodes_in_group("treasures"):
		if treasure.whose != Skirmish.YOU:
			_draw_cross(_on_chart(treasure.position), 5.0, 2.5, BLUE)
	for scroll in _captain.scrolls:
		_draw_cross(_on_chart(_world.island_named(scroll.island).to_global(scroll.spot)), 6.0, 3.0)
	for gate: WayIn in get_tree().get_nodes_in_group("gates"):
		if _captain.scroll_to(gate.delve):
			_draw_door(gate.delve, _on_chart(gate.global_position), 8.0, gate.delve.ink)
		elif gate.delve in _delves and gate is ForgeGate:
			_draw_burning_ship(gate)
		elif gate.delve in _delves:
			_draw_door(gate.delve, _on_chart(gate.global_position), 7.0, Color(gate.delve.ink, 0.6))
	if not _aboard:
		_draw_boat(_on_chart(_your_ship))
	for mate in party.mates:
		if mate.is_known:
			var at := _on_chart(mate.whereabouts())
			_marks.draw_circle(at, 5.0, PAPER)
			_marks.draw_circle(at, 4.0, BLUE)
			_write_middle(mate.called, at + Vector2(0, -9), 14, BLUE)
	_draw_arrow(_on_chart(_you), 11.0, _your_bearing)

	for i in _delves.size():
		_draw_dungeon_scroll(_delves[i], _card(i))
	for i in _captain.scrolls.size():
		_draw_scroll(_captain.scrolls[i], _card(_delves.size() + i))
	if _captain.scrolls.is_empty():
		var corner := _card(_delves.size()).position
		_write("No scrolls yet" if _delves.is_empty() else "No other scrolls", corner + Vector2(10, 40), 26, INK)
		_write("Map sellers in the villages have them for %d gold." % Captain.SCROLL_PRICE, corner + Vector2(10, 72), 17, INK)
		_write("Each one marks a buried treasure.", corner + Vector2(10, 98), 17, INK)
	_write(_night, Vector2(CHART.position.x + 2.0, PAGE.y - 9), 14, Color(INK, 0.75))
	_write("M to close", Vector2(PAGE.x - 108, PAGE.y - 9), 14, Color(INK, 0.6))


## One scroll: a map of its island with a red X.
func _draw_scroll(scroll: Scroll, card: Rect2) -> void:
	var island := _world.island_named(scroll.island)
	_marks.draw_rect(card, Color(INK, 0.55), false, 1.5)
	var little := _card_map(card)
	var middle := little.get_center()
	var to_card := little.size.x / island.chart_width()
	var tight := card.size.y / CARD.size.y
	for sight in island.get_children():
		if sight is Sight and sight.on_maps:
			_marks.draw_circle(middle + _flat(sight.global_position - island.position) * to_card, 5.0, INK, false, 2.0, true)
	_draw_cross(middle + _flat(island.to_global(scroll.spot) - island.position) * to_card, 8.0, 4.0)

	var text := Vector2(little.end.x + 18.0, card.position.y + 44.0 * tight)
	var threat := Threat.of(scroll.level)
	if tight < SMALL:
		_draw_small_scroll(scroll, card, Vector2(text.x, card.position.y + 25.0))
		return
	_write(scroll.island, text, 25, INK)
	Skulls.draw_row(_marks, text + Vector2(0, 98 * tight), 25.0, scroll.level, RED if scroll.level > Captain.EASY else INK, PAPER)
	_write(threat.title, text + Vector2(142, 98 * tight + 7.0), 17, INK)
	var to := island.position - _you
	var away := _flat(to).length()
	if away < island.chart_width() * 0.5:
		_draw_arrow(middle - _flat(to) * to_card, 9.0, _your_bearing)
		_write("You're here. Find the red X", text + Vector2(0, 34 * tight), 17, INK)
		_write("in the ground and hold E to dig.", text + Vector2(0, 58 * tight), 17, INK)
	else:
		_write("%d m to the %s" % [roundi(away / 10.0) * 10, _direction(to)], text + Vector2(0, 34 * tight), 17, INK)
		_write("Worth %d to %d gold" % [threat.gold_min, threat.gold_max], text + Vector2(0, 58 * tight), 17, INK)


## There are so many cards that there's only room for three short lines.
func _draw_small_scroll(scroll: Scroll, card: Rect2, text: Vector2) -> void:
	var threat := Threat.of(scroll.level)
	var to := _world.island_named(scroll.island).position - _you
	_write(scroll.island, text, 20, INK)
	_write("%d m to the %s, %d to %d gold" % [roundi(_flat(to).length() / 10.0) * 10, _direction(to), threat.gold_min, threat.gold_max], text + Vector2(0, 22), 15, INK)
	Skulls.draw_row(_marks, text + Vector2(0, card.end.y - text.y - 15.0), 19.0, scroll.level, RED if scroll.level > Captain.EASY else INK, PAPER)
	_write(threat.title, text + Vector2(112, card.end.y - text.y - 9.0), 15, INK)


## The scroll that opens a dungeon, or what you've heard about it.
func _draw_dungeon_scroll(delve: Delve, card: Rect2) -> void:
	var scroll := _captain.scroll_to(delve)
	var ink := delve.ink
	var island := _world.island_named(delve.island)
	var little := _card_map(card)
	var middle := little.get_center()
	var to_card := little.size.x / island.chart_width()
	var tight := card.size.y / CARD.size.y
	var text := Vector2(little.end.x + 18.0, card.position.y + 40.0 * tight)
	var wide := card.end.x - text.x - 12.0
	if not scroll:
		_marks.draw_rect(card, Color(ink, 0.5), false, 1.5)
		_write_middle("?", middle + Vector2(0, 26.0 * lerpf(0.6, 1.0, tight)), roundi(72.0 * lerpf(0.4, 1.0, tight)), Color(ink, 0.75))
		if tight < SMALL:
			text.y = card.position.y + 24.0
			_write(delve.scroll_title, text, 19, Color(ink, 0.8))
			_write_lines(delve.rumour, text + Vector2(0, 19), wide, 14)
			return
		_write(delve.scroll_title, text, _size_for(delve.scroll_title, wide, 25), Color(ink, 0.8))
		_write_lines(delve.rumour, text + Vector2(0, 32 * tight), wide, 17)
		return
	_marks.draw_rect(card.grow(-1.0), Color(ink, 0.12))
	_marks.draw_rect(card, ink, false, 3.0)
	_marks.draw_rect(card.grow(-5.0), Color(ink, 0.6), false, 1.0)
	for sight in island.get_children():
		if sight is WayIn and sight.delve == delve:
			var trail := PackedVector2Array()
			for point: Vector3 in sight.trail():
				trail.append(middle + _flat(island.to_global(point) - island.position) * to_card)
			for i in range(0, trail.size() - 1, 2):
				_marks.draw_line(trail[i], trail[i + 1], ink, 2.0, true)
			_draw_door(delve, middle + _flat(sight.global_position - island.position) * to_card, 9.0 * lerpf(0.7, 1.0, tight), ink)
	if tight < SMALL:
		text.y = card.position.y + 27.0
		_write(delve.scroll_title, text, 19, ink)
		_write(Dungeon.omen_of(scroll.number, delve.realm).title, text + Vector2(0, 23), 16, RED)
		_write("%s, %d m %s" % [island.display_name, roundi(_flat(island.position - _you).length() / 10.0) * 10, _direction(island.position - _you)], text + Vector2(0, 43), 15, INK)
		return
	_write(delve.scroll_title, text, _size_for(delve.scroll_title, wide, 27), ink)
	var omen := Dungeon.omen_of(scroll.number, delve.realm)
	var to := island.position - _you
	var away := _flat(to).length()
	var y := 32.0 * tight
	if away < island.chart_width() * 0.5:
		_draw_arrow(middle - _flat(to) * to_card, 9.0, _your_bearing)
		y += _write_lines(delve.note, text + Vector2(0, y), wide, 17)
	else:
		_write("%s, %d m %s" % [island.display_name, roundi(away / 10.0) * 10, _direction(to)], text + Vector2(0, y), 17, INK)
		y += 23.0
	y += 13.0 * tight
	_write(omen.title, text + Vector2(0, y), 19, RED)
	_write_lines(omen.note, text + Vector2(0, y + 23.0), wide, 16)


func _draw_door(delve: Delve, at: Vector2, reach: float, color: Color) -> void:
	if delve.realm == Delve.Realm.SEA:
		_draw_trident(at, reach, color)
	else:
		_draw_wheel(at, reach, color)


## The king's trident, over the hole in the reef.
func _draw_trident(at: Vector2, reach: float, color: Color) -> void:
	_marks.draw_circle(at, reach * 1.25, PAPER, true, -1.0, true)
	_marks.draw_circle(at, reach * 1.25, color, false, 1.6, true)
	_marks.draw_line(at + Vector2(0, reach), at - Vector2(0, reach), color, 2.0, true)
	for side: float in [-1.0, 1.0]:
		_marks.draw_polyline(PackedVector2Array([at, at + Vector2(side * reach * 0.34, -reach * 0.06), at + Vector2(side * reach * 0.5, -reach * 0.3), at + Vector2(side * reach * 0.48, -reach * 0.86)]), color, 1.8, true)


## The iron door, seen from the front.
func _draw_wheel(at: Vector2, reach: float, color: Color) -> void:
	_marks.draw_circle(at, reach, PAPER, true, -1.0, true)
	_marks.draw_circle(at, reach, color, false, 2.2, true)
	for i in 4:
		var out := Vector2.from_angle(PI * i / 4.0) * reach
		_marks.draw_line(at - out, at + out, color, 1.4, true)
	_marks.draw_circle(at, reach * 0.36, color, true, -1.0, true)


## The way she goes round the mountain, as people tell it.
func _draw_burning_ship(gate: WayIn) -> void:
	var middle := _on_chart(gate.island.position)
	var reach := (gate.island.radius * 1.35 + 60.0) * CHART.size.x / (World.EDGE * 2.0)
	for i in 28:
		_marks.draw_arc(middle, reach, TAU * i / 28.0, TAU * (i + 0.5) / 28.0, 5, Color(EMBER, 0.7), 1.6, true)
	var at := middle + Vector2.from_angle(-0.7) * reach
	_marks.draw_circle(at, 13.0, PAPER, true, -1.0, true)
	_marks.draw_colored_polygon([at + Vector2(-9, 3), at + Vector2(9, 3), at + Vector2(6, 9), at + Vector2(-6, 9)], INK)
	for flame: Array in [[-5.0, 7.0], [0.5, 12.0], [5.5, 6.0]]:
		var foot := at + Vector2(flame[0], 3.0)
		_marks.draw_colored_polygon([foot + Vector2(-3, 0), foot + Vector2(-2.2, -flame[1] * 0.45), foot + Vector2(0.6, -flame[1]), foot + Vector2(2.4, -flame[1] * 0.4), foot + Vector2(3, 0)], EMBER)


func _direction(to: Vector3) -> String:
	const NAMES: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return NAMES[posmod(roundi(atan2(to.x, -to.z) / (TAU / 8.0)), 8)]


func _flat(vector: Vector3) -> Vector2:
	return Vector2(vector.x, vector.z)


func _on_chart(point: Vector3) -> Vector2:
	var spot := _flat(point) / World.EDGE * CHART.size * 0.5
	return (CHART.get_center() + spot).clamp(CHART.position + Vector2(8, 8), CHART.end - Vector2(8, 8))


func _draw_boat(at: Vector2) -> void:
	_marks.draw_colored_polygon([at + Vector2(0, -9), at + Vector2(7, 0), at + Vector2(0, 0)], INK)
	_marks.draw_colored_polygon([at + Vector2(-8, 2), at + Vector2(8, 2), at + Vector2(5, 7), at + Vector2(-5, 7)], INK)
