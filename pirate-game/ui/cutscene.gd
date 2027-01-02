class_name Cutscene
extends CanvasLayer
## Plays the scenes where people talk. The screen goes wide, cameras cut between whoever's talking and whoever's
## listening, and their words come up at the bottom. Everything they say and do is in story/words.txt.

signal ended

const MARGIN := 70.0 # on either side of the words
const LETTER := 0.021 # seconds
const READ := 0.042 # and this much longer for each letter before it moves on by itself
const PAUSE := 1.5
const BREATH := 0.55 # after a line that somebody's recorded
const SILENCE := 1.3 # for a line with nothing in it but something to do
const BLACK := 0.9 # how long it takes to go dark
const SKIP := 0.8 # seconds to hold the key
const BARS := 0.115 # share of the screen
const OPENING := 0.45 # seconds
const YOU := "YOU"
const INK := Color("0a0f13")
const PAPER := Color("f7edd6")
const GOLD := Color("ffcf66")
## How open a mouth is for each letter. The ones that aren't here don't make you move your lips much.
const MOUTHS: Dictionary[String, float] = {"a": 1.0, "o": 0.9, "e": 0.62, "i": 0.5, "u": 0.55, "y": 0.45, "m": 0.0, "b": 0.0, "p": 0.0, "f": 0.12, "v": 0.12, "w": 0.25, " ": 0.1, ",": 0.0, ".": 0.0, "?": 0.0, "!": 0.1}
enum Shot { TWO, OVER, CLOSE, LOW, LISTEN, WIDE }
## The order it goes through them, so that it isn't the same two over and over.
const ORDER: Array[Shot] = [Shot.OVER, Shot.CLOSE, Shot.TWO, Shot.CLOSE, Shot.LOW, Shot.OVER, Shot.CLOSE, Shot.LISTEN]

var is_on := false
var world: World
var camera := Camera3D.new()

var _lines: Array[Tale.Line] = []
var _then := Callable()
var _at := -1
var _cast: Dictionary[String, Person] = {}
var _names: Dictionary[String, String] = {}
var _main_one := "" # who talks when a line doesn't say who
var _you: Person
var _stage: Node3D # what everybody's standing on. The camera goes wherever it goes.
var _centre := Vector3.INF # where you stand when there are several of them
var _player: Player
var _flip := 1.0
var _from := Transform3D.IDENTITY
var _drift := Vector3.ZERO
var _aim := Vector3.ZERO
var _vision: Vision
var _recording: Recording # if somebody's recorded this line
var _voice: AudioStreamPlayer
var _spoken := 0.0 # seconds
var _letters := 0.0
var _waited := 0.0
var _held := 0.0
var _is_closing := false
var _is_dark := false
var _shots := 0

var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _dark := ColorRect.new()
var _name := Label.new()
var _words := Label.new()
var _help := Label.new()
var _lamp := OmniLight3D.new() # so you can see their faces in the dark
var _curtain: Tween
var _wide := 0.0: # how far in the bars are, from 0 to 1
	set(value):
		_wide = value
		_top.anchor_bottom = BARS * value
		_bottom.anchor_top = 1.0 - BARS * value
		_top.offset_bottom = 0.0
		_bottom.offset_top = 0.0


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var all := Control.new()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(all)
	for box: ColorRect in [_dark, _top, _bottom]:
		box.color = INK
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.anchor_right = 1.0
		all.add_child(box)
	_dark.anchor_bottom = 1.0
	_dark.modulate.a = 0.0
	_bottom.anchor_bottom = 1.0
	for label: Label in [_name, _words, _help]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.anchor_right = 1.0
		label.add_theme_color_override("font_outline_color", INK)
		all.add_child(label)
	_name.anchor_top = 1.0 - BARS
	_name.anchor_bottom = _name.anchor_top
	_name.offset_top = -136.0
	_name.offset_bottom = -106.0
	_words.anchor_top = 1.0 - BARS
	_words.anchor_bottom = _words.anchor_top
	_words.offset_top = -102.0
	_words.offset_bottom = -14.0
	_words.offset_left = MARGIN
	_words.offset_right = -MARGIN
	_help.anchor_top = 1.0
	_help.anchor_bottom = 1.0
	_help.offset_top = -40.0
	_help.offset_right = -28.0
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_name.add_theme_font_size_override("font_size", 22)
	_name.add_theme_color_override("font_color", GOLD)
	_name.add_theme_constant_override("outline_size", 8)
	_words.add_theme_font_size_override("font_size", 27)
	_words.add_theme_color_override("font_color", PAPER)
	_words.add_theme_constant_override("outline_size", 10)
	_words.add_theme_constant_override("line_spacing", 2)
	_help.add_theme_font_size_override("font_size", 16)
	_help.add_theme_color_override("font_color", Color(PAPER, 0.55))
	_help.text = "Click for the next line. Hold E to skip."
	_lamp.omni_range = 4.5
	_lamp.light_color = Color("ffe2bd")
	_lamp.position = Vector3(0.35, 0.4, 0.2)
	camera.add_child(_lamp)
	camera.near = 0.06
	camera.far = 4000.0
	hide()


## Starts a scene. `cast` is everybody in it by the names they've got in words.txt, and `names` is what it says on the
## screen. The first one talks unless a line says otherwise. `then` is called once it's over, even if you skip it.
func play(lines: Array[Tale.Line], cast: Dictionary[String, Person], names: Dictionary[String, String], player: Player, captain: Captain, then := Callable()) -> void:
	if is_on:
		stop()
	if lines.is_empty() or cast.is_empty():
		if then.is_valid():
			then.call()
		return
	is_on = true
	_is_closing = false
	_lines = lines
	_then = then
	_at = -1
	_shots = 0
	_held = 0.0
	_cast = cast.duplicate()
	_names = names
	_main_one = cast.keys()[0]
	_player = player
	_stage = player.ship if player.is_aboard() else world
	_is_dark = false
	_stage.add_child(camera)
	player.frozen = true
	player.hands.visible = false
	_take_places(captain)
	for who: String in _cast:
		_cast[who].is_acting = true
	show()
	_help.show()
	_name.text = ""
	_words.text = ""
	_wide = 0.0
	_curtain = create_tween()
	_curtain.tween_property(self, "_wide", 1.0, OPENING).set_trans(Tween.TRANS_SINE)
	_go_on()
	camera.make_current()


## True while you can hear somebody.
func is_speaking() -> bool:
	return is_on and _recording != null and _spoken < _recording.length


## Ends it at once, without anything coming of it. They'll say it all again if you ask them.
func stop() -> void:
	if not is_on:
		return
	_then = Callable()
	_finish()


## Your captain stands in front of whoever's talking, and they turn to face each other.
func _take_places(captain: Captain) -> void:
	var host := _cast[_main_one]
	if _stage is Ship and _cast.size() > 1:
		_gather()
	_you = Person.make(Person.Kind.CAPTAIN, captain.look)
	_you.is_acting = true
	_stage.add_child(_you)
	_cast[YOU] = _you
	var there := _stage.to_local(host.global_position)
	var feet := _stage.to_local(_player.global_position) if _centre == Vector3.INF else _centre
	var to := (feet - there) * Vector3(1, 0, 1)
	if to.length() < 0.1:
		to = _stage.global_basis.inverse() * -host.global_basis.z
	var ahead := _stage.global_basis.inverse() * -host.global_basis.z * Vector3(1, 0, 1)
	var off := ahead.signed_angle_to(to, Vector3.UP)
	var most := 0.7 if host.pose == Person.Pose.SIT else 1.5
	var away := clampf(to.length(), 1.35, 2.1)
	var mark := there + ahead.normalized().rotated(Vector3.UP, clampf(off, -most, most)) * away
	mark = _on_the_floor(mark, feet.y)
	if not _can_see(there + Vector3.UP * 1.4, mark + Vector3.UP * 1.4) or absf(mark.y - feet.y) > 0.8:
		mark = _on_the_floor(there + to.normalized() * maxf(to.length(), 1.1), feet.y)
	_you.position = mark
	if _centre != Vector3.INF:
		_you.position = _on_the_floor(_centre, feet.y)
	_centre = Vector3.INF
	for who in _cast:
		var person := _cast[who]
		person.gesture("")
		if person == _you:
			_face(person, host.global_position)
	_flip = 1.0
	_flip = 1.0 if _room_for(Shot.TWO, _main_one) >= 0.95 or _room_for(Shot.OVER, _main_one) >= 0.95 else -1.0


## On a ship there's stuff everywhere, so this finds somewhere close to you with room for everybody to stand in a ring.
func _gather() -> void:
	var model: ShipModel = (_stage as Ship).model
	var feet := _stage.to_local(_player.global_position)
	var best := INF
	var spots: Array[Vector3] = []
	var turns: Array[float] = [0.0]
	for i in _cast.size() - 1:
		turns.append((0.75 + 0.5 * floorf(i * 0.5)) * (1.0 if i % 2 == 0 else -1.0))
	for x in range(-6, 7):
		for z in range(-12, 13):
			var middle := Vector3(x * 0.3, feet.y, feet.z + z * 0.4)
			if middle.distance_to(feet) > best or not model.is_clear(middle, 0.42) or model.keep_on_deck(middle, 0.42).distance_to(middle) > 0.02 or absf(model.floor_at(middle) - feet.y) > 0.25:
				continue
			for heading in 16:
				var ring: Array[Vector3] = []
				for turn in turns:
					var mark := middle + Vector3.FORWARD.rotated(Vector3.UP, heading * TAU / 16.0 + turn) * 1.55
					if not model.is_clear(mark, 0.34) or model.keep_on_deck(mark, 0.34).distance_to(mark) > 0.02 or absf(model.floor_at(mark) - feet.y) > 0.25:
						break
					ring.append(mark)
				if ring.size() == turns.size():
					best = middle.distance_to(feet)
					spots = ring
					_centre = middle
					break
	if spots.is_empty():
		return
	_player.board(_centre, _stage as Ship)
	for i in _cast.size():
		var person: Person = _cast.values()[i]
		var mark := Vector3(spots[i].x, model.floor_at(spots[i]), spots[i].z)
		person.global_position = _stage.to_global(mark)
		person.pose = Person.Pose.STAND
		_face(person, _stage.to_global(_centre))


func _on_the_floor(mark: Vector3, height: float) -> Vector3:
	if _stage is Ship:
		var model: ShipModel = (_stage as Ship).model
		mark = model.keep_on_deck(mark, 0.25)
		return Vector3(mark.x, model.floor_at(mark), mark.z)
	var ray := PhysicsRayQueryParameters3D.create(_stage.to_global(Vector3(mark.x, height + 0.9, mark.z)), _stage.to_global(Vector3(mark.x, height - 2.0, mark.z)), 1, [_player.get_rid()])
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	return _stage.to_local(hit.position) if hit else Vector3(mark.x, height, mark.z)


func _face(person: Person, place: Vector3) -> void:
	var to := place - person.global_position
	person.global_rotation = Vector3(0.0, atan2(-to.x, -to.z), 0.0)


# --- One line after another -----------------------------------------------------------

func _go_on() -> void:
	_at += 1
	_hush()
	if _at >= _lines.size():
		_finish()
		return
	var line := _lines[_at]
	if line.sees != "":
		_look_at_vision(line.sees)
		if _is_dark:
			_letters = 0.0
			_waited = 0.0
			_words.text = ""
			_name.text = ""
		else:
			_go_on()
		return
	var who := line.who if _cast.has(line.who) else _main_one
	_letters = 0.0
	_waited = 0.0
	_words.text = line.text
	_words.visible_characters = 0
	_name.text = "" if line.text == "" or who == YOU else _names.get(who, "")
	for each in _cast:
		_cast[each].is_talking = false
		_cast[each].mouth = 0.0
		if _cast[each].is_doing(["whispers", "leans in"]): # they're done with that
			_cast[each].gesture("")
	for does in line.does:
		_cast[who].gesture(does)
	if line.does.is_empty():
		_cast[who].gesture("")
	_speak(_cast[who].voice, line.text)
	if _vision:
		_vision.next_line()
	else:
		_choose_shot(who, line)


func _speak(who: String, text: String) -> void:
	_recording = Voices.find(who, text)
	_spoken = 0.0
	if _recording:
		_voice = AudioStreamPlayer.new()
		_voice.stream = _recording.stream
		_voice.volume_linear = _recording.gain
		_voice.bus = Voices.BUS
		add_child(_voice)
		_voice.play(_recording.start)


## It fades for a moment, because it clicks if you cut somebody off in the middle of a word.
func _hush() -> void:
	_recording = null
	if _voice:
		var tween := create_tween()
		tween.tween_property(_voice, "volume_linear", 0.0, 0.08)
		tween.tween_callback(_voice.queue_free)
		_voice = null


func _process(delta: float) -> void:
	if not is_on or _is_closing or _at >= _lines.size():
		return
	var line := _lines[_at]
	if _is_dark:
		_waited += delta
		if _waited > BLACK:
			_go_on()
		return
	var who := line.who if _cast.has(line.who) else _main_one
	_mind_the_cast(who, delta)
	_lamp.light_energy = lerpf(0.22, 0.75, Weather.darkness)
	_lamp.visible = _vision == null
	var was_typing := _letters < line.text.length()
	var before := _letters
	_spoken += delta
	if _recording: # the words come up as they say them
		_letters = maxf(_letters, _recording.told(_spoken) * line.text.length())
	else:
		_letters += delta / LETTER
	_words.visible_characters = mini(int(_letters), line.text.length())
	for at: int in line.later:
		if _letters >= at and before < at:
			_cast[who].gesture(line.later[at])
	if is_speaking():
		_cast[who].is_talking = true
		_cast[who].mouth = _recording.mouth(_spoken)
	elif _letters < line.text.length():
		var letter := line.text[int(_letters)].to_lower()
		_cast[who].is_talking = true
		_cast[who].mouth = MOUTHS.get(letter, 0.3)
	else:
		_cast[who].is_talking = false
		_cast[who].mouth = 0.0
		_waited += delta
	if _vision:
		_vision.update(camera, delta)
	else:
		_hold_camera(delta)

	_held = _held + delta if Input.is_action_pressed("use") else 0.0
	if _held > SKIP:
		_finish()
		return
	if (Input.is_action_just_pressed("use") or Input.is_action_just_pressed("fire") or Input.is_action_just_pressed("jump")) and _wide > 0.5:
		if was_typing and line.text != "":
			_letters = line.text.length()
			if line.later:
				_cast[who].gesture(line.later.values()[-1])
		else:
			_go_on()
		return
	var long := BREATH if _recording else PAUSE + READ * line.text.length() if line.text != "" else SILENCE
	if _waited > long:
		_go_on()


## Everybody looks at whoever's talking, and they look at you.
func _mind_the_cast(speaker: String, delta: float) -> void:
	for who in _cast:
		var person := _cast[who]
		var other := _cast[speaker] if who != speaker else (_you if person != _you else _cast[_main_one])
		person.is_watching = true
		person.watching = _head(other)
		if person.pose in [Person.Pose.STAND, Person.Pose.WALK]:
			person.pose = Person.Pose.STAND
			var to := other.global_position - person.global_position
			if person != _you or _cast.size() > 2:
				person.global_rotation.y = lerp_angle(person.global_rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-5.0 * delta))


func _finish() -> void:
	if _is_closing:
		return
	_is_closing = true
	_hush()
	_words.text = ""
	_name.text = ""
	_help.hide()
	if _vision:
		_vision.leave()
		_vision = null
	for who in _cast:
		var person := _cast[who]
		if not is_instance_valid(person):
			continue
		person.is_acting = false
		person.is_talking = false
		person.mouth = -1.0
		person.gesture("")
		if person != _you and person.pose != Person.Pose.SIT:
			var turned := person.global_rotation.y
			person.rotation = Vector3.ZERO if person.get_parent() is Local else person.rotation
			if person.get_parent() is Local:
				person.rotation.y = wrapf(turned - person.get_parent().global_rotation.y, -PI, PI)
				person.create_tween().tween_property(person, "rotation:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	# Your own eyes end up looking where your captain was.
	if is_instance_valid(_you) and is_instance_valid(_cast[_main_one]):
		_player.look_towards(_head(_cast[_main_one]))
	if is_instance_valid(_you):
		_you.queue_free()
	_cast = {}
	_player.hands.visible = true
	_player.camera.make_current()
	if camera.get_parent():
		camera.get_parent().remove_child(camera)
	_player.frozen = false
	is_on = false
	if _curtain:
		_curtain.kill()
	_curtain = create_tween()
	_curtain.tween_property(self, "_wide", 0.0, OPENING * 0.7).set_trans(Tween.TRANS_SINE)
	_curtain.parallel().tween_property(_dark, "modulate:a", 0.0, 1.1 if _is_dark else 0.3)
	_curtain.tween_callback(hide)
	var then := _then
	_then = Callable()
	ended.emit()
	if then.is_valid():
		then.call()


func _exit_tree() -> void:
	if camera and not camera.is_inside_tree():
		camera.free()


# --- The camera -----------------------------------------------------------------------

## Cuts to something that isn't here, like an old story. Anything it doesn't know comes back, and "black" goes dark, so
## that nobody can see what happens next.
func _look_at_vision(title: String) -> void:
	_is_dark = title == "black"
	if _is_dark:
		create_tween().tween_property(_dark, "modulate:a", 1.0, 0.5)
		return
	if _vision and _vision.turn_to(title):
		return
	if _vision:
		_vision.leave()
		_vision = null
	_dark.modulate.a = 1.0
	create_tween().tween_property(_dark, "modulate:a", 0.0, 0.8)
	_vision = Vision.make(title, world, _player, _cast)
	if _vision:
		camera.get_parent().remove_child(camera)
		_vision.stage().add_child(camera)
		camera.make_current()
		_vision.update(camera, 0.0)
	elif camera.get_parent() != _stage:
		camera.get_parent().remove_child(camera)
		_stage.add_child(camera)
		camera.make_current()


## The middle of somebody's face, wherever they're standing.
func _head(person: Person) -> Vector3:
	return person.figure.global_transform * (person.figure.get_bone_global_pose(Figure.Joint.HEAD) * Vector3(0.0, 0.1, -0.05))


func _choose_shot(who: String, line: Tale.Line) -> void:
	var wanted := ORDER[_shots % ORDER.size()]
	if _shots == 0 and _lines.size() > 1:
		wanted = Shot.TWO
	if who == YOU:
		wanted = Shot.LISTEN
	elif wanted == Shot.LISTEN and (line.text.length() > 70 or _lines.size() < 6 or not line.does.is_empty()):
		wanted = Shot.LOW
	elif not line.does.is_empty() and wanted == Shot.CLOSE and line.does[0] not in ["nods", "shakes head", "frowns", "looks down", "looks away", "sighs", "leans in"]:
		wanted = Shot.OVER # so that you can see their hands
	_shots += 1
	# If there's a wall in the way, something else will do.
	var best := wanted
	var most := 0.0
	var others: Array[Shot] = [Shot.CLOSE if who != YOU else Shot.LISTEN, Shot.OVER, Shot.TWO]
	if "bows" in line.does: # a hat in the face is a bit much
		wanted = Shot.TWO if wanted == Shot.CLOSE else wanted
		best = wanted
		others = [Shot.OVER, Shot.LOW, Shot.TWO]
	for shot: Shot in [wanted] + others:
		if who == YOU and shot in [Shot.OVER]:
			continue
		var room := _room_for(shot, who)
		if room > most + 0.08:
			most = room
			best = shot
		if room > 0.95:
			break
	var frame := _frame(best, who)
	var look: Vector3 = frame[1]
	_from = Transform3D(Basis.IDENTITY, look.lerp(frame[0], clampf(most, 0.35, 1.0)))
	_aim = look
	camera.fov = frame[2]
	_drift = (look - _from.origin).normalized() * [0.05, 0.035, 0.02, 0.03, 0.03, 0.08][best]
	camera.position = _from.origin
	_aim_camera()


## Where a shot's taken from, what it's looking at and how wide it is, all on the stage.
func _frame(shot: Shot, who: String) -> Array:
	var speaker := _cast[who]
	var other := _you if speaker != _you else _cast[_main_one]
	var b := _stage.to_local(_head(speaker))
	var a := _stage.to_local(_head(other))
	if speaker == _you: # the line between them stays the same way round
		var swap := a
		a = b
		b = swap
	var along := ((b - a) * Vector3(1, 0, 1)).normalized()
	var side := along.cross(Vector3.UP) * _flip
	var middle := (a + b) * 0.5
	match shot:
		Shot.TWO: return [middle + side * (2.35 + absf(a.y - b.y) * 1.5) + Vector3.DOWN * 0.08 - along * 0.15, middle + Vector3.DOWN * 0.24, 43.0]
		Shot.OVER: return [a - along * 0.95 + side * 0.5 + Vector3.UP * 0.1, b + Vector3.DOWN * 0.13 + side * 0.06, 36.0]
		Shot.CLOSE: return [b - along * 0.98 + side * 0.42 + Vector3.UP * 0.01, b + Vector3.DOWN * 0.055 + side * 0.03, 30.0]
		Shot.LOW: return [b - along * 1.25 + side * 0.85 + Vector3.DOWN * 0.42, b + Vector3.DOWN * 0.15, 42.0]
		Shot.LISTEN: return [b + along * 0.75 + side * 0.55 + Vector3.UP * 0.08, a + Vector3.DOWN * 0.1, 34.0]
	return [middle + side * 4.4 + Vector3.UP * 1.3, middle + Vector3.DOWN * 0.4, 46.0]


## How much of the way from a face to the camera is free, from 0 to 1.
func _room_for(shot: Shot, who: String) -> float:
	var frame := _frame(shot, who)
	var eye: Vector3 = frame[0]
	var look: Vector3 = frame[1]
	var least := 1.0
	var global := _stage.to_global(eye)
	if not _stage is Ship and world.height_at(global) > global.y - 0.3:
		least = 0.5
	if _stage is Ship:
		for i in range(1, 11): # the back deck's got a wall under it and a rail on top
			var on_the_way := look.lerp(eye, i / 10.0)
			if (_stage as Ship).model.floor_at(on_the_way) > on_the_way.y - 0.95:
				least = minf(least, i / 10.0 - 0.15)
				break
		for post in (_stage as Ship).model.posts():
			var near := Geometry2D.get_closest_point_to_segment(Vector2(post.x, post.y), Vector2(eye.x, eye.z), Vector2(look.x, look.z))
			if near.distance_to(Vector2(post.x, post.y)) < post.z + 0.1 and post.z < 0.4:
				least = minf(least, near.distance_to(Vector2(look.x, look.z)) / Vector2(eye.x - look.x, eye.z - look.z).length() - 0.1)
	for from: Vector3 in [look, look + Vector3.DOWN * 0.3]:
		var ray := PhysicsRayQueryParameters3D.create(_stage.to_global(from), global, 1, [_player.get_rid()])
		var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			least = minf(least, (from.distance_to(_stage.to_local(hit.position)) - 0.2) / from.distance_to(eye))
	return maxf(least, 0.0)


func _can_see(from: Vector3, to: Vector3) -> bool:
	if _stage is Ship:
		return true
	var ray := PhysicsRayQueryParameters3D.create(_stage.to_global(from), _stage.to_global(to), 1, [_player.get_rid()])
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _hold_camera(delta: float) -> void:
	_from.origin += _drift * delta
	camera.position = _from.origin
	_aim_camera()


func _aim_camera() -> void:
	camera.transform = Transform3D(Basis.looking_at(_aim - _from.origin, Vector3.UP), _from.origin)
