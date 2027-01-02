extends Control
## For everybody who's recording voices. Open voice_desk.tscn and press F6, and it gives every line in story/words.txt
## a number, writes a script for each actor in voices/scripts/, and tells you what's been recorded so far and what's
## wrong with it. Do it again whenever you've changed the words or added recordings. Players never see this.

const SCRIPTS := Voices.FOLDER + "scripts/"
const SHARED := "crew" # scenes with several people in them that don't belong to anyone
const WORDS_A_MINUTE := 150.0
const WIDE := 84 # letters
const TOO_QUIET := 0.012
const GUIDE := """HOW TO RECORD

- Pick the quietest, softest room you've got. Beds, curtains and a cupboard full of clothes are all good.
  Kitchens and bathrooms echo.
- Keep the microphone about a hand away from your mouth, a bit to one side so that it doesn't catch
  your breath, and keep it there for every line.
- Do a few takes of each line, and keep the one you like best.
- Each line is its own file. Call it {file} for number 1, and so on. Anything with the right number
  in its name works.
- WAV is best. MP3 and OGG are fine too.
- Don't add any music, echo or other effects. You don't have to cut off the silence or make everything
  the same volume, because the game does that.
- Say the words as they're written. If something's hard to say, ask if it can be changed.
- (whispers) and things like that are what your character's doing. Don't read them out. You don't have
  to do all of it, but it should sound as if you are.
- Lines without a number are somebody else's. They're only there so that you know what's going on.
- "You" is the player, and so is "captain"."""

## One line for one actor.
class Cue:
	var number := 0
	var text := "" # what they say
	var shown := "" # and with what they do in between

## One thing that's printed in a script.
class Row:
	var cues: Array[Cue] = [] # several if it's a line with a name in it that isn't always the same one
	var other := "" # or somebody else does something

var _numbers: Dictionary[String, Dictionary] = {} # text by number, by who says it
var _actors: Array[String] = []
var _notes: Dictionary[String, String] = {}
var _names: Dictionary[String, Array] = {} # what can go in the curly brackets
var _hands: Array[String] = [] # everybody who could be MATE

@onready var _report: RichTextLabel = %Report


func _ready() -> void:
	%Open.pressed.connect(func() -> void: OS.shell_open(ProjectSettings.globalize_path(SCRIPTS)))
	var text := write()
	_report.text = text
	if DisplayServer.get_name() == "headless":
		print(text.replace("[b]", "").replace("[/b]", "").replace("[cell]", " ").replace("[/cell]", "").replace("[table=3]", "").replace("[/table]", ""))
		get_tree().quit()


## Does everything, and returns what there is to say about it.
func write() -> String:
	Voices.forget()
	_prepare()
	var report := ""
	var missing := 0
	var trouble: Array[String] = []
	DirAccess.make_dir_recursive_absolute(SCRIPTS)
	for who in _actors:
		DirAccess.make_dir_recursive_absolute(Voices.FOLDER + who)
		var script := _script_for(who)
		var numbers: Array[int] = []
		var words := 0
		for scene: Dictionary in script:
			for row: Row in scene.rows:
				for cue in row.cues:
					if cue.number not in numbers:
						numbers.append(cue.number)
						words += cue.text.split(" ", false).size()
		var minutes := maxi(roundi(words / WORDS_A_MINUTE), 1)
		_save(SCRIPTS + _name_of(who) + ".txt", _as_text(who, script, numbers.size(), minutes))
		var done := numbers.filter(func(number: int) -> bool: return Voices.files(who).has(number)).size()
		missing += numbers.size() - done
		report += "[cell][b]%s[/b]    [/cell][cell]%d of %d recorded    [/cell][cell]%d min of talking[/cell]\n" % [_name_of(who), done, numbers.size(), minutes]
		trouble.append_array(_problems(who, numbers))
	_save_numbers()
	Voices.forget()
	report = "[table=3]%s[/table]\n" % report
	report += "\n%s\n" % ("Everything's been recorded!" if missing == 0 else "%d to go. Lines that nobody's recorded only have words on the screen." % missing)
	if trouble:
		report += "\n[b]Something's wrong with these:[/b]\n%s\n" % "\n".join(trouble)
	return report


func _prepare() -> void:
	_numbers.clear()
	_actors.clear()
	var old := FileAccess.get_file_as_string(Voices.NUMBERS) if FileAccess.file_exists(Voices.NUMBERS) else ""
	var who := ""
	for line in old.replace("\r", "").split("\n"):
		if line.begins_with("["):
			who = line.trim_prefix("[").trim_suffix("]")
			_numbers[who] = {}
		elif who != "" and " = " in line:
			_numbers[who][int(line.get_slice(" = ", 0))] = line.get_slice(" = ", 1)
	for title in Tale.titles():
		if title.begins_with("actor."):
			_actors.append(title.trim_prefix("actor."))
			_numbers.get_or_add(_actors[-1], {})
	# A note right above a name says what's going on.
	var note: Array[String] = []
	for line in FileAccess.get_file_as_string(Tale.FILE).replace("\r", "").split("\n"):
		if line.begins_with("[") and note:
			_notes[line.trim_prefix("[").trim_suffix("]")] = " ".join(note)
		if line.begins_with("# ") and not line.begins_with("# =="):
			note.append(line.trim_prefix("#").strip_edges())
		else:
			note.clear()
	var world: Node = load("res://world/world.tscn").instantiate()
	var islands: Array[Island] = []
	for child in world.get_children():
		if child is Island:
			islands.append(child)
	_names = {"price": [str(Opening.BRIG.price)], "holes": ["2"], "island": [], "mate": []}
	_hands.clear()
	for village in islands:
		var hand := Shipmate.living_in(village.display_name)
		if hand:
			_hands.append(hand.id)
			_names.mate.append(hand.called)
			var first := Opening.first_island(islands, village.position).display_name
			if first not in _names.island:
				_names.island.append(first)
	world.free()


## Every scene that somebody's in.
func _script_for(who: String) -> Array[Dictionary]:
	var scenes: Array[Dictionary] = []
	for title in Tale.titles():
		var owner_of := title.get_slice(".", 0)
		if owner_of != SHARED and owner_of not in _actors:
			continue
		var rows: Array[Row] = []
		for words in Tale.lines(title):
			rows.append(_row(who, owner_of, words.replace("\n", " ")))
		if rows.any(func(row: Row) -> bool: return not row.cues.is_empty()):
			scenes.append({"title": title, "note": _notes.get(title, ""), "rows": rows})
	return scenes


func _row(who: String, owner_of: String, words: String) -> Row:
	var row := Row.new()
	var line := Tale.as_line(words)
	var speaker := line.who.to_lower() if line.who != "" else owner_of
	var shown := words.trim_prefix(line.who + ":").strip_edges()
	if line.sees != "":
		row.other = "[%s]" % ("Back to whoever's talking" if line.sees == "back" else "It goes dark" if line.sees == "black" else "On the screen: %s" % line.sees)
	elif line.who == Cutscene.YOU:
		row.other = "[The player: %s]" % ", ".join(line.does)
	elif line.text != "" and (speaker == who or (speaker == "mate" and who in _hands)):
		for version in _versions(shown):
			var cue := Cue.new()
			cue.shown = version
			cue.text = Tale.as_line(version).text
			cue.number = _number(who, cue.text)
			row.cues.append(cue)
	else:
		row.other = "%s: %s" % ["Whoever's second" if speaker == "mate" else _name_of(speaker), _versions(shown)[0]]
	return row


## The same line with everything that could be in its curly brackets.
func _versions(words: String) -> Array[String]:
	for what in _names:
		if "{%s}" % what in words:
			var list: Array[String] = []
			for each: String in _names[what]:
				list.append_array(_versions(words.replace("{%s}" % what, each)))
			return list
	return [words]


## A line keeps its number for as long as its words stay the same, and nobody else ever gets it.
func _number(who: String, text: String) -> int:
	var most := 0
	for number: int in _numbers[who]:
		most = maxi(most, number)
		if Voices.key(_numbers[who][number]) == Voices.key(text):
			_numbers[who][number] = text
			return number
	_numbers[who][most + 1] = text
	return most + 1


func _name_of(who: String) -> String:
	return Tale.line("actor." + who)


func _as_text(who: String, script: Array[Dictionary], count: int, minutes: int) -> String:
	var text := "%s\n%d lines, about %d minute%s of talking\n\n" % [_name_of(who).to_upper(), count, minutes, "" if minutes == 1 else "s"]
	for line in Tale.lines("actor." + who).slice(1):
		text += _wrap(line, "") + "\n"
	text += "\n\n%s\n" % GUIDE.replace("{file}", "%s_001.wav" % who)
	for scene in script:
		text += "\n%s\n%s\n\n" % ["-".repeat(WIDE), _wrap(scene.note if scene.note != "" else scene.title, "")]
		for row: Row in scene.rows:
			if row.cues.size() > 1:
				text += _wrap("[One of these, depending on the game. Please record all %d.]" % row.cues.size(), "        ") + "\n"
			for cue in row.cues:
				text += ("%5d   " % cue.number) + _wrap(cue.shown, "        ").strip_edges() + "\n\n"
			if row.other != "":
				text += _wrap(row.other, "              ") + "\n\n"
	return text


static func _wrap(text: String, margin: String) -> String:
	var lines: Array[String] = [margin]
	for word in text.split(" ", false):
		if lines[-1].length() + word.length() > WIDE and lines[-1] != margin:
			lines.append(margin)
		lines[-1] += word + " "
	return "\n".join(lines.map(func(line: String) -> String: return line.rstrip(" ")))


## What you'd want to know before somebody's gone home with their microphone.
func _problems(who: String, numbers: Array[int]) -> Array[String]:
	var list: Array[String] = []
	var folder := Voices.FOLDER + who + "/"
	var taken: Dictionary[int, String] = {}
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["import", "uid"] or file.begins_with("."):
			continue
		var number := Voices.number_in(file)
		var where := who + "/" + file
		if file.get_extension().to_lower() not in Voices.KINDS:
			list.append("%s: Godot can't play this kind of file. Save it as a WAV." % where)
		elif number == 0:
			list.append("%s: there's no number in its name." % where)
		elif not _numbers[who].has(number):
			list.append("%s: there's no line %d." % [where, number])
		elif number not in numbers:
			list.append("%s: the words have changed since then, so the game won't play it. It used to be: %s" % [where, _numbers[who][number]])
		elif taken.has(number):
			list.append("%s: %s has the same number, and only one of them gets played." % [where, taken[number]])
		elif not ResourceLoader.exists(folder + file):
			list.append("%s: Godot hasn't read this one yet. Go back to the editor for a moment and try again." % where)
		else:
			var recording := Recording.of(load(folder + file))
			if recording.is_silent():
				list.append("%s: there's nothing to hear in it." % where)
			elif recording.loudness < TOO_QUIET:
				list.append("%s: it's very quiet, so you'll hear the room as well. Get closer to the microphone." % where)
			elif recording.peak > 0.995:
				list.append("%s: it's so loud that it crackles. Turn the microphone down a bit." % where)
		taken[number] = file
	return list


func _save_numbers() -> void:
	var text := "# The number of every line that somebody can record. voice_desk.tscn writes this, and the game needs it.\n# Don't change it: a recording belongs to its number. Numbers of lines that aren't in the story any more stay here.\n"
	for who in _numbers:
		text += "\n[%s]\n" % who
		var order: Array = _numbers[who].keys()
		order.sort()
		for number: int in order:
			text += "%d = %s\n" % [number, _numbers[who][number]]
	_save(Voices.NUMBERS, text)


func _save(path: String, text: String) -> void:
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == text:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_warning("Couldn't write %s. Open the project in Godot and press F6 there." % path)
		return
	file.store_string(text)
