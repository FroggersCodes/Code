@tool
class_name ShipPaint
extends RefCounted
## What a ship is made of: sound timber, something black that crawled up from the deep, what's left
## after years on a beach, or black timber that never stops burning.

enum Style { SOUND, HAUNTED, WRECKED, CINDER }

var style := Style.SOUND
var hull := Color.WHITE # a sound ship's own colour goes on afterwards, as its `coat`
var wood := Color("7a5030")
var dark := Color("4a301e")
var deck := Color("a88656")
var trim := Color("b48a45") # mouldings and frames
var rail := Color("8d5f38")
var metal := Color("c9973f")
var lamp := Color("ffdc8c")


func _init(of_style: Style) -> void:
	style = of_style
	match style:
		Style.HAUNTED, Style.CINDER:
			hull = Color("2b2b2e")
			wood = Color("383738")
			dark = Color("222224")
			deck = Color("56524e")
			trim = Color("48433e")
			rail = Color("434041")
			metal = Color("5d5747")
			lamp = Color("5dffb0") if style == Style.HAUNTED else Color("ff7a26")
		Style.WRECKED:
			hull = Color("6a6458")
			wood = Color("6d6659")
			dark = Color("453f37")
			deck = Color("847b6a")
			trim = Color("5f584c")
			rail = Color("7a7263")
			metal = Color("5d5747")
			lamp = Color("22251f")


## True if the dead sail it.
func is_haunted() -> bool:
	return style == Style.HAUNTED or style == Style.CINDER


## Only a sound ship has fresh paint. On the others it peeled off long ago.
func on_hull(model: MeshMaker, shade := 0.0) -> MeshMaker:
	return model.use(Surface.PAINTED if style == Style.SOUND else Surface.CHARRED if style == Style.CINDER else Surface.PLANKS, hull.darkened(shade))


func on_trim(model: MeshMaker) -> MeshMaker:
	return model.use(Surface.PLAIN if style == Style.SOUND else Surface.WOOD, trim)
