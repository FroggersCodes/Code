class_name DriftRoom
extends CrossingRoom
## A trench with something in it that stings. You get across on whatever's swimming about in there: jellyfish that
## throw you from one to the next, or manta rays you can ride.

const TIPS := {RoomShapes.Crossing.STONES: "The jellyfish will throw you. Steer while you're in the air.", RoomShapes.Crossing.SLABS: "The rays don't mind you standing on them. Hop on, and change halfway."}
const FIRST := 5.6 # metres from the edge to the first jellyfish
const APART := 8.4 # and then to the next
const SMALL := 1.55 # jellyfish
const BIG := 1.85


func _lay_steps(from: float, to: float) -> void:
	Kit.draft(&"coral_post", DrownedProps.post)
	var side := 1.0 if random.randf() < 0.5 else -1.0
	if plan.variant == RoomShapes.Crossing.STONES:
		var far := edge * 2.0 - FIRST * 2.0
		var count := ceili(far / APART) + 1
		for i in count:
			var on := i / (count - 1.0)
			var z := edge - FIRST - far * on
			var x := lerpf(from, to, (i + 1.0) / (count + 1.0)) + side * (1.5 if i % 2 else -1.5)
			_spots.append({"at": Vector3(x, 0.0, z), "size": random.randf_range(SMALL, BIG), "drift": Vector3(random.randf_range(0.9, 1.9) * side if i % 2 else 0.0, 0.0, 0.0), "beat": random.randf()})
			if i == (count - 1) / 2:
				_prize_stone = Vector2(signf(-side if i % 2 == 0 else side) * 7.0, z + 1.5) # close enough to jump back from
	else:
		Kit.draft(&"manta", DrownedProps.manta)
		var long := (edge - 3.6 - 1.5) * 0.5 # each of them goes up and down half of the trench
		for i in 2:
			var x := lerpf(from, to, 0.25 + i * 0.5)
			_spots.append({"at": Vector3(x, 0.0, (edge - 3.6 - long) * (1.0 if i == 0 else -1.0)), "reach": Vector2(3.0 * side, long), "beat": 0.5 * i + 0.1})
			side = -side
		_prize_stone = Vector2(7.2 * side, random.randf_range(-1.5, 1.5))


func _fill() -> void:
	for spot in _spots:
		if spot.has("size"):
			var pad := JellyPad.make(spot.at, spot.size, SeaLamps.strong(dungeon.flame).lerp(Color("c58cff"), random.randf() * 0.6), spot.drift, spot.beat)
			pad.made_noise.connect(made_noise.emit)
			steps.append(pad)
			add_child(pad)
		else:
			var ray := Manta.make(spot.at, spot.reach, lerpf(12.5, 10.0, plan.depth), spot.beat)
			steps.append(ray)
			add_child(ray)
	_put_up_the_prize()


func meet() -> void:
	dungeon.explain(TIPS[plan.variant])


func _move_steps(delta: float) -> void:
	for step in steps:
		if step is JellyPad:
			step.update(dungeon.player, dungeon.everyone(), dungeon.clock, delta)
		else:
			(step as Manta).update(dungeon.player, dungeon.clock)
