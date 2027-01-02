class_name Tale
## Reads story/words.txt, which has every word of the story in it. People can change that file however they like, so
## nothing in here may ever stop the game: if something's missing, it says so and carries on.

const FILE := "res://story/words.txt"

## One thing that happens in a scene.
class Line:
	var who := "" # whoever's talking, if it says
	var text := ""
	var does: Array[String] = [] # what they do meanwhile, out of Gestures
	var later: Dictionary[int, String] = {} # and what they do once they've got to some letter
	var sees := "" # cuts to one of the things in Vision

static var _words: Dictionary[String, PackedStringArray] = {}


## Everything under a name, one line at a time, for speech bubbles and lists.
static func lines(title: String) -> Array[String]:
	var list: Array[String] = []
	for line in _under(title):
		if line != "":
			list.append(line.replace(" / ", "\n"))
	if list.is_empty():
		list.append("(There's nothing under [%s] in story/words.txt)" % title)
	return list


## Everything under a name as a scene. Before what they say there can be a name in capitals, like "MAGS:", and things
## that they do, like "(shrugs)". A line with a ">" in front shows you something else.
static func scene(title: String, filled_in := {}) -> Array[Line]:
	var list: Array[Line] = []
	for words in lines(title):
		list.append(as_line(words.format(filled_in)))
	return list


static func as_line(words: String) -> Line:
	var line := Line.new()
	words = words.strip_edges()
	if words.begins_with(">"):
		line.sees = words.trim_prefix(">").strip_edges().to_lower()
		return line
	var colon := words.find(":")
	if colon > 1 and words.left(colon) == words.left(colon).to_upper() and words.left(colon).to_lower() != words.left(colon):
		line.who = words.left(colon)
		words = words.substr(colon + 1).strip_edges()
	while words.begins_with("("):
		var what := words.substr(1, words.find(")") - 1).strip_edges().to_lower()
		if not Gestures.has(what):
			break
		line.does.append(what)
		words = words.substr(words.find(")") + 1).strip_edges()
	# They can do something else halfway through.
	var from := 0
	while words.find("(", from) >= 0 and words.find(")", from) > 0:
		var start := words.find("(", from)
		var end := words.find(")", start)
		var what := words.substr(start + 1, end - start - 1).to_lower()
		if Gestures.has(what):
			line.later[start] = what
			words = words.left(start) + words.substr(end + 1).strip_edges(true, false)
		else:
			from = end + 1
	line.text = words
	return line


## Just the first line. `filled_in` has what goes in the curly brackets.
static func line(title: String, filled_in := {}) -> String:
	return lines(title)[0].format(filled_in)


## Everything under a name as paragraphs, with an empty line between them.
static func page(title: String) -> String:
	return "\n".join(_under(title)).strip_edges()


static func has(title: String) -> bool:
	return not _under(title).is_empty()


## Every name there is, in order.
static func titles() -> Array[String]:
	_under("")
	return _words.keys()


static func _under(title: String) -> PackedStringArray:
	if _words.is_empty():
		_read(FileAccess.get_file_as_string(FILE))
	return _words.get(title, PackedStringArray())


static func _read(text: String) -> void:
	var title := ""
	for line in text.replace("\r", "").split("\n"):
		line = line.strip_edges()
		if line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			title = line.trim_prefix("[").trim_suffix("]").strip_edges()
			_words[title] = PackedStringArray()
		elif title != "":
			_words[title].append(line)
