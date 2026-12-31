@tool
class_name Volcano
extends Sight
## Lava, smoke and rubies in the crater, and a river of lava that runs down to the sea. Goes in the
## middle of an island that has a crater.

@export var ruby: Good
## How big the lake of lava is, in metres from its middle.
@export var pool := 24.0
## Where the lava runs, from the edge of the lake to the sea. Measured from the middle of the island.
@export var river := PackedVector2Array()

const WIDTH := 7.0 # of the river
const DEEP := 2.6 # how far it has cut into the ground
const STEP := 4.0
const ROCK := Color("3d3735")

## Where you can hear it bubble along the river.
var falls: Array[Node3D] = []
## The middle of the river, from top to bottom. Measured from the middle of the island.
var stream := PackedVector3Array()

var _surface := 0.0 # of the lake


func shape_land(on_island: Island) -> void:
	var bed := on_island.ground(0.0, 0.0)
	for angle in 8:
		bed = minf(bed, on_island.ground(cos(angle * PI / 4.0) * pool * 0.6, sin(angle * PI / 4.0) * pool * 0.6))
	_surface = bed + 0.9
	on_island.reshape(Vector2.ZERO, pool * 1.6, func(spot: Vector2, now: float) -> float: # with a bank to walk on
		var away := spot.length() / pool
		return lerpf(lerpf(bed, _surface + 0.8, smoothstep(1.0, 1.2, away)), now, smoothstep(1.3, 1.52, away)))
	stream.clear()
	if river.size() < 2:
		return
	var curve := Curve2D.new()
	for i in river.size():
		var bend := (river[mini(i + 1, river.size() - 1)] - river[maxi(i - 1, 0)]) / 6.0
		curve.add_point(river[i], -bend, bend)
	var height := _surface
	for i in int(curve.get_baked_length() / STEP) + 1:
		var spot := curve.sample_baked(i * STEP)
		height = minf(height - 0.04, on_island.ground(spot.x, spot.y) - DEEP + 0.8)
		stream.append(Vector3(spot.x, height, spot.y))
		if height < -1.6: # it sets as soon as it's in the sea
			break
	var bottom := PackedVector3Array()
	for point in stream:
		bottom.append(point - Vector3.UP * 0.8)
	on_island.make_shelf(bottom, WIDTH, 5.0, true)


func _build() -> void:
	_surface -= position.y
	falls.clear()
	var lake := Lava.lake(pool * 1.12)
	lake.position.y = _surface
	_add(lake, "Lava")
	_add_glow(Vector3(0.0, _surface + 8.0, 0.0), 11.0, pool * 3.4)
	var embers := Lava.embers(Vector2.ONE * pool * 0.6, 90, 1.4)
	embers.visibility_range_end = 420.0
	embers.position.y = _surface
	_add(embers, "Embers")
	for i in 3:
		var angle := i * 2.1 + 0.4
		var away := pool * 1.12 + 2.5
		var spot := Vector3(cos(angle) * away, 0.0, sin(angle) * away)
		spot.y = _ground(spot.x, spot.z)
		_hide_find(Find.Look.GEM, spot, angle).good = ruby

	var smoke := Smoke.make(46.0, 7.5, 26.0, 52, Color("575253"))
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = pool * 0.35
	smoke.position.y = _surface + 4.0
	smoke.material_override = Smoke.PUFF.duplicate()
	smoke.material_override.set_shader_parameter("fire", Vector3(5.5, 1.5, 0.25))
	smoke.material_override.set_shader_parameter("fire_height", global_position.y + _surface)
	_add(smoke, "Smoke")
	if stream:
		_add_river()


func _add_river() -> void:
	var line := PackedVector3Array()
	for point in stream:
		line.append(point - position)
	_add(Lava.river(line, WIDTH + 1.6), "River")
	_model.area = 60.0
	for i in line.size():
		island.keep_clear(stream[i].x, stream[i].z, WIDTH * 0.5 + 5.0)
		if i % 9 == 4 and line[i].y > -position.y:
			falls.append(_add_glow(line[i] + Vector3.UP * 2.6, 4.5, 24.0))
		if stream[i].y < -1.0:
			continue
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]) * Vector3(1.0, 0.0, 1.0)
		var side := way.normalized().cross(Vector3.UP)
		for bank: float in [-1.0, 1.0]: # stone that has already set
			for j in 2:
				var size := _model.random.randf_range(1.3, 3.0)
				var spot := line[i] + side * bank * (WIDTH * 0.5 + 0.7 + j * 1.3) + way.normalized() * _model.random.randf_range(-1.8, 1.8)
				spot.y = maxf(_ground(spot.x, spot.z), line[i].y - 0.7)
				_model.use(Surface.ROCK, ROCK.lightened(_model.random.randf() * 0.09))
				_model.ball(spot, Vector3(size, size * _model.random.randf_range(0.5, 0.95), size * _model.random.randf_range(0.8, 1.2)), 9, 0.24)
	# Where it meets the sea.
	for i in line.size():
		if stream[i].y < 0.4:
			var steam := Smoke.make(15.0, 4.2, 9.0, 26, Color("dfe6e8"))
			steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			steam.emission_sphere_radius = WIDTH * 0.7
			steam.visibility_range_end = 700.0
			steam.position = line[i]
			_add(steam, "Steam")
			break


func _add_glow(where: Vector3, strength: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = Color("ff7a34")
	light.light_energy = strength
	light.omni_range = reach
	light.position = where
	_add(light, "Glow")
	return light


## Where you get thrown back from if you've put your feet in the lava, or INF if you haven't.
func burnt_by(point: Vector3) -> Vector3:
	var spot := to_local(point)
	if Vector2(spot.x, spot.z).length() < pool * 1.12 - 0.3 and spot.y < _surface + 0.2:
		return global_position
	spot += position
	for i in stream.size() - 1:
		var on_line := Geometry3D.get_closest_point_to_segment(spot, stream[i], stream[i + 1])
		if absf(spot.y - on_line.y) < 0.55 and Vector2(spot.x - on_line.x, spot.z - on_line.z).length() < WIDTH * 0.5 + 0.2:
			return island.to_global(on_line)
	return Vector3.INF


func _ready() -> void:
	add_to_group("volcanoes")
