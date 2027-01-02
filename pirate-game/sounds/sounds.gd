class_name Sounds
extends Node3D
## Plays every sound in the game. make_sounds.gd makes the WAV files.

const FOLDER := "res://sounds/%s.wav"
const SPEED_OF_SOUND := 343.0 # metres per second, so you see a far-off cannon before you hear it

## How loud each sound is, and how many metres away it still sounds that loud. 0 metres means
## it's right by your ears.
const MIX: Dictionary[String, Vector2] = {
	"cannon": Vector2(1.0, 38.0), "reload": Vector2(0.6, 0.0), "wood": Vector2(0.9, 30.0),
	"splash": Vector2(0.5, 16.0), "sinking": Vector2(1.0, 45.0), "horn": Vector2(0.6, 90.0),
	"creak": Vector2(0.14, 6.0), "sails": Vector2(0.35, 8.0), "bell": Vector2(0.25, 0.0),
	"step_sand": Vector2(0.16, 0.0), "step_wood": Vector2(0.7, 0.0), "step_water": Vector2(0.15, 0.0),
	"coins": Vector2(0.25, 0.0), "pickup": Vector2(0.9, 0.0), "dig": Vector2(0.3, 5.0),
	"treasure": Vector2(0.4, 0.0), "paper": Vector2(0.2, 0.0), "sizzle": Vector2(0.3, 0.0),
	"click": Vector2(0.2, 6.0), "hammer": Vector2(0.6, 6.0), "thunder": Vector2(0.9, 0.0),
	"gull": Vector2(0.22, 20.0), "parrot": Vector2(0.2, 14.0), "cluck": Vector2(0.16, 4.0),
	"whale": Vector2(0.6, 45.0),
	"swing": Vector2(0.22, 4.0), "equip": Vector2(0.18, 0.0), "thud": Vector2(0.5, 4.0),
	"pistol": Vector2(0.6, 12.0), "blast": Vector2(0.75, 0.0), "anvil": Vector2(0.35, 5.0),
	"clash": Vector2(0.45, 5.0), "crack": Vector2(0.55, 5.0), "bones": Vector2(0.6, 6.0),
	"rattle": Vector2(0.45, 6.0), "hurt": Vector2(0.7, 0.0), "rumble": Vector2(0.9, 25.0), "toll": Vector2(0.5, 40.0),
	"rip": Vector2(0.7, 14.0), "chop": Vector2(0.6, 5.0), "balls": Vector2(0.45, 0.0), "lumber": Vector2(0.55, 0.0), "canvas": Vector2(0.4, 0.0),
	"boom": Vector2(0.95, 14.0), "flames": Vector2(0.5, 7.0), "clang": Vector2(0.7, 11.0), "chains": Vector2(0.4, 9.0),
	"shatter": Vector2(0.45, 5.0), "crumble": Vector2(0.55, 7.0), "grind": Vector2(0.55, 8.0), "spikes": Vector2(0.4, 5.0),
	"step_stone": Vector2(0.28, 0.0), "ghost": Vector2(0.4, 8.0), "chime": Vector2(0.45, 10.0), "power": Vector2(0.5, 0.0),
	"bubbles": Vector2(0.3, 6.0), "boing": Vector2(0.5, 8.0), "zap": Vector2(0.4, 6.0), "snap": Vector2(0.6, 7.0),
	"conch": Vector2(0.45, 12.0), "knocks": Vector2(0.8, 9.0), "roar": Vector2(0.9, 26.0),
}
## These play all the time, louder or quieter depending on what's going on.
const BACKGROUND: Array[String] = ["waves", "wind", "rain", "wake", "crickets", "drums", "tune", "cave"]

var is_hushed := false # somebody's talking

var _streams: Dictionary[String, AudioStream] = {}
var _background: Dictionary[String, AudioStreamPlayer] = {}
var _loops: Array[AudioStreamPlayer3D] = [] # fires and other things that stay in one place
var _sample: AudioStreamPlayer
var _on_the_way: Array[Dictionary] = [] # far-off sounds that haven't reached you yet
var _ear := Vector3.ZERO
var _next_bird := 3.0
var _next_hen := 4.0
var _next_creak := 5.0
var _next_tune := 0.0
var _next_whale := 12.0
var _water: AudioEffectLowPassFilter


func _ready() -> void:
	for title in MIX:
		_streams[title] = load(FOLDER % title)
	for title in BACKGROUND:
		var player := AudioStreamPlayer.new()
		player.stream = load(FOLDER % title)
		player.volume_linear = 0.0
		if title in ["drums", "tune"]:
			player.bus = "Music"
		_background[title] = player
		add_child(player)
		if title != "tune":
			player.finished.connect(player.play) # in case your own recording has no loop points
			player.play(randf() * player.stream.get_length())
	get_tree().node_added.connect(_listen_for_clicks)
	for button in get_tree().root.find_children("*", "BaseButton", true, false):
		_listen_for_clicks(button)


## Adds the sounds that stay in one place, like campfires.
func set_up() -> void:
	for fire: Node3D in get_tree().get_nodes_in_group("fires"):
		_loop_at(fire, "fire", 0.35, 2.5)
	for volcano: Volcano in get_tree().get_nodes_in_group("volcanoes"):
		_loop_at(volcano, "lava", 0.8, 34.0)
		for fall in volcano.falls:
			_loop_at(fall, "lava", 0.4, 9.0)
	for stones: Node3D in get_tree().get_nodes_in_group("stones"):
		_loop_at(stones, "stones", 0.3, 6.0)


## Lets you hear how loud you've set the volume, even though the game is paused.
func sample(bus: String) -> void:
	if is_instance_valid(_sample) and _sample.bus == bus:
		return # the last one is still going
	_sample = play("bell" if bus == "Music" else "coins")
	_sample.bus = bus
	_sample.process_mode = Node.PROCESS_MODE_ALWAYS


## Plays a sound right by your ears.
func play(title: String, loudness := 1.0, pitch := 1.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _streams[title]
	player.volume_linear = MIX[title].x * loudness
	player.pitch_scale = pitch * randf_range(0.94, 1.06) # never quite the same twice
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
	return player


## Plays a sound somewhere in the world. It takes a moment to reach you if it's far away.
func play_at(title: String, where: Vector3, loudness := 1.0, pitch := 1.0) -> void:
	_on_the_way.append({"title": title, "where": where, "loudness": loudness, "pitch": pitch, "wait": _ear.distance_to(where) / SPEED_OF_SOUND})


## Thunder is quieter, deeper and later the further away it is.
func thunder(away: float) -> void:
	var near := clampf(1.0 - away / 2600.0, 0.12, 1.0)
	_on_the_way.append({"title": "thunder", "where": Vector3.INF, "loudness": near * near, "pitch": lerpf(0.7, 1.05, near), "wait": away / SPEED_OF_SOUND})


## The crackle and the bubbling in one room of the dungeon.
func add_room(room: Room) -> void:
	for fire in room.fires.slice(0, 2):
		_loop_at(fire, "fire", 0.28, 2.2)
	var lava := room.get_node_or_null("Lava")
	if lava:
		_loop_at(lava, "lava", 0.5, 8.0)


## Under water everything sounds dull, and a long way off.
func dive(is_under: bool) -> void:
	var bus := AudioServer.get_bus_index("Master")
	if is_under and not _water:
		_water = AudioEffectLowPassFilter.new()
		_water.cutoff_hz = 1900.0
		_water.resonance = 0.35
		AudioServer.add_bus_effect(bus, _water, 0)
	elif not is_under and _water:
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i) == _water:
				AudioServer.remove_bus_effect(bus, i)
				break
		_water = null


func _exit_tree() -> void:
	dive(false)


## Instead of update(), while you're in a dungeon.
func update_below(fighting: bool, in_the_sea: bool, delta: float) -> void:
	_listen(delta)
	dive(in_the_sea)
	if in_the_sea:
		_next_whale -= delta
		if _next_whale <= 0.0: # something big, somewhere out there
			_next_whale = randf_range(28.0, 70.0)
			play_at("whale", _ear + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 60.0, 0.7, randf_range(0.6, 0.8))
	for title in BACKGROUND:
		if title != "tune":
			_set_level(title, 0.16 if title == "cave" else 0.5 if title == "drums" and fighting else 0.0, delta)
	_play_music(true, true, delta)


## Called once a frame, even while you're choosing a village. `hunted` means skeletons are
## after you.
func update(weather: Weather, ship: Ship, player: Player, world: World, wildlife: Wildlife, playing: bool, hunted: bool, delta: float) -> void:
	_listen(delta)
	dive(false)
	var island := world.nearest_island(_ear)
	var inland := clampf((island.radius - World.flat_distance(_ear, island.position)) / 45.0, 0.0, 1.0)
	var storm := weather.storm
	var rush := ship.speed / 12.0 if player.is_aboard() else 0.5 * player.velocity.length() / Player.SWIM if player.swimming else 0.0
	_set_level("waves", lerpf(0.15, 0.05, inland) * lerpf(1.0, 2.2, storm), delta)
	_set_level("wind", clampf(0.1 * (weather.wind.length() - 0.4), 0.03, 0.09) + storm * 0.2, delta)
	_set_level("rain", 0.28 * smoothstep(0.35, 1.0, storm), delta)
	_set_level("wake", 0.08 * clampf(rush, 0.0, 1.2) if playing else 0.02, delta)
	_set_level("crickets", 0.08 * Weather.darkness * inland * (1.0 - storm), delta)
	_set_level("drums", 0.5 if hunted else 0.0, delta)
	_set_level("cave", 0.0, delta)
	_play_music(playing, hunted or storm > 0.3, delta)
	if Weather.darkness < 0.5:
		_call_of_the_birds(delta)
	if playing:
		_next_hen -= delta
		if _next_hen <= 0.0:
			_next_hen = randf_range(4.0, 11.0)
			var hen := wildlife.nearest_hen(_ear)
			if hen.distance_to(_ear) < 30.0:
				play_at("cluck", hen)
		_next_creak -= delta * lerpf(1.0, 2.5, storm)
		if _next_creak <= 0.0:
			_next_creak = randf_range(4.0, 11.0)
			if ship.distance_to(_ear) < 20.0:
				play_at("creak", ship.to_global(Vector3(0.0, 1.5, randf_range(-0.3, 0.3) * ship.type.length)), 1.0, randf_range(0.7, 1.1))


func _listen(delta: float) -> void:
	_ear = get_viewport().get_camera_3d().global_position
	for sound in _on_the_way.duplicate():
		sound.wait -= delta
		if sound.wait <= 0.0:
			_on_the_way.erase(sound)
			_arrive(sound)
	for i in range(_loops.size() - 1, -1, -1):
		if is_instance_valid(_loops[i]):
			_loops[i].stream_paused = not _loops[i].is_visible_in_tree() # ships only crackle while they burn
		else:
			_loops.remove_at(i) # its room is gone


## A shanty while you choose a village, and now and then when the sea is quiet.
func _play_music(playing: bool, in_trouble: bool, delta: float) -> void:
	var tune := _background["tune"]
	if tune.playing:
		_next_tune = randf_range(260.0, 420.0) if playing else 9.0
	else:
		_next_tune -= delta
		if _next_tune <= 0.0 and not in_trouble:
			tune.play()
	_set_level("tune", 0.0 if playing and in_trouble else 0.14 if playing else 0.26, delta)


func _call_of_the_birds(delta: float) -> void:
	_next_bird -= delta
	if _next_bird > 0.0:
		return
	_next_bird = randf_range(3.0, 10.0)
	var near := get_tree().get_nodes_in_group("flocks").filter(func(birds: Flock) -> bool:
		return birds.global_position.distance_to(_ear) < 150.0)
	if near.is_empty():
		return
	var flock: Flock = near.pick_random()
	play_at("parrot" if flock.kind == Flock.Kind.PARROT else "gull", flock.somewhere_up_there(), randf_range(0.6, 1.0), randf_range(0.9, 1.15))


func _set_level(title: String, loudness: float, delta: float) -> void:
	loudness *= 0.3 if is_hushed else 1.0
	var player := _background[title]
	player.volume_linear = lerpf(player.volume_linear, loudness, 1.0 - exp(-1.6 * delta))
	player.stream_paused = player.volume_linear < 0.002 and loudness == 0.0


func _arrive(sound: Dictionary) -> void:
	if sound.where == Vector3.INF:
		play(sound.title, sound.loudness, sound.pitch)
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = _streams[sound.title]
	player.volume_linear = MIX[sound.title].x * sound.loudness
	player.unit_size = MIX[sound.title].y
	player.max_distance = player.unit_size * 14.0
	player.pitch_scale = sound.pitch * (randf_range(0.94, 1.06) if sound.title != "chime" else 1.0) # bells stay in tune
	player.finished.connect(player.queue_free)
	player.position = sound.where
	add_child(player)
	player.play()


func _loop_at(where: Node3D, title: String, loudness: float, carries: float) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = load(FOLDER % title)
	player.volume_linear = loudness
	player.unit_size = carries
	player.max_distance = carries * 14.0
	player.finished.connect(player.play)
	where.add_child(player)
	player.play(randf() * player.stream.get_length()) # so that two of them never sound like one
	_loops.append(player)


## Every button clicks, even while the game is paused.
func _listen_for_clicks(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(func() -> void: play("click").process_mode = Node.PROCESS_MODE_ALWAYS)
