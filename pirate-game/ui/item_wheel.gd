class_name ItemWheel
extends Control
## The ring you choose things from. Hold Q, push the mouse towards something and let go. A quick
## tap of Q swaps back to the last thing you held. The number keys and mouse wheel work too.

signal picked(gear: Gear) # null means empty hands
signal swapped
signal moved # on to the next thing

const OUTER := 216.0
const INNER := 96.0
const ICON := 94.0
const SLOW := 0.25 # how fast time goes while it's open
const TAP := 0.2 # seconds
const DARK := Color(0.045, 0.105, 0.135)
const PAPER := Color("f7edd6")
const GOLD := Color("ffcc54")
const HAND := preload("res://textures/items/hand.webp")

## False while you can't use it, like in a shop.
var allowed := false:
	set(value):
		allowed = value
		if not allowed:
			_put_down()

var _all: Array[Gear] = []
var _things: Array[Gear] = [] # the ones on the wheel
var _captain: Captain
var _push := Vector2.ZERO # which way you've moved the mouse
var _choice := -1 # nothing until you move it
var _open_for := 0.0


func set_up(things: Array[Gear], captain: Captain) -> void:
	_all = things
	_captain = captain
	hide()


func _choose_things() -> void:
	_things = _all.filter(func(gear: Gear) -> bool: return not gear.is_secret or gear in _captain.gear)


func _process(delta: float) -> void:
	if not visible:
		if allowed and Input.is_action_just_pressed("items"):
			_choose_things()
			_push = Vector2.ZERO
			_choice = -1
			_open_for = 0.0
			show()
		return
	_open_for += delta / Engine.time_scale
	Engine.time_scale = lerpf(1.0, SLOW, smoothstep(0.08, TAP, _open_for)) if not Party.together else 1.0
	queue_redraw()
	if not Input.is_action_pressed("items"):
		_let_go()


func _let_go() -> void:
	var choice := _choice
	var was_tapped := _open_for < TAP
	_put_down()
	if choice == _things.size():
		picked.emit(null)
	elif choice >= 0 and _things[choice] in _captain.gear:
		picked.emit(_things[choice])
	elif choice < 0 and was_tapped:
		swapped.emit()


## Closes it without choosing anything.
func _put_down() -> void:
	if visible:
		hide()
		Engine.time_scale = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
		_put_down()


func _input(event: InputEvent) -> void:
	if not visible or event is not InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled() # so you don't look around as well
	_push = (_push + event.screen_relative).limit_length(80.0)
	if _push.length() < 26.0:
		return
	var slots := _things.size() + 1
	var choice := posmod(roundi((_push.angle() + PI * 0.5) / TAU * slots), slots)
	if choice != _choice:
		_choice = choice
		moved.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not allowed or not event.is_pressed() or event.is_echo():
		return
	_choose_things()
	if event is InputEventKey:
		var number: int = event.physical_keycode - KEY_1
		if number >= 0 and number < _things.size() and _things[number] in _captain.gear:
			picked.emit(_things[number])
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var mine := _things.filter(func(gear: Gear) -> bool: return gear in _captain.gear)
		var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		var now := mine.find(_captain.in_hand)
		picked.emit(mine[posmod(now + step, mine.size()) if now >= 0 else 0])


# --- Drawing --------------------------------------------------------------------------

func _draw() -> void:
	var seen := smoothstep(0.06, 0.18, _open_for)
	if seen <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.3 * seen))
	var middle := size * 0.5
	var grow := lerpf(0.9, 1.0, seen)
	var slots := _things.size() + 1
	var icon := minf(ICON, PI * (INNER + OUTER) / slots) # they get smaller when there are a lot
	var font := get_theme_font("font", "Label")
	draw_circle(middle, (INNER - 8.0) * grow, Color(DARK, 0.9 * seen), true, -1.0, true)
	for i in slots:
		var gear := _things[i] if i < _things.size() else null
		var is_mine := gear == null or gear in _captain.gear
		var angle := TAU * i / slots - PI * 0.5
		var far := (OUTER + (12.0 if i == _choice else 0.0)) * grow
		var color := Color("7d5f27") if i == _choice and is_mine else DARK.lightened(0.07) if i == _choice else DARK
		_draw_slice(middle, INNER * grow, far, angle, TAU / slots - 0.035, Color(color, 0.9 * seen))
		if gear == _captain.in_hand:
			draw_arc(middle, INNER * grow + 4.0, angle - PI / slots + 0.04, angle + PI / slots - 0.04, 16, Color(GOLD, seen), 4.0, true)
		var out := Vector2.from_angle(angle)
		var spot := middle + out * (INNER + OUTER) * 0.5 * grow
		var picture := gear.icon if gear else HAND
		draw_texture_rect(picture, Rect2(spot - Vector2.ONE * icon * 0.5, Vector2.ONE * icon), false, Color(1.0, 1.0, 1.0, seen) if is_mine else Color(0.3, 0.38, 0.42, 0.45 * seen))
		if gear and i < 9:
			var label := middle + out * (far - 15.0) + Vector2(-20.0, 5.0)
			draw_string(font, label, str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 15, Color(PAPER, (0.75 if is_mine else 0.3) * seen))
	if _choice >= 0:
		var way := _push.normalized()
		var tip := middle + way * (INNER - 12.0)
		draw_colored_polygon([tip, tip - way * 13.0 + way.orthogonal() * 8.0, tip - way * 13.0 - way.orthogonal() * 8.0], Color(GOLD, seen))
	_draw_words(middle, font, seen)


## Says what you're about to pick.
func _draw_words(middle: Vector2, font: Font, seen: float) -> void:
	var title := _captain.in_hand.title if _captain.in_hand else "Empty hands"
	var note := "Move the mouse to choose"
	if _choice == _things.size():
		title = "Empty hands"
		note = "Put everything away"
	elif _choice >= 0:
		var gear := _things[_choice]
		title = gear.title
		note = gear.note
		if gear not in _captain.gear:
			note = "The smith sells these" if gear.price > 0 else "It has to be forged" if Smithing.recipe_for(gear) else "You haven't found it yet"
	const WIDE := 142.0
	var high := font.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, WIDE, 20).y
	draw_multiline_string(font, middle + Vector2(-WIDE * 0.5, 2.0 - high * 0.5), title, HORIZONTAL_ALIGNMENT_CENTER, WIDE, 20, -1, Color(GOLD, seen))
	draw_multiline_string(font, middle + Vector2(-WIDE * 0.5, 6.0 + high * 0.5), note, HORIZONTAL_ALIGNMENT_CENTER, WIDE, 14, -1, Color(PAPER, 0.85 * seen))


func _draw_slice(middle: Vector2, near: float, far: float, angle: float, wide: float, color: Color) -> void:
	const STEPS := 12
	var points := PackedVector2Array()
	for i in STEPS + 1:
		points.append(middle + Vector2.from_angle(angle + wide * (float(i) / STEPS - 0.5)) * far)
	for i in STEPS + 1:
		points.append(middle + Vector2.from_angle(angle + wide * (0.5 - float(i) / STEPS)) * near)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 1.5, true) # smooths the edges
