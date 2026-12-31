class_name Burst
extends CPUParticles3D
## A puff of smoke, a splash or a spray of splinters. It plays once and removes itself.

static var _shapes: Dictionary[String, Mesh] = {}


## Gun smoke, blown along `direction`. `size` 1 is a cannon.
static func smoke(parent: Node3D, where: Vector3, direction: Vector3, size := 1.0) -> void:
	var burst := _make(18, 2.4 * sqrt(size), Smoke.square(), Smoke.PUFF)
	burst.direction = direction
	burst.spread = 16.0
	burst.initial_velocity_min = 2.0 * size
	burst.initial_velocity_max = 11.0 * sqrt(size)
	burst.damping_min = 5.0
	burst.damping_max = 8.0
	burst.gravity = Vector3(0.6, 0.5, 0.2)
	burst._grow(0.6 * size, 4.6 * size)
	burst._fade([Color(1.0, 0.8, 0.45, 0.95), Color(0.82, 0.82, 0.8, 0.55), Color(0.85, 0.86, 0.87, 0.0)], [0.0, 0.08, 1.0])
	burst._play(parent, where)
	var flash := OmniLight3D.new()
	flash.light_color = Color("ffb050")
	flash.light_energy = 4.0
	flash.omni_range = 12.0 * sqrt(size)
	burst.add_child(flash)
	burst.create_tween().tween_property(flash, "light_energy", 0.0, 0.18)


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
static func scraps(parent: Node3D, where: Vector3, direction: Vector3, color: Color) -> void:
	var burst := _make(14, 2.6, _shape("scrap" + color.to_html(), func(shape: MeshMaker) -> void:
		shape.use(Surface.SAIL, color.darkened(0.1)).box(Vector3.ZERO, Vector3(0.3, 0.22, 0.012), 0.0)), MeshMaker.SOLID)
	burst.direction = direction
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
static func dust(parent: Node3D, where: Vector3, color: Color, size := 1.0) -> void:
	var burst := _make(14, 1.4, Smoke.square(), Smoke.PUFF)
	burst.direction = Vector3.UP
	burst.spread = 60.0
	burst.initial_velocity_min = 1.0 * size
	burst.initial_velocity_max = 4.5 * size
	burst.damping_min = 2.0
	burst.damping_max = 3.0
	burst.gravity = Vector3.ZERO
	burst._grow(0.5 * size, 2.6 * size)
	burst._fade([Color(color, 0.85), Color(color, 0.0)], [0.0, 1.0])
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
static func clods(parent: Node3D, where: Vector3, color: Color) -> void:
	var burst := _make(26, 1.1, _shape("clod", func(shape: MeshMaker) -> void:
		shape.use(Surface.DIRT, color).ball(Vector3.ZERO, Vector3.ONE * 0.1, 7, 0.25)), MeshMaker.SOLID)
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
	dust(parent, where, color, 0.5)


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


# --- Shared parts ---------------------------------------------------------------------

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


func _play(parent: Node3D, where: Vector3) -> void:
	position = where
	finished.connect(queue_free)
	emitting = true
	parent.add_child(self)
