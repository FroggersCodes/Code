class_name Lightning
extends MeshInstance3D
## A fork of lightning out at sea. `flash` lights up the sky and fades away.

signal struck(away: float) # metres from whoever is watching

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
	var bolt := LowPoly.new(randi())
	_draw_fork(bolt, Vector3(0.0, 230.0, 0.0), 230.0, 2.2, 2)
	mesh = bolt.build()
	_shown = 0.2
	flash = remap(away, 280.0, 900.0, 0.55, 0.3)
	struck.emit(away)


## A jagged line down from a point. Smaller forks split off it.
func _draw_fork(bolt: LowPoly, from: Vector3, length: float, width: float, forks: int) -> void:
	var steps := 8
	var lean := Vector3(randf_range(-0.35, 0.35), -1.0, randf_range(-0.35, 0.35))
	for i in steps:
		var jag := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * length * 0.045
		var to := from + lean * length / steps + jag
		var thick := width * (1.0 - 0.6 * i / steps)
		bolt.spar(from, to, thick, thick * 0.9, Color.WHITE, 4)
		if forks > 0 and i in [2, 4]:
			_draw_fork(bolt, to, length * 0.38, width * 0.5, forks - 1)
		from = to
