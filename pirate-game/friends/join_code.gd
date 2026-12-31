class_name JoinCode
extends RefCounted
## Turns a computer's address into four words you can read out to a friend, and back again. An
## address is four numbers from 0 to 255, and there are 256 words, so it's one word for each.

const LIST := (
		"almond anchor apple arrow autumn badge bamboo banana bandit banjo barnacle barrel basket beacon beard beetle biscuit "
		+ "blanket bonfire bosun bottle boulder bounty breeze bridge bronze buccaneer bucket butter cactus canary candle "
		+ "cannon canoe canvas captain cargo carpet castle cavern chain cheese cherry chest cinnamon clover cobra coconut "
		+ "comet compass copper corsair crab crater crimson crown cucumber cutlass dagger daisy deckhand diamond dolphin "
		+ "dragon driftwood dune eagle ebony echo elbow emerald falcon feather fiddle firefly flagon flamingo flute forest "
		+ "fossil fountain fox galleon garlic gecko ginger glove goblet goose grape gravy grotto gunpowder hammer hammock "
		+ "harpoon hawk hazel hedgehog helmet honey hook horizon hornet iguana inkwell iron island ivory jackal jasmine "
		+ "jellyfish jewel jungle kettle kipper kraken ladder lagoon lantern lava lavender lemon lighthouse lobster magnet "
		+ "mango marble marigold marlin melon mermaid midnight mirror monkey moss mushroom mustard nectar needle nugget "
		+ "nutmeg oasis ocean octopus olive onion opal orange orchid osprey otter oyster paddle palm panther parrot peanut "
		+ "pearl pebble pelican penguin pepper pickle pigeon pineapple pirate pistol plank plum porridge potato puffin "
		+ "pumpkin quartz quill rabbit raccoon radish raft rainbow raven reef ribbon rocket rooster rope ruby rudder saffron "
		+ "sailor salmon sapphire sardine satchel scroll seagull seahorse shadow shanty shark shipwreck shovel silver siren "
		+ "skull sloop snail soup spider sponge spoon squid stallion starfish storm sugar sunset swan sword tambourine teapot "
		+ "telescope temple thimble thunder tiger toad torch tornado tortoise treasure trident trumpet tulip tunnel turnip "
		+ "turtle umbrella vanilla velvet violin volcano vulture waffle walnut walrus whale whisker whistle willow windmill "
		+ "wizard wolf yacht zebra")

var address := ""
var port := Party.PORT
## What's wrong with it, or "" if nothing is.
var problem := ""


## The code for an address. There's a fifth word if the port isn't the usual one.
static func of(where: String, at_port := Party.PORT) -> String:
	var words := LIST.split(" ")
	var code := PackedStringArray()
	for number in where.split("."):
		code.append(words[int(number)])
	if at_port != Party.PORT:
		code.append(words[clampi(at_port - Party.PORT, 0, 255)])
	return " ".join(code)


## Works out where a code leads. Capitals and commas don't matter, and it understands plain
## addresses like 192.168.1.20 as well.
static func read(text: String) -> JoinCode:
	var code := JoinCode.new()
	text = text.strip_edges().to_lower()
	var parts := text.split(":")
	if parts[0].is_valid_ip_address() and parts[0].count(".") == 3:
		code.address = parts[0]
		if parts.size() > 1:
			code.port = clampi(int(parts[1]), 1, 65535)
		return code
	var words := LIST.split(" ")
	var numbers := PackedInt32Array()
	for word in _split(text):
		var found := words.find(word)
		if found < 0:
			var guess := _closest(word, words)
			if guess < 0 or _changes(word, words[guess]) > 1:
				code.problem = "There's no \"%s\" in any code." % word if guess < 0 else "There's no \"%s\" in any code. Did you mean \"%s\"?" % [word, words[guess]]
				return code
			found = guess # one wrong letter is easy to put right
		numbers.append(found)
	if numbers.size() < 4 or numbers.size() > 5:
		code.problem = "A code is four words, like \"%s\"." % of("12.200.31.7")
		return code
	code.address = "%d.%d.%d.%d" % [numbers[0], numbers[1], numbers[2], numbers[3]]
	if numbers.size() == 5:
		code.port = Party.PORT + numbers[4]
	return code


## Everything that isn't a letter goes between words.
static func _split(text: String) -> PackedStringArray:
	var words := PackedStringArray()
	var word := ""
	for letter in text + " ":
		if letter >= "a" and letter <= "z":
			word += letter
		elif word != "":
			words.append(word.left(20))
			word = ""
	return words


## The word that looks most like what they typed, or -1 if nothing's close.
static func _closest(typed: String, words: PackedStringArray) -> int:
	var best := -1
	var fewest := 3
	for i in words.size():
		var changes := _changes(typed, words[i])
		if changes < fewest:
			fewest = changes
			best = i
	return best


## How many letters you'd have to add, remove or swap to turn one word into another.
static func _changes(from: String, to: String) -> int:
	var row := range(to.length() + 1)
	for i in from.length():
		var next := [i + 1]
		for j in to.length():
			next.append(mini(mini(row[j + 1], next[j]) + 1, row[j] + int(from[i] != to[j])))
		row = next
	return row[-1]
