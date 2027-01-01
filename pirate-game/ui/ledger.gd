class_name Ledger
extends PaperScreen
## What the dead have written down about the ships they've built.

const LEFT := 48.0

var _knows_last := false # there's a new line about the Kittiwake


func open(knows_last := false) -> void:
	_knows_last = knows_last
	_unfold()


func _draw_marks() -> void:
	var right := _page.size.x - LEFT
	_write_middle(Tale.line("ledger.title"), Vector2(_page.size.x * 0.5, 64), 30)
	_rule(84.0)
	var y := 114.0
	for line in Tale.lines("ledger.ships"):
		var ship := line.split(" | ")
		if ship.size() < 3:
			continue
		_write(ship[0], Vector2(LEFT, y), 18, Color(INK, 0.75))
		_write(ship[1], Vector2(LEFT + 44.0, y), 18)
		_write(ship[2], Vector2(LEFT + 116.0, y), 16, Color(INK, 0.85))
		y += 29.0
	_rule(y - 8.0)
	y += 26.0
	_write("13", Vector2(LEFT, y), 22, RED)
	_write(Tale.line("ledger.13.title"), Vector2(LEFT + 44.0, y), 22, RED)
	y += 32.0
	for text in Tale.lines("ledger.13"):
		y += _write_lines(text, Vector2(LEFT + 44.0, y), right - LEFT - 44.0, 18) + 11.0
	_rule(y - 6.0)
	_write("14", Vector2(LEFT, y + 28.0), 18, Color(INK, 0.75))
	_write_lines(Tale.line("ledger.14") if _knows_last else Tale.line("ledger.14.before"), Vector2(LEFT + 44.0, y + 28.0), right - LEFT - 44.0, 16, RED if _knows_last else Color(INK, 0.85))
	_write_middle("E to close", Vector2(_page.size.x * 0.5, _page.size.y - 14.0), 14, Color(INK, 0.6))


func _rule(y: float) -> void:
	_marks.draw_line(Vector2(LEFT, y), Vector2(_page.size.x - LEFT, y), Color(INK, 0.5), 1.5, true)
