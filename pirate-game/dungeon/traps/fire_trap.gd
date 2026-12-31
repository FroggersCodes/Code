class_name FireTrap
extends Trap
## Two skulls that face each other across the corridor and breathe fire. Their eyes light up first.

const EVERY := 3.2
const WARNS := 0.55 # seconds their eyes glow for
const LASTS := 1.25
const HIGH := 1.5
const WIDE := 0.62 # metres either side of the middle of the flame
const DAMAGE := 18.0

var _jets: Array[CPUParticles3D] = []
var _light: OmniLight3D
var _throats: Array[MeshInstance3D] = []


static func draft() -> void:
	Kit.draft(&"fire_skull", Props.fire_skull)
	Kit.draft(&"throat", _draw_throat)


## The glow in its mouth, which grows before the fire comes.
static func _draw_throat(model: MeshMaker) -> void:
	model.glow = 1.0
	model.use(Surface.PLAIN, Color("ffb347")).ball(Vector3.ZERO, Vector3(0.44, 0.4, 0.44), 10)


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		var skull := Kit.part(&"fire_skull", Props.fire_skull)
		skull.transform = Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * (HALF - 0.1), HIGH, 0.0))
		add_child(skull)
		_jets.append(_make_jet(side))
		var throat := Kit.part(&"throat", _draw_throat)
		throat.position = Vector3(side * (HALF - 0.56), HIGH - 0.14, 0.0)
		throat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_throats.append(throat)
		add_child(throat)
	_light = OmniLight3D.new()
	_light.light_color = Color("ff8a3c")
	_light.omni_range = 9.0
	_light.position.y = HIGH + 0.2
	_light.light_energy = 0.0
	add_child(_light)


func _make_jet(side: float) -> CPUParticles3D:
	var jet := CPUParticles3D.new()
	jet.mesh = Smoke.square()
	jet.material_override = Smoke.PUFF
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.amount = 26
	jet.lifetime = 0.42
	jet.local_coords = true
	jet.position = Vector3(side * (HALF - 0.6), HIGH - 0.1, 0.0)
	jet.direction = Vector3(-side, 0.03, 0.0)
	jet.spread = 6.0
	jet.gravity = Vector3.UP * 1.4
	jet.initial_velocity_min = 7.0
	jet.initial_velocity_max = 10.0
	jet.angle_min = -180.0
	jet.angle_max = 180.0
	jet.scale_amount_min = 0.7
	jet.scale_amount_max = 1.1
	jet.scale_amount_curve = Curve.new()
	jet.scale_amount_curve.max_value = 1.4
	jet.scale_amount_curve.add_point(Vector2(0.0, 0.3))
	jet.scale_amount_curve.add_point(Vector2(1.0, 1.4))
	jet.color_ramp = Gradient.new()
	jet.color_ramp.offsets = PackedFloat32Array([0.0, 0.5, 0.85, 1.0])
	jet.color_ramp.colors = PackedColorArray([Color(1.0, 0.95, 0.65, 0.95), Color(1.0, 0.7, 0.24, 0.95), Color(1.0, 0.42, 0.1, 0.7), Color(0.4, 0.16, 0.1, 0.0)])
	jet.emitting = false
	add_child(jet)
	return jet


func _is_burning(clock: float) -> bool:
	var turn := _turn(clock, EVERY)
	return turn > WARNS and turn < WARNS + LASTS


func hurts(spot: Vector3, clock: float) -> bool:
	# It's still growing for the first moment.
	return _is_burning(clock) and _is_burning(clock - 0.1) and absf(spot.z) < WIDE and spot.y < 2.2


func show_at(clock: float) -> void:
	var turn := _turn(clock, EVERY)
	var is_lit := _is_burning(clock)
	for jet in _jets:
		jet.emitting = is_lit
	var warmth := smoothstep(0.0, WARNS, turn) if turn < WARNS else smoothstep(WARNS + LASTS + 0.4, WARNS + LASTS, turn)
	for throat in _throats:
		throat.visible = warmth > 0.02
		throat.scale = Vector3.ONE * maxf(warmth, 0.02)
	_light.light_energy = warmth * (0.5 if not is_lit else 2.6 + 0.5 * sin(clock * 31.0))


func _make_noise(before: float, now: float) -> void:
	if _passed(WARNS, before, now, EVERY):
		made_noise.emit("flames", global_position + Vector3.UP * HIGH, randf_range(0.95, 1.05))


func hit(dungeon: Dungeon, spot: Vector3) -> void:
	dungeon.hurt_you(DAMAGE, to_global(Vector3(signf(spot.x) * HALF, HIGH, 0.0)), true)
