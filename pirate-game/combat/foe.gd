class_name Foe
extends Resource
## A kind of skeleton that guards treasure. The files are in combat/foes. To invent one,
## duplicate a file, change its numbers and add it to a wave in combat/threats.

@export var title := ""
## 1 wears rags and 5 is a captain. It sets their clothes and the colour of their eyes. 6 is burnt
## black, with a fire where its heart was. 7 to 10 come from the bottom of the sea: the drowned, the king's guards, the
## ones with a jellyfish on their heads, and the king.
@export_range(1, 10) var rank := 1
## Each one carries one of these.
@export var weapons: Array[Outfit.Item] = []
@export var size := 1.0

@export_group("Fighting")
@export var health := 30.0
@export var damage := 8.0
## Metres per second. You walk at 4.6 and run at 7.8.
@export var speed := 3.6
## How far away it can hit you, in metres.
@export var reach := 2.3
## Seconds it takes to wind up a swing. Longer is easier to block.
@export var wind_up := 0.8
## Seconds it waits after a swing.
@export var rest := 1.4
## How many swings it can do in a row.
@export var combo := 1
## How much you have to hurt it before it staggers. 0 means every hit does it.
@export var poise := 0.0
## How often it parries a swing, from 0 to 1. Heavy weapons get through anyway.
@export var parry := 0.0
## Stays back and fires a pistol.
@export var shoots := false
## Seconds it takes to load its pistol again.
@export var load_seconds := 3.4
## Stays back and throws bombs.
@export var throws := false
## Its heart bursts into flames a moment after you break it.
@export var bursts := false
## Its two-handed swings shake the ground. Jump over the wave.
@export var quakes := false
## The same, but there's a second wave right behind the first.
@export var quakes_twice := false
## How often a swing is one of those, from 0 to 1.
@export var slams := 0.0
## Gets a health bar at the top of the screen, and calls for help when it's half beaten.
@export var is_boss := false


## The weapon that goes with one of its looks, so the same look always holds the same thing.
func weapon_for(look: int) -> Outfit.Item:
	return weapons[look % weapons.size()]
