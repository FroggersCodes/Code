class_name TripReport
extends PaperScreen
## What you carried out of the mountain, and how the trip went.

const LEFT := 48.0
const LINE := 27.0

var _haul: Haul
var _sold := 0
var _footnote := ""


## `sold` is what you got for things that wouldn't fit in your hold.
func open(haul: Haul, sold: int, footnote := "") -> void:
	_haul = haul
	_sold = sold
	_footnote = footnote
	_unfold()


func _draw_marks() -> void:
	if not _haul:
		return
	var right := _page.size.x - LEFT
	var middle := _page.size.x * 0.5
	_write_middle("%s is beaten!" % _haul.beaten if _haul.beaten != "" else "Out with your life", Vector2(middle, 66), 32, RED if _haul.beaten != "" else INK)
	_marks.draw_line(Vector2(LEFT, 88), Vector2(right, 88), Color(INK, 0.5), 1.5, true)
	var y := 122.0
	for line: Array in [["Time down there", "%d:%02d" % [int(_haul.seconds) / 60, int(_haul.seconds) % 60]], ["Rooms found", "%d of %d" % [_haul.rooms, _haul.rooms_in_all]], ["Skeletons broken", str(_haul.broken)]]:
		_write(line[0], Vector2(LEFT, y), 18, Color(INK, 0.85))
		_write_right(line[1], Vector2(right, y), 18)
		y += LINE
	y += 4.0
	_marks.draw_line(Vector2(LEFT, y - 12.0), Vector2(right, y - 12.0), Color(INK, 0.5), 1.5, true)
	y += 16.0
	_write("Gold", Vector2(LEFT, y), 21)
	_write_right(str(_haul.gold), Vector2(right, y), 21)
	y += LINE
	var counts := _haul.count_goods()
	for good in counts:
		_write(good.display_name if counts[good] == 1 else "%d x %s" % [counts[good], good.display_name], Vector2(LEFT, y), 18)
		_write_right("worth about %d" % (good.value * counts[good]), Vector2(right, y), 16, Color(INK, 0.7))
		y += LINE
	if _sold > 0:
		_write("Sold what wouldn't fit in your hold", Vector2(LEFT, y), 16, Color(INK, 0.85))
		_write_right("+%d gold" % _sold, Vector2(right, y), 16)
		y += LINE
	for gear in _haul.gear:
		y += 6.0
		_write(gear.title, Vector2(LEFT, y), 22, RED)
		y += 22.0
		y += _write_lines(gear.note, Vector2(LEFT, y), right - LEFT, 16) + 8.0
	_write_middle(_footnote, Vector2(middle, _page.size.y - 48.0), 16, Color(INK, 0.85))
	_write_middle("E to close", Vector2(middle, _page.size.y - 14.0), 14, Color(INK, 0.6))
