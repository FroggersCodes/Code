class_name Gear
extends Resource
## Something you can hold. To add a weapon, make another .tres file like the ones in
## combat/gear, then add it to the Fighter's list in main.tscn.

@export var title := ""
## A few words about it, for the wheel and the smith's shop.
@export var note := ""
## Which model goes in your hands. ItemMaker draws them.
@export var item: Outfit.Item
@export var icon: Texture2D
## What the smith wants for it. 0 if he doesn't sell it. Guns have to be forged.
@export var price := 0
## Doesn't show up on the wheel until you've got it.
@export var is_secret := false

@export_group("Fighting")
## How much one hit hurts. For guns, that's each ball.
@export var damage := 10.0
## How far away you can hit something, in metres.
@export var reach := 2.7
## How long a swing takes.
@export var seconds := 0.7
## How hard it shoves them back.
@export var knock := 1.0
@export var burns := false
## Health you get back with every hit.
@export var drain := 0.0
## True if it cuts wood from trees.
@export var chops := false

@export_group("Guns")
## How many balls come out at once. 0 if it isn't a gun.
@export var balls := 0
## How far off they can go, in degrees.
@export var spread := 0.0
@export var reload := 0.0
## How many others a shot jumps on to, like lightning.
@export var jumps := 0


func is_gun() -> bool:
	return balls > 0
