class_name Strongbox
extends Node3D
## An iron box that's bolted to the dungeon's floor. Its lid swings open once, and the light of whatever's inside
## comes out.

signal opened

const COLORS: Array[Color] = [Color("ffc46a"), Color("ffc46a"), Color("ff9a5a"), Color("9fc4ff"), Color("ffe08a")]

var rank := 2
var is_open := false
var spot: Spot

var _lid := Node3D.new()
var _light := OmniLight3D.new()


static func make(of_rank: int, where: Transform3D) -> Strongbox:
	var box := Strongbox.new()
	box.rank = of_rank
	box.transform = where
	return box


## Gets one drawn while the room's being dug.
static func draft(of_rank: int) -> void:
	Kit.draft("box%d" % of_rank, Props.strongbox.bind(of_rank))
	Kit.draft("lid%d" % of_rank, Props.strongbox_lid.bind(of_rank))


func _ready() -> void:
	add_child(Kit.part("box%d" % rank, Props.strongbox.bind(rank)))
	_lid.position = Props.STRONGBOX_HINGE
	_lid.add_child(Kit.part("lid%d" % rank, Props.strongbox_lid.bind(rank)))
	add_child(_lid)
	_light.light_color = COLORS[rank - 1]
	_light.light_energy = 0.0
	_light.omni_range = 6.0
	_light.position = Vector3(0.0, 0.9, 0.2)
	add_child(_light)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(1.3, 0.6, 0.78)
	shape.shape = block
	shape.position.y = 0.3
	body.add_child(shape)
	add_child(body)
	spot = Spot.make("Open the strongbox", Vector3(0.0, 0.5, 0.3), opened.emit, 2.6)
	add_child(spot)


## Comes up out of the floor.
func rise() -> void:
	var top := position
	position.y -= 1.3
	spot.enabled = false
	var tween := create_tween()
	tween.tween_property(self, "position", top, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: spot.enabled = not is_open)


func open() -> void:
	if is_open:
		return
	is_open = true
	spot.enabled = false
	var tween := create_tween()
	tween.tween_property(_lid, "rotation:x", -1.9, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_light, "light_energy", 2.6, 0.5)
	tween.tween_property(_light, "light_energy", 0.7, 2.5)
	Burst.coins(self, Vector3(0.0, 0.7, 0.1), 14 + rank * 4)
