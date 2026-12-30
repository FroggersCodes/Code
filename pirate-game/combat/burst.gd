class_name Burst
extends CPUParticles3D
## A puff of smoke, a splash or a spray of splinters. It plays once and removes itself.

const SMOKE := preload("res://models/smoke.tres")


## Cannon smoke, blown along `direction`.
static func smoke(parent: Node3D, where: Vector3, direction: Vector3) -> void:
	var burst := _make(16, 2.2, _lump(1.0, Color.WHITE, 0.12), SMOKE)
	burst.direction = direction
	burst.spread = 16.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 11.0
	burst.damping_min = 5.0
	burst.damping_max = 8.0
	burst.gravity = Vector3(0.6, 0.5, 0.2)
	burst._grow(0.35, 2.8)
	burst._fade([Color(1.0, 0.8, 0.45, 0.95), Color(0.82, 0.82, 0.8, 0.55), Color(0.85, 0.86, 0.87, 0.0)], [0.0, 0.08, 1.0])
	burst._play(parent, where)
	var flash := OmniLight3D.new()
	flash.light_color = Color("ffb050")
	flash.light_energy = 4.0
	flash.omni_range = 12.0
	burst.add_child(flash)
	burst.create_tween().tween_property(flash, "light_energy", 0.0, 0.18)


## A column of water. `size` 1 is a cannonball.
static func splash(parent: Node3D, where: Vector3, size := 1.0) -> void:
	var burst := _make(26, 1.3, _lump(0.34 * size, Color("e8f7f6"), 0.1), LowPoly.PAINT)
	burst.direction = Vector3.UP
	burst.spread = 13.0
	burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = 0.45 * size
	burst.initial_velocity_min = 3.0 * sqrt(size)
	burst.initial_velocity_max = 10.5 * sqrt(size)
	burst.gravity = Vector3.DOWN * 13.0
	burst._grow(1.0, 0.35)
	burst._play(parent, where)


## Bits of broken ship.
static func splinters(parent: Node3D, where: Vector3, out: Vector3) -> void:
	var plank := LowPoly.new()
	plank.box(Vector3.ZERO, Vector3(0.12, 0.62, 0.06), Color("8a6238"))
	var burst := _make(16, 1.5, plank.build(), LowPoly.PAINT)
	burst.particle_flag_align_y = true
	burst.direction = out + Vector3.UP * 0.8
	burst.spread = 48.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 9.5
	burst.gravity = Vector3.DOWN * 12.0
	burst.scale_amount_min = 0.5
	burst._play(parent, where)
	dust(parent, where, Color("6f6455"))


## A cloud of dust or dirt.
static func dust(parent: Node3D, where: Vector3, color: Color) -> void:
	var burst := _make(12, 1.3, _lump(0.8, Color.WHITE, 0.14), SMOKE)
	burst.direction = Vector3.UP
	burst.spread = 60.0
	burst.initial_velocity_min = 1.0
	burst.initial_velocity_max = 4.5
	burst.damping_min = 2.0
	burst.damping_max = 3.0
	burst.gravity = Vector3.ZERO
	burst._grow(0.4, 1.9)
	burst._fade([Color(color, 0.9), Color(color, 0.0)], [0.0, 1.0])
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
	return burst


static func _lump(size: float, color: Color, rough: float) -> Mesh:
	var shape := LowPoly.new(3)
	shape.ball(Vector3.ZERO, Vector3.ONE * size, color, 6, rough)
	return shape.build()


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
