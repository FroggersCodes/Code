class_name Graphics
extends Node
## Trades good looks for speed, for computers that find the game hard work. The pause menu sets
## the level.

## Emitted once if the game keeps running slowly.
signal struggling

enum Level { LOW, MEDIUM, HIGH }

const SLOW := 32.0 # frames per second
const PATIENCE := 8 # seconds of that before saying something

@export var sun: DirectionalLight3D
@export var grass: Grass

var level := Level.HIGH
var has_warned := false

var _next_look := 0
var _slow_seconds := 0


func use(new_level: Level) -> void:
	level = new_level
	var view := get_viewport()
	# Drawing fewer pixels and stretching the picture to fit helps the most.
	view.scaling_3d_scale = [0.66, 0.85, 1.0][level]
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	grass.amount = [0.3, 0.65, 1.0][level]
	sun.shadow_enabled = level != Level.LOW
	RenderingServer.global_shader_parameter_set("sun_has_shadows", sun.shadow_enabled)
	RenderingServer.directional_shadow_atlas_set_size(4096 if level == Level.HIGH else 2048, true)


## Called every frame while you're playing.
func watch() -> void:
	var now := Time.get_ticks_msec()
	if has_warned or level == Level.LOW or now < _next_look:
		return
	_next_look = now + 1000
	_slow_seconds = _slow_seconds + 1 if Engine.get_frames_per_second() < SLOW else maxi(_slow_seconds - 1, 0)
	if _slow_seconds >= PATIENCE:
		has_warned = true
		struggling.emit()
