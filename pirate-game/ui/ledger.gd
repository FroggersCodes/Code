class_name Ledger
extends PaperScreen
## What the dead have written down about the ships they've built.

const LEFT := 48.0
const SHIPS: Array[Array] = [
	["9", "Sloop", "Sunk off Saltwick. Raised her. Sunk again."],
	["10", "Sloop", "Lost. Crew walked home along the bottom."],
	["11", "Brig", "Guards Skull Rock. Nobody's been back to complain."],
	["12", "Sloop", "Out east. Leaks. They don't mind."],
]


func open() -> void:
	_unfold()


func _draw_marks() -> void:
	var right := _page.size.x - LEFT
	_write_middle("The shipwright's ledger", Vector2(_page.size.x * 0.5, 64), 30)
	_rule(84.0)
	var y := 114.0
	for ship in SHIPS:
		_write(ship[0], Vector2(LEFT, y), 18, Color(INK, 0.75))
		_write(ship[1], Vector2(LEFT + 44.0, y), 18)
		_write(ship[2], Vector2(LEFT + 116.0, y), 16, Color(INK, 0.85))
		y += 29.0
	_rule(y - 8.0)
	y += 26.0
	_write("13", Vector2(LEFT, y), 22, RED)
	_write("Brig. The Everburning.", Vector2(LEFT + 44.0, y), 22, RED)
	y += 32.0
	for text: String in [
		"Caught fire on the slipway and won't go out. Won't burn down either.",
		"The sun doesn't agree with her. She comes up at midnight, sails round the mountain till it gets light, then goes back under.",
		"Gave her the Ember Scroll to look after. The iron door won't open without it, and nobody will ever get it off her.",
	]:
		y += _write_lines(text, Vector2(LEFT + 44.0, y), right - LEFT - 44.0, 18) + 11.0
	_rule(y - 6.0)
	_write("14", Vector2(LEFT, y + 28.0), 18, Color(INK, 0.75))
	_write("Not finished. Need more ribs.", Vector2(LEFT + 44.0, y + 28.0), 16, Color(INK, 0.85))
	_write_middle("E to close", Vector2(_page.size.x * 0.5, _page.size.y - 14.0), 14, Color(INK, 0.6))


func _rule(y: float) -> void:
	_marks.draw_line(Vector2(LEFT, y), Vector2(_page.size.x - LEFT, y), Color(INK, 0.5), 1.5, true)
