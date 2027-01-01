class_name TripPanel
extends Control
## What you've found on this trip underground, in the corner, and the powers you've picked up.

const GOLD := Color("ffcc54")
const PAPER := Color("f7edd6")
const EDGE := Color(0.045, 0.105, 0.135, 0.85)
const LEFT := 28.0
const TOP := 96.0

var _dungeon: Dungeon
var _shown := 0.0 # the gold on the screen, on its way to the real number
var _pop := 0.0 # just after you've found something


func show_trip(dungeon: Dungeon) -> void:
	visible = dungeon != null
	if dungeon and dungeon != _dungeon:
		dungeon.found.connect(func() -> void: _pop = 1.0)
	if dungeon:
		_dungeon = dungeon


func _process(delta: float) -> void:
	if not visible:
		_shown = 0.0
		return
	_pop = move_toward(_pop, 0.0, delta * 2.5)
	_shown = move_toward(_shown, _dungeon.haul.gold, maxf(absf(_dungeon.haul.gold - _shown) * 6.0, 30.0) * delta)
	queue_redraw()


func _draw() -> void:
	if not _dungeon:
		return
	var font := get_theme_font("font", "Label")
	var right := size.x - 28.0
	_write(font, "+%d gold" % roundi(_shown), Vector2(right, 46.0), 28 + int(_pop * 5.0), GOLD, true)
	var y := 48.0
	var haul := _dungeon.haul
	if _dungeon.has_key:
		y += 24.0
		_write(font, "Vault key", Vector2(right, y), 18, PAPER, true)
	if not haul.sent.is_empty():
		y += 24.0
		_write(font, "%d sent up" % haul.sent.size(), Vector2(right, y), 18, PAPER, true)
	var counts := Haul.count(haul.goods)
	if not counts.is_empty() or not haul.gear.is_empty() or not haul.stuff.is_empty():
		y += 28.0
		_write(font, "yours once you're out", Vector2(right, y), 15, Color(PAPER, 0.75), true)
	for good in counts:
		y += 24.0
		_write(font, Haul.name_of(good, counts[good]), Vector2(right, y), 18, PAPER, true)
	for gear in haul.gear:
		y += 24.0
		_write(font, gear.title, Vector2(right, y), 18, PAPER, true)
	var plain := {} as Dictionary[Stuff, int] # on one line, so it doesn't fill the screen
	for stuff in haul.stuff:
		if stuff in Smithing.COMMON:
			plain[stuff] = haul.stuff[stuff]
		else:
			y += 24.0
			_write(font, stuff.count(haul.stuff[stuff]), Vector2(right, y), 18, stuff.color.lightened(0.35), true)
	if not plain.is_empty():
		y += 24.0
		_write(font, Smithing.describe(plain), Vector2(right, y), 16, PAPER, true)
	y = TOP
	for brand in _dungeon.brands:
		draw_circle(Vector2(LEFT + 7.0, y - 6.0), 7.0, EDGE, true, -1.0, true)
		draw_circle(Vector2(LEFT + 7.0, y - 6.0), 5.0, brand.color.lightened(0.15), true, -1.0, true)
		var text := brand.title
		if brand.changes.has(&"ward"):
			text += " (%d)" % _dungeon.powers.wards_left
		elif brand.changes.has(&"second_wind") and _dungeon.powers.second_wind <= 0.0:
			text += " (used)"
		_write(font, text, Vector2(LEFT + 22.0, y), 18, brand.color.lightened(0.4), false)
		y += 26.0


## Words with a dark edge, so you can read them on anything.
func _write(font: Font, text: String, where: Vector2, letters: int, color: Color, from_right: bool) -> void:
	if from_right:
		where.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, letters).x
	draw_string_outline(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, letters, 7, Color(EDGE, EDGE.a * color.a))
	draw_string(font, where, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, letters, color)
