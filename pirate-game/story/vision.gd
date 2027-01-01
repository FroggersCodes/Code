class_name Vision
extends Node3D
## Something you see while somebody's telling a story, instead of them. In story/words.txt, a line like
## "> the burning ship" cuts to one, and "> back" comes back again.

const ALL: Array[String] = ["the rowing boat", "the midnight sea", "the burning ship", "the iron door",
		"the king and the sea", "the wedding", "the locked door", "the doorman", "the three captains"]
const PLAY: Array[String] = ["the king and the sea", "the wedding", "the locked door", "the doorman", "the three captains"] # all on one sail

var world: World
var time := 0.0
var part := "" # its name
var cast: Dictionary[String, Person] = {} # who's in the scene


## Null if there isn't one with that name, which is how you come back.
static func make(title: String, in_world: World, player: Player, people: Dictionary[String, Person] = {}) -> Vision:
	var vision: Vision = null
	match title:
		"the rowing boat": vision = RowingVision.new()
		"the midnight sea", "the burning ship", "the iron door": vision = BurningVision.new(title)
	if title in PLAY and player.is_aboard():
		vision = SailVision.new(title)
	if vision:
		vision.world = in_world
		vision.part = title
		vision.cast = people
		(player.ship if vision is SailVision else in_world as Node3D).add_child(vision)
		vision.begin(player)
	return vision


## What the camera moves around on.
func stage() -> Node3D:
	return self


## Goes on to another part without a cut, if it can.
func turn_to(_title: String) -> bool:
	return false


## Whoever's telling it has started another line.
func next_line() -> void:
	pass


func begin(_player: Player) -> void:
	pass


func update(_camera: Camera3D, delta: float) -> void:
	time += delta


func leave() -> void:
	queue_free()
