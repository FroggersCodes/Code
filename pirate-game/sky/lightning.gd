class_name Lightning
extends MeshInstance3D
## A fork of lightning out at sea. `flash` lights up the sky and fades away.

signal struck(away: float) # metres from whoever is watching

const CLOUDS := 430.0 # how high up it starts

var flash := 0.0

var _shown := 0.0 # seconds the bolt stays


func _ready() -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("dfe8ff")
	glow.disable_fog = true
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = glow
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


func update(delta: float) -> void:
	flash = move_toward(flash, 0.0, delta * 1.9)
	_shown -= delta
	visible = _shown > 0.0


func strike(eye: Vector3) -> void:
	var away := randf_range(280.0, 900.0)
	position = Vector3(eye.x, 0.0, eye.z) + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * away
	var bolt := MeshMaker.new(randi())
	_draw_fork(bolt, Vector3.UP * CLOUDS, Vector3(randf_range(-0.2, 0.2), -1.0, randf_range(-0.2, 0.2)) * CLOUDS, 1.5, 2)
	mesh = bolt.build()
	_shown = 0.2
	flash = remap(away, 280.0, 900.0, 0.55, 0.3)
	struck.emit(away)


## A jagged line that's thin at both ends. Smaller forks split off it.
func _draw_fork(bolt: MeshMaker, from: Vector3, reach: Vector3, width: float, forks: int) -> void:
	var steps := 16
	var start := from
	var length := reach.length()
	for i in steps:
		var jag := Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5), randf_range(-1.0, 1.0)) * length * 0.028
		var to := start + reach * (i + 1.0) / steps + (jag if i < steps - 1 else Vector3.ZERO)
		var thick := width * minf((i + 1.0) / 5.0, 1.0) * (1.0 - 0.75 * i / steps)
		bolt.spar(from, to, thick, thick, 5)
		if forks > 0 and i > 2 and randf() < 0.3:
			var out := Vector3(randf_range(-1.0, 1.0), -1.0, randf_range(-1.0, 1.0)).normalized()
			_draw_fork(bolt, to, out * length * randf_range(0.16, 0.34), thick * 0.5, forks - 1)
		from = to
