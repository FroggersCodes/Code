class_name Weather
extends WorldEnvironment
## Fades the sky, light, fog and waves from a calm afternoon to a storm.

@export var sun: DirectionalLight3D
@export var ocean: Ocean

@export_group("Calm")
@export var calm_sky := Color("2f83c4")
@export var calm_horizon := Color("d8ecee")
@export var calm_sea := Color("0d6076")
@export var calm_crest := Color("3ba39f")
@export var calm_sunlight := 0.72
@export var calm_waves := 0.55

@export_group("Storm")
@export var storm_sky := Color("28333b")
@export var storm_horizon := Color("71807f")
@export var storm_sea := Color("0f3038")
@export var storm_crest := Color("41706c")
@export var storm_sunlight := 0.25
@export var storm_waves := 1.7

var _shown := -1.0


## 0 is calm, 1 is the worst of the storm.
func set_storm(amount: float) -> void:
	ocean.wave_scale = lerpf(calm_waves, storm_waves, amount)
	# The colours change too slowly to need updating every frame.
	if absf(amount - _shown) < 0.005 and amount != 0.0:
		return
	_shown = amount
	var horizon := calm_horizon.lerp(storm_horizon, amount)
	var sky: ProceduralSkyMaterial = environment.sky.sky_material
	sky.sky_top_color = calm_sky.lerp(storm_sky, amount)
	sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon
	sky.ground_bottom_color = calm_sea.lerp(storm_sea, amount)
	environment.fog_light_color = horizon
	environment.fog_depth_end = lerpf(1900.0, 420.0, amount)
	environment.ambient_light_energy = lerpf(0.5, 0.55, amount)
	sun.light_energy = lerpf(calm_sunlight, storm_sunlight, amount)
	ocean.set_colors(calm_sea.lerp(storm_sea, amount), calm_crest.lerp(storm_crest, amount), Color("5fd6c4"), horizon, 1.0)
