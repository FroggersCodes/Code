class_name Recording
extends RefCounted
## One line that an actor's recorded. Everybody has a different microphone, and leaves a bit of silence at both ends, so
## this listens to it first: where the talking starts and stops, how loud it is, and when their mouth would be open.

const STEP := 1.0 / 30.0 # seconds
const EVERY := 8 # it doesn't have to look at every single sample
const EVEN := 0.16 # how loud everybody ends up
const MOST := 12.0 # times louder. More than that and you'd only hear the hiss.
const RUN := 3 # this many steps in a row are somebody talking. Anything shorter is them clicking on "record".

var stream: AudioStream
var start := 0.0 # seconds into the file
var length := 0.0 # seconds, without the silence
var gain := 1.0
var peak := 0.0 # 1.0 is as loud as a file can be
var loudness := 0.0 # on average, while they're talking

var _levels := PackedFloat32Array()
var _told := PackedFloat32Array() # how much of the line you've heard after each step, from 0 to 1


static func of(sound: AudioStream) -> Recording:
	var recording := Recording.new()
	recording.stream = sound
	recording._listen()
	return recording


func _listen() -> void:
	var playback := stream.instantiate_playback()
	playback.start(0.0)
	var rate := AudioServer.get_mix_rate()
	var samples := playback.mix_audio(1.0, int(stream.get_length() * rate))
	playback.stop()
	var per_step := int(rate * STEP)
	var all := PackedFloat32Array()
	for from in range(0, samples.size(), per_step):
		var sum := 0.0
		var count := 0
		for i in range(from, mini(from + per_step, samples.size()), EVERY):
			var level := (samples[i].x + samples[i].y) * 0.5
			sum += level * level
			count += 1
			peak = maxf(peak, absf(level))
		all.append(sqrt(sum / count))
	# Talking is anything that's a good deal louder than the room they're in.
	var loudest := 0.0
	for level in all:
		loudest = maxf(loudest, level)
	var quiet := maxf(loudest * 0.07, 0.002)
	var first := -1
	var last := -1
	var run := 0
	for i in all.size():
		run = run + 1 if all[i] > quiet else 0
		if run >= RUN:
			first = i - RUN + 1 if first < 0 else first
			last = i
	if first < 0:
		length = stream.get_length()
		return
	first = maxi(first - 2, 0)
	last = mini(last + 5, all.size() - 1) # the end of a word is quieter than the rest of it
	_levels = all.slice(first, last + 1)
	start = first * STEP
	length = minf(_levels.size() * STEP, stream.get_length() - start)
	var sum := 0.0
	var loud := 0
	for level in _levels:
		if level > quiet:
			sum += level * level
			loud += 1
		_told.append(loud)
	for i in _told.size():
		_told[i] /= loud
	loudness = sqrt(sum / loud)
	gain = minf(EVEN / loudness, MOST)


func is_silent() -> bool:
	return loudness < 0.0015


## How far open their mouth is at some moment, from 0 to 1.
func mouth(time: float) -> float:
	var at := int(time / STEP)
	if at < 0 or at >= _levels.size():
		return 0.0
	return clampf(_levels[at] / loudness * 0.75 - 0.08, 0.0, 1.0)


## How much of the line they've said by then, from 0 to 1. It waits while they take a breath.
func told(time: float) -> float:
	var at := int(time / STEP)
	return 1.0 if at >= _told.size() or time >= length else _told[maxi(at, 0)]
