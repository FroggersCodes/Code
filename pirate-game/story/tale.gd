class_name Tale
## Reads story/words.txt, which has every word of the story in it. People can change that file however they like, so
## nothing in here may ever stop the game: if something's missing, it says so and carries on.

const FILE := "res://story/words.txt"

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


## Just the first line. `filled_in` has what goes in the curly brackets.
static func line(title: String, filled_in := {}) -> String:
	return lines(title)[0].format(filled_in)


## Everything under a name as paragraphs, with an empty line between them.
static func page(title: String) -> String:
	return "\n".join(_under(title)).strip_edges()


static func has(title: String) -> bool:
	return not _under(title).is_empty()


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
