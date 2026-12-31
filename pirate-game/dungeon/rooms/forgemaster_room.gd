class_name ForgemasterRoom
extends BossRoom
## The one who made all this. His hammer shakes the floor. He calls for his hands when he's a third
## beaten, and near the end his hammer's so hot that it sends out two rings instead of one.

enum Mood { WORKING, ANGRY, WHITE_HOT }

var _hands: Array[Foe] = [] # who he calls for
var _mood := Mood.WORKING


func set_up(with_plan: RoomPlan, in_dungeon: Dungeon) -> void:
	super(with_plan, in_dungeon)
	boss = _cast_boss(preload("res://combat/foes/forgemaster.tres"))
	for i in 3:
		_hands.append(dungeon.crew.change(preload("res://combat/foes/cinder.tres")))
	cast.append_array(_hands)


## Fires round the edge of the floor, and an anvil that only he could use.
func _design() -> void:
	for i in 6:
		var spot := Vector2.from_angle(PI * 0.5 + TAU * (i + 0.5) / 6.0) * 12.4
		take(spot, 0.8)
		model.place = Transform3D(Basis(Vector3.UP, i * 1.1), on_floor(spot))
		Props.fire_bowl(model)
		add_post(on_floor(spot), 0.42, 1.25)
		add_fire(on_floor(spot, 1.3), 1.25, 1.35)
	var side := 1.0 if random.randf() < 0.5 else -1.0
	var there := Vector2(side * 7.0, -5.0)
	model.place = Transform3D(Basis(Vector3.UP, -side * 0.6).scaled(Vector3.ONE * 1.9), on_floor(there))
	FoundryProps.anvil(model)
	model.place = Transform3D.IDENTITY
	add_post(on_floor(there + Vector2(-side * 0.6, 1.1)), 1.35, 1.7)
	take(there + Vector2(-side * 0.6, 1.1), 1.9)


func _begin() -> void:
	dungeon.player.shake(0.8)
	made_noise.emit("rumble", dungeon.player.global_position, 0.8)
	dungeon.say("The Forgemaster looks up from his work.", Hud.BAD, 4.5)
	dungeon.explain("When his hammer hits the floor, jump over the fire.", 9.0)
	bring_in(boss, to_global(on_floor(Vector2(0.0, -2.0))))
	_next_storm = 9.0


func _fight_on(delta: float) -> void:
	var him := _find(boss)
	if not him:
		tell(&"won")
		return
	var left := him.health / dungeon.crew.change(preload("res://combat/foes/forgemaster.tres")).health
	if _mood == Mood.WORKING and left < 0.66:
		_mood = Mood.ANGRY
		boss.speed *= 1.1
		call_in(_hands)
		_next_storm = 5.0
		_turn_worse(him, "He's calling for his hands!")
	elif _mood == Mood.ANGRY and left < 0.33:
		_mood = Mood.WHITE_HOT
		boss.speed *= 1.1
		boss.wind_up *= 0.9
		boss.slams = 0.65
		boss.quakes_twice = true
		_next_storm = 1.0
		_turn_worse(him, "The roof's coming down!")
	_next_storm -= delta
	if _next_storm <= 0.0:
		_next_storm = [10.0, 8.5, 7.0][_mood]
		_rain(6 if _mood == Mood.WHITE_HOT else 4, 2.3, 1.7, 20.0, true)
	dungeon.show_struggle(boss.title, left)
