extends SceneTree
## Makes every sound in the game out of noise and simple tones, and saves them as WAV files.
## Change some numbers, then run it again from the project folder with:
##   godot --headless --path . --script sounds/make_sounds.gd
## Add names, like "-- cannon splash", to make only those. To use your own recording instead,
## save it over the WAV file with the same name.

const RATE := 22050 # samples a second
const FOLDER := "res://sounds/"
## These play round and round, so their ends have to join up.
const LOOPS: Array[String] = ["waves", "wind", "rain", "wake", "crickets", "fire", "lava", "stones", "drums", "cave"]

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	var recipes: Dictionary[String, Callable] = {
		"waves": _waves, "wind": _wind, "rain": _rain, "wake": _wake, "crickets": _crickets,
		"fire": _fire, "lava": _lava, "stones": _stones, "drums": _drums, "tune": _tune,
		"cannon": _cannon, "reload": _reload, "wood": _wood, "splash": _splash, "sinking": _sinking,
		"thunder": _thunder, "horn": _horn, "creak": _creak, "sails": _sails, "bell": _bell,
		"step_sand": _step_sand, "step_wood": _step_wood, "step_water": _step_water,
		"coins": _coins, "pickup": _pickup, "dig": _dig, "treasure": _treasure, "paper": _paper,
		"sizzle": _sizzle, "click": _click, "hammer": _hammer,
		"swing": _swing, "equip": _equip, "thud": _thud, "pistol": _pistol, "blast": _blast, "anvil": _anvil,
		"clash": _clash, "crack": _crack, "bones": _bones, "rattle": _rattle, "hurt": _hurt, "rumble": _rumble, "toll": _toll,
		"rip": _rip, "chop": _chop, "balls": _balls, "lumber": _lumber, "canvas": _canvas,
		"cave": _cave, "boom": _boom, "flames": _flames, "clang": _clang, "chains": _chains, "shatter": _shatter, "crumble": _crumble,
		"grind": _grind, "spikes": _spikes, "step_stone": _step_stone, "ghost": _ghost, "chime": _chime, "power": _power,
		"gull": _gull, "parrot": _parrot, "cluck": _cluck, "whale": _whale,
		"bubbles": _bubbles, "boing": _boing, "zap": _zap, "snap": _snap, "conch": _conch, "roar": _roar, "knocks": _knocks,
	}
	var only := OS.get_cmdline_user_args()
	for title in recipes:
		if only.is_empty() or title in only:
			_random.seed = title.hash()
			_save(title, recipes[title].call())
			print("made ", title)
	quit()


# --- Sea and weather ------------------------------------------------------------------

## Two big swells and a few small ones, with a brighter wash as each one breaks.
func _waves() -> PackedFloat32Array:
	var deep := _even(_join(_muffle(_muffle(_hiss(14.0), 240.0), 300.0), 12.0))
	var wash := _even(_join(_thin(_muffle(_hiss(14.0), 1700.0), 450.0), 12.0))
	for i in deep.size():
		var t := TAU * i / deep.size()
		var big := 0.5 + 0.5 * sin(2.0 * t)
		var small := 0.5 + 0.5 * sin(5.0 * t + 1.0)
		deep[i] = deep[i] * (0.35 + 0.45 * big + 0.2 * small) + wash[i] * (0.05 + 0.42 * big ** 3.0 + 0.16 * small ** 4.0)
	return deep


## Hiss through a filter that wanders up and down, like wind round the ropes.
func _wind() -> PackedFloat32Array:
	const SECONDS := 12.0
	var air := _hiss(SECONDS + 2.0)
	var low := 0.0
	var band := 0.0
	for i in air.size():
		var t := TAU * i / (SECONDS * RATE)
		var hz := 430.0 + 170.0 * sin(t) + 80.0 * sin(3.0 * t + 2.0) + 35.0 * sin(7.0 * t)
		var bend := 2.0 * sin(PI * hz / RATE)
		low += bend * band
		band += bend * (air[i] - low - 0.4 * band)
		air[i] = (band + 0.35 * low) * (0.62 + 0.25 * sin(2.0 * t + 1.0) + 0.13 * sin(5.0 * t))
	return _join(air, SECONDS)


func _rain() -> PackedFloat32Array:
	var rain := _even(_join(_thin(_muffle(_hiss(7.0), 6500.0), 1100.0), 6.0), 0.5)
	for i in 420:
		var drop := _fade(_glide(_random.randf_range(1500.0, 4200.0), 1200.0, 0.03), 0.001, 0.006)
		_mix(rain, drop, _random.randf() * 6.0, 1.6 * _random.randf() ** 3.0, true)
	return rain


## Water rushing past the hull.
func _wake() -> PackedFloat32Array:
	var rush := _even(_join(_thin(_muffle(_hiss(7.0), 1500.0), 320.0), 6.0))
	for i in rush.size():
		var t := TAU * i / rush.size()
		rush[i] *= 0.62 + 0.18 * sin(3.0 * t) + 0.12 * sin(7.0 * t + 1.0) + 0.08 * sin(17.0 * t + 2.0)
	for i in 50:
		var from := _random.randf_range(220.0, 480.0)
		_mix(rush, _fade(_glide(from, from * 1.9, 0.09), 0.01, 0.025), _random.randf() * 6.0, _random.randf_range(0.3, 1.1), true)
	return rush


func _crickets() -> PackedFloat32Array:
	var night := _silence(6.0)
	for cricket: Array in [[4350.0, 9, 1.0], [4800.0, 11, 0.5], [4050.0, 7, 0.35], [5150.0, 13, 0.2]]:
		for chirp: int in cricket[1]:
			var start: float = (chirp + _random.randf() * 0.12) * 6.0 / cricket[1]
			for pulse in 4:
				var buzz := _glide(cricket[0], cricket[0], 0.016)
				for i in buzz.size():
					buzz[i] *= sin(PI * i / buzz.size())
				_mix(night, buzz, start + pulse * 0.024, cricket[2], true)
	return night


func _thunder() -> PackedFloat32Array:
	const SECONDS := 7.0
	var rumble := _even(_muffle(_muffle(_hiss(SECONDS), 130.0), 230.0))
	var loudness := _silence(SECONDS)
	for i in 10: # it rolls because the sound comes from all along the bolt
		var bump := PackedFloat32Array()
		bump.resize(int(3.5 * RATE))
		bump.fill(1.0)
		_mix(loudness, _fade(bump, _random.randf_range(0.03, 0.2), _random.randf_range(0.4, 1.1)), 3.2 * _random.randf() ** 1.6, _random.randf_range(0.3, 1.0))
	for i in rumble.size():
		rumble[i] *= loudness[i]
	for i in 5: # the crack
		_mix(rumble, _fade(_even(_muffle(_hiss(0.4), 1300.0)), 0.003, _random.randf_range(0.03, 0.12)), 0.35 * _random.randf(), _random.randf_range(0.6, 1.6))
	return _squash(rumble, 0.5)


# --- The ship and fighting ------------------------------------------------------------

func _cannon() -> PackedFloat32Array:
	var bang := _silence(2.8)
	_mix(bang, _fade(_even(_muffle(_hiss(0.4), 3600.0)), 0.001, 0.035), 0.0, 1.5) # the crack
	_mix(bang, _fade(_glide(125.0, 34.0, 1.4), 0.002, 0.3), 0.0, 2.6) # the boom
	_mix(bang, _fade(_even(_muffle(_muffle(_hiss(1.6), 380.0), 500.0)), 0.004, 0.2), 0.0, 1.3)
	_mix(bang, _fade(_even(_muffle(_muffle(_hiss(2.7), 150.0), 200.0)), 0.06, 0.65), 0.05, 0.8) # rolling away
	return _squash(bang, 0.8)


## Iron on wood as the crew runs a cannon back out.
func _reload() -> PackedFloat32Array:
	var gun := _silence(0.8)
	_mix(gun, _fade(_even(_muffle(_thin(_hiss(0.35), 200.0), 900.0)), 0.12, 0.06), 0.0, 0.25)
	for knock in 2:
		_mix(gun, _knock([110.0, 260.0, 540.0], [0.22, 0.14, 0.08], 0.5), 0.28 + knock * 0.17, 1.0)
		_mix(gun, _knock([1180.0, 1950.0, 3120.0], [0.12, 0.09, 0.06], 0.3), 0.28 + knock * 0.17, 0.22)
	return gun


## A cannonball, a rock or another ship hitting the hull.
func _wood() -> PackedFloat32Array:
	var crash := _knock([95.0, 170.0, 330.0, 610.0, 980.0], [0.4, 0.3, 0.2, 0.13, 0.08], 1.1)
	_mix(crash, _fade(_even(_muffle(_hiss(0.3), 4500.0)), 0.0008, 0.03), 0.0, 0.5)
	for i in 16: # splinters
		var hz := _random.randf_range(900.0, 3200.0)
		_mix(crash, _knock([hz, hz * 1.7], [0.05, 0.03], 0.12), 0.04 + 0.55 * _random.randf() ** 1.5, _random.randf_range(0.08, 0.3))
	return _squash(crash, 1.2)


func _splash() -> PackedFloat32Array:
	var water := _silence(1.5)
	_mix(water, _fade(_even(_muffle(_hiss(0.4), 900.0)), 0.004, 0.06), 0.0, 1.0) # the slap
	_mix(water, _fade(_even(_thin(_muffle(_hiss(1.4), 2600.0), 380.0)), 0.035, 0.24), 0.01, 0.8)
	_mix(water, _drops(26, 0.12, 1.2), 0.0, 0.35)
	return water


## Groaning timbers and a lot of bubbles.
func _sinking() -> PackedFloat32Array:
	var wreck := _silence(5.0)
	_mix(wreck, _fade(_even(_muffle(_muffle(_hiss(4.9), 160.0), 260.0)), 0.6, 1.8), 0.0, 0.5)
	for i in 4:
		_mix(wreck, _groan(_random.randf_range(0.9, 1.5), 13.0 + 4.0 * i, 0.55), 0.1 + i * 0.75, 1.0 - 0.18 * i)
	for i in 3:
		_mix(wreck, _wood(), 0.5 + i * 0.9 + _random.randf() * 0.4, 0.35)
	for i in 90:
		var from := _random.randf_range(90.0, 330.0)
		_mix(wreck, _fade(_glide(from, from * 2.2, 0.16), 0.02, 0.04), 1.2 + 3.4 * _random.randf(), _random.randf_range(0.05, 0.4))
	return _squash(wreck, 0.9)


func _creak() -> PackedFloat32Array:
	return _groan(1.3, 26.0, 1.0)


## Canvas snapping as the sails fill or get rolled up.
func _sails() -> PackedFloat32Array:
	var canvas := _silence(1.0)
	for flap: Array in [[0.0, 1.0], [0.15, 0.6], [0.36, 0.8], [0.52, 0.35]]:
		_mix(canvas, _fade(_even(_thin(_muffle(_hiss(0.3), 620.0), 90.0)), 0.012, 0.045), flap[0], flap[1])
		_mix(canvas, _fade(_even(_thin(_muffle(_hiss(0.2), 3800.0), 1200.0)), 0.004, 0.02), flap[0], flap[1] * 0.25)
	return canvas


## A ship's bell, rung twice.
func _bell() -> PackedFloat32Array:
	var bell := _silence(3.6)
	for strike in 2:
		for part: Array in [[0.5, 0.25], [1.0, 1.0], [1.19, 0.7], [1.5, 0.4], [2.0, 0.55], [2.74, 0.35], [3.76, 0.22], [5.4, 0.12]]:
			var hz: float = 560.0 * part[0]
			_mix(bell, _fade(_glide(hz, hz, 3.1), 0.001, 0.75 / part[0] ** 0.75), strike * 0.36, part[1])
	return bell


## A horn from the skeletons' ship. Two notes that don't quite fit together sound wrong,
## which is what makes it creepy.
func _horn() -> PackedFloat32Array:
	var horn := _silence(3.0)
	for voice: Array in [[146.8, 1.0], [155.6, 0.45], [73.4, 0.6]]:
		var phase := 0.0
		for i in horn.size():
			var t := float(i) / RATE
			phase += TAU * voice[0] * (1.0 - 0.09 * exp(-t * 7.0) + 0.004 * sin(t * 30.0)) / RATE
			var push := smoothstep(0.0, 0.4, t) * (1.0 - smoothstep(1.9, 2.9, t))
			var brass := 0.0
			for k in range(1, 8): # louder blowing brings out the higher parts
				brass += sin(phase * k) * push ** (0.6 + 0.35 * k) / k ** 0.8
			horn[i] += brass * voice[1]
	return _squash(horn, 0.5)


# --- You ------------------------------------------------------------------------------

func _step_sand() -> PackedFloat32Array:
	var step := _silence(0.24)
	var grit := _even(_thin(_muffle(_hiss(0.2), 3000.0), 450.0))
	_mix(step, _fade(grit.duplicate(), 0.012, 0.025), 0.0, 1.0) # heel, then toe
	_mix(step, _fade(grit, 0.02, 0.03), 0.07, 0.6)
	return step


func _step_wood() -> PackedFloat32Array:
	var step := _knock([92.0, 205.0, 430.0], [0.14, 0.1, 0.05], 0.26)
	_mix(step, _fade(_even(_muffle(_hiss(0.1), 1600.0)), 0.002, 0.012), 0.0, 0.12)
	return step


func _step_water() -> PackedFloat32Array:
	var step := _silence(0.5)
	_mix(step, _fade(_even(_thin(_muffle(_hiss(0.4), 2200.0), 420.0)), 0.03, 0.07), 0.0, 1.0)
	_mix(step, _drops(6, 0.06, 0.4), 0.0, 0.4)
	return step


func _coins() -> PackedFloat32Array:
	var purse := _silence(0.75)
	for i in 8:
		var hz := _random.randf_range(2700.0, 4100.0)
		var start := 0.38 * float(i) / 8.0 + _random.randf() * 0.03
		for part: Array in [[1.0, 1.0], [1.47, 0.6], [2.09, 0.45], [2.56, 0.3]]:
			if hz * part[0] < RATE * 0.45:
				_mix(purse, _fade(_glide(hz * part[0], hz * part[0], 0.3), 0.0005, 0.05 / part[0] ** 0.5), start, part[1] * _random.randf_range(0.5, 1.0))
	return purse


## Hauling something wet over the side.
func _pickup() -> PackedFloat32Array:
	var crate := _silence(0.8)
	_mix(crate, _knock([130.0, 290.0, 520.0], [0.16, 0.12, 0.07], 0.4), 0.0, 1.0)
	_mix(crate, _knock([150.0, 340.0, 610.0], [0.12, 0.08, 0.05], 0.3), 0.13, 0.5)
	_mix(crate, _drops(10, 0.05, 0.7), 0.0, 0.22)
	return crate


func _dig() -> PackedFloat32Array:
	var spade := _silence(0.75)
	var scrape := _even(_thin(_muffle(_hiss(0.35), 3400.0), 500.0))
	var grain := 0.0
	for i in scrape.size(): # uneven, because there are stones in it
		if i % 90 == 0:
			grain = _random.randf_range(0.3, 1.0)
		scrape[i] *= grain * sin(PI * float(i) / scrape.size())
	_mix(spade, scrape, 0.0, 0.8)
	_mix(spade, _knock([78.0, 150.0], [0.16, 0.1], 0.3), 0.04, 0.9)
	_mix(spade, _fade(_even(_muffle(_hiss(0.25), 1400.0)), 0.02, 0.05), 0.45, 0.35) # the dirt lands
	return spade


## A little run up a D major chord.
func _treasure() -> PackedFloat32Array:
	var cheer := _silence(2.6)
	var notes: Array[float] = [62, 66, 69, 74, 78, 81]
	for i in notes.size():
		_mix(cheer, _pluck(notes[i], 1.6), i * 0.085, 0.7)
	for note: float in [50, 62, 69, 74, 78]:
		_mix(cheer, _pluck(note, 1.9), 0.62, 0.55)
	return cheer


func _paper() -> PackedFloat32Array:
	var page := _even(_thin(_hiss(0.5), 2300.0))
	var level := 0.0
	var goal := 0.0
	for i in page.size():
		if i % 160 == 0:
			goal = _random.randf() ** 2.0
		level += (goal - level) * 0.02
		page[i] *= level * sin(PI * float(i) / page.size())
	return page


func _sizzle() -> PackedFloat32Array:
	return _fade(_even(_thin(_hiss(1.1), 2600.0)), 0.01, 0.25)


func _click() -> PackedFloat32Array:
	return _knock([1250.0, 2350.0], [0.035, 0.02], 0.07)


# --- On land --------------------------------------------------------------------------

func _fire() -> PackedFloat32Array:
	var fire := _even(_join(_muffle(_muffle(_hiss(6.0), 170.0), 260.0), 5.0), 0.16)
	for i in 95: # crackles
		var snap := _fade(_thin(_hiss(0.03), _random.randf_range(500.0, 2500.0)), 0.0004, _random.randf_range(0.001, 0.005))
		_mix(fire, snap, _random.randf() * 5.0, 1.1 * _random.randf() ** 3.0, true)
	return fire


## The volcano: a rumble you can feel, and slow heavy bubbles.
func _lava() -> PackedFloat32Array:
	var rumble := _even(_join(_muffle(_muffle(_hiss(9.0), 85.0), 130.0), 8.0), 0.5)
	for i in 26:
		var from := _random.randf_range(55.0, 110.0)
		_mix(rumble, _fade(_glide(from, from * 1.8, 0.3), 0.04, 0.07), _random.randf() * 8.0, _random.randf_range(0.3, 1.0), true)
	return rumble


## The stone circle: low notes that drift in and out, and whispering.
func _stones() -> PackedFloat32Array:
	const SECONDS := 10.0
	var hum := _silence(SECONDS)
	var whisper := _even(_join(_thin(_muffle(_hiss(SECONDS + 1.5), 3200.0), 1500.0), SECONDS))
	for note: Array in [[110.0, 1], [110.4, 2], [164.8, 3], [220.2, 2], [277.2, 5]]:
		var hz := roundf(note[0] * SECONDS) / SECONDS # a whole number of waves, so it joins up
		for i in hum.size():
			var t := float(i) / RATE
			hum[i] += sin(TAU * hz * t) * (0.6 + 0.4 * sin(TAU * note[1] * t / SECONDS + hz)) * 110.0 / hz
	for i in hum.size():
		var t := TAU * i / hum.size()
		hum[i] += whisper[i] * 0.3 * maxf(sin(3.0 * t) * sin(23.0 * t), 0.0)
	return hum


func _hammer() -> PackedFloat32Array:
	var tap := _knock([190.0, 640.0, 1230.0, 2150.0], [0.08, 0.06, 0.05, 0.03], 0.2)
	_mix(tap, _fade(_even(_muffle(_hiss(0.05), 5000.0)), 0.0004, 0.003), 0.0, 0.4)
	return tap


# --- On foot --------------------------------------------------------------------------

## A blade going through the air.
func _swing() -> PackedFloat32Array:
	var air := _hiss(0.42)
	var low := 0.0
	var band := 0.0
	for i in air.size():
		var along := float(i) / air.size()
		var bend := 2.0 * sin(PI * lerpf(500.0, 2100.0, sin(PI * along ** 0.8)) / RATE)
		low += bend * band
		band += bend * (air[i] - low - 0.7 * band)
		air[i] = band * sin(PI * along) ** 2.0
	return air


## Leather, then a click of metal.
func _equip() -> PackedFloat32Array:
	var sound := _silence(0.5)
	_mix(sound, _fade(_even(_thin(_muffle(_hiss(0.3), 2400.0), 700.0)), 0.09, 0.05), 0.0, 0.5)
	_mix(sound, _knock([1650.0, 2900.0, 4300.0], [0.2, 0.14, 0.09], 0.3), 0.16, 0.45)
	return sound


## Steel hitting something that isn't a skeleton.
func _thud() -> PackedFloat32Array:
	var knock := _knock([150.0, 270.0, 520.0], [0.12, 0.09, 0.05], 0.35)
	_mix(knock, _fade(_even(_muffle(_hiss(0.2), 1600.0)), 0.001, 0.025), 0.0, 0.6)
	return knock


func _pistol() -> PackedFloat32Array:
	var bang := _silence(1.3)
	_mix(bang, _fade(_even(_muffle(_hiss(0.06), 3000.0)), 0.001, 0.012), 0.0, 0.35) # the flint
	_mix(bang, _fade(_even(_muffle(_hiss(0.3), 6500.0)), 0.0006, 0.022), 0.03, 1.6)
	_mix(bang, _fade(_glide(230.0, 70.0, 0.5), 0.001, 0.07), 0.03, 1.8)
	_mix(bang, _fade(_even(_muffle(_muffle(_hiss(1.2), 700.0), 900.0)), 0.004, 0.16), 0.03, 0.7)
	return _squash(bang, 0.9)


func _blast() -> PackedFloat32Array:
	var bang := _silence(1.8)
	_mix(bang, _fade(_even(_muffle(_hiss(0.4), 4800.0)), 0.0008, 0.04), 0.0, 1.7)
	_mix(bang, _fade(_glide(165.0, 48.0, 0.9), 0.001, 0.16), 0.0, 2.2)
	_mix(bang, _fade(_even(_muffle(_muffle(_hiss(1.7), 420.0), 600.0)), 0.004, 0.26), 0.0, 1.0)
	return _squash(bang, 0.9)


func _anvil() -> PackedFloat32Array:
	var ring := _knock([1320.0, 2210.0, 3480.0, 4950.0], [1.7, 1.2, 0.7, 0.4], 1.5)
	_mix(ring, _fade(_even(_muffle(_hiss(0.05), 6000.0)), 0.0004, 0.004), 0.0, 0.5)
	return ring


## Two blades.
func _clash() -> PackedFloat32Array:
	var ring := _knock([1890.0, 3120.0, 4470.0, 6260.0], [0.55, 0.4, 0.26, 0.16], 0.8)
	_mix(ring, _fade(_even(_thin(_hiss(0.2), 2200.0)), 0.0005, 0.02), 0.0, 0.8)
	_mix(ring, _knock([2350.0, 3890.0], [0.2, 0.12], 0.3), 0.045, 0.4) # they slide off each other
	return ring


## A blade on bone.
func _crack() -> PackedFloat32Array:
	var knock := _knock([540.0, 1010.0, 1720.0], [0.1, 0.07, 0.045], 0.3)
	_mix(knock, _fade(_even(_muffle(_hiss(0.12), 4200.0)), 0.0005, 0.012), 0.0, 0.9)
	_mix(knock, _knock([130.0], [0.12], 0.2), 0.0, 0.6)
	return knock


func _one_bone() -> PackedFloat32Array:
	var note := _random.randf_range(420.0, 1150.0)
	return _knock([note, note * 1.72, note * 2.9], [0.09, 0.06, 0.035], 0.2)


## A skeleton falling to pieces.
func _bones() -> PackedFloat32Array:
	var pile := _silence(1.5)
	for i in 17:
		var when := 0.95 * pow(i / 16.0, 1.25)
		_mix(pile, _one_bone(), when, _random.randf_range(0.35, 1.0) * lerpf(1.0, 0.3, i / 16.0))
	_mix(pile, _fade(_even(_muffle(_hiss(0.9), 1500.0)), 0.02, 0.25), 0.05, 0.25)
	return pile


## Teeth chattering.
func _rattle() -> PackedFloat32Array:
	var teeth := _silence(0.75)
	for i in 13:
		var note := _random.randf_range(1050.0, 1350.0)
		_mix(teeth, _knock([note, note * 1.9], [0.035, 0.02], 0.08), i * 0.047, 0.45 + 0.55 * sin(PI * i / 12.0))
	return teeth


## Three knocks on the outside of a hull, from somebody with no skin on their knuckles.
func _knocks() -> PackedFloat32Array:
	var hull := _silence(1.9)
	for i in 3:
		var loud: float = [0.85, 0.8, 1.0][i]
		_mix(hull, _knock([92.0, 148.0, 236.0, 410.0], [0.2, 0.15, 0.1, 0.06], 0.6), i * 0.46, loud)
		_mix(hull, _knock([1180.0, 2240.0], [0.018, 0.01], 0.05), i * 0.46, 0.35 * loud)
	return hull


## A blow landing on you.
func _hurt() -> PackedFloat32Array:
	var thump := _silence(0.45)
	_mix(thump, _fade(_glide(190.0, 62.0, 0.4), 0.002, 0.07), 0.0, 1.3)
	_mix(thump, _fade(_even(_muffle(_hiss(0.2), 900.0)), 0.001, 0.035), 0.0, 0.8)
	return _squash(thump, 0.9)


## The ground shaking.
func _rumble() -> PackedFloat32Array:
	var deep := _even(_muffle(_muffle(_hiss(3.2), 95.0), 130.0))
	for i in deep.size():
		var t := float(i) / RATE
		deep[i] *= smoothstep(0.0, 0.35, t) * smoothstep(3.2, 1.4, t) * (0.75 + 0.25 * sin(TAU * 7.0 * t))
	for i in 9: # stones
		_mix(deep, _knock([_random.randf_range(120.0, 300.0)], [0.12], 0.25), _random.randf_range(0.1, 2.2), _random.randf_range(0.1, 0.4))
	return _squash(deep, 1.2)


## A cracked bell, a long way down.
func _toll() -> PackedFloat32Array:
	var bell := _knock([98.0, 196.6, 233.4, 294.0, 391.0, 523.0], [4.5, 3.6, 2.8, 2.0, 1.4, 0.8], 3.4)
	_mix(bell, _fade(_even(_muffle(_hiss(0.1), 1200.0)), 0.001, 0.012), 0.0, 0.3)
	return bell


# --- Under the mountain ---------------------------------------------------------------

## Air moving a long way off, and drips that echo.
func _cave() -> PackedFloat32Array:
	const SECONDS := 14.0
	var air := _even(_join(_muffle(_muffle(_hiss(SECONDS + 1.5), 160.0), 240.0), SECONDS), 0.4)
	for i in air.size():
		air[i] *= 0.7 + 0.3 * sin(TAU * 2.0 * i / air.size())
	for i in 13:
		var when := _random.randf() * SECONDS
		var note := _random.randf_range(900.0, 1900.0)
		var loud := _random.randf_range(0.12, 0.4)
		for echo in 4:
			_mix(air, _fade(_glide(note, note * 1.35, 0.09), 0.002, 0.018 + 0.01 * echo), when + echo * 0.19, loud * pow(0.42, echo), true)
	return air


## Powder going up in a closed room.
func _boom() -> PackedFloat32Array:
	var bang := _silence(2.6)
	_mix(bang, _fade(_even(_muffle(_hiss(0.3), 2600.0)), 0.001, 0.04), 0.0, 1.5)
	_mix(bang, _fade(_glide(96.0, 28.0, 1.5), 0.003, 0.34), 0.0, 2.8)
	_mix(bang, _fade(_even(_muffle(_muffle(_hiss(1.6), 420.0), 520.0)), 0.01, 0.26), 0.0, 1.6)
	for echo in 3:
		_mix(bang, _fade(_even(_muffle(_muffle(_hiss(1.2), 190.0), 260.0)), 0.03, 0.3), 0.22 + echo * 0.27, 0.7 * pow(0.55, echo))
	for i in 14: # bits coming down again
		_mix(bang, _knock([_random.randf_range(300.0, 1400.0)], [0.03], 0.08), _random.randf_range(0.35, 1.7), _random.randf_range(0.05, 0.2))
	return _squash(bang, 1.0)


## Fire rushing out of something.
func _flames() -> PackedFloat32Array:
	var rush := _thin(_muffle(_hiss(1.15), 1500.0), 140.0)
	for i in rush.size():
		var t := float(i) / RATE
		rush[i] *= smoothstep(0.0, 0.09, t) * smoothstep(1.15, 0.35, t) * (0.7 + 0.3 * sin(TAU * 21.0 * t + sin(TAU * 7.0 * t)))
	rush = _even(rush)
	_mix(rush, _fade(_glide(105.0, 62.0, 0.8), 0.03, 0.2), 0.0, 0.9)
	return rush


## An iron gate hitting the floor.
func _clang() -> PackedFloat32Array:
	var gate := _knock([148.0, 233.0, 371.0, 588.0, 902.0, 1430.0, 2210.0], [0.55, 0.6, 0.45, 0.4, 0.3, 0.2, 0.12], 1.6)
	_mix(gate, _fade(_even(_muffle(_hiss(0.2), 1800.0)), 0.001, 0.03), 0.0, 1.0)
	_mix(gate, _fade(_glide(86.0, 44.0, 0.4), 0.002, 0.1), 0.0, 1.4)
	for i in 5: # it bounces
		_mix(gate, _knock([233.0, 588.0, 1430.0], [0.16, 0.12, 0.07], 0.4), 0.09 + 0.055 * i, 0.4 * pow(0.6, i))
	return gate


func _chains() -> PackedFloat32Array:
	var chain := _silence(1.9)
	for i in 34:
		var note := _random.randf_range(1500.0, 2900.0)
		_mix(chain, _knock([note, note * 1.47, note * 2.3], [0.045, 0.03, 0.02], 0.1), 0.02 + i * 0.05 + _random.randf_range(-0.012, 0.012), _random.randf_range(0.25, 0.8))
	_mix(chain, _fade(_even(_muffle(_hiss(1.8), 420.0)), 0.15, 0.6), 0.0, 0.35)
	return chain


## A pot in pieces.
func _shatter() -> PackedFloat32Array:
	var pot := _knock([420.0, 980.0, 1740.0], [0.05, 0.045, 0.03], 0.75)
	_mix(pot, _fade(_even(_thin(_hiss(0.12), 1600.0)), 0.0005, 0.018), 0.0, 0.9)
	for i in 16:
		var note := _random.randf_range(1700.0, 5200.0)
		_mix(pot, _knock([note, note * 1.6], [0.022, 0.014], 0.07), 0.02 + 0.55 * pow(_random.randf(), 1.6), _random.randf_range(0.12, 0.5))
	return pot


## Stones sliding down a heap.
func _crumble() -> PackedFloat32Array:
	var fall := _fade(_even(_muffle(_hiss(1.3), 700.0)), 0.02, 0.35)
	for i in 22:
		var note := _random.randf_range(130.0, 620.0)
		_mix(fall, _knock([note, note * 2.1], [0.05, 0.025], 0.14), pow(_random.randf(), 1.5) * 1.1, _random.randf_range(0.3, 1.0))
	return _squash(fall, 0.8)


## Something heavy being dragged over stone.
func _grind() -> PackedFloat32Array:
	var drag := _muffle(_thin(_hiss(1.5), 90.0), 480.0)
	for i in drag.size():
		var t := float(i) / RATE
		drag[i] *= smoothstep(0.0, 0.12, t) * smoothstep(1.5, 1.1, t) * (0.55 + 0.45 * absf(sin(TAU * 13.0 * t + 2.0 * sin(TAU * 3.0 * t))))
	drag = _even(drag)
	_mix(drag, _fade(_glide(58.0, 52.0, 1.4), 0.1, 0.5), 0.0, 0.8)
	return drag


func _spikes() -> PackedFloat32Array:
	var points := _knock([2350.0, 3710.0, 5200.0], [0.09, 0.07, 0.05], 0.5)
	_mix(points, _fade(_even(_thin(_hiss(0.18), 2400.0)), 0.004, 0.03), 0.0, 0.8)
	_mix(points, _knock([210.0, 460.0], [0.05, 0.03], 0.2), 0.05, 1.0)
	return points


## Boots on rock.
func _step_stone() -> PackedFloat32Array:
	var step := _knock([170.0, 420.0, 1150.0], [0.028, 0.018, 0.008], 0.2)
	_mix(step, _fade(_even(_thin(_muffle(_hiss(0.12), 2600.0), 500.0)), 0.004, 0.02), 0.01, 0.5)
	return step


## A long breath with a voice in it.
func _ghost() -> PackedFloat32Array:
	const SECONDS := 2.8
	var moan := _silence(SECONDS)
	var breath := _even(_thin(_muffle(_hiss(SECONDS), 1300.0), 420.0))
	var turn := 0.0
	for i in moan.size():
		var t := float(i) / RATE
		var hz := 210.0 + 70.0 * sin(PI * t / SECONDS) + 6.0 * sin(TAU * 5.2 * t)
		turn += TAU * hz / RATE
		var swell := sin(PI * minf(t / SECONDS, 1.0)) ** 1.4
		moan[i] = swell * (0.5 * sin(turn) + 0.22 * sin(turn * 2.02) + 0.12 * sin(turn * 2.98) + breath[i] * 0.3)
	return moan


## A small bell with one clear note.
func _chime() -> PackedFloat32Array:
	var bell := _knock([330.0, 662.0, 991.0, 1390.0, 2050.0], [1.5, 1.0, 0.7, 0.4, 0.2], 2.4)
	_mix(bell, _fade(_even(_muffle(_hiss(0.05), 3000.0)), 0.001, 0.006), 0.0, 0.25)
	return bell


## Taking a brand: a chord that climbs out of nothing.
func _power() -> PackedFloat32Array:
	var chord := _silence(2.6)
	for i in 7:
		var note: float = [110.0, 165.0, 220.0, 330.0, 440.0, 554.4, 660.0][i]
		_mix(chord, _fade(_glide(note * 0.97, note, 2.2), 0.25, 0.55), i * 0.07, 0.75 / (1.0 + i * 0.3))
	_mix(chord, _fade(_even(_thin(_hiss(1.5), 3000.0)), 0.4, 0.3), 0.1, 0.22)
	return chord


# --- Supplies -------------------------------------------------------------------------

## A cannonball going through a sail. Cloth tears one thread at a time, faster and faster.
func _rip() -> PackedFloat32Array:
	var tear := _silence(0.75)
	_mix(tear, _fade(_even(_muffle(_hiss(0.2), 700.0)), 0.002, 0.035), 0.0, 1.0) # the ball
	var when := 0.02
	while when < 0.5:
		var along := when / 0.5
		_mix(tear, _fade(_even(_thin(_muffle(_hiss(0.02), 5200.0), lerpf(900.0, 1900.0, along))), 0.0008, 0.0035), when, lerpf(0.9, 0.4, along) * _random.randf_range(0.5, 1.0))
		when += _random.randf_range(0.004, 0.011)
	_mix(tear, _sails(), 0.2, 0.3)
	return tear


## An axe in a tree.
func _chop() -> PackedFloat32Array:
	var cut := _knock([170.0, 330.0, 610.0, 1040.0], [0.11, 0.08, 0.05, 0.03], 0.35)
	_mix(cut, _fade(_even(_muffle(_hiss(0.12), 3800.0)), 0.0005, 0.011), 0.0, 0.75)
	for i in 4: # chips
		var hz := _random.randf_range(1100.0, 2600.0)
		_mix(cut, _knock([hz], [0.03], 0.06), _random.randf_range(0.05, 0.2), _random.randf_range(0.05, 0.16))
	return cut


## Iron balls knocking together.
func _balls() -> PackedFloat32Array:
	var pile := _silence(1.1)
	for i in 6:
		var hz := _random.randf_range(690.0, 900.0)
		var when := 0.1 * i + _random.randf() * 0.05
		_mix(pile, _knock([hz, hz * 2.31, hz * 3.94], [0.16, 0.1, 0.05], 0.3), when, _random.randf_range(0.5, 1.0) * lerpf(1.0, 0.6, i / 5.0))
		_mix(pile, _knock([105.0], [0.12], 0.2), when, 0.7)
	return pile


## Planks being picked up.
func _lumber() -> PackedFloat32Array:
	var stack := _silence(0.9)
	for i in 5:
		var hz := _random.randf_range(210.0, 380.0)
		_mix(stack, _knock([hz, hz * 2.4, hz * 4.7], [0.13, 0.08, 0.04], 0.3), 0.11 * i + _random.randf() * 0.05, _random.randf_range(0.45, 1.0))
	_mix(stack, _fade(_even(_thin(_muffle(_hiss(0.4), 1800.0), 300.0)), 0.08, 0.09), 0.05, 0.22)
	return stack


## Heavy cloth being gathered up.
func _canvas() -> PackedFloat32Array:
	var cloth := _silence(0.8)
	for sweep: Array in [[0.0, 0.8], [0.22, 1.0], [0.46, 0.6]]:
		_mix(cloth, _fade(_even(_thin(_muffle(_hiss(0.3), 1500.0), 220.0)), 0.07, 0.05), sweep[0], sweep[1])
		_mix(cloth, _fade(_even(_thin(_muffle(_hiss(0.2), 5200.0), 1800.0)), 0.05, 0.03), sweep[0] + 0.02, sweep[1] * 0.22)
	return cloth


# --- Animals --------------------------------------------------------------------------

func _gull() -> PackedFloat32Array:
	var cry := _silence(2.4)
	for note: Array in [[0.0, 0.42, 1.0], [0.52, 0.3, 0.92], [0.88, 0.28, 0.9], [1.22, 0.26, 0.86], [1.55, 0.3, 0.8]]:
		_mix(cry, _voice(note[1], [780.0 * note[2], 1320.0 * note[2], 1150.0 * note[2], 820.0 * note[2]], 62.0, 0.35), note[0], note[2])
	return cry


func _parrot() -> PackedFloat32Array:
	var squawk := _silence(1.0)
	_mix(squawk, _voice(0.32, [1500.0, 2150.0, 1900.0, 1300.0], 110.0, 0.7), 0.0, 1.0)
	_mix(squawk, _voice(0.22, [1700.0, 2300.0, 1500.0], 120.0, 0.7), 0.42, 0.8)
	return squawk


func _cluck() -> PackedFloat32Array:
	var hen := _silence(1.0)
	for note: Array in [[0.0, 0.07, 1.0], [0.16, 0.07, 0.95], [0.31, 0.08, 1.05]]:
		_mix(hen, _voice(note[1], [420.0 * note[2], 520.0 * note[2], 330.0], 0.0, 0.0), note[0], 0.8)
	_mix(hen, _voice(0.3, [420.0, 700.0, 820.0, 560.0], 45.0, 0.3), 0.5, 1.0)
	return hen


## It breathes out, then sings.
func _whale() -> PackedFloat32Array:
	var whale := _silence(6.0)
	_mix(whale, _fade(_even(_thin(_muffle(_hiss(1.8), 1300.0), 260.0)), 0.07, 0.4), 0.0, 0.8)
	var song := _voice(2.6, [135.0, 230.0, 190.0, 240.0, 105.0], 0.0, 0.0)
	_mix(whale, song, 2.0, 0.7)
	_mix(whale, _muffle(song.duplicate(), 400.0), 2.45, 0.35) # an echo
	_mix(whale, _muffle(song, 250.0), 2.95, 0.25)
	return whale


# --- Music ----------------------------------------------------------------------------

func _drums() -> PackedFloat32Array:
	const BEAT := 60.0 / 104.0
	var hide := _silence(BEAT * 16.0)
	var hits := "X..x..X.X..x.xx.X..x..X.x.x.xXXX"
	for i in hits.length():
		if hits[i] == ".":
			continue
		var strong := hits[i] == "X"
		_mix(hide, _fade(_glide(118.0 if strong else 165.0, 58.0 if strong else 88.0, 0.7), 0.002, 0.15), i * BEAT * 0.5, 1.0 if strong else 0.55, true)
		_mix(hide, _fade(_even(_muffle(_hiss(0.1), 1100.0)), 0.001, 0.014), i * BEAT * 0.5, 0.2, true)
	return hide


## "Drunken Sailor", a sea shanty nearly two hundred years old, so it belongs to everyone.
func _tune() -> PackedFloat32Array:
	const BEAT := 60.0 / 138.0
	# Each note is its number on a piano (60 is middle C), then how many beats it lasts.
	var verse := [69, 1, 69, 0.5, 69, 0.5, 69, 1, 69, 0.5, 69, 0.5, 69, 1, 62, 1, 65, 1, 69, 1,
			67, 1, 67, 0.5, 67, 0.5, 67, 1, 67, 0.5, 67, 0.5, 67, 1, 60, 1, 64, 1, 67, 1,
			69, 1, 69, 0.5, 69, 0.5, 69, 1, 69, 0.5, 69, 0.5, 69, 1, 71, 1, 72, 1, 74, 1,
			72, 1, 69, 1, 67, 1, 64, 1, 62, 2, 62, 2]
	var chorus := [69, 2, 69, 2, 69, 1, 62, 1, 65, 1, 69, 1, 67, 2, 67, 2, 67, 1, 60, 1, 64, 1, 67, 1,
			69, 2, 69, 2, 69, 1, 71, 1, 72, 1, 74, 1, 72, 1, 69, 1, 67, 1, 64, 1, 62, 2, 62, 2]
	var chords := [[38, 57, 62, 65], [38, 57, 62, 65], [36, 55, 60, 64], [36, 55, 60, 64],
			[38, 57, 62, 65], [38, 57, 62, 65], [45, 57, 60, 64], [38, 57, 62, 65]]
	var song := _silence(BEAT * 64.0 + 2.5)
	var beat := 0.0
	var melody := verse + chorus
	for i in range(0, melody.size(), 2):
		_mix(song, _pluck(melody[i], 1.5), beat * BEAT, 0.9)
		if beat >= 32.0: # someone joins in on the chorus
			_mix(song, _pluck(melody[i] + 12, 0.9), beat * BEAT + 0.012, 0.25)
		beat += melody[i + 1]
	for bar in 16:
		var chord: Array = chords[bar % 8]
		_mix(song, _pluck(chord[0], 1.7), bar * 4.0 * BEAT, 0.95)
		_mix(song, _pluck(chord[0] + 7, 1.4), (bar * 4.0 + 2.0) * BEAT, 0.6)
		for strum: float in [1.0, 3.0]:
			for i in range(1, 4):
				_mix(song, _pluck(chord[i], 0.9), (bar * 4.0 + strum) * BEAT + i * 0.012, 0.3)
	return song


# --- Building blocks ------------------------------------------------------------------

func _silence(seconds: float) -> PackedFloat32Array:
	var sound := PackedFloat32Array()
	sound.resize(int(seconds * RATE))
	return sound


func _hiss(seconds: float) -> PackedFloat32Array:
	var sound := _silence(seconds)
	for i in sound.size():
		sound[i] = _random.randf_range(-1.0, 1.0)
	return sound


## A pure tone that slides from one pitch to another.
func _glide(from: float, to: float, seconds: float) -> PackedFloat32Array:
	var sound := _silence(seconds)
	var phase := 0.0
	for i in sound.size():
		phase += TAU * lerpf(to, from, exp(-5.0 * i / sound.size())) / RATE
		sound[i] = sin(phase)
	return sound


## Takes away everything much higher than `hz`, like hearing it through a wall.
func _muffle(sound: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var share := 1.0 - exp(-TAU * hz / RATE)
	var level := 0.0
	for i in sound.size():
		level += (sound[i] - level) * share
		sound[i] = level
	return sound


## Takes away everything much lower than `hz`.
func _thin(sound: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var share := 1.0 - exp(-TAU * hz / RATE)
	var level := 0.0
	for i in sound.size():
		level += (sound[i] - level) * share
		sound[i] -= level
	return sound


## Rises quickly, then dies away. Both times are in seconds.
func _fade(sound: PackedFloat32Array, rise: float, fall: float) -> PackedFloat32Array:
	var tail := minf(0.02, 0.2 * sound.size() / RATE) # never stops with a click
	for i in sound.size():
		var t := float(i) / RATE
		sound[i] *= (t / rise if t < rise else exp((rise - t) / fall)) * minf((sound.size() - i) / (tail * RATE), 1.0)
	return sound


## Sets how loud a sound is on average.
func _even(sound: PackedFloat32Array, loudness := 1.0) -> PackedFloat32Array:
	var total := 0.0
	for value in sound:
		total += value * value
	var scale := loudness / maxf(sqrt(total / sound.size()), 0.00001)
	for i in sound.size():
		sound[i] *= scale
	return sound


## Adds one sound to another. `wraps` carries on from the start if it runs off the end.
func _mix(into: PackedFloat32Array, sound: PackedFloat32Array, at: float, loudness: float, wraps := false) -> void:
	var start := int(at * RATE)
	var room := into.size()
	for i in sound.size():
		var place := start + i
		if place >= room:
			if not wraps:
				return
			place %= room
		into[place] += sound[i] * loudness


## Cuts a sound down to `seconds`, and blends what's left over into its start so it can loop.
func _join(sound: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var size := int(seconds * RATE)
	var extra := sound.size() - size
	for i in extra:
		var share := 0.5 * PI * i / extra
		sound[i] = sound[i] * sin(share) + sound[size + i] * cos(share)
	sound.resize(size)
	return sound


## Rounds off the loudest parts, which makes a bang sound bigger.
func _squash(sound: PackedFloat32Array, drive: float) -> PackedFloat32Array:
	for i in sound.size():
		sound[i] = tanh(sound[i] * drive)
	return sound


## Something hard being hit. Each pitch rings on for its own number of seconds.
func _knock(pitches: Array[float], rings: Array[float], seconds: float) -> PackedFloat32Array:
	var sound := _silence(seconds)
	for i in pitches.size():
		_mix(sound, _fade(_glide(pitches[i] * 1.06, pitches[i], seconds), 0.0008, rings[i] * 0.3), 0.0, 1.0 / (1.0 + 0.45 * i))
	return sound


## Water drops: little tones that slide upwards.
func _drops(count: int, from: float, to: float) -> PackedFloat32Array:
	var sound := _silence(to + 0.1)
	for i in count:
		var hz := _random.randf_range(480.0, 1500.0)
		_mix(sound, _fade(_glide(hz, hz * 1.8, 0.06), 0.004, 0.012), lerpf(from, to, _random.randf() ** 1.5), _random.randf_range(0.2, 1.0))
	return sound


## Wood under strain. It sticks and slips over and over, `rate` times a second.
func _groan(seconds: float, rate: float, size: float) -> PackedFloat32Array:
	var sound := _silence(seconds)
	var next := 0.0
	while next < seconds - 0.1:
		var along := next / seconds
		var hz := 340.0 * size * (1.0 + 0.25 * sin(along * 5.0))
		var slip := _knock([hz, hz * 1.83, hz * 3.4], [0.06, 0.045, 0.03], 0.07)
		_mix(sound, slip, next, sin(PI * along) * _random.randf_range(0.5, 1.0))
		next += _random.randf_range(0.8, 1.25) / (rate * (1.0 + 1.1 * sin(PI * along)))
	return sound


## An animal's call. It slides through `pitches`, and `rattle` makes it hoarse.
func _voice(seconds: float, pitches: Array[float], rattle: float, hoarse: float) -> PackedFloat32Array:
	var sound := _silence(seconds)
	var phase := 0.0
	for i in sound.size():
		var along := float(i) / sound.size()
		var place := along * (pitches.size() - 1)
		var from := int(place)
		var hz := lerpf(pitches[from], pitches[from + 1], smoothstep(0.0, 1.0, place - from))
		phase += TAU * hz / RATE
		var value := 0.0
		for k in range(1, 7):
			if hz * k < RATE * 0.45:
				value += sin(phase * k) * [1.0, 0.85, 0.6, 0.35, 0.2, 0.1][k - 1]
		var rough := 1.0 - hoarse * (0.5 + 0.5 * sin(TAU * rattle * i / RATE)) if rattle > 0.0 else 1.0
		sound[i] = (value * rough + hoarse * 0.3 * _random.randf_range(-1.0, 1.0)) * sin(PI * along) ** 0.6
	return sound


var _plucked: Dictionary[String, PackedFloat32Array] = {}


## A plucked string. 60 is middle C, and each step up is one key on a piano.
func _pluck(note: float, seconds: float) -> PackedFloat32Array:
	var key := "%s %s" % [note, seconds]
	if key in _plucked:
		return _plucked[key]
	var hz := 440.0 * pow(2.0, (note - 69.0) / 12.0)
	var sound := _silence(seconds)
	for k in range(1, 11): # the higher parts of the sound die away sooner
		if hz * k > RATE * 0.45:
			break
		var loudness := absf(sin(PI * k * 0.22)) / k ** 1.15
		var fall := 0.62 * pow(220.0 / hz, 0.35) / (1.0 + 0.32 * (k - 1))
		var turn := TAU * hz * k * (1.0 + 0.0002 * k * k) / RATE # real strings are a touch sharp up there
		for i in sound.size():
			sound[i] += loudness * sin(turn * i) * exp(-i / (fall * RATE))
	_mix(sound, _fade(_thin(_hiss(0.03), 900.0), 0.001, 0.004), 0.0, 0.18) # the finger letting go
	for i in sound.size():
		sound[i] *= minf(i / (0.0015 * RATE), 1.0) * minf((sound.size() - i) / (0.05 * RATE), 1.0)
	_plucked[key] = sound
	return sound


# --- Saving ---------------------------------------------------------------------------

func _save(title: String, sound: PackedFloat32Array) -> void:
	var loops := title in LOOPS
	var top := 0.00001
	for value in sound:
		top = maxf(top, absf(value))
	var bytes := PackedByteArray()
	bytes.resize(sound.size() * 2)
	for i in sound.size():
		bytes.encode_s16(i * 2, int(sound[i] / top * 0.9 * 32767.0))

	var file := FileAccess.open(FOLDER + title + ".wav", FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + bytes.size() + (68 if loops else 0))
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1) # plain samples, not compressed
	file.store_16(1) # one speaker
	file.store_32(RATE)
	file.store_32(RATE * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(bytes.size())
	file.store_buffer(bytes)
	if loops: # tells Godot where to jump back to
		file.store_buffer("smpl".to_ascii_buffer())
		file.store_32(60)
		@warning_ignore("integer_division")
		for number: int in [0, 0, 1000000000 / RATE, 60, 0, 0, 0, 1, 0, 0, 0, 0, sound.size() - 1, 0, 0]:
			file.store_32(number)


# --- The bottom of the sea --------------------------------------------------------------

func _bubbles() -> PackedFloat32Array:
	var rise := _silence(1.3)
	for i in 34:
		var from := _random.randf_range(180.0, 620.0)
		_mix(rise, _fade(_glide(from, from * 2.1, 0.11), 0.01, 0.03), 0.95 * _random.randf() ** 1.4, _random.randf_range(0.15, 1.0))
	return rise


## Landing on a jellyfish.
func _boing() -> PackedFloat32Array:
	var jelly := _silence(0.9)
	_mix(jelly, _fade(_glide(95.0, 60.0, 0.2), 0.004, 0.06), 0.0, 1.2)
	var phase := 0.0
	var wobble := _silence(0.8)
	for i in wobble.size():
		var t := float(i) / RATE
		phase += TAU * (130.0 + 330.0 * smoothstep(0.0, 0.5, t) + 26.0 * sin(t * 62.0) * exp(-t * 3.0)) / RATE
		wobble[i] = (sin(phase) + 0.3 * sin(phase * 2.0)) * smoothstep(0.0, 0.02, t) * exp(-t * 6.0)
	_mix(jelly, wobble, 0.03, 0.9)
	return jelly


## A sting.
func _zap() -> PackedFloat32Array:
	var sting := _silence(0.6)
	for i in sting.size():
		var t := float(i) / RATE
		var buzz := fposmod(t * 118.0, 1.0) * 2.0 - 1.0
		sting[i] = buzz * 0.35 * exp(-t * 8.0) * (0.6 + 0.4 * signf(sin(t * 160.0)))
	for i in 26:
		_mix(sting, _fade(_even(_thin(_hiss(0.03), 2200.0)), 0.0005, 0.006), 0.4 * _random.randf() ** 1.5, _random.randf_range(0.3, 1.0))
	return _squash(sting, 0.9)


## A clam that's shut.
func _snap() -> PackedFloat32Array:
	var shell := _knock([150.0, 420.0, 940.0, 1630.0], [0.2, 0.12, 0.07, 0.04], 0.5)
	_mix(shell, _fade(_even(_muffle(_hiss(0.1), 5200.0)), 0.0006, 0.012), 0.0, 0.8)
	_mix(shell, _fade(_glide(300.0, 620.0, 0.14), 0.02, 0.04), 0.1, 0.25)
	return _squash(shell, 1.1)


## Somebody blowing into a big shell.
func _conch() -> PackedFloat32Array:
	var shell := _silence(1.9)
	var breath := _even(_muffle(_thin(_hiss(1.9), 300.0), 900.0))
	var phase := 0.0
	for i in shell.size():
		var t := float(i) / RATE
		var push := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.7, 1.8, t))
		phase += TAU * 262.0 * (1.0 - 0.05 * exp(-t * 16.0) + 0.003 * sin(t * 33.0)) / RATE
		shell[i] = (sin(phase) + 0.42 * push * sin(phase * 2.0) + 0.22 * push * push * sin(phase * 3.0) + 0.1 * push * push * sin(phase * 4.0)) * push + breath[i] * 0.1 * push
	return shell


## Something very big that doesn't want you here.
func _roar() -> PackedFloat32Array:
	const SECONDS := 2.6
	var throat := _silence(SECONDS)
	var phase := 0.0
	var wander := 0.0
	for i in throat.size():
		var t := float(i) / RATE
		if i % 60 == 0:
			wander = lerpf(wander, _random.randf_range(-1.0, 1.0), 0.5)
		phase = fposmod(phase + (62.0 - 20.0 * smoothstep(0.4, 2.4, t) + 9.0 * wander) / RATE, 1.0)
		throat[i] = (phase * 2.0 - 1.0) * (0.7 + 0.3 * sin(t * 140.0 + wander * 2.0)) * smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(1.5, 2.5, t))
	var roar := _silence(SECONDS)
	_mix(roar, _even(_muffle(_muffle(throat.duplicate(), 420.0), 700.0)), 0.0, 1.0)
	_mix(roar, _fade(_even(_thin(_muffle(throat, 1900.0), 600.0)), 0.2, 1.2), 0.0, 0.25)
	_mix(roar, _fade(_even(_muffle(_hiss(SECONDS), 800.0)), 0.3, 0.9), 0.0, 0.22)
	_mix(roar, _bubbles(), 0.9, 0.3)
	return _squash(roar, 1.1)
