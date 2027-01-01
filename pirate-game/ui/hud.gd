class_name Hud
extends Control
## What you see while playing: hull, sails, gold, the compass, what E does, and messages.

const GOOD := Color("41f0ae") # same green as the light on planks
const GOLD := Color("ffcc54")
const BAD := Color("ff7a5c")
const PLAIN := Color("f7edd6")
const CARGO_AT := 58.0
const CARGO_LINE := 25.5

var _message_tween: Tween
var _flash_tween: Tween
var _help_tween: Tween
var _quest_tween: Tween
var _counts: Dictionary[Supply, Label] = {}

@onready var compass: Compass = %Compass
@onready var reticle: Reticle = %Reticle
@onready var _ship_status: Control = %ShipStatus
@onready var _hull_bar: ProgressBar = %HullBar
@onready var _hull_text: Label = %HullText
@onready var _sail_text: Label = %SailText
@onready var _gold_text: Label = %GoldText
@onready var _cargo_text: Label = %CargoText
@onready var _message: Control = %Message
@onready var _message_text: Label = %MessageText
@onready var _flash: ColorRect = %Flash
@onready var _help: Control = %Help
@onready var _help_text: Label = %HelpText
@onready var _offer: Control = %Offer
@onready var _offer_text: Label = %OfferText
@onready var _offer_bar: ProgressBar = %OfferBar


func _ready() -> void:
	for supply in Captain.SUPPLIES:
		var picture := TextureRect.new()
		picture.texture = supply.icon
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.custom_minimum_size = Vector2(30, 30)
		%Supplies.add_child(picture)
		var count := Label.new()
		count.add_theme_color_override("font_outline_color", Color(0.045, 0.105, 0.135, 0.85))
		count.add_theme_constant_override("outline_size", 7)
		count.custom_minimum_size.x = 28.0
		%Supplies.add_child(count)
		_counts[supply] = count


func begin() -> void:
	show()
	_message.modulate.a = 0.0
	_flash.modulate.a = 0.0
	_help.modulate.a = 0.0
	offer("")


func show_ship(ship: Ship, aboard: bool) -> void:
	_ship_status.visible = aboard
	var share := ship.hull / ship.max_hull()
	_hull_bar.max_value = ship.max_hull()
	_hull_bar.value = ship.hull
	_hull_bar.self_modulate = GOOD if share > 0.35 else BAD
	_hull_text.text = "Hull %d / %d" % [ceili(ship.hull), roundi(ship.max_hull())]
	_sail_text.text = "Sails %d%%" % roundi(ship.sails * 100.0)
	if ship.torn > 0.0:
		_sail_text.text += ", torn"
	_sail_text.add_theme_color_override("font_color", PLAIN if ship.torn < 1.0 else BAD)


## Says that R mends the ship. Only when it needs it.
func show_mending(ship: Ship) -> void:
	%Mend.visible = (ship.is_mending or ship.could_mend) and not ship.mates.is_empty()
	%MendText.text = "Mending..." if ship.is_mending else "Mend the ship"


func show_wind(wind: Vector2, ship: Ship, tailwind: float) -> void:
	%WindDial.show_wind(wind, ship, tailwind)
	%WindText.text = "Wind behind you" if tailwind > 0.5 else "Wind against you" if tailwind < -0.45 else "Wind from the side"


## The skeleton ship that's after you. Pass null when there isn't one.
func show_enemy(enemy: SkeletonShip) -> void:
	%Enemy.visible = enemy != null
	if enemy:
		%EnemyName.text = enemy.patrol.title
		%EnemyBar.value = enemy.hull / enemy.max_hull()


## How the fight's going. Pass null when there isn't one.
func show_fight(threat: Threat, wave := 0, left := 0, boss: Guardian = null) -> void:
	if not threat:
		show_struggle("")
	elif boss:
		show_struggle(boss.foe.title, threat.level, boss.health / boss.most_health)
	elif left == 0:
		show_struggle("Get ready...", threat.level)
	elif threat.waves.size() == 1:
		show_struggle("%d left" % left, threat.level)
	else:
		show_struggle("Wave %d of %d, %d left" % [wave, threat.waves.size(), left], threat.level)


## The panel at the top: how dangerous it is, a few words, and the health of whoever's in charge, from
## 0 to 1. Pass "" to hide it.
func show_struggle(text: String, level := 1, boss := -1.0) -> void:
	%Fight.visible = text != ""
	if text == "":
		return
	%Skulls.level = level
	%FightText.text = text
	%BossBar.visible = boss >= 0.0
	%BossBar.value = boss
	%BossBar.self_modulate = Threat.color(level)


## Only while you're on foot, and only if you're hurt or in a fight.
func show_health(health: float, show_it: bool) -> void:
	%HealthStatus.visible = show_it
	%HealthBar.value = health
	%HealthBar.self_modulate = GOOD if health > 35.0 else BAD
	%HealthText.text = "Health %d" % ceili(health)
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.006)
	%Hurt.modulate.a = smoothstep(55.0, 5.0, health) * pulse if show_it else 0.0


func show_captain(captain: Captain) -> void:
	_gold_text.text = "%d gold" % captain.gold
	var lines: Array[String] = ["Shelves %d / %d" % [captain.shelves.size(), captain.ship.shelves()], "Hold %d / %d" % [captain.hold_used(), captain.hold_size()], "Scrolls %d / %d" % [captain.bought_scrolls().size(), Captain.MAX_SCROLLS]]
	if captain.satchel:
		lines.append("Satchel %d" % captain.in_satchel())
	_cargo_text.text = "\n".join(lines)
	var below := CARGO_AT + CARGO_LINE * lines.size()
	var special := captain.dungeon_scrolls.size()
	%Special.visible = special > 0
	if special > 0:
		%Special.text = "\n".join(captain.dungeon_scrolls.map(func(scroll: DungeonScroll) -> String: return scroll.delve.scroll_title))
		%Special.add_theme_color_override("font_color", captain.dungeon_scrolls[0].delve.color.lightened(0.2))
		%Special.position.y = below
		below += CARGO_LINE * special
	%Supplies.position.y = below + 3.0
	%Quest.position.y = below + 42.0
	for supply in _counts:
		var left := captain.supplies[supply]
		_counts[supply].text = str(left)
		_counts[supply].add_theme_color_override("font_color", PLAIN if left > 0 else BAD)


## What you're meant to be doing. Pass "" when there's nothing. `is_news` lights it up for a moment.
func show_quest(title: String, text: String, is_news: bool) -> void:
	%QuestTitle.text = title if text != "" else ""
	%QuestText.text = text
	if _quest_tween:
		_quest_tween.kill()
	%Quest.modulate = Color(1.0, 1.0, 1.0, 0.85)
	if is_news and text != "":
		%Quest.modulate = Color(1.5, 1.4, 1.0, 0.0)
		_quest_tween = create_tween()
		_quest_tween.tween_property(%Quest, "modulate:a", 1.0, 0.5)
		_quest_tween.tween_interval(2.5)
		_quest_tween.tween_property(%Quest, "modulate", Color(1.0, 1.0, 1.0, 0.85), 2.0)


## Your friends' names, and how they're doing. They go under whatever else is in that corner.
func show_friends(mates: Array[Mate]) -> void:
	%Crew.position.y = _ship_status.position.y
	for above: Control in [_ship_status, %HealthStatus]:
		if above.visible:
			%Crew.position.y += above.get_combined_minimum_size().y + 12.0
	if %Crew.get_child_count() != mates.size() * 2:
		for each in %Crew.get_children():
			%Crew.remove_child(each)
			each.queue_free()
		for mate in mates:
			var called := Label.new()
			called.add_theme_color_override("font_outline_color", Color(0.045, 0.105, 0.135, 0.85))
			called.add_theme_constant_override("outline_size", 6)
			called.add_theme_font_size_override("font_size", 16)
			%Crew.add_child(called)
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(90, 8)
			bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			%Crew.add_child(bar)
	for i in mates.size():
		var called: Label = %Crew.get_child(i * 2)
		called.text = mates[i].called
		called.modulate.a = 1.0 if mates[i].place != Mate.Place.AWAY else 0.5
		var bar: ProgressBar = %Crew.get_child(i * 2 + 1)
		bar.value = mates[i].health if mates[i].is_standing() else 0.0
		bar.self_modulate = GOOD if mates[i].health > 35.0 else BAD


## What you've got so far on a trip into the mountain. Pass null when you're not on one.
func show_trip(dungeon: Dungeon) -> void:
	for each: Control in [_gold_text, _cargo_text, %Supplies, %Special, %Quest]:
		each.visible = dungeon == null
	%Trip.show_trip(dungeon)


## Shows what's in your hands, in the corner. Null for nothing.
func show_held(gear: Gear) -> void:
	%HeldIcon.texture = gear.icon if gear else ItemWheel.HAND


## The same, for something big that you've got in both arms.
func show_load(prize: Prize) -> void:
	%HeldIcon.texture = prize.good.icon


## Says what pressing E does right now. Pass "" to hide it. `progress` is for holding E down.
func offer(text: String, progress := 0.0) -> void:
	_offer.visible = text != ""
	_offer_text.text = text
	_offer_bar.visible = progress > 0.0
	_offer_bar.value = progress


func say(text: String, color := PLAIN, seconds := 2.0) -> void:
	_message_text.text = text
	_message_text.add_theme_color_override("font_color", color)
	_message.modulate.a = 1.0
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


## Shows a tip at the bottom of the screen for a while.
func explain(text: String, seconds := 9.0) -> void:
	_help_text.text = text
	_help.modulate.a = 1.0
	if _help_tween:
		_help_tween.kill()
	_help_tween = create_tween()
	_help_tween.tween_interval(seconds)
	_help_tween.tween_property(_help, "modulate:a", 0.0, 1.0)


## Puts away whatever it's saying.
func hush() -> void:
	for tween in [_message_tween, _help_tween]:
		if tween:
			tween.kill()
	_message.modulate.a = 0.0
	_help.modulate.a = 0.0


## Fills the screen with a colour, and lets you see again a moment later.
func blind(color: Color, seconds := 0.8) -> void:
	var tween := create_tween()
	%Blind.color = color
	%Blind.modulate.a = 1.0
	tween.tween_property(%Blind, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func flash() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.modulate.a = 0.22 # gentle, because cannonballs often land in a row
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.5)
