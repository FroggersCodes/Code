class_name Gossip
## What people say. Add your own lines to any of these lists.

const RUMOURS: Array[String] = [
	"Buy a scroll from the map seller and dig where the X is. That's how I paid for my roof.",
	"Keep side-on to the skeletons. Cannons don't point forwards.",
	"Skeletons never follow anyone into harbour. Nobody knows why.",
	"See gulls circling out at sea? There's usually something floating under them.",
	"There's a gold idol in the old temple on Parrot Key. Mind the stairs.",
	"A big ship broke in half on Broken Keel. Her cargo's still aboard.",
	"Don't go for a dip on Mount Cinder. That isn't water.",
	"Touch every one of the Whispering Stones and the wind will do as you ask.",
	"Somebody's living on Crab Cay. We see their fire at night.",
	"The clams in Pearl Lagoon are worth the swim.",
	"Ever seen a light out by Mount Cinder in the small hours? It's a ship. She's been on fire since before I was born.",
	"Granny Brine sits on the quay in Port Ember. Ask her about the hammer.",
	"Our smith talks about a hammer that could make anything. Granny Brine in Port Ember knows the story.",
	"There's an iron door halfway up Mount Cinder. I knocked once. Something knocked back.",
	"The map seller won't talk about the scroll that glows. Says it isn't for sale, not at any price.",
	"The dead build their ships on Mount Cinder. They keep a ledger, if you can stand the smell.",
	"A black brig guards Skull Rock. I'd get a stronger hull first.",
	"Wind behind you, all sails out. Wind against you, be patient.",
	"Port Ember buys cursed skulls. I don't ask what for.",
	"My cousin bought a galleon. Now she can't find anywhere to park it.",
	"Count the skulls on your scroll before you dig. One's easy. Five will finish you.",
	"Five skulls on a scroll? I've only ever seen the one. The man who bought it didn't come back.",
	"Start digging and the dead climb out to stop you. Keep your sword handy.",
	"Wait for a skeleton to swing, then block at the last moment. Knocks them right off balance.",
	"Black sails mean skeletons. Don't wave.",
	"Those old guns on Parrot Key still have cannonballs next to them. Help yourself.",
	"Take an axe to a tree and you'll never pay for planks again.",
	"Torn sails? There's always some cloth washed up on a beach somewhere.",
	"You can't buy a pistol for any money. Somebody has to forge it, and nobody here can.",
	"Take a torch if you're going out after dark. I tripped over a chicken last night.",
]
const HELLOS: Array[String] = ["Fair winds, captain.", "Nice ship.", "Ahoy!", "Back already?", "Hello there."]
const STORMY: Array[String] = ["Get inside, you'll be soaked!", "I hate thunder.", "Lovely weather for ducks."]
const LATE: Array[String] = ["Evening, captain.", "I'm off to bed soon.", "Watch your step in the dark."]


static func hello(weather: Weather) -> String:
	if weather.storm > 0.25:
		return STORMY.pick_random()
	if weather.hour > 18.0:
		return LATE.pick_random()
	if weather.hour < 11.0 and randf() < 0.5:
		return "Morning, captain."
	return HELLOS.pick_random()


static func about(village: Village, weather: Weather) -> String:
	var luck := randf()
	if weather.is_storm_near() and luck < 0.5:
		return "My knee hurts. There's a storm coming."
	if village.wants and luck > 0.75:
		return "We're short of %s here. The trader pays extra for it." % village.wants.pick_random().display_name.to_lower()
	return RUMOURS.pick_random()
