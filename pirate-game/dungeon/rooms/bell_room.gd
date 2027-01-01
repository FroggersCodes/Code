class_name BellRoom
extends RiddleRoom
## Four bells that play you a tune. Ring it back to them. Then they play a longer one.

const COLORS: Array[Color] = [Color("ff5a4a"), Color("5dffb0"), Color("6fb0ff"), Color("ffd34d")]
const NOTES: Array[float] = [0.8, 0.9, 1.0, 1.2] # how high each one sounds
const RING := 5.6 # metres from the middle
const LONG: Array[int] = [4, 5] # notes in each tune
const BEAT := 0.72 # seconds

var tunes: Array[Array] = [[], []]
var round_now := 0
var heard := 0 # how many you've got right so far

var _spots: Array[Vector2] = []
var _bells: Array[Node3D] = []
var _bands: Array[MeshInstance3D] = []
var _glows: Array[OmniLight3D] = []
var _rung: Array[float] = [9.0, 9.0, 9.0, 9.0] # seconds ago
var _playing := -1 # which note it's got to, or -1
var _next_note := 0.0
var _has_played := false


func _design() -> void:
	super()
	Kit.draft(&"bell_band", _draw_band)
	_draft_bells()
	var door := plan.doors[0].at.normalized()
	for turn: float in [60.0, 120.0, 240.0, 300.0]:
		var spot := door.rotated(deg_to_rad(turn)) * RING
		_spots.append(spot)
		take(spot, 1.0)
		_draw_stand(spot)
	model.place = Transform3D(Basis(Vector3.UP, plan.doors[0].at.angle_to(Vector2.DOWN)), on_floor(Vector2.ZERO))
	Props.pedestal(model)
	model.place = Transform3D.IDENTITY
	add_post(on_floor(Vector2.ZERO), 0.5, 1.1)
	take(Vector2.ZERO, 0.9)
	for i in LONG.size():
		var last := -1
		while tunes[i].size() < LONG[i]:
			var note := random.randi() % 4
			if note != last:
				tunes[i].append(note)
				last = note
	_keep_room_for_the_prize()


func _draft_bells() -> void:
	Kit.draft(&"bell", Props.bell)


func _draw_stand(spot: Vector2) -> void:
	model.place = _frame_at(spot)
	Props.bell_frame(model)
	add_box(_frame_at(spot).translated_local(Vector3.UP * 1.15), Vector3(1.6, 2.3, 0.6))


func _hang_bell(which: int) -> Node3D:
	var bell := Node3D.new()
	bell.transform = _frame_at(_spots[which]).translated_local(Vector3(0.0, 2.08, 0.0))
	var part := Kit.part(&"bell", Props.bell)
	part.scale = Vector3.ONE * lerpf(1.5, 1.15, which / 3.0) # deeper ones are bigger
	bell.add_child(part)
	return bell


## The part of it that lights up.
func _make_band(which: int, bell: Node3D) -> MeshInstance3D:
	var band := Props.glowing(Kit.mesh(&"bell_band", _draw_band), Color(COLORS[which], 0.35))
	bell.get_child(0).add_child(band)
	return band


## What the prompts say, and what you're told when you come in.
func _words() -> Array[String]:
	return ["Ring the bell", "Listen to the tune", "The bells will play you a tune. Ring them in the same order."]


func _sound(which: int) -> void:
	made_noise.emit("chime", _bells[which].global_position, NOTES[which])


func _frame_at(spot: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-spot.x, -spot.y)), on_floor(spot))


static func _draw_band(part: MeshMaker) -> void:
	part.glow = 1.0
	part.use(Surface.PLAIN, Color.WHITE)
	part.lathe(Vector3.DOWN * 0.72, PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.385, 0.0), Vector2(0.375, 0.07), Vector2(0.33, 0.07)]), 24)


func _fill() -> void:
	super()
	for i in 4:
		var bell := _hang_bell(i)
		var band := _make_band(i, bell)
		add_child(bell)
		var light := OmniLight3D.new()
		light.light_color = COLORS[i]
		light.light_energy = 0.0
		light.omni_range = 6.0
		light.position = _frame_at(_spots[i]) * Vector3(0.0, 1.3, 0.8)
		add_child(light)
		_bells.append(bell)
		_bands.append(band)
		_glows.append(light)
		add_child(Spot.make(_words()[0], on_floor(_spots[i], 1.3), _try_to_ring.bind(i), 2.6))
	var horn := Props.glowing(Kit.mesh(&"bell_band", _draw_band), Color("fff2d0"))
	horn.position = on_floor(Vector2.ZERO, 1.85)
	add_child(horn)
	add_child(Spot.make(_words()[1], on_floor(Vector2.ZERO, 1.2), func() -> void: tell(&"listen"), 2.0))


func meet() -> void:
	dungeon.explain(_words()[2])
	if not _has_played:
		tell(&"listen")


func _try_to_ring(which: int) -> void:
	if not is_solved and _playing < 0:
		tell(&"ring", which)


func knows(what: StringName, which: int) -> bool:
	return what == &"listen" or what == &"ring" and which < _bells.size() or super(what, which)


func allows(what: StringName, which: int) -> bool:
	return not is_solved and _playing < 0 if what in [&"listen", &"ring"] else super(what, which)


func on_told(what: StringName, value: int) -> void:
	super(what, value)
	if is_solved:
		_playing = -1
		return
	match what:
		&"listen":
			_has_played = true
			_playing = 0
			_next_note = 1.0
			heard = 0
		&"ring":
			_ring(value)
			_check_tune(value)


func sum_up() -> int:
	return round_now * 100 + heard * 2 + int(_has_played)


@warning_ignore("integer_division")
func catch_up(sum: int) -> void:
	round_now = clampi(sum / 100, 0, tunes.size() - 1)
	heard = clampi(sum % 100 / 2, 0, tunes[round_now].size() - 1)
	_has_played = sum % 2 == 1


func _ring(which: int) -> void:
	_rung[which] = 0.0
	_sound(which)


func _check_tune(which: int) -> void:
	if which != tunes[round_now][heard]:
		heard = 0
		say("That wasn't it, and something heard you.", Hud.BAD, 3.0)
		_mistake()
		return
	heard += 1
	if heard < tunes[round_now].size():
		return
	round_now += 1
	heard = 0
	if round_now == tunes.size():
		round_now -= 1
		tell(&"solved")
	else:
		say("Good. Now a longer one.", Hud.GOOD, 2.5)
		_playing = 0
		_next_note = 2.0


func update(delta: float) -> void:
	super(delta)
	if _playing >= 0:
		_next_note -= delta
		if _next_note <= 0.0:
			_next_note = BEAT
			if _playing < tunes[round_now].size():
				_ring(tunes[round_now][_playing])
				_playing += 1
			else:
				_playing = -1
	for i in 4:
		_rung[i] += delta
		var left := exp(-1.7 * _rung[i])
		_bells[i].rotation.x = 0.55 * left * sin(_rung[i] * 7.0)
		_glows[i].light_energy = 3.2 * exp(-3.0 * _rung[i])
		_bands[i].material_override.set_shader_parameter("tint", Color(COLORS[i], 0.35 + exp(-2.2 * _rung[i])))
