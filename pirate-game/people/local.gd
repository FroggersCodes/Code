class_name Local
extends Node3D
## Someone who lives on an island. They look at you when you're close, and can say things in
## a speech bubble.

signal talked(lines: Array[Tale.Line]) # you've asked them something, and this is what they say

const NOTICE := 7.0 # metres

var person: Person
var called := "" # their name, if you know it

var _bubble := Label3D.new()
var _bubble_left := 0.0


func _init(kind := Person.Kind.VILLAGER, look := 1, pose := Person.Pose.STAND) -> void:
	person = Person.make(kind, look, pose)


func _ready() -> void:
	add_to_group("locals")
	add_child(person)
	_bubble.position.y = 2.25
	_bubble.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_bubble.fixed_size = true # the same size on screen however far away they are
	_bubble.no_depth_test = true
	_bubble.font_size = 36
	_bubble.outline_size = 14
	_bubble.pixel_size = 0.00105
	_bubble.width = 640.0
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bubble.modulate = Color("f7edd6")
	_bubble.outline_modulate = Color(0.045, 0.105, 0.135, 0.9)
	_bubble.shaded = false
	_bubble.hide()
	add_child(_bubble)


func say(text: String, seconds := 5.0) -> void:
	_bubble.text = text
	_bubble.show()
	_bubble_left = seconds


func is_talking() -> bool:
	return _bubble_left > 0.0


## Called once a frame while you're on the same island.
func update(player: Player, delta: float) -> void:
	_bubble_left -= delta
	_bubble.modulate.a = clampf(_bubble_left * 2.0, 0.0, 1.0)
	_bubble.outline_modulate.a = 0.9 * _bubble.modulate.a
	_bubble.visible = _bubble_left > 0.0
	person.is_talking = _bubble_left > 1.0
	person.is_watching = global_position.distance_to(player.global_position) < NOTICE
	person.watching = player.camera.global_position


## Turns the whole body towards a place, a bit at a time.
func _turn_to(place: Vector3, delta: float) -> void:
	var to := place - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		global_rotation.y = lerp_angle(global_rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
