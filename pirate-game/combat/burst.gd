class_name Burst
extends CPUParticles3D
## A puff of smoke, a splash or a spray of splinters. It plays once and removes itself.

## While this is true nothing shows up. It's for things that happened before you got there.
static var is_quiet := false
## Under the sea there are bubbles instead of smoke and flames.
static var is_under_water := false

static var _shapes: Dictionary[String, Mesh] = {}


## Gun smoke, blown along `way`. `size` 1 is a cannon.
static func smoke(parent: Node3D, where: Vector3, way: Vector3, size := 1.0) -> void:
	if is_under_water:
		bubbles(parent, where, way, size)
		return
	var burst := _make(18, 2.4 * sqrt(size), Smoke.square(), Smoke.PUFF)
	burst.direction = way
	burst.spread = 16.0
	burst.initial_velocity_min = 2.0 * size
	burst.initial_velocity_max = 11.0 * sqrt(size)
	burst.damping_min = 5.0
	burst.damping_max = 8.0
	burst.gravity = Vector3(0.6, 0.5, 0.2)
	burst._grow(0.6 * size, 4.6 * size)
	burst._fade([Color(1.0, 0.8, 0.45, 0.95), Color(0.82, 0.82, 0.8, 0.55), Color(0.85, 0.86, 0.87, 0.0)], [0.0, 0.08, 1.0])
	burst._play(parent, where)
	_flash(burst, Color("ffb050"), 4.0, 12.0 * sqrt(size), 0.18)


## White clouds from something hot going into water.
static func steam(parent: Node3D, where: Vector3, size := 1.0) -> void:
	if is_under_water:
		bubbles(parent, where, Vector3.UP, size * 0.5)
		return
	var burst := _make(14, 1.9, Smoke.square(), Smoke.PUFF)
	burst.direction = Vector3.UP
	burst.spread = 38.0
	burst.initial_velocity_min = 0.5 * size
	burst.initial_velocity_max = 2.4 * size
	burst.damping_min = 0.6
	burst.damping_max = 1.4
	burst.gravity = Vector3.UP * 0.5
	burst._grow(0.3 * size, 1.7 * size)
	burst._fade([Color(0.96, 0.97, 0.98, 0.8), Color(0.94, 0.95, 0.96, 0.4), Color(0.94, 0.95, 0.96, 0.0)], [0.0, 0.4, 1.0])
	burst._play(parent, where)


## A column of water. `size` 1 is a cannonball.
static func splash(parent: Node3D, where: Vector3, size := 1.0) -> void:
	_drops(parent, where, size)
	var burst := _make(22, 1.25, Smoke.square(), Smoke.PUFF)
	burst.direction = Vector3.UP
	burst.spread = 12.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.45 * size
	burst.initial_velocity_min = 3.0 * sqrt(size)
	burst.initial_velocity_max = 10.5 * sqrt(size)
	burst.gravity = Vector3.DOWN * 13.0
	burst._grow(0.7 * size, 2.3 * size)
	burst._fade([Color(0.96, 1.0, 1.0, 0.85), Color(0.95, 1.0, 1.0, 0.6), Color(0.95, 1.0, 1.0, 0.0)], [0.0, 0.5, 1.0])
	burst._play(parent, where)


static func _drops(parent: Node3D, where: Vector3, size: float) -> void:
	var burst := _make(26, 1.4, _shape("drop", func(shape: MeshMaker) -> void:
		shape.use(Surface.POLISHED, Color("dcf1f1")).ball(Vector3.ZERO, Vector3.ONE * 0.11, 6)), MeshMaker.SOLID)
	burst.direction = Vector3.UP
	burst.spread = 26.0
	burst.initial_velocity_min = 4.0 * sqrt(size)
	burst.initial_velocity_max = 11.5 * sqrt(size)
	burst.gravity = Vector3.DOWN * 13.0
	burst._grow(size, 0.5 * size)
	burst._play(parent, where)


## Bits of broken ship.
static func splinters(parent: Node3D, where: Vector3, out: Vector3) -> void:
	var burst := _make(20, 1.5, _shape("splinter", func(shape: MeshMaker) -> void:
		shape.use(Surface.WOOD, Color("9a7348")).spar(Vector3(0.0, -0.32, 0.0), Vector3(0.0, 0.34, 0.0), 0.05, 0.004, 4)), MeshMaker.SOLID)
	burst.particle_flag_align_y = true
	burst.direction = out + Vector3.UP * 0.8
	burst.spread = 48.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 9.5
	burst.gravity = Vector3.DOWN * 12.0
	burst.scale_amount_min = 0.5
	burst._play(parent, where)
	dust(parent, where, Color("6f6455"))


## Bits of torn sail.
static func scraps(parent: Node3D, where: Vector3, way: Vector3, cloth: Color) -> void:
	var burst := _make(14, 2.6, _shape("scrap" + cloth.to_html(), func(shape: MeshMaker) -> void:
		shape.use(Surface.SAIL, cloth.darkened(0.1)).box(Vector3.ZERO, Vector3(0.3, 0.22, 0.012), 0.0)), MeshMaker.SOLID)
	burst.direction = way
	burst.spread = 50.0
	burst.initial_velocity_min = 1.5
	burst.initial_velocity_max = 8.0
	burst.damping_min = 3.0
	burst.damping_max = 5.0
	burst.gravity = Vector3.DOWN * 3.0
	burst.angular_velocity_min = -260.0
	burst.angular_velocity_max = 260.0
	burst.particle_flag_rotate_y = true
	burst.scale_amount_min = 0.35
	burst._play(parent, where)


## A cloud of dust or dirt.
static func dust(parent: Node3D, where: Vector3, tint: Color, size := 1.0) -> void:
	var burst := _make(14, 1.4, Smoke.square(), Smoke.PUFF)
	burst.direction = Vector3.UP
	burst.spread = 60.0
	burst.initial_velocity_min = 1.0 * size
	burst.initial_velocity_max = 4.5 * size
	burst.damping_min = 2.0
	burst.damping_max = 3.0
	burst.gravity = Vector3.ZERO
	burst._grow(0.5 * size, 2.6 * size)
	burst._fade([Color(tint, 0.85), Color(tint, 0.0)], [0.0, 1.0])
	burst._play(parent, where)


## Steel hitting steel.
static func sparks(parent: Node3D, where: Vector3) -> void:
	var burst := _make(16, 0.4, _shape("spark", func(shape: MeshMaker) -> void:
		shape.glow = 1.0
		shape.use(Surface.PLAIN, Color("ffd98a")).spar(Vector3(0.0, -0.03, 0.0), Vector3(0.0, 0.04, 0.0), 0.0035, 0.001, 4)), MeshMaker.SOLID)
	burst.particle_flag_align_y = true
	burst.direction = Vector3.UP
	burst.spread = 95.0
	burst.initial_velocity_min = 1.5
	burst.initial_velocity_max = 5.0
	burst.gravity = Vector3.DOWN * 9.0
	burst._grow(1.0, 0.2)
	burst._play(parent, where)


## Bits of bone.
static func chips(parent: Node3D, where: Vector3, count := 8) -> void:
	var burst := _make(count, 0.9, _shape("chip", func(shape: MeshMaker) -> void:
		shape.use(Surface.BONE, Bones.BONE).spar(Vector3(0.0, -0.03, 0.0), Vector3(0.0, 0.035, 0.0), 0.011, 0.004, 5)), MeshMaker.SOLID)
	burst.direction = Vector3.UP
	burst.spread = 80.0
	burst.initial_velocity_min = 1.0
	burst.initial_velocity_max = 4.0
	burst.gravity = Vector3.DOWN * 12.0
	burst.scale_amount_min = 0.4
	burst._play(parent, where)
	dust(parent, where, Color("cfc5ae"), 0.16)


## Dirt thrown up from the ground.
static func clods(parent: Node3D, where: Vector3, dirt: Color) -> void:
	var burst := _make(26, 1.1, _shape("clod", func(shape: MeshMaker) -> void:
		shape.use(Surface.DIRT, dirt).ball(Vector3.ZERO, Vector3.ONE * 0.1, 7, 0.25)), MeshMaker.SOLID)
	burst.explosiveness = 0.55
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.35
	burst.direction = Vector3.UP
	burst.spread = 35.0
	burst.initial_velocity_min = 1.6
	burst.initial_velocity_max = 4.6
	burst.gravity = Vector3.DOWN * 11.0
	burst.scale_amount_min = 0.35
	burst._play(parent, where)
	dust(parent, where, dirt, 0.5)


## Gold thrown up out of a chest.
static func coins(parent: Node3D, where: Vector3, count: int) -> void:
	var burst := _make(count, 1.5, _shape("coin", func(shape: MeshMaker) -> void:
		Riches.coin(shape, Vector3.ZERO)), MeshMaker.SOLID)
	burst.explosiveness = 0.6
	burst.direction = Vector3.UP
	burst.spread = 24.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 6.5
	burst.gravity = Vector3.DOWN * 9.8
	burst.angular_velocity_min = -720.0
	burst.angular_velocity_max = 720.0
	burst.particle_flag_rotate_y = true
	burst._play(parent, where)


## A ball of fire that turns into black smoke. `size` is how many metres it reaches.
static func fireball(parent: Node3D, where: Vector3, size := 2.5) -> void:
	if is_under_water:
		_thump(parent, where, size)
		return
	var burst := _make(22, 1.15, Smoke.square(), Smoke.BLAZE)
	burst.direction = Vector3.UP
	burst.spread = 90.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = size * 0.22
	burst.initial_velocity_min = size * 0.6
	burst.initial_velocity_max = size * 2.6
	burst.damping_min = 4.0
	burst.damping_max = 8.0
	burst.gravity = Vector3.UP * 2.4
	burst._grow(size * 0.45, size * 1.25)
	burst._burn([0.95, 0.68, 0.3, 0.0], [0.9, 0.9, 0.7, 0.0], [0.0, 0.2, 0.48, 1.0])
	burst._play(parent, where)
	for i in 2:
		var bits := _make(16, 0.8, _shape("ember", func(shape: MeshMaker) -> void:
			shape.glow = 1.0
			shape.use(Surface.PLAIN, Color("ffa03c")).ball(Vector3.ZERO, Vector3.ONE * 0.09, 5)), MeshMaker.SOLID)
		bits.direction = Vector3.UP
		bits.spread = 75.0
		bits.initial_velocity_min = size * 1.4
		bits.initial_velocity_max = size * 3.6
		bits.gravity = Vector3.DOWN * 11.0
		bits._grow(1.0, 0.1)
		bits._play(parent, where)
	_flash(burst, Color("ff9a3c"), 6.0, size * 4.5, 0.4)


## A jet of flame straight up out of the ground.
static func geyser(parent: Node3D, where: Vector3, size := 2.0) -> void:
	if is_under_water:
		for i in 3:
			bubbles(parent, where + Vector3.UP * i * 0.7, Vector3.UP, size * 0.7)
		return
	var burst := _make(34, 0.9, Smoke.square(), Smoke.BLAZE)
	burst.explosiveness = 0.55
	burst.direction = Vector3.UP
	burst.spread = 9.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = size * 0.3
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 9.5
	burst.gravity = Vector3.UP * 1.5
	burst._grow(size * 0.5, size * 1.15)
	burst._burn([0.86, 0.66, 0.36, 0.05], [0.0, 0.85, 0.5, 0.0], [0.0, 0.08, 0.6, 1.0])
	burst._play(parent, where)
	_flash(burst, Color("ff7a2c"), 5.0, size * 5.0, 0.7)


## Bits of pottery, stone or wood.
static func shards(parent: Node3D, where: Vector3, color: Color, count := 14, size := 1.0) -> void:
	var burst := _make(count, 1.1, _shape("shard" + color.to_html(), func(shape: MeshMaker) -> void:
		shape.use(Surface.ROCK, color).ball(Vector3.ZERO, Vector3(0.13, 0.05, 0.1), 5, 0.3)), MeshMaker.SOLID)
	burst.direction = Vector3.UP
	burst.spread = 70.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.2 * size
	burst.initial_velocity_min = 1.0 * sqrt(size)
	burst.initial_velocity_max = 4.5 * sqrt(size)
	burst.gravity = Vector3.DOWN * 12.0
	burst.scale_amount_min = 0.4 * size
	burst.scale_amount_max = 1.2 * size
	burst._play(parent, where)
	dust(parent, where, color.lightened(0.15), 0.3 * size)


## Light and sparks in any colour, for magic.
static func glitter(parent: Node3D, where: Vector3, color: Color, size := 1.0) -> void:
	var burst := _make(34, 1.3, _shape("glitter" + color.to_html(), func(shape: MeshMaker) -> void:
		shape.glow = 1.0
		shape.use(Surface.PLAIN, color.lightened(0.25)).ball(Vector3.ZERO, Vector3.ONE * 0.05, 5)), MeshMaker.SOLID)
	burst.explosiveness = 0.8
	burst.direction = Vector3.UP
	burst.spread = 180.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.4 * size
	burst.initial_velocity_min = 0.8 * size
	burst.initial_velocity_max = 3.4 * size
	burst.gravity = Vector3.UP * 0.8
	burst.damping_min = 1.0
	burst.damping_max = 3.0
	burst._grow(1.0, 0.0)
	burst._play(parent, where)
	_flash(burst, color, 3.5, 8.0 * size, 0.8)


# --- Under the sea --------------------------------------------------------------------

## A rush of bubbles along `way`, which then drift up. `size` 1 is a cannon.
static func bubbles(parent: Node3D, where: Vector3, way: Vector3, size := 1.0, count := 26, fine := 1.0) -> void:
	var burst := _make(count, 1.7, _bubble(), MeshMaker.SOLID)
	burst.explosiveness = 0.8
	burst.direction = way
	burst.spread = 24.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.16 * size
	burst.initial_velocity_min = 1.5 * size
	burst.initial_velocity_max = 9.0 * sqrt(size)
	burst.damping_min = 4.0
	burst.damping_max = 9.0
	burst.gravity = Vector3.UP * 2.6
	burst._grow(0.7, 1.3)
	burst.scale_amount_min = (0.25 + size * 0.3) * fine
	burst.scale_amount_max = (0.7 + size * 1.3) * fine
	burst._play(parent, where)


static func _bubble() -> Mesh:
	return _shape("bubble", func(shape: MeshMaker) -> void:
		shape.glow = 0.3
		shape.use(Surface.GEM, Color("c9f5ee")).ball(Vector3.ZERO, Vector3.ONE * 0.11, 8))


## An explosion: the water jumps away from it, and then there's nothing but bubbles.
static func _thump(parent: Node3D, where: Vector3, size: float) -> void:
	var burst := _make(46, 1.9, _bubble(), MeshMaker.SOLID)
	burst.explosiveness = 0.97
	burst.direction = Vector3.UP
	burst.spread = 180.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = size * 0.3
	burst.initial_velocity_min = size * 1.5
	burst.initial_velocity_max = size * 5.0
	burst.damping_min = size * 4.0
	burst.damping_max = size * 7.0
	burst.gravity = Vector3.UP * 2.8
	burst._grow(1.3, 0.8)
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.2 + size * 0.7
	burst._play(parent, where)
	var cloud := _make(12, 0.9, Smoke.square(), Smoke.PUFF)
	cloud.direction = Vector3.UP
	cloud.spread = 180.0
	cloud.initial_velocity_min = size * 0.8
	cloud.initial_velocity_max = size * 2.2
	cloud.damping_min = 3.0
	cloud.damping_max = 6.0
	cloud._grow(size * 0.5, size * 1.5)
	cloud._fade([Color(0.75, 1.0, 0.95, 0.85), Color(0.6, 0.9, 0.88, 0.4), Color(0.5, 0.8, 0.8, 0.0)], [0.0, 0.25, 1.0])
	cloud._play(parent, where)
	_flash(burst, Color("8ffff0"), 5.0, size * 4.5, 0.35)


# --- Shared parts ---------------------------------------------------------------------

static func _flash(burst: Burst, color: Color, brightness: float, reach: float, seconds: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = brightness
	light.omni_range = reach
	light.position.y = 0.6
	burst.add_child(light)
	burst.create_tween().tween_property(light, "light_energy", 0.0, seconds)


static func _make(count: int, seconds: float, shape: Mesh, paint: Material) -> Burst:
	var burst := Burst.new()
	burst.amount = count
	burst.lifetime = seconds
	burst.one_shot = true
	burst.explosiveness = 0.93
	burst.mesh = shape
	burst.material_override = paint
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.angle_min = -180.0
	burst.angle_max = 180.0
	return burst


## Draws a small model once and remembers it.
static func _shape(shape_name: String, draw: Callable) -> Mesh:
	if not _shapes.has(shape_name):
		var shape := MeshMaker.new()
		draw.call(shape)
		_shapes[shape_name] = shape.build()
	return _shapes[shape_name]


func _grow(from: float, to: float) -> void:
	scale_amount_curve = Curve.new()
	scale_amount_curve.max_value = maxf(from, to)
	scale_amount_curve.add_point(Vector2(0.0, from))
	scale_amount_curve.add_point(Vector2(1.0, to))
	scale_amount_min = 0.6


func _fade(colors: Array[Color], times: Array[float]) -> void:
	color_ramp = Gradient.new()
	color_ramp.offsets = PackedFloat32Array(times)
	color_ramp.colors = PackedColorArray(colors)


## How hot and how thick a Smoke.BLAZE is, at these times.
func _burn(heat: Array[float], thick: Array[float], times: Array[float]) -> void:
	var list: Array[Color] = []
	for i in heat.size():
		list.append(Color(heat[i], 0.0, 0.0, thick[i]))
	_fade(list, times)


func _play(parent: Node3D, where: Vector3) -> void:
	position = where
	finished.connect(queue_free)
	emitting = not is_quiet
	parent.add_child(self)
	if is_quiet:
		hide()
		queue_free()
