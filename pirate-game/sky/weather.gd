class_name Weather
extends WorldEnvironment
## The time of day, the light and colours that go with it, the wind, and storms.

signal storm_coming
signal thunder(away: float) # metres away

const SUNRISE := 6.0
const SUNSET := 19.0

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

@export_group("Sea")
@export var sea := Color("0d6076")
@export var sea_crest := Color("3ba39f")
@export var storm_sea := Color("0f3038")
@export var storm_crest := Color("41706c")
@export var calm_waves := 0.55
@export var storm_waves := 1.35

@export_group("Storms")
@export var minutes_between_storms := Vector2(6.0, 11.0)
@export var storm_seconds := Vector2(100.0, 170.0)

## 0 is calm, 1 is the worst of a storm.
var storm := 0.0
## The way the wind is blowing, as x and z. About 1 long on a normal day.
var wind := Vector2(0.8, 0.3)

var _time := 0.0
var _next_storm := 0.0 # seconds until one starts to build
var _storm_left := 0.0 # seconds until it starts to clear
var _next_bolt := 6.0
var _warned := false
var _drift := FastNoiseLite.new()

@onready var sun: DirectionalLight3D = $Sun
@onready var clouds: Clouds = $Clouds
@onready var rain: Rain = $Rain
@onready var lightning: Lightning = $Lightning
@onready var _sky: ShaderMaterial = environment.sky.sky_material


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
	_paint(eye, delta)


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


# --- Wind and storms ------------------------------------------------------------------

func _blow(delta: float) -> void:
	var angle := 0.4 + 2.6 * _drift.get_noise_1d(_time * 0.6)
	var strength := lerpf(0.5, 1.15, 0.5 + 0.9 * _drift.get_noise_1d(_time * 2.0 + 500.0)) + storm * 0.8
	wind = wind.lerp(Vector2.from_angle(angle) * strength, 1.0 - exp(-0.5 * delta))
	RenderingServer.global_shader_parameter_set("wind", wind)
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

func _paint(eye: Vector3, delta: float) -> void:
	var sun_direction := _path_across_the_sky(inverse_lerp(SUNRISE, SUNSET, hour))
	var moon_hour := fposmod(hour - SUNSET, 24.0)
	var moon_direction := _path_across_the_sky(moon_hour / (24.0 - SUNSET + SUNRISE))
	var daylight := smoothstep(-0.12, 0.22, sun_direction.y)
	var low_sun := 1.0 - smoothstep(0.05, 0.42, absf(sun_direction.y))
	darkness = maxf(1.0 - smoothstep(-0.04, 0.2, sun_direction.y), storm * 0.55)
	RenderingServer.global_shader_parameter_set("night", darkness)

	var now := hour / 24.0
	var dim := lerpf(0.36, 1.0, daylight) # storm clouds are darker at night
	var top := sky_top.sample(now).lerp(Color("36444d") * dim, storm * 0.92)
	var haze := horizon.sample(now).lerp(Color("76858a") * dim, storm * 0.92)
	var glare := light.sample(now)
	var gloom := shade.sample(now).lerp(Color("8a99a3") * lerpf(0.85, 1.0, daylight), storm * 0.8)

	var is_sun_up := sun_direction.y > 0.0
	var to_light := sun_direction if is_sun_up else moon_direction
	sun.look_at_from_position(to_light, Vector3.ZERO)
	sun.light_color = glare
	sun.light_energy = (0.62 if is_sun_up else 0.3) * smoothstep(0.0, 0.16, to_light.y) * (1.0 - lerpf(0.3, 0.72, daylight) * storm)
	environment.ambient_light_color = gloom
	environment.ambient_light_energy = 0.47 + lightning.flash * 0.9
	environment.fog_light_color = haze
	environment.fog_depth_end = lerpf(1900.0, 480.0, storm)
	environment.fog_depth_begin = lerpf(110.0, 20.0, storm)

	_sky.set_shader_parameter("top_color", top)
	_sky.set_shader_parameter("horizon_color", haze)
	_sky.set_shader_parameter("sun_color", glare.lerp(Color.WHITE, 0.35))
	_sky.set_shader_parameter("sun_direction", sun_direction)
	_sky.set_shader_parameter("moon_direction", moon_direction)
	_sky.set_shader_parameter("low_sun", low_sun)
	_sky.set_shader_parameter("stars", 1.0 - smoothstep(-0.16, 0.02, sun_direction.y))
	_sky.set_shader_parameter("clear", clampf(1.0 - storm * 1.6, 0.0, 1.0))
	_sky.set_shader_parameter("flash", lightning.flash)
	_sky.set_shader_parameter("twinkle", _time)

	ocean.wave_scale = lerpf(calm_waves, storm_waves, storm)
	ocean.set_colors(sea.lerp(storm_sea, storm), sea_crest.lerp(storm_crest, storm), Color("5fd6c4"), haze, 1.0)
	var cover := lerpf(0.42 + 0.3 * _drift.get_noise_1d(_time * 0.8 + 900.0), 1.0, storm)
	clouds.update(eye, wind, cover, delta)
	var cloud_light := glare.lerp(Color.WHITE, 0.45 * daylight).lerp(haze.lightened(0.15), low_sun * 0.75) * lerpf(0.42, 1.0, maxf(daylight, low_sun * 0.8))
	clouds.paint(cloud_light.lerp(Color("7f8c94") * dim, storm), top.lerp(haze, 0.55).lerp(Color("4a565e") * dim, storm), haze, to_light)
	rain.update(smoothstep(0.35, 0.8, storm), wind, haze.lightened(0.25), delta)


## Rises in the east, passes over the south, and sets in the west. `share` goes from 0 to 1.
func _path_across_the_sky(share: float) -> Vector3:
	var angle := share * PI
	return Vector3(cos(angle), sin(angle), 0.55 * sin(clampf(angle, 0.0, PI)) + 0.12).normalized()
