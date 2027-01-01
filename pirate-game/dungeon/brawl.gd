class_name Brawl
extends Skirmish
## Every fight in the dungeon. With friends about there can be one in several rooms at the same time, so
## skeletons stick to whoever's in there with them.

const EARTH := Color("5d5148")
const SAND := Color("b9ad8c")

var dungeon: Dungeon


func lay(where: Vector3, ground: Footing, radius: float, seconds: float, to_you: float, to_them: float, is_vent := false, falls := false, by := YOU) -> Blast:
	var blast := super(where, ground, radius, seconds, to_you, to_them, is_vent, falls, by)
	if dungeon.is_sea():
		blast.color = Color("5ff0dd")
		if is_vent: # you can see it coming
			blast.add_child(SeaLife.bubbles(14, 2.2, radius * 0.5))
	return blast


func _is_in_the_sea() -> bool:
	return dungeon.is_sea()


## A harpoon doesn't bang. You see the bubbles it leaves.
func _show_shot(from: Vector3, way: Vector3) -> void:
	if not dungeon.is_sea():
		super(from, way)
		return
	made_noise.emit("thud", from, 1.5)
	made_noise.emit("swing", from, 1.5)
	Harpoon.shoot(self, from, way)


func act(delta: float) -> void:
	super(delta)
	for guardian in guardians: # no peeping through the rock
		guardian.visible = (guardian.visible or not is_copy) and guardian.ground().visible
	if is_copy:
		return
	for guardian in standing(): # it gets harder if somebody turns up, and easier again if they leave the mountain
		var how_many := clampi(guardian.crowd, maxi(_how_many_at(guardian.ground()), 1), dungeon.company().size() + 1)
		if how_many != guardian.crowd:
			guardian.fit_for(how_many)
	if not _is_over and not dungeon.company().is_empty():
		_gloat()


## They cheer once everybody in their room is down, even if somebody's still on their feet in another one.
func _gloat() -> void:
	for guardian in standing():
		if not dungeon.people_by(guardian.ground(), true).is_empty():
			guardian.stop_cheering()
		elif guardian.mood != Guardian.Mood.CHEER and not dungeon.people_by(guardian.ground()).is_empty():
			guardian.cheer()


func _choose_prey(guardian: Guardian, fighting: Array[Node3D]) -> void:
	var close := fighting if fighting.size() < 2 else dungeon.people_by(guardian.ground(), true)
	super(guardian, fighting if close.is_empty() else close)


func _how_many_at(ground: Footing, is_up := false) -> int:
	return dungeon.people_by(ground, is_up).size()


func _break_ground(guardian: Guardian) -> void:
	if guardian.health < guardian.most_health * 0.9: # it was in pieces a moment ago
		made_noise.emit("rattle", guardian.position + Vector3.UP * 0.5, 0.7)
		Burst.glitter(self, guardian.position + Vector3.UP * 0.4, Color("5dffb0"), 0.9)
	elif dungeon.is_sea():
		Burst.dust(self, guardian.position + Vector3.UP * 0.2, SAND, 0.9)
		Burst.bubbles(self, guardian.position, Vector3.UP, 1.0)
		made_noise.emit("dig", guardian.position, 0.5)
	else:
		Burst.clods(self, guardian.position, EARTH)
		made_noise.emit("dig", guardian.position, 0.65)
