class_name Delve
extends Resource
## A dungeon you can go to, and the scroll that opens it. The files are in dungeon/delves.

@export var title := ""
## The island the way in is on.
@export var island := ""
@export var scroll_title := ""
## A picture of it, if it's something you can make.
@export var icon: Texture2D
@export_multiline var note := ""
## What you'd hear about the scroll before you have it.
@export_multiline var rumour := ""
@export var color := Color("ff8c2a")

@export_group("Words")
enum Realm { MOUNTAIN, SEA }
## What it's like inside.
@export var realm := Realm.MOUNTAIN
## The way in, for the middle of a sentence. And for the compass.
@export var door := "the iron door"
@export var door_title := "The iron door"
@export var place := "the mountain"
## What happens when you've got what opens it. %s is the scroll's title.
@export var opens := "%s flares up, and the door starts to roll."
## What you find out when you haven't.
## And what you hear when you come out and it isn't finished with you. %s is the scroll's title again.
@export var still_works := "%s still glows. Somebody else is waiting down there."
@export_multiline var locked := ""
@export var answer := "Something knocks back."
@export var used_up := "%s has burned away. Somebody out at sea has another."
## For friends who came along without one of their own.
@export var win_one := "You can win a scroll of your own from somebody out at sea."
@export var sent_up := "Up it goes. It'll be waiting for you on the beach."
@export var saved := "Not yet, says the mountain. You get back up."
## For drawing it on a map.
@export var ink := Color("b8481c")

@export_group("The first time")
## Who's at the bottom until you've got what they carry. It's a number from RoomShapes.Boss, and -1 is for anybody.
@export var first_boss := -1
@export var first_prize: Gear

@export_group("The totem")
## What's in the hoard, for anybody who's beaten everyone who keeps it.
@export var totem: Good
## Who they are, in the order of RoomShapes.Boss, for the middle of a sentence.
@export var keepers := PackedStringArray()

@export_group("Forging")
## What's in its better strongboxes.
@export var steel: Stuff
## What you get for beating whoever's at the bottom.
@export var heart: Stuff
