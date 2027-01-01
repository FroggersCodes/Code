class_name Recipe
extends Resource
## Something you can make at an anvil if you've got the Forge Hammer. Smithing.RECIPES has the whole list.

## What you get.
@export var gear: Gear
## Or the dungeon it opens, if it's a key.
@export var opens: Delve
@export var needs: Dictionary[Stuff, int] = {}
## How many times you have to hit it.
@export var blows := 5


func title() -> String:
	return gear.title if gear else opens.scroll_title


func note() -> String:
	return gear.note if gear else "It opens a door under %s" % opens.island


func icon() -> Texture2D:
	return gear.icon if gear else opens.icon


func can_make(with: Dictionary[Stuff, int]) -> bool:
	for stuff in needs:
		if with.get(stuff, 0) < needs[stuff]:
			return false
	return true


## Draws it the way ItemMaker does.
func draw(model: MeshMaker) -> void:
	if gear:
		ItemMaker.draw(model, gear.item)
	else:
		OreMaker.key(model)


## On its side, pointing left, with the part you're hitting in the middle. Blades point up +Y and guns along -Z.
func lying_down() -> Transform3D:
	if gear and gear.is_gun():
		var basis := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
		return Transform3D(basis, Vector3.UP * 0.022 - basis * Vector3(0.0, 0.07, -0.22))
	var high := 1.12 if gear and gear.item in ItemMaker.POLES else 0.42 if gear else 0.2
	var on_edge := Basis(Vector3.UP, Vector3.LEFT, Vector3.BACK)
	return Transform3D(on_edge, Vector3.UP * 0.01 - on_edge * Vector3(0.0, high, 0.0))


## The middle of it, for turning it round.
func middle() -> Vector3:
	if gear and gear.is_gun():
		return Vector3(0.0, 0.04, ItemMaker.MUZZLES[gear.item].z * 0.5 + (0.15 if gear.item in ItemMaker.LEFT_HAND else 0.03))
	return Vector3(0.0, 0.38 if gear else 0.2, 0.0)


## How big it is when you're looking at it, so that it fits on the screen.
func showing_size() -> float:
	return 0.5 if gear and (gear.item in ItemMaker.POLES or gear.item == Outfit.Item.MUSKET) else 0.8
