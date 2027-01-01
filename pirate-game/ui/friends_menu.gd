class_name FriendsMenu
extends Control
## Where you play with friends. You pick a name and a look here, then let friends join you, or find
## their game and join that.

signal closed
signal you_changed # your name or your look

const FADED := Color(0.97, 0.93, 0.84, 0.72)
const BAD := Color(1.0, 0.6, 0.45)

var _captain: Captain
var _party: Party
var _model: Person
var _behind: Control # the menu you came from

@onready var _name: LineEdit = %Name
@onready var _code: LineEdit = %Code
@onready var _problem: Label = %Problem


func _ready() -> void:
	%Before.pressed.connect(_change_look.bind(-1))
	%After.pressed.connect(_change_look.bind(1))
	_name.text_submitted.connect(func(_text: String) -> void: _name.release_focus())
	_name.focus_exited.connect(_change_name)
	%Host.pressed.connect(func() -> void:
		if not _party.host():
			_problem.text = "Another program is in the way. Restart your computer and try again.")
	_code.text_submitted.connect(func(_text: String) -> void: _join_by_code())
	%Join.pressed.connect(_join_by_code)
	%Cancel.pressed.connect(func() -> void: _party.leave())
	%Leave.pressed.connect(func() -> void: _party.leave())
	%Outside.pressed.connect(func() -> void:
		_party.front_door.open(_party.port)
		_refresh())
	for pair: Array in [[%CopyHome, %HomeCode], [%CopyOutside, %OutsideCode]]:
		var button: Button = pair[0]
		var code: Label = pair[1]
		button.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(code.text)
			button.text = "Copied!")
	%Close.pressed.connect(close)


func set_up(party: Party, captain: Captain) -> void:
	_party = party
	_captain = captain
	party.changed.connect(_refresh)
	party.neighbours.changed.connect(_refresh)
	party.front_door.answered.connect(_refresh)
	party.turned_away.connect(func(reason: String) -> void: _problem.text = reason)
	party.got_in.connect(func() -> void: if visible: close())


func open(behind: Control) -> void:
	_behind = behind
	behind.hide()
	_problem.text = ""
	_name.text = _captain.nickname
	show()
	_show_look()
	_party.neighbours.look()
	_refresh()
	%Close.grab_focus()


func close() -> void:
	_change_name()
	_party.neighbours.stop_looking()
	hide()
	_behind.show()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()


# --- You ------------------------------------------------------------------------------

func _change_name() -> void:
	_name.text = Party.tidy(_name.text)
	if _name.text != _captain.nickname:
		_captain.nickname = _name.text
		you_changed.emit()
		_refresh()


func _change_look(step: int) -> void:
	_captain.look = posmod(_captain.look + step, Person.LOOKS[Person.Kind.CAPTAIN])
	you_changed.emit()
	_show_look()


func _show_look() -> void:
	if _model and _model.look_seed == _captain.look:
		return
	if _model:
		_model.queue_free()
	_model = Person.make(Person.Kind.CAPTAIN, _captain.look)
	_model.rotation.y = PI + 0.35
	%Stand.add_child(_model)
	_model.build()


func _process(delta: float) -> void:
	if visible and _model:
		_model.rotation.y += delta * 0.35


# --- Everyone else --------------------------------------------------------------------

func _join_by_code() -> void:
	var code := JoinCode.read(_code.text)
	_problem.text = code.problem
	if code.problem == "":
		_party.join(code.address, code.port)


func _refresh() -> void:
	if not visible:
		return
	var state := _party.state
	%Alone.visible = state == Party.State.ALONE
	%Knocking.visible = state == Party.State.KNOCKING
	%Together.visible = state in [Party.State.HOSTING, Party.State.VISITING]
	if state != Party.State.ALONE:
		_problem.text = ""
	_list_games()
	_list_crew()
	%Invite.visible = state == Party.State.HOSTING
	%Leave.text = "Stop hosting" if state == Party.State.HOSTING else "Leave this game"
	if state == Party.State.HOSTING:
		_show_codes()


## Games on the same Wi-Fi.
func _list_games() -> void:
	_empty(%Nearby)
	for game in _party.neighbours.games:
		var row := HBoxContainer.new()
		var title := Label.new()
		title.text = "%s's game" % game.title
		row.add_child(title)
		var note := Label.new()
		note.text = "%d of %d captains" % [game.players, Party.MOST]
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.add_theme_color_override("font_color", FADED)
		note.add_theme_font_size_override("font_size", 16)
		row.add_child(note)
		var button := Button.new()
		button.text = "Full" if game.is_full() else "Join"
		button.disabled = game.is_full()
		button.pressed.connect(func() -> void: _party.join(game.address, game.port))
		row.add_child(button)
		%Nearby.add_child(row)
	%Nobody.visible = _party.neighbours.games.is_empty()


func _list_crew() -> void:
	_empty(%Crew)
	var names: Array[String] = ["%s (you)" % _captain.nickname]
	for mate in _party.mates:
		names.append(mate.called)
	for each in names:
		var line := Label.new()
		line.text = each
		%Crew.add_child(line)
	if names.size() == 1:
		var line := Label.new()
		line.text = "Nobody else is here yet."
		line.add_theme_color_override("font_color", FADED)
		line.add_theme_font_size_override("font_size", 16)
		%Crew.add_child(line)


## One code works on your Wi-Fi. The other one works from anywhere, if your router lets it.
func _show_codes() -> void:
	var homes := Neighbours.own_addresses()
	%Invite/HomeText.text = ("Friends on your Wi-Fi can see your game already. If they can't, give them this code:" if homes
			else "This computer isn't on a network right now, so nobody else can find your game.")
	%HomeRow.visible = not homes.is_empty()
	if homes:
		%HomeCode.text = JoinCode.of(homes[0], _party.port)
	%CopyHome.text = "Copy"
	%CopyOutside.text = "Copy"
	var door := _party.front_door
	var address := door.address
	var text := ""
	match door.state:
		FrontDoor.State.SHUT: text = "Playing with someone who isn't on your Wi-Fi? They need a different code, and your router has to let them in."
		FrontDoor.State.ASKING: text = "Asking your router..."
		FrontDoor.State.OPEN: text = "Your router says yes. This code works from anywhere:"
		FrontDoor.State.REFUSED:
			for home in homes:
				if FrontDoor.is_private_network(home):
					address = home
			text = ("Your router said no, but you've got a private network. This code works for anyone who's on it:" if address != ""
					else "Your router said no. A free app like Tailscale gets around that: you both install it and join the same network, then come back here for a code.")
	%OutsideText.text = text
	%Outside.visible = door.state == FrontDoor.State.SHUT
	%OutsideRow.visible = address != ""
	if address != "":
		%OutsideCode.text = JoinCode.of(address, _party.port)


func _empty(rows: Container) -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
