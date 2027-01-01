class_name Folk
extends Node3D
## Everyone who lives on the islands. Only the people near you move, to save work.

const NEAR := 260.0

@export var villagers_each := 6

var locals: Dictionary[Island, Array] = {} # the people on each island
## The people who knew Captain Bell, by the names they've got in story/words.txt.
var tellers: Dictionary[String, Storyteller] = {}


func set_up(world: World) -> void:
	var look := 1
	for island in world.islands:
		locals[island] = []
	for village: Village in get_tree().get_nodes_in_group("villages"):
		var trader := Shopkeeper.new(Person.Kind.TRADER, look * 5, Person.Pose.STAND, "Selling something?")
		_put(trader, village.island, village.trader_spot.rotated_local(Vector3.UP, PI))
		var map_seller := Shopkeeper.new(Person.Kind.MAP_SELLER, look * 5 + 1, Person.Pose.STAND, "Looking for treasure?")
		_put(map_seller, village.island, village.map_spot.rotated_local(Vector3.UP, PI))
		var shipwright := Shopkeeper.new(Person.Kind.SHIPWRIGHT, look * 5 + 2, Person.Pose.HAMMER, "She could be faster, you know.")
		_put(shipwright, village.island, village.shipwright_spot.translated_local(Vector3(1.0, 0.0, -0.55)))
		var smith := Shopkeeper.new(Person.Kind.SMITH, look * 5 + 3, Person.Pose.HAMMER, "Need something sharp?")
		_put(smith, village.island, village.smith_spot.translated_local(Vector3(0.78, 0.0, -0.26)).rotated_local(Vector3.UP, PI))
		if village.storyteller != "":
			tellers[village.storyteller] = _storyteller(village.storyteller)
			_put(tellers[village.storyteller], village.island, village.story_spot.rotated_local(Vector3.UP, PI))
		for i in villagers_each:
			var villager := Villager.new(village, look)
			look += 1
			_put(villager, village.island, Transform3D(Basis.IDENTITY, villager.position))
	for camp: Camp in get_tree().get_nodes_in_group("camps"):
		var island: Island = camp.get_parent()
		tellers["wick"] = Castaway.new()
		_put(tellers["wick"], island, camp.transform * camp.castaway_spot)


func _storyteller(who: String) -> Storyteller:
	match who:
		"pell": return Storyteller.new("Talk to Tam Pell", Person.Kind.BOSUN, 1, Person.Pose.SIT)
		"ines": return Storyteller.new("Talk to Ines Marrow", Person.Kind.HARBOR_KEEPER)
		"anselm": return Storyteller.new("Talk to Brother Anselm", Person.Kind.CHAPLAIN)
	return Storyteller.new("Listen to Granny Brine", Person.Kind.STORYTELLER, 1, Person.Pose.SIT)


func _put(local: Local, island: Island, where: Transform3D) -> void:
	local.transform = where
	island.add_child(local)
	locals[island].append(local)


func update(player: Player, delta: float) -> void:
	for island in locals:
		var is_near := World.flat_distance(island.position, player.global_position) < NEAR
		for local: Local in locals[island]:
			local.process_mode = Node.PROCESS_MODE_INHERIT if is_near else Node.PROCESS_MODE_DISABLED
			if is_near:
				local.update(player, delta)


## Everyone on every island.
func everyone() -> Array[Local]:
	var all: Array[Local] = []
	for group: Array in locals.values():
		all.append_array(group)
	return all
