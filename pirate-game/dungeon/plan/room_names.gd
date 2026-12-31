class_name RoomNames
## What the rooms are called. You see it when you walk in, and on the map.

const Kind := RoomPlan.Kind
const Look := Hollow.Look

const HALLS: Dictionary[Look, Array] = {
	Look.MINE: ["The Broken Gallery", "Dead Man's Shaft", "Lantern Hall", "The Drowned Diggings", "The Long Props", "Gravedigger's Rest"],
	Look.FOUNDRY: ["The Casting Hall", "The Gunsmiths", "Hammer Hall", "The Cooling Floor", "Bellows Hall", "The Iron Choir"],
	Look.HEART: ["The Burnt Congregation", "The Red Dark", "The Hall of Ribs", "The Ember Court", "The Black Pillars", "Where the Crew Sleep"],
}
const LANES: Dictionary[Look, Array] = {
	Look.MINE: ["The Mad Shaft", "The Snapping Way"], Look.FOUNDRY: ["The Hammer Walk", "The Testing Line"], Look.HEART: ["The Devil's Throat", "The Teeth"],
}


static func pick(room: RoomPlan, random: RandomNumberGenerator, taken: Array[String]) -> String:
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
	for i in list.size() * 2:
		var title: String = list[random.randi() % list.size()]
		if title not in taken:
			return title
	return list[0]
