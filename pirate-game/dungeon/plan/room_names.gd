class_name RoomNames
## What the rooms are called. You see it when you walk in, and on the map.

const Kind := RoomPlan.Kind
const Look := Hollow.Look

const HALLS: Dictionary[Look, Array] = {
	Look.MINE: ["The Broken Gallery", "Dead Man's Shaft", "Lantern Hall", "The Drowned Diggings", "The Long Props", "Gravedigger's Rest"],
	Look.FOUNDRY: ["The Casting Hall", "The Gunsmiths", "Hammer Hall", "The Cooling Floor", "Bellows Hall", "The Iron Choir"],
	Look.HEART: ["The Burnt Congregation", "The Red Dark", "The Hall of Ribs", "The Ember Court", "The Black Pillars", "Where the Crew Sleep"],
	Look.REEF: ["The Painted Gardens", "The Staghorn Wood", "Anemone Hall", "The Swaying Green", "Parrotfish Row", "The Nursery"],
	Look.PALACE: ["The Mermaid Court", "The Flooded Ballroom", "The Hall of Shells", "The King's Table", "The Harpers' Gallery", "The Pearl Steps"],
	Look.ABYSS: ["The Midnight Floor", "Where the Whales Fall", "The Hall of Lures", "The Cold Smokers", "The Black Garden", "The Last Fathom"],
}
const LANES: Dictionary[Look, Array] = {
	Look.MINE: ["The Mad Shaft", "The Snapping Way"], Look.FOUNDRY: ["The Hammer Walk", "The Testing Line"], Look.HEART: ["The Devil's Throat", "The Teeth"],
	Look.REEF: ["The Eel Run", "The Pinching Way"], Look.PALACE: ["The Servants' Passage", "The Guards' Walk"], Look.ABYSS: ["The Gullet", "The Stinging Dark"],
}


static func pick(room: RoomPlan, random: RandomNumberGenerator, taken: Array[String]) -> String:
	var list := _in_the_sea(room) if room.is_sea() else _in_the_mountain(room)
	for i in list.size() * 2:
		var title: String = list[random.randi() % list.size()]
		if title not in taken:
			return title
	return list[0]


static func _in_the_sea(room: RoomPlan) -> Array:
	match room.kind:
		Kind.MOUTH: return ["The Foot of the Well"]
		Kind.HALL: return HALLS[room.look]
		Kind.CROSSING: return [["The Lantern Drift", "Bell Water"], ["The Ray Road", "Wingbeat Lake"]][room.variant]
		Kind.GAUNTLET: return LANES[room.look]
		Kind.RIDDLE:
			return [["The Mirror Room", "The Borrowed Light"], ["The Singing Shells", "The Choir of Conches"], ["The Blind Floor", "Follow the Lantern"]][room.variant]
		Kind.SHRINE: return ["The Shrine of the Tide", "The Still Shrine", "The Shrine of Bubbles"]
		Kind.VAULT: return ["The King's Purse"]
		Kind.NOOK: return ["An Octopus's Garden", "Somebody's Last Dive", "A Hermit's Hole"]
		Kind.LAIR: return ["The Warden's Grotto"]
		Kind.ARENA: return [["The Drowned Throne"], ["The Kraken's Bed"], ["The Dark with Teeth"]][room.variant]
	return ["The King's Hoard"]


static func _in_the_mountain(room: RoomPlan) -> Array:
	var list: Array = []
	match room.kind:
		Kind.MOUTH: list = ["The Mouth of the Mountain"]
		Kind.HALL: list = HALLS[room.look]
		Kind.CROSSING: list = ["Ash Lake", "The Boiling Reach", "Salamander Water"]
		Kind.GAUNTLET: list = LANES[room.look]
		Kind.RIDDLE:
			list = [["The Lamplighter's Room", "The Six Fires"], ["The Bell Ringers", "The Drowned Chapel"], ["The Gun Deck", "The Last Broadside"]][room.variant]
		Kind.SHRINE: list = ["The Quiet Shrine", "The Forgotten Shrine", "The Shrine of Sparks"]
		Kind.VAULT: list = ["The Purser's Vault"]
		Kind.NOOK: list = ["A Hidden Nook", "Somebody's Hiding Place", "A Forgotten Corner"]
		Kind.LAIR: list = ["The Keeper's Den"]
		Kind.ARENA:
			list = [["The Great Forge"], ["The Duelling Floor"], ["The Wreck of the Ashen Maid"]][room.variant]
		Kind.HOARD: list = ["The Hoard"]
	return list
