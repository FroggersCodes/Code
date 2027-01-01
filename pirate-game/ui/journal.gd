class_name Journal
extends PaperScreen
## Captain Bell's log. The first page is a list of what there is to do, and you can pick what goes on your compass. After
## that it's her own pages, and stubs where the ones you haven't found yet were torn out. The last two are her drawing of
## the five totems, and the first page that you write in it yourself. A and D turn the pages.

signal tracked(job: int)
signal turned

const MARGIN := 62.0
const TOP := 78.0
const LAST_SPREAD := 5 # two pages at a time: the list and page 1, then 2 and 3, and so on

var spread := 0

var _quests: Quests
var _captain: Captain
var _rows: Array[Rect2] = []
var _jobs: Array[Quests.Job] = []
var _hand: FontVariation # her handwriting
var _is_intro := false


func _ready() -> void:
	super()
	_hand = FontVariation.new()
	_hand.base_font = get_theme_default_font()
	_hand.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.24, 1.0), Vector2.ZERO)
	_hand.spacing_glyph = 0


## Opens it where a page is, or at the list if it's 0.
func open(captain: Captain, quests: Quests, at_page := 0) -> void:
	_captain = captain
	_quests = quests
	_is_intro = false
	@warning_ignore("integer_division")
	spread = clampi(at_page / 2, 0, LAST_SPREAD)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_unfold()
	_page.queue_redraw()


## The very first time, it tells you who you are.
func introduce(captain: Captain, quests: Quests) -> void:
	open(captain, quests)
	_is_intro = true
	_marks.queue_redraw()


func close() -> void:
	if _is_intro: # then the first page
		_is_intro = false
		_marks.queue_redraw()
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	super()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("journal"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("move_right") or _is_wheel(event, MOUSE_BUTTON_WHEEL_DOWN):
		_turn(1)
	elif event.is_action_pressed("move_left") or _is_wheel(event, MOUSE_BUTTON_WHEEL_UP):
		_turn(-1)
	elif event.is_action_pressed("move_back"):
		_pick_next(1)
	elif event.is_action_pressed("move_forward"):
		_pick_next(-1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_click(_page.get_local_mouse_position())
	else:
		super(event)


func _is_wheel(event: InputEvent, button: MouseButton) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == button


func _turn(way: int) -> void:
	if _is_intro:
		close()
		return
	var to := clampi(spread + way, 0, LAST_SPREAD)
	if to != spread:
		spread = to
		turned.emit()
		_marks.queue_redraw()


func _pick_next(way: int) -> void:
	if spread > 0 or _jobs.is_empty() or _is_intro:
		return
	var now := _jobs.find(_quests.tracked() as Quests.Job)
	_pick(_jobs[wrapi(now + way, 0, _jobs.size())])


func _pick(job: Quests.Job) -> void:
	tracked.emit(job)
	_marks.queue_redraw()


func _click(at: Vector2) -> void:
	if _is_intro:
		close()
		return
	if spread == 0:
		for i in _rows.size():
			if _rows[i].has_point(at):
				_pick(_jobs[i])
				return
	if at.x > _page.size.x - MARGIN * 1.6:
		_turn(1)
	elif at.x < MARGIN * 1.6:
		_turn(-1)


# --- Drawing --------------------------------------------------------------------------

func _draw_marks() -> void:
	if not _captain:
		return
	var half := _page.size.x * 0.5
	if _is_intro:
		_draw_intro()
		return
	for i in 7: # the shadow in the fold
		_marks.draw_line(Vector2(half + (i - 3) * 5.0, 14.0), Vector2(half + (i - 3) * 5.0, _page.size.y - 14.0), Color(0.25, 0.16, 0.06, 0.13 - 0.03 * absf(i - 3)), 5.0)
	for side in 2:
		var number := spread * 2 + side
		var corner := Vector2(half * side, 0.0)
		if number == 0:
			_draw_list(corner, half)
		elif number <= 2 or _quests.has_page(number):
			_draw_entry(number, corner, half)
		elif number == Quests.FIVE:
			_draw_the_five(corner, half)
		elif number == Quests.YOURS:
			_draw_yours(corner, half)
		else:
			_draw_stub(number, corner, half)
	if spread > 0:
		_draw_arrow(Vector2(24.0, _page.size.y * 0.5), 10.0, -90.0)
	if spread < LAST_SPREAD:
		_draw_arrow(Vector2(_page.size.x - 24.0, _page.size.y * 0.5), 10.0, 90.0)
	_write_middle("A and D turn the pages, J closes the log", Vector2(half, _page.size.y - 16.0), 14, Color(INK, 0.6))


func _draw_intro() -> void:
	var middle := _page.size.x * 0.5
	_write_middle(Tale.line("intro.title"), Vector2(middle, 150.0), 46)
	_marks.draw_line(Vector2(middle - 150.0, 176.0), Vector2(middle + 150.0, 176.0), Color(INK, 0.5), 2.0, true)
	_paragraphs(Tale.page("intro"), Vector2(middle - 330.0, 236.0), 660.0, 24, get_theme_default_font())
	_write_middle("E to open the log", Vector2(middle, _page.size.y - 40.0), 18, Color(INK, 0.7))


func _draw_list(corner: Vector2, wide: float) -> void:
	_rows.clear()
	_jobs = _quests.open_jobs()
	var left := corner.x + MARGIN
	var room := wide - MARGIN * 1.7
	_write(Tale.line("journal.title"), Vector2(left, TOP), _size_for(Tale.line("journal.title"), room, 30))
	_marks.draw_line(Vector2(left, TOP + 14.0), Vector2(left + room, TOP + 14.0), Color(INK, 0.5), 1.5, true)
	var y := TOP + 48.0
	if _jobs.is_empty():
		_write_lines(Tale.line("journal.waiting" if _captain.totems.size() >= Totems.ALL.size() else "journal.nothing"), Vector2(left, y), room, 20)
		return
	_write(Tale.line("journal.quests"), Vector2(left, y), 20, Color(INK, 0.7))
	y += 36.0
	for job in _jobs:
		var is_yours := job == _quests.tracked()
		var start := y - 20.0
		_marks.draw_circle(Vector2(left + 8.0, y - 7.0), 7.0, INK, false, 1.5, true)
		if is_yours:
			_draw_cross(Vector2(left + 8.0, y - 7.0), 6.0, 2.5)
		_write(_quests.title(job), Vector2(left + 28.0, y), 20, RED if is_yours else INK)
		y += 22.0
		y += _write_lines(_quests.words(job), Vector2(left + 28.0, y), room - 28.0, 15, Color(INK, 0.85)) + 16.0
		_rows.append(Rect2(left, start, room, y - start - 10.0))
	_write(Tale.line("journal.help"), Vector2(left, _page.size.y - 52.0), 14, Color(INK, 0.6))


func _draw_entry(number: int, corner: Vector2, wide: float) -> void:
	var key := "page.%d" % number
	var y := _draw_words(key, corner, wide, _page.size.y - TOP - 190.0)
	JournalSketch.draw(_marks, number, Vector2(corner.x + wide * 0.5, minf(y + 70.0, _page.size.y - 105.0)))
	_write_middle(str(number), Vector2(corner.x + wide * 0.5, _page.size.y - 38.0), 15, Color(INK, 0.55))


## A title and some paragraphs, small enough to fit in `tall`. Returns where the next line would go.
func _draw_words(key: String, corner: Vector2, wide: float, tall: float) -> float:
	var left := corner.x + MARGIN
	var room := wide - MARGIN * 1.75
	var heading := Tale.line(key + ".title")
	var size := 27
	while size > 12 and _hand.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		size -= 1
	_marks.draw_string(_hand, Vector2(left, TOP), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, size, RED.darkened(0.25))
	var text := Tale.page(key)
	size = 21
	while size > 12 and _height_of(text, room, size) > tall:
		size -= 1
	return _paragraphs(text, Vector2(left, TOP + 42.0), room, size, _hand)


func _height_of(text: String, room: float, size: int) -> float:
	var high := 0.0
	for part in text.split("\n\n", false):
		high += _hand.get_multiline_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, room, size).y + size * 0.7
	return high


## Returns where the next line would go.
func _paragraphs(text: String, at: Vector2, room: float, size: int, font: Font) -> float:
	for part in text.split("\n\n", false):
		_marks.draw_multiline_string(font, at, part, HORIZONTAL_ALIGNMENT_LEFT, room, size, -1, INK)
		at.y += font.get_multiline_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, room, size).y + size * 0.7
	return at.y


## What's left of a page after somebody's torn it out.
func _draw_stub(number: int, corner: Vector2, wide: float) -> void:
	var is_right := corner.x > 0.0
	var fold := corner.x if is_right else corner.x + wide
	var out := 1.0 if is_right else -1.0
	var random := RandomNumberGenerator.new()
	random.seed = number
	var edge := PackedVector2Array([Vector2(fold, 18.0)])
	var y := 18.0
	while y < _page.size.y - 18.0:
		edge.append(Vector2(fold + out * random.randf_range(20.0, 46.0), y))
		y += random.randf_range(9.0, 24.0)
	edge.append(Vector2(fold, _page.size.y - 18.0))
	# The page under it is a little darker, because nobody was ever meant to see it.
	_marks.draw_rect(Rect2(corner + Vector2(16.0 if not is_right else 0.0, 16.0), Vector2(wide - 16.0, _page.size.y - 32.0)), Color(0.35, 0.22, 0.08, 0.16))
	_marks.draw_colored_polygon(edge, PAPER.darkened(0.03))
	_marks.draw_polyline(edge, Color("a98a54"), 2.0, true)
	_write_middle(Tale.line("page.missing"), Vector2(corner.x + wide * 0.5 + out * 14.0, _page.size.y * 0.5), 22, Color(INK, 0.35))


## All five totems, side by side. A face is inked in when you've beaten whoever it belongs to, and the whole thing is once
## it's on your ship. Nobody knows what the last three look like.
func _draw_the_five(corner: Vector2, wide: float) -> void:
	var left := corner.x + MARGIN
	var room := wide - MARGIN * 1.75
	_draw_words("page.%d" % Quests.FIVE, corner, wide, 110.0)
	var foot := _page.size.y * 0.66
	JournalSketch.rail(_marks, Vector2(left, foot), room)
	for i in Totems.PLACES:
		var middle := Vector2(left + room * (i + 0.5) / Totems.PLACES, foot)
		if i >= Totems.ALL.size():
			JournalSketch.shadow(_marks, middle)
			_write_middle("?", middle + Vector2(0.0, -56.0), 30, Color(INK, 0.4))
			continue
		var delve := _delve_with(Totems.ALL[i])
		var is_set := Totems.ALL[i] in _captain.totems
		var seen := _captain.count_beaten(delve)
		if seen == 0 and not is_set:
			JournalSketch.shadow(_marks, middle)
			_write_middle("?", middle + Vector2(0.0, -56.0), 30, Color(INK, 0.4))
		else:
			var awake := []
			for level in Totems.FACES:
				awake.append(is_set or range(Totems.FACES).any(func(boss: int) -> bool: return TotemMaker.level_of(delve.totem.look, boss) == level and _captain.has_beaten(delve, boss)))
			JournalSketch.totem(_marks, middle, awake, is_set, i)
	var y := foot + 52.0
	for i in Totems.ALL.size():
		var delve := _delve_with(Totems.ALL[i])
		if _captain.count_beaten(delve) == 0 and delve.totem not in _captain.totems:
			continue
		_write(delve.totem.display_name, Vector2(left, y), 18, RED if delve.totem in _captain.totems else INK)
		var names := PackedStringArray()
		for boss in Totems.FACES:
			if delve.totem not in _captain.totems:
				names.append(delve.keepers[boss].trim_prefix("the ") if _captain.has_beaten(delve, boss) else "?")
		_write("on your ship" if names.is_empty() else ", ".join(names), Vector2(left + 150.0, y), 15, Color(INK, 0.8))
		y += 28.0
	_write_middle(str(Quests.FIVE), Vector2(corner.x + wide * 0.5, _page.size.y - 38.0), 15, Color(INK, 0.55))


func _delve_with(totem: Good) -> Delve:
	return Quests.CINDER if totem == Quests.CINDER.totem else Quests.DROWNED


## Nobody's written anything here until you do.
func _draw_yours(corner: Vector2, wide: float) -> void:
	if _captain.totems.is_empty():
		_write_middle(Tale.line("page.empty"), Vector2(corner.x + wide * 0.5, _page.size.y * 0.5), 22, Color(INK, 0.35))
		return
	_draw_words("page.%d.%s" % [Quests.YOURS, "one" if _captain.totems.size() == 1 else "two"], corner, wide, _page.size.y - TOP - 120.0)
	_write_middle(str(Quests.YOURS), Vector2(corner.x + wide * 0.5, _page.size.y - 38.0), 15, Color(INK, 0.55))
