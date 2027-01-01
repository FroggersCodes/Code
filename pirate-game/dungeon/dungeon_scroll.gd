class_name DungeonScroll
extends Resource
## A scroll that opens a dungeon. You can't buy one, and you only ever have one of each.

@export var delve: Delve
## Which tunnels it leads to. The same number always gives the same ones.
@export var number := 0
## How many times you've been carried out with your pockets full of gold. There's less left every time.
@export var times_robbed := 0


static func make(for_delve: Delve) -> DungeonScroll:
	var scroll := DungeonScroll.new()
	scroll.delve = for_delve
	scroll.move_the_tunnels()
	return scroll


## The share of the gold that's still down there.
func left_over() -> float:
	return pow(0.5, times_robbed)


## Nothing down there will be where it was.
func move_the_tunnels() -> void:
	number = randi_range(1, 0x7fffffff)
