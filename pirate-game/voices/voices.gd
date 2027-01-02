class_name Voices
## Finds out whether somebody's recorded a line. Every line has a number, and a recording is any file in that
## character's folder with the number in its name, like voices/mags/mags_014.wav. A line that nobody's recorded just
## has words on the screen. voice_desk.tscn hands out the numbers.

const FOLDER := "res://voices/"
const NUMBERS := FOLDER + "numbers.txt"
const KINDS: Array[String] = ["wav", "ogg", "mp3"]
const BUS := "Voices"

static var _numbers: Dictionary[String, Dictionary] = {} # by who it is, and then what it says
static var _files: Dictionary[String, Dictionary] = {} # by who it is, and then the number


## Null if nobody's recorded it, or if you've turned the voices all the way down.
static func find(who: String, text: String) -> Recording:
	if who == "" or text == "" or not _can_be_heard():
		return null
	var file: String = files(who).get(number(who, text), "")
	var sound := load(file) as AudioStream if file != "" else null
	return Recording.of(sound) if sound else null


## Which number a line has, or 0.
static func number(who: String, text: String) -> int:
	if _numbers.is_empty():
		_numbers = read(FileAccess.get_file_as_string(NUMBERS))
	return _numbers.get(who, {}).get(key(text), 0)


## Commas and capitals don't make it a different line. Other words do.
static func key(text: String) -> String:
	var plain := ""
	for letter in text.to_lower():
		if letter.to_upper() != letter or letter.is_valid_int():
			plain += letter
	return plain


## All of somebody's recordings by number.
static func files(who: String) -> Dictionary:
	if not _files.has(who):
		_files[who] = {}
		for file in ResourceLoader.list_directory(FOLDER + who):
			if file.get_extension().to_lower() in KINDS and number_in(file) > 0:
				_files[who][number_in(file)] = FOLDER + who + "/" + file
	return _files[who]


## The first number in a name, so it doesn't matter what else is in it.
static func number_in(file: String) -> int:
	var digits := ""
	for letter in file.get_file():
		if letter.is_valid_int():
			digits += letter
		elif digits != "":
			break
	return int(digits)


## What's in numbers.txt: the number of every line, by who says it and what it says.
static func read(text: String) -> Dictionary[String, Dictionary]:
	var all: Dictionary[String, Dictionary] = {}
	var who := ""
	for line in text.replace("\r", "").split("\n"):
		if line.begins_with("["):
			who = line.trim_prefix("[").trim_suffix("]")
			all[who] = {}
		elif who != "" and " = " in line:
			all[who][key(line.get_slice(" = ", 1))] = int(line.get_slice(" = ", 0))
	return all


static func forget() -> void:
	_numbers = {}
	_files = {}


static func _can_be_heard() -> bool:
	return [BUS, "Master"].all(func(bus: String) -> bool: return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus)) > 0.001)
