class_name MapScreen
extends PaperScreen
## Your sea chart, with the scrolls you're carrying next to it.

const PAGE := Vector2(1180, 660)
const CHART := Rect2(28, 28, 604, 604)
const CARD := Rect2(660, 28, 492, 192)
const CARD_MAP := Rect2(8, 6, 180, 180) # where the little map sits on a card

var _world: World
var _captain: Captain
var _you := Vector3.ZERO
var _your_bearing := 0.0 # degrees clockwise from north
var _your_ship := Vector3.ZERO
var _aboard := false

@onready var _land: ColorRect = %Land # the big chart


func _ready() -> void:
	super()
	for i in Captain.MAX_SCROLLS: # one little map for each scroll
		var land: ColorRect = _land.duplicate()
		land.material = _land.material.duplicate()
		land.name = "ScrollLand%d" % i
		_page.add_child(land)
		_page.move_child(land, 1 + i)


func open(world: World, captain: Captain, you: Vector3, bearing: float, ship: Vector3, aboard: bool) -> void:
	_world = world
	_captain = captain
	_you = you
	_your_bearing = bearing
	_your_ship = ship
	_aboard = aboard
	_show_land(_land, CHART, Vector3.ZERO, World.EDGE * 2.0)
	for i in Captain.MAX_SCROLLS:
		var land: ColorRect = _page.get_node("ScrollLand%d" % i)
		land.visible = i < captain.scrolls.size()
		if land.visible:
			var island := world.island_named(captain.scrolls[i].island)
			_show_land(land, Rect2(_card(i).position + CARD_MAP.position, CARD_MAP.size), island.position, island.chart_width())
	_unfold()


func _show_land(land: ColorRect, where: Rect2, center: Vector3, width: float) -> void:
	land.position = where.position
	land.size = where.size
	var ink: ShaderMaterial = land.material
	ink.set_shader_parameter("seabed", _world.seabed)
	ink.set_shader_parameter("seabed_size", World.SIZE)
	ink.set_shader_parameter("center", Vector2(center.x, center.z))
	ink.set_shader_parameter("width", width)


func _card(i: int) -> Rect2:
	return Rect2(CARD.position + Vector2(0, i * (CARD.size.y + 14)), CARD.size)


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

	for scroll in _captain.scrolls:
		_draw_cross(_on_chart(_world.island_named(scroll.island).to_global(scroll.spot)), 6.0, 3.0)
	if not _aboard:
		_draw_boat(_on_chart(_your_ship))
	_draw_arrow(_on_chart(_you), 11.0, _your_bearing)

	for i in _captain.scrolls.size():
		_draw_scroll(_captain.scrolls[i], _card(i))
	if _captain.scrolls.is_empty():
		_write("No scrolls yet", CARD.position + Vector2(10, 40), 26, INK)
		_write("Map sellers in the villages have them for %d gold." % Captain.SCROLL_PRICE, CARD.position + Vector2(10, 72), 17, INK)
		_write("Each one marks a buried treasure.", CARD.position + Vector2(10, 98), 17, INK)
	_write("M to close", Vector2(PAGE.x - 108, PAGE.y - 9), 14, Color(INK, 0.6))


## One scroll: a map of its island with a red X.
func _draw_scroll(scroll: Scroll, card: Rect2) -> void:
	var island := _world.island_named(scroll.island)
	_marks.draw_rect(card, Color(INK, 0.55), false, 1.5)
	var middle := card.position + CARD_MAP.get_center()
	var to_card := CARD_MAP.size.x / island.chart_width()
	for sight in island.get_children():
		if sight is Sight and sight.on_maps:
			_marks.draw_circle(middle + _flat(sight.global_position - island.position) * to_card, 5.0, INK, false, 2.0, true)
	_draw_cross(middle + _flat(island.to_global(scroll.spot) - island.position) * to_card, 8.0, 4.0)

	var text := card.position + Vector2(206, 44)
	var threat := Threat.of(scroll.level)
	_write(scroll.island, text, 25, INK)
	Skulls.draw_row(_marks, text + Vector2(0, 98), 25.0, scroll.level, RED if scroll.level > Captain.EASY else INK, PAPER)
	_write(threat.title, text + Vector2(142, 105), 17, INK)
	var to := island.position - _you
	var away := _flat(to).length()
	if away < island.chart_width() * 0.5:
		_draw_arrow(middle - _flat(to) * to_card, 9.0, _your_bearing)
		_write("You're here. Find the red X", text + Vector2(0, 34), 17, INK)
		_write("in the ground and hold E to dig.", text + Vector2(0, 58), 17, INK)
	else:
		_write("%d m to the %s" % [roundi(away / 10.0) * 10, _direction(to)], text + Vector2(0, 34), 17, INK)
		_write("Worth %d to %d gold" % [threat.gold_min, threat.gold_max], text + Vector2(0, 58), 17, INK)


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
