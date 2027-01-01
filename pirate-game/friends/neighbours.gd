class_name Neighbours
extends Node
## Finds games on the same Wi-Fi. Whoever's looking shouts a question to every computer nearby, and
## any that are hosting a game answer it.

signal changed # there's somebody new, or somebody's gone

const PORT := 28470 # not the one the game itself uses
const PORTS := 4 # for when there are several games on one computer
const QUESTION := "PIRATES?"
const EVERY := 1.2 # seconds between shouts
const FORGETS := 8.0 # seconds without an answer. Wi-Fi loses a shout now and then.
const MOST := 12

var games: Array[Game] = []

var _ear: PacketPeerUDP # hears questions while you're hosting
var _voice: PacketPeerUDP # shouts them while you're looking
var _answer := Callable()
var _next_shout := 0.0


class Game:
	var address := ""
	var port := 0
	var version := 0
	var players := 0
	var title := "" # who's hosting it
	var heard_at := 0.0

	func is_full() -> bool:
		return players >= Party.MOST


## Answers anyone who's looking. `describe` returns the game's port, how many are in it and your name.
func answer_with(describe: Callable) -> void:
	_answer = describe
	for i in PORTS:
		_ear = PacketPeerUDP.new()
		if _ear.bind(PORT + i) == OK:
			return
	_ear = null


func stop_answering() -> void:
	if _ear:
		_ear.close()
	_ear = null


func look() -> void:
	if _voice:
		return
	games.clear()
	_next_shout = 0.0
	_voice = PacketPeerUDP.new()
	_voice.set_broadcast_enabled(true)
	if _voice.bind(0) != OK:
		_voice = null


func stop_looking() -> void:
	if _voice:
		_voice.close()
	_voice = null


func _process(delta: float) -> void:
	if _ear:
		_hear_questions()
	if _voice:
		_next_shout -= delta
		if _next_shout <= 0.0:
			_next_shout = EVERY
			_shout()
		_hear_answers()


## The addresses other computers know this one by.
static func own_addresses() -> PackedStringArray:
	var list := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			list.append(address)
	return list


func _shout() -> void:
	var places: Array[String] = ["255.255.255.255", "127.0.0.1"]
	for address in own_addresses():
		places.append(address.get_slice(".", 0) + "." + address.get_slice(".", 1) + "." + address.get_slice(".", 2) + ".255")
	for place in places:
		for i in PORTS:
			_voice.set_dest_address(place, PORT + i)
			_voice.put_packet(QUESTION.to_utf8_buffer())


func _hear_questions() -> void:
	while _ear.get_available_packet_count() > 0:
		var question := _ear.get_packet()
		if question.get_string_from_utf8() != QUESTION:
			continue
		var about: Array = _answer.call()
		_ear.set_dest_address(_ear.get_packet_ip(), _ear.get_packet_port())
		_ear.put_packet(("PIRATES|%d|%d|%d|%s" % [Party.VERSION, about[0], about[1], about[2]]).to_utf8_buffer())


func _hear_answers() -> void:
	var is_new := false
	while _voice.get_available_packet_count() > 0:
		var words := _voice.get_packet().get_string_from_utf8().split("|", true, 4)
		if words.size() != 5 or words[0] != "PIRATES" or not words[1].is_valid_int() or not words[2].is_valid_int() or not words[3].is_valid_int():
			continue
		var game := _game_at(_voice.get_packet_ip(), clampi(int(words[2]), 1, 65535), Party.tidy(words[4]))
		if not game:
			continue
		is_new = is_new or game.heard_at == 0.0 or game.players != int(words[3])
		game.version = int(words[1])
		game.players = clampi(int(words[3]), 1, Party.MOST)
		game.heard_at = Track.clock()
	for game: Game in games.duplicate():
		if Track.clock() - game.heard_at > FORGETS:
			games.erase(game)
			is_new = true
	if is_new:
		changed.emit()


## The same game can answer from two addresses if it's on this computer, so it goes by name and port.
func _game_at(address: String, port: int, title: String) -> Game:
	for game in games:
		if game.port == port and game.title == title and (game.address == address or address in own_addresses() or address == "127.0.0.1"):
			return game
	if games.size() >= MOST:
		return null
	var game := Game.new()
	game.address = address
	game.port = port
	game.title = title
	games.append(game)
	return game
