@tool
class_name Outfit
extends RefCounted
## What somebody looks like and wears. Worked out from their job and a number, so the same
## number always gives the same person.

enum Kind { SAILOR, VILLAGER, TRADER, MAP_SELLER, SHIPWRIGHT, SMITH, CASTAWAY, SKELETON, CAPTAIN, STORYTELLER,
		BOSUN, HARBOR_KEEPER, CHAPLAIN, BELL, FISHER, GUNNER, TOPHAND, APPRENTICE, NOVICE }
enum Item { NONE, HAMMER, SHOVEL, TORCH, CUTLASS, AXE, PISTOL, BLUNDERBUSS, DEAD_MANS_BLADE, RUSTY_CUTLASS, BONE_CLUB,
		BOMB, FORGE_HAMMER, CINDER_CUTLASS, TWIN_PISTOL, MUSKET, PIKE, HELLMOUTH, TIDECUTTER, TRIDENT, STORM_GUN,
		HARPOON_GUN, URCHIN, LINSTOCK } # what they're holding
enum Face { BROAD, FINE, OLD }
enum Hair { SHORT, LONG, TIED, BUN, SHAGGY, BALD }
enum Beard { NONE, STUBBLE, MOUSTACHE, GOATEE, FULL, LONG }
enum Hat { NONE, BANDANA, STRAW, TRICORN, HOOD, SCARF, TOPPER }
enum Legs { BREECHES, TROUSERS, TORN, SKIRT }
enum Feet { SHOES, BOOTS, BARE }
enum Over { NONE, VEST, COAT, APRON, ROBE }

const SKINS: Array[Color] = [Color("dfb596"), Color("c89a76"), Color("a3785a"), Color("7b5743"), Color("543b2f")]
const HAIRS: Array[Color] = [Color("231a16"), Color("44301f"), Color("6e4526"), Color("94592b"), Color("b8924f"), Color("8b867d")]
const CLOTHS: Array[Color] = [Color("8f4a40"), Color("466c86"), Color("cfc2a4"), Color("5c7a57"), Color("a87c46"), Color("665b78"), Color("77695a")]
const TROUSERS: Array[Color] = [Color("4b4138"), Color("5d4c39"), Color("3b4550"), Color("6e5f4c")]
const COATS: Array[Color] = [Color("2f3a48"), Color("5c2f2a"), Color("3f4a33"), Color("54422f")]
const LINEN := Color("dccfb3")
## The coats captains can choose from. There are two captains for each.
const FINE_COATS: Array[Color] = [Color("7c2a26"), Color("27405f"), Color("2f5a3c"), Color("a87a2c"), Color("553663"), Color("26282d"), Color("1f6468")]

var face := Face.BROAD
var skin := Color.WHITE
var hair := Hair.SHORT
var hair_color := Color.WHITE
var beard := Beard.NONE
var hat := Hat.NONE
var hat_color := Color.WHITE
var shirt := Color.WHITE
var has_shirt := true
var rolled_sleeves := false
var legs := Legs.BREECHES
var legs_color := Color.WHITE
var feet := Feet.SHOES
var over := Over.NONE
var over_color := Color.WHITE
var sash := Color.TRANSPARENT # no sash, just a belt
var neckerchief := Color.TRANSPARENT
var shawl := Color.TRANSPARENT
var eye_color := Color("4a3324")
var earring := false
var peg := 0.0 # the side with a wooden leg: 1 for the right one, -1 for the left one
var stout := 1.0 # how wide they are
var tall := 1.0


func _init(kind: Kind, look_seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = look_seed * 7919
	var pick := func(from: Array[Color]) -> Color: return from[random.randi() % from.size()]
	face = [Face.BROAD, Face.FINE, Face.BROAD, Face.FINE, Face.OLD][random.randi() % 5]
	skin = pick.call(SKINS)
	hair_color = pick.call(HAIRS)
	if face == Face.OLD:
		hair_color = hair_color.lerp(Color("b5b0a6"), 0.75)
	eye_color = [Color("4a3324"), Color("4a3324"), Color("40586b"), Color("51603a")][random.randi() % 4]
	shirt = LINEN if random.randf() < 0.45 else pick.call(CLOTHS)
	legs_color = pick.call(TROUSERS)
	hat_color = pick.call(CLOTHS)
	tall = random.randf_range(0.94, 1.05)
	stout = random.randf_range(0.93, 1.1)
	if face != Face.FINE:
		beard = [Beard.NONE, Beard.STUBBLE, Beard.FULL, Beard.MOUSTACHE, Beard.GOATEE, Beard.FULL][random.randi() % 6]
	hair = [Hair.SHORT, Hair.SHORT, Hair.TIED, Hair.SHAGGY, Hair.BALD][random.randi() % 5] if face != Face.FINE else [Hair.LONG, Hair.TIED, Hair.BUN, Hair.LONG, Hair.SHORT][random.randi() % 5]
	rolled_sleeves = random.randf() < 0.4
	var luck := random.randf()

	match kind:
		Kind.SAILOR:
			hat = Hat.BANDANA if luck < 0.65 else Hat.NONE
			over = Over.VEST if random.randf() < 0.6 else Over.NONE
			over_color = pick.call(COATS)
			sash = pick.call(CLOTHS) if random.randf() < 0.6 else Color.TRANSPARENT
			neckerchief = pick.call(CLOTHS) if random.randf() < 0.5 else Color.TRANSPARENT
			feet = Feet.BARE if random.randf() < 0.35 else Feet.SHOES
			earring = random.randf() < 0.5
		Kind.VILLAGER:
			if face == Face.FINE and random.randf() < 0.75 or face == Face.OLD and random.randf() < 0.4:
				legs = Legs.SKIRT
				legs_color = pick.call(CLOTHS)
				shirt = LINEN if random.randf() < 0.7 else shirt
				beard = Beard.NONE
				hair = [Hair.LONG, Hair.BUN, Hair.TIED][random.randi() % 3]
				hat = Hat.SCARF if luck < 0.3 else Hat.STRAW if luck < 0.5 else Hat.NONE
				over = Over.APRON if random.randf() < 0.5 else Over.VEST
				over_color = LINEN.darkened(0.1) if over == Over.APRON else legs_color.darkened(0.35)
			else:
				legs = Legs.TROUSERS if random.randf() < 0.5 else Legs.BREECHES
				hat = Hat.STRAW if luck < 0.35 else Hat.BANDANA if luck < 0.45 else Hat.NONE
				over = Over.VEST if random.randf() < 0.45 else Over.NONE
				over_color = pick.call(COATS)
		Kind.TRADER:
			stout = random.randf_range(1.16, 1.28)
			hat = Hat.STRAW
			rolled_sleeves = true
			over = Over.APRON
			over_color = LINEN
			neckerchief = pick.call(CLOTHS)
		Kind.MAP_SELLER:
			face = Face.OLD
			beard = Beard.LONG
			hair = Hair.SHAGGY
			hair_color = Color("c2bdb2")
			hat = Hat.HOOD
			over = Over.ROBE
			over_color = Color("43385a")
			hat_color = over_color
			feet = Feet.BOOTS
		Kind.SHIPWRIGHT:
			hat = Hat.BANDANA
			hat_color = Color("3d5a70")
			rolled_sleeves = true
			over = Over.APRON
			over_color = Color("7a5433")
			feet = Feet.BOOTS
		Kind.SMITH:
			face = Face.BROAD
			hair = Hair.BALD
			beard = Beard.FULL
			stout = random.randf_range(1.14, 1.24)
			tall = 1.05
			shirt = Color("6f665a")
			rolled_sleeves = true
			over = Over.APRON
			over_color = Color("4a372a")
			feet = Feet.BOOTS
		Kind.CASTAWAY:
			face = Face.BROAD
			hair = Hair.SHAGGY
			hair_color = Color("6a5238")
			beard = Beard.LONG
			has_shirt = false
			legs = Legs.TORN
			feet = Feet.BARE
			stout = 0.92
		Kind.STORYTELLER:
			face = Face.OLD
			skin = SKINS[1]
			hair = Hair.BUN
			hair_color = Color("cfcac0")
			beard = Beard.NONE
			hat = Hat.SCARF
			hat_color = Color("5a3a4a")
			legs = Legs.SKIRT
			legs_color = Color("3d3a4e")
			shirt = Color("7a6a5c")
			rolled_sleeves = false
			over = Over.NONE
			shawl = Color("8c3b30")
			tall = 0.9
			stout = 1.02
		Kind.BOSUN: # Tam Pell
			face = Face.OLD
			skin = SKINS[1]
			hair = Hair.BALD
			beard = Beard.FULL
			hair_color = Color("a9a296")
			hat = Hat.BANDANA
			hat_color = Color("3f5f74")
			shirt = Color("b9ab8c")
			rolled_sleeves = true
			over = Over.VEST
			over_color = Color("3a3f45")
			legs = Legs.BREECHES
			legs_color = Color("4f4638")
			feet = Feet.SHOES
			neckerchief = Color("9a4a38")
			earring = true
			peg = 1.0
			stout = 1.14
			tall = 1.0
		Kind.HARBOR_KEEPER: # Ines Marrow
			face = Face.FINE
			skin = SKINS[3]
			hair = Hair.TIED
			hair_color = Color("2a211d")
			beard = Beard.NONE
			hat = Hat.STRAW
			shirt = LINEN
			rolled_sleeves = true
			over = Over.VEST
			over_color = Color("7d3b34")
			legs = Legs.TROUSERS
			legs_color = Color("3d4a52")
			feet = Feet.SHOES
			tall = 1.0
			stout = 0.98
		Kind.CHAPLAIN: # Brother Anselm
			face = Face.BROAD
			skin = SKINS[2]
			hair = Hair.SHORT
			hair_color = Color("57493b")
			beard = Beard.GOATEE
			hat = Hat.NONE
			over = Over.ROBE
			over_color = Color("6d6250")
			sash = Color.TRANSPARENT
			neckerchief = Color.TRANSPARENT
			feet = Feet.SHOES
			tall = 1.04
			stout = 1.06
		Kind.FISHER: # Mags Tarrow
			face = Face.FINE
			skin = SKINS[1]
			hair = Hair.TIED
			hair_color = Color("8a4a26")
			beard = Beard.NONE
			hat = Hat.BANDANA
			hat_color = Color("2f5f63")
			shirt = Color("cdbf9d")
			rolled_sleeves = true
			over = Over.VEST
			over_color = Color("6b4a2a")
			legs = Legs.TROUSERS
			legs_color = Color("3b4550")
			feet = Feet.BOOTS
			neckerchief = Color("b6553a")
			eye_color = Color("51603a")
			earring = true
			tall = 1.0
			stout = 1.02
		Kind.GUNNER: # Dunstan Cobb
			face = Face.OLD
			skin = SKINS[0]
			hair = Hair.BALD
			hair_color = Color("c9c4b8")
			beard = Beard.LONG
			hat = Hat.NONE
			shirt = Color("77695a")
			rolled_sleeves = true
			over = Over.COAT
			over_color = Color("2f3a48")
			legs = Legs.BREECHES
			legs_color = Color("5d4c39")
			feet = Feet.SHOES
			sash = Color("7a2f2a")
			neckerchief = Color.TRANSPARENT
			earring = false
			tall = 1.03
			stout = 1.2
		Kind.TOPHAND: # Sal Whitlock
			face = Face.FINE
			skin = SKINS[4]
			hair = Hair.SHORT
			hair_color = Color("1c1613")
			beard = Beard.NONE
			hat = Hat.NONE
			shirt = Color("466c86")
			rolled_sleeves = true
			over = Over.NONE
			legs = Legs.TORN
			legs_color = Color("77695a")
			feet = Feet.BARE
			sash = Color("c9a24a")
			neckerchief = Color("dccfb3")
			earring = true
			tall = 0.95
			stout = 0.9
		Kind.APPRENTICE: # Tobias Rusk
			face = Face.BROAD
			skin = SKINS[2]
			hair = Hair.SHAGGY
			hair_color = Color("44301f")
			beard = Beard.NONE
			hat = Hat.NONE
			shirt = LINEN
			rolled_sleeves = true
			over = Over.APRON
			over_color = Color("7a5433")
			legs = Legs.BREECHES
			legs_color = Color("4b4138")
			feet = Feet.BOOTS
			sash = Color.TRANSPARENT
			neckerchief = Color("5c7a57")
			earring = false
			tall = 1.06
			stout = 0.94
		Kind.NOVICE: # Edda
			face = Face.FINE
			skin = SKINS[3]
			hair = Hair.BUN
			hair_color = Color("2a211d")
			beard = Beard.NONE
			hat = Hat.NONE
			over = Over.ROBE
			over_color = Color("8a7c62")
			sash = Color("6f4f2f")
			neckerchief = Color.TRANSPARENT
			feet = Feet.SHOES
			earring = false
			tall = 0.97
			stout = 0.95
		Kind.BELL: # Captain Bell. On the Kittiwake she's got her hat, and the sea has got into her.
			var is_lost := look_seed == 1
			face = Face.FINE
			skin = Color("93aaa6") if is_lost else SKINS[0]
			eye_color = Color("bff5e6") if is_lost else Color("40586b")
			hair = Hair.LONG
			hair_color = Color("5b3423").darkened(0.45 if is_lost else 0.0)
			beard = Beard.NONE
			hat = Hat.TRICORN if is_lost else Hat.NONE
			hat_color = Color("22303a")
			shirt = LINEN.darkened(0.25 if is_lost else 0.0)
			rolled_sleeves = false
			over = Over.COAT
			over_color = Color("23424d").darkened(0.25 if is_lost else 0.0)
			legs = Legs.BREECHES
			legs_color = Color("4b4138")
			feet = Feet.BOOTS
			sash = Color("b0892f")
			tall = 1.01
			stout = 0.97
		Kind.CAPTAIN:
			var first := look_seed < FINE_COATS.size()
			hat = Hat.TRICORN if first else Hat.BANDANA
			over = Over.COAT
			over_color = FINE_COATS[look_seed % FINE_COATS.size()]
			hat_color = over_color.darkened(0.5) if first else over_color.lightened(0.12)
			shirt = LINEN
			rolled_sleeves = false
			legs = Legs.BREECHES
			feet = Feet.BOOTS
			sash = CLOTHS[(look_seed + 1) % CLOTHS.size()]
			neckerchief = CLOTHS[(look_seed + 4) % CLOTHS.size()] if not first else Color.TRANSPARENT
			earring = not first
