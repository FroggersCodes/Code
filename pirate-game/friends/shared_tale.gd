class_name SharedTale
extends Node
## The parts of the story you can do together. When somebody finishes a job that you were doing too, you've finished it
## as well, and everybody hears the same stones.

signal friend_finished(mate: Mate, job: int)
signal touched(stone: int, by: Mate)
signal last_asked(wanted: LastWatch.State) # somebody's done something on board the Kittiwake, and the host has to decide
signal last_is(state: LastWatch.State) # and has decided

## What you're up to, in the same number as the scrolls you still need.
enum Part { WIDOW = 1 << 8, LAST = 1 << 9, BELL = 1 << 10 } # BELL is for when Captain Bell's on your ship

var _party: Party
var _quests: Quests


func set_up(party: Party, quests: Quests) -> void:
	_party = party
	_quests = quests
	quests.finished.connect(func(job: Quests.Job) -> void:
		if Party.together:
			_has_finished.rpc(job))


## The parts of the story you're in the middle of, for your friends.
func your_parts() -> int:
	var parts := 0
	if _quests and _quests.step(Quests.Job.GANNET) == "hunt":
		parts |= Part.WIDOW
	if _quests and _quests.step(Quests.Job.LAST) != "":
		parts |= Part.LAST
	if _party.your_ship().has_bell:
		parts |= Part.BELL
	return parts


## Whether you or any of your friends are doing this part.
func is_anyone_in(part: Part) -> bool:
	return your_parts() & part != 0 or _party.mates.any(func(mate: Mate) -> bool: return mate.lacks & part != 0)


## Tells somebody who has just joined how many of the stones are awake.
func tell(id: int) -> void:
	if _quests.stones and _party.state == Party.State.HOSTING:
		_are_awake.rpc_id(id, _quests.stones.woken)
	if _quests.last_watch and _party.state == Party.State.HOSTING:
		_last_is.rpc_id(id, _quests.last_watch.state)


## You've rung the Kittiwake's bell, or given Captain Bell her journal.
func ask_last(wanted: LastWatch.State) -> void:
	if _party.runs_the_sea():
		last_asked.emit(wanted)
	else:
		_wants_last.rpc_id(Party.HOST, wanted)


func say_last(state: LastWatch.State) -> void:
	if Party.together:
		_last_is.rpc(state)


@rpc("any_peer", "call_remote", "reliable")
func _wants_last(wanted: int) -> void:
	if _party.mate_of(multiplayer.get_remote_sender_id()) and wanted in [LastWatch.State.RUNG, LastWatch.State.GIVEN]:
		last_asked.emit(wanted as LastWatch.State)


@rpc("authority", "call_remote", "reliable")
func _last_is(state: int) -> void:
	if state >= 0 and state < LastWatch.State.size():
		last_is.emit(state as LastWatch.State)


func touch(stone: int) -> void:
	if Party.together:
		_touch.rpc(stone)


@rpc("any_peer", "call_remote", "reliable")
func _has_finished(job: int) -> void:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	if mate and job >= 0 and job < Quests.NAMES.size():
		friend_finished.emit(mate, job)


@rpc("any_peer", "call_remote", "reliable")
func _touch(stone: int) -> void:
	var mate := _party.mate_of(multiplayer.get_remote_sender_id())
	if mate and stone >= 0 and stone < Stones.COUNT:
		touched.emit(stone, mate)


@rpc("authority", "call_remote", "reliable")
func _are_awake(count: int) -> void:
	_quests.stones.sleep()
	for i in clampi(count, 0, Stones.ORDER.size()):
		_quests.stones.wake(Stones.ORDER[i])
