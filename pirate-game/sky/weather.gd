class_name Weather
extends WorldEnvironment
## The time of day, the light and colours that go with it, the wind, and storms.

signal storm_coming
signal thunder(away: float) # metres away

const SUNRISE := 6.0
const SUNSET := 19.0
const CLOUD_SPEED := 0.0011 # how fast clouds drift in a wind of 1
const NEWS := 8 # how many numbers tell() gives

## 0 in daylight, 1 in the dark. Lamps and lanterns look at this.
static var darkness := 0.0

## The time, from 0 to 24. This is when you start playing.
@export_range(0.0, 24.0) var hour := 8.0
## How long it's light for, in real minutes.
@export var day_minutes := 13.0
@export var night_minutes := 5.0
@export var ocean: Ocean

@export_group("Colours from midnight to midnight")
@export var sky_top: Gradient
@export var horizon: Gradient
@export var light: Gradient
@export var shade: Gradient

@export_group("Brightness")
@export var sun_strength := 2.0
@export var moon_strength := 0.3
@export var sky_strength := 0.62

@export_group("Sea")
@export var sea := Color("0d6076")
@export var sea_crest := Color("3ba39f")
@export var storm_sea := Color("2f5f66")
@export var storm_crest := Color("6f9c94")
@export var calm_waves := 0.55
@export var storm_waves := 1.35

@export_group("Storms")
@export var minutes_between_storms := Vector2(6.0, 11.0)
@export var storm_seconds := Vector2(100.0, 170.0)

## 0 is calm, 1 is the worst of a storm.
var storm := 0.0
## The hour it looks like while somebody's telling you about another night. Below 0 it looks like what it is.
var pretend_hour := -1.0
## How much the dead have darkened the sky, from 0 to 1.
var curse := 0.0
## Set while you're inside the mountain, where there's no sky.
var gloom: Gloom
## The way the wind is blowing, as x and z. About 1 long on a normal day.
var wind := Vector2(0.8, 0.3)

var _time := 0.0
var _next_storm := 0.0 # seconds until one starts to build
var _storm_left := 0.0 # seconds until it starts to clear
var _next_bolt := 6.0
var _warned := false
var _drift := FastNoiseLite.new()
var _clouds_moved := Vector2.ZERO
var _wetness := 0.0

@onready var sun: DirectionalLight3D = $Sun
@onready var rain: Rain = $Rain
@onready var lightning: Lightning = $Lightning
@onready var _sky: ShaderMaterial = environment.sky.sky_material


## The light somewhere underground, where it's always the same time of day.
class Gloom:
	var above: Color # on things that face up
	var below: Color # on things that face down
	var haze: Color # what the distance fades into
	var sight := 80.0 # how many metres you can see

	func _init(on_top: Color, underneath: Color, smoke: Color, metres := 80.0) -> void:
		above = on_top
		below = underneath
		haze = smoke
		sight = metres

	func mix(other: Gloom, share: float) -> Gloom:
		return Gloom.new(above.lerp(other.above, share), below.lerp(other.below, share), haze.lerp(other.haze, share), lerpf(sight, other.sight, share))


func _ready() -> void:
	add_to_group("weather")
	_drift.seed = randi()
	_drift.frequency = 0.004
	_next_storm = randf_range(minutes_between_storms.x, minutes_between_storms.y) * 60.0
	lightning.struck.connect(thunder.emit)


## Called once a frame. The clock only runs while you're playing.
func update(eye: Vector3, clock_runs: bool, delta: float) -> void:
	_time += delta
	if clock_runs:
		var hours_a_minute := (SUNSET - SUNRISE) / day_minutes if is_day() else (24.0 - SUNSET + SUNRISE) / night_minutes
		hour = fposmod(hour + hours_a_minute * delta / 60.0, 24.0)
		_run_storms(eye, delta)
	_blow(delta)
	lightning.update(delta)
	_paint(delta)


func is_day() -> bool:
	return hour > SUNRISE and hour < SUNSET


func is_storm_near() -> bool:
	return storm > 0.0 or _next_storm < 120.0


## Skips straight to the middle of a storm, or to clear weather.
func set_storm(raging: bool) -> void:
	storm = 1.0 if raging else 0.0
	_storm_left = storm_seconds.y if raging else 0.0
	_next_storm = randf_range(minutes_between_storms.x, minutes_between_storms.y) * 60.0


## How much the wind helps or slows a ship. It's best from behind and worst head on.
func push(ship: Ship) -> float:
	return lerpf(0.72, 1.12, smoothstep(-1.0, 0.6, tailwind(ship))) * lerpf(0.94, 1.06, clampf(wind.length() - 0.5, 0.0, 1.0))


## 1 when the wind is right behind a ship, -1 when it's head on.
func tailwind(ship: Ship) -> float:
	return Vector2(ship.forward().x, ship.forward().z).dot(wind.normalized())


# --- Sharing it with friends ----------------------------------------------------------

## Everything a friend's computer needs to have the same weather as this one.
func tell() -> PackedFloat64Array:
	return PackedFloat64Array([hour, storm, _storm_left, _next_storm, _time, _drift.seed, _clouds_moved.x, _clouds_moved.y])


## Does what the host's computer says. Small corrections are gradual, unless this is the first time.
func hear(sky: PackedFloat64Array, is_first: bool) -> void:
	var off := wrapf(sky[0] - hour, -12.0, 12.0)
	var share := 1.0 if is_first or absf(off) > 0.25 else 0.15
	hour = fposmod(hour + off * share, 24.0)
	storm = clampf(lerpf(storm, sky[1], 1.0 if is_first else 0.3), 0.0, 1.0)
	_storm_left = sky[2]
	_next_storm = sky[3]
	_time = sky[4]
	if _drift.seed != int(sky[5]):
		_drift.seed = int(sky[5])
	if is_first:
		_clouds_moved = Vector2(sky[6], sky[7])
		_warned = _next_storm < 25.0


# --- Wind and storms ------------------------------------------------------------------

func _blow(delta: float) -> void:
	var angle := 0.4 + 2.6 * _drift.get_noise_1d(_time * 0.6)
	var strength := lerpf(0.5, 1.15, 0.5 + 0.9 * _drift.get_noise_1d(_time * 2.0 + 500.0)) + storm * 0.8
	wind = wind.lerp(Vector2.from_angle(angle) * strength, 1.0 - exp(-0.5 * delta))
	_tell_shaders("wind", wind)
	for smoke: Smoke in get_tree().get_nodes_in_group("smoke"):
		smoke.blow(wind)


func _run_storms(eye: Vector3, delta: float) -> void:
	if _storm_left > 0.0:
		storm = move_toward(storm, 1.0, delta / 45.0)
		if storm >= 1.0:
			_storm_left -= delta
	else:
		storm = move_toward(storm, 0.0, delta / 60.0)
		_next_storm -= delta
		if _next_storm < 25.0 and not _warned:
			_warned = true
			storm_coming.emit()
		if _next_storm <= 0.0:
			_warned = false
			_storm_left = randf_range(storm_seconds.x, storm_seconds.y)
			_next_storm = randf_range(minutes_between_storms.x, minutes_between_storms.y) * 60.0
	if storm > 0.75:
		_next_bolt -= delta
		if _next_bolt <= 0.0:
			_next_bolt = randf_range(6.0, 17.0)
			lightning.strike(eye)


# --- Light and colour -----------------------------------------------------------------

func _paint(delta: float) -> void:
	var shown := hour if pretend_hour < 0.0 else pretend_hour
	var sun_direction := _path_across_the_sky(inverse_lerp(SUNRISE, SUNSET, shown))
	var moon_hour := fposmod(shown - SUNSET, 24.0)
	var moon_direction := _path_across_the_sky(moon_hour / (24.0 - SUNSET + SUNRISE))
	var daylight := smoothstep(-0.12, 0.22, sun_direction.y)
	var low_sun := 1.0 - smoothstep(0.05, 0.42, absf(sun_direction.y))
	darkness = maxf(1.0 - smoothstep(-0.04, 0.2, sun_direction.y), maxf(storm * 0.55, curse * 0.9))

	var now := shown / 24.0
	var dim := lerpf(0.36, 1.0, daylight) # storm clouds are darker at night
	var top := sky_top.sample(now).lerp(Color("36444d") * dim, storm * 0.92)
	var haze := horizon.sample(now).lerp(Color("76858a") * dim, storm * 0.92)
	var glare := light.sample(now)
	var overhead := shade.sample(now).lerp(Color("8a99a3") * lerpf(0.85, 1.0, daylight), storm * 0.8)

	# The curse turns everything dark and green, but never too dark to fight in.
	top = top.lerp(Color("10282c"), curse * 0.93)
	haze = haze.lerp(Color("3f6a5e"), curse * 0.92)
	overhead = overhead.lerp(Color("9fd0ba"), curse * 0.85)
	var overcast := maxf(storm, curse * 0.95)

	var is_sun_up := sun_direction.y > 0.0
	var to_light := sun_direction if is_sun_up else moon_direction
	sun.look_at_from_position(to_light, Vector3.ZERO)
	var strength := (sun_strength if is_sun_up else moon_strength) * smoothstep(0.0, 0.16, to_light.y)
	strength *= (1.0 - lerpf(0.3, 0.8, daylight) * storm) * (1.0 - lerpf(0.0, 0.72, daylight) * curse)
	sun.visible = strength > 0.001
	var direct := _real(glare) * strength * Vector3.ONE.lerp(Vector3(0.8, 1.0, 0.84), curse)
	var sky := _real(overhead) * sky_strength * lerpf(1.45, 1.0, daylight) + Vector3(0.5, 0.56, 0.72) * lightning.flash * 1.6
	_tell_shaders("sun_light", direct)
	_tell_shaders("sky_light", sky)
	_tell_shaders("ground_light", (direct * maxf(to_light.y, 0.1) * 0.35 + sky * 0.45) * Vector3(0.62, 0.54, 0.42))
	_tell_shaders("sky_top", _off_film(top))
	_tell_shaders("sky_edge", _off_film(haze))
	_tell_shaders("night", darkness)
	_wetness = move_toward(_wetness, smoothstep(0.35, 0.7, storm), delta * (0.12 if storm > 0.4 else 0.02))
	_tell_shaders("wet", _wetness)

	# The same haze twice: for our own shaders, and for everything Godot draws by itself.
	_tell_shaders("haze", Vector4(haze.r, haze.g, haze.b, lerpf(1700.0, 420.0, storm)))
	environment.fog_light_color = haze
	environment.fog_depth_end = lerpf(2100.0, 480.0, storm)
	environment.fog_depth_begin = lerpf(130.0, 20.0, storm)

	var clear := clampf(1.0 - overcast * 1.6, 0.0, 1.0)
	_sky.set_shader_parameter("sun_color", _real(glare.lerp(Color.WHITE, 0.25)))
	_sky.set_shader_parameter("sun_direction", sun_direction)
	_sky.set_shader_parameter("moon_direction", moon_direction)
	_sky.set_shader_parameter("low_sun", low_sun)
	_sky.set_shader_parameter("stars", 1.0 - smoothstep(-0.16, 0.02, sun_direction.y))
	_sky.set_shader_parameter("clear", clear)
	_sky.set_shader_parameter("flash", lightning.flash)
	_sky.set_shader_parameter("twinkle", _time)

	# Clouds go white at noon, pink at dusk and grey in a storm.
	_clouds_moved += wind * CLOUD_SPEED * delta
	var haze_light := _off_film(haze)
	var lit := (_real(glare) * lerpf(0.10, 2.3, daylight) + haze_light * 0.25).lerp(haze_light * 0.8, overcast)
	var dark := (_off_film(top) * 0.35 + haze_light * 0.3).lerp(haze_light * 0.28, overcast)
	for material: ShaderMaterial in [_sky, ocean.material]:
		material.set_shader_parameter("cloud_drift", _clouds_moved)
		material.set_shader_parameter("cloud_cover", lerpf(0.42 + 0.26 * _drift.get_noise_1d(_time * 0.8 + 900.0), 1.0, overcast))
		material.set_shader_parameter("cloud_light", lit)
		material.set_shader_parameter("cloud_shade", dark)
		material.set_shader_parameter("light_way", to_light)

	ocean.wave_scale = lerpf(calm_waves, storm_waves, storm)
	ocean.set_colors(sea.lerp(storm_sea, storm), sea_crest.lerp(storm_crest, storm))
	rain.update(smoothstep(0.35, 0.8, storm) if not gloom else 0.0, wind, haze.lightened(0.25), delta)
	environment.background_mode = Environment.BG_COLOR if gloom else Environment.BG_SKY
	if gloom:
		_paint_underground()


func _paint_underground() -> void:
	darkness = 1.0
	sun.visible = false
	_tell_shaders("sun_light", Vector3.ZERO)
	_tell_shaders("sky_light", _real(gloom.above))
	_tell_shaders("ground_light", _real(gloom.below))
	_tell_shaders("sky_top", _real(gloom.above) * 0.5)
	_tell_shaders("sky_edge", _real(gloom.haze))
	_tell_shaders("night", 1.0)
	_tell_shaders("wet", 0.0)
	_tell_shaders("haze", Vector4(gloom.haze.r, gloom.haze.g, gloom.haze.b, gloom.sight))
	environment.background_color = gloom.haze
	environment.fog_light_color = gloom.haze
	environment.fog_depth_begin = 0.0
	environment.fog_depth_end = gloom.sight


func _tell_shaders(what: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(what, value)


## Turns a colour picked on screen into an amount of light. The same as real() in the shaders.
static func _real(color: Color) -> Vector3:
	return Vector3(pow(color.r, 2.2), pow(color.g, 2.2), pow(color.b, 2.2))


## The amount of light that ends up as this colour on screen: film() in the shaders, backwards.
static func _off_film(color: Color) -> Vector3:
	var amount := _real(color)
	for i in 3:
		var y := clampf(amount[i], 0.0, 0.94)
		var a := 2.51 - 2.43 * y
		var b := 0.59 * y - 0.03
		amount[i] = (b + sqrt(b * b + 4.0 * a * 0.14 * y)) / (2.0 * a) / 0.47
	return amount


## Rises in the east, passes over the south, and sets in the west. `share` goes from 0 to 1.
func _path_across_the_sky(share: float) -> Vector3:
	var angle := share * PI
	return Vector3(cos(angle), sin(angle), 0.55 * sin(clampf(angle, 0.0, PI)) + 0.12).normalized()
