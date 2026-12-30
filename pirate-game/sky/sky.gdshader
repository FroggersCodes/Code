shader_type sky;
// The sky: a blend from the horizon up, clouds, a sun, a moon and stars. weather.gd fills in
// the values. The ones here are what you see in the editor.

#include "res://models/film.gdshaderinc"
#include "clouds.gdshaderinc"

uniform vec3 sun_color = vec3(1.0, 0.9, 0.7);
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.5);
uniform vec3 moon_direction = vec3(-0.3, -0.8, 0.5);
uniform float low_sun = 0.0; // 1 while the sun is near the horizon
uniform float stars = 0.0;
uniform float clear = 1.0; // 0 hides the sun, moon and stars behind storm clouds
uniform float flash = 0.0; // lightning
uniform float twinkle = 0.0; // seconds, for the stars

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 4375.5453);
}

vec3 star_light(vec3 look) {
	vec3 cell = floor(look * 60.0);
	float luck = hash(cell);
	if (luck < 0.965) {
		return vec3(0.0);
	}
	vec3 middle = normalize(cell + 0.5 + 0.5 * vec3(hash(cell + 1.0), hash(cell + 2.0), hash(cell + 3.0)) - 0.25);
	float size = mix(0.0009, 0.0024, pow(hash(cell + 4.0), 4.0));
	float shine = 1.0 - smoothstep(size * 0.3, size, distance(look, middle));
	shine *= 0.75 + 0.25 * sin(twinkle * (2.0 + luck * 3.0) + luck * 900.0);
	return mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), hash(cell + 5.0)) * shine * 1.5;
}

void sky() {
	vec3 look = EYEDIR;
	float up = max(look.y, 0.0);
	float to_sun = max(dot(look, sun_direction), 0.0);
	float to_moon = max(dot(look, moon_direction), 0.0);
	vec3 light = mix(sky_edge, sky_top, 1.0 - pow(1.0 - up, 5.0));

	// Dawn and dusk glow around the sun and leave the far side of the sky cooler.
	float side = dot(normalize(look.xz + 0.0001), normalize(sun_direction.xz + 0.0001));
	light = mix(light, mix(light, sky_top, 0.6), low_sun * (0.5 - 0.5 * side) * (1.0 - up) * 0.7);
	vec3 around_sun = sun_color * (0.9 * pow(to_sun, 14.0) * low_sun + 0.16 * pow(to_sun, 6.0) + 0.55 * pow(to_sun, 220.0) + 2.5 * pow(to_sun, 2500.0));
	light += around_sun * clear * smoothstep(-0.05, 0.02, look.y);

	// The Milky Way, faintly, and the stars.
	float band = exp(-pow(dot(look, normalize(vec3(0.5, 0.35, -0.8))), 2.0) * 9.0);
	light += vec3(0.05, 0.055, 0.085) * band * textureLod(cloud_map, look.xz * 0.6, 0.0).r * stars * clear;
	light += star_light(look) * (0.6 + 0.8 * band) * stars * clear * smoothstep(0.02, 0.25, look.y);

	float disc = smoothstep(0.99922, 0.99945, to_sun);
	light = mix(light, sun_color * 26.0, disc * clear * smoothstep(-0.03, 0.0, look.y));
	// The moon, with one side in shadow and grey seas on it.
	vec3 beside = normalize(moon_direction + 0.011 * normalize(cross(moon_direction, vec3(0.3, 1.0, 0.1))));
	float moon = smoothstep(0.99945, 0.9995, to_moon) * smoothstep(0.99985, 0.9995, dot(look, beside) - 0.00012);
	float seas = textureLod(cloud_map, (look.xy - moon_direction.xy) * 9.0 + 0.4, 0.0).r;
	light += vec3(0.3, 0.38, 0.6) * (0.10 * pow(to_moon, 60.0) + 0.22 * pow(to_moon, 900.0)) * stars * clear;
	light = mix(light, vec3(1.9, 1.85, 1.65) * (0.55 + 0.6 * seas), moon * clear * smoothstep(0.0, 0.03, look.y) * clamp(stars + 0.2, 0.0, 1.0));

	// Thin streaks a long way up, then the big clouds.
	vec2 high = look.xz / (look.y + 0.16) * 0.055 + cloud_drift * 0.4;
	float streaks = smoothstep(0.42, 0.95, textureLod(cloud_map, high, 0.0).b) * smoothstep(0.05, 0.35, look.y) * 0.42;
	light = mix(light, cloud_light * 0.85, streaks * (1.0 - cloud_cover));
	vec4 cloud = clouds_towards(look, 10);
	cloud.rgb += around_sun * 0.8 * (1.0 - cloud.a) * clear; // edges light up in front of the sun
	light = mix(light, mix(sky_edge, cloud.rgb, smoothstep(0.0, 0.3, look.y) * 0.75 + 0.25), cloud.a);

	light += vec3(0.5, 0.56, 0.72) * flash * (0.6 + cloud.a);
	COLOR = film(light); // the same as the haze on the sea when you look below the horizon
}
