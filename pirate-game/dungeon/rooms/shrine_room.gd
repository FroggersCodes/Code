class_name ShrineRoom
extends Room
## A quiet place with three brands to choose from. You can only take one.

const HIGH := 1.62

var offers: Array[Brand] = []
var has_chosen := false

var _spots: Array[Transform3D] = []
var _marks: Array[Node3D] = []
var _places: Array[Spot] = []
var _time := 0.0
var _lift := Vector2.ZERO # which takes things up, but not you


## Which brands are on offer. It has to be called before draft().
func offer(brands: Array[Brand]) -> void:
	offers = brands


func _design() -> void:
	var alcove: Vector2 = plan.outline[1].at
	var side := signf(alcove.x)
	for i in 3:
		var out := Vector2(side, 0.0).rotated((i - 1) * 0.95)
		var spot := alcove + out * 2.9
		var way := -out
		_spots.append(Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), on_floor(spot)))
		take(spot, 0.9)
		model.place = _spots[i]
		if plan.is_sea():
			DrownedProps.pedestal(model)
		else:
			Props.pedestal(model)
		add_post(_spots[i].origin, 0.5, 1.1)
		Kit.draft(StringName("brand%d" % Dungeon.BRANDS.find(offers[i])), Props.rune.bind(Dungeon.BRANDS.find(offers[i])))
		for j in 9: # candles all round the back of it
			var angle := PI * 0.5 + (j - 4.0) * 0.42 + random.randf_range(-0.1, 0.1)
			var far := random.randf_range(0.68, 0.98)
			var foot := Vector3(cos(angle) * far, 0.0, -sin(angle) * far)
			if plan.is_sea():
				DrownedProps.pearl_light(model, foot, random.randf_range(0.16, 0.27))
			else:
				HeartProps.candle(model, foot, random.randf_range(0.12, 0.38))
	model.place = Transform3D.IDENTITY
	take(alcove, 2.0, false)
	draft_hoist()
	_lift = clearest_spot(Vector2(-side * 2.6, 0.0), 1.2)
	take(_lift, 1.2, false)
	add_lamp(on_floor(alcove, 3.4), 9.0, 1.3, Color("a9c8ff"))


func _fill() -> void:
	add_hoist(_lift)
	for i in offers.size():
		var brand := offers[i]
		var mark := Node3D.new()
		mark.transform = _spots[i].translated_local(Vector3.UP * HIGH)
		var rune := Props.glowing(Kit.mesh(StringName("brand%d" % Dungeon.BRANDS.find(brand)), Props.rune.bind(Dungeon.BRANDS.find(brand))), brand.color)
		mark.add_child(rune)
		var light := OmniLight3D.new()
		light.light_color = brand.color
		light.light_energy = 1.7
		light.omni_range = 4.6
		light.position = Vector3(0.0, 0.1, 0.35)
		mark.add_child(light)
		_marks.append(mark)
		add_child(mark)
		var place := Spot.make("%s. %s" % [brand.title, brand.note], _spots[i] * Vector3(0.0, 1.3, 0.3), choose.bind(i), 2.1)
		_places.append(place)
		add_child(place)


func meet() -> void:
	dungeon.explain("Take one of these brands. It's yours until you leave %s." % dungeon.delve.place)


## Everybody chooses their own, so nobody else needs to know.
func choose(which: int) -> void:
	if has_chosen:
		return
	has_chosen = true
	for i in _marks.size():
		_places[i].enabled = false
		Burst.glitter(self, _marks[i].position, offers[i].color, 1.5 if i == which else 0.5)
		_marks[i].hide()
	made_noise.emit("power", _marks[which].global_position, 1.0)
	dungeon.take_brand(offers[which])
	dungeon.heal(100.0)


func update(delta: float) -> void:
	super(delta)
	_time += delta
	for i in _marks.size():
		_marks[i].position.y = _spots[i].origin.y + HIGH + 0.05 * sin(_time * 1.6 + i * 2.0)
		_marks[i].get_child(0).rotation.y = 0.5 * sin(_time * 0.9 + i * 2.0)
