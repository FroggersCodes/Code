shader_type sky;
// The sky: a blend from the horizon up, with a sun, a moon and stars. weather.gd fills in
// the values. The ones here are what you see in the editor.

uniform vec3 top_color : source_color = vec3(0.184, 0.514, 0.769);
uniform vec3 horizon_color : source_color = vec3(0.847, 0.925, 0.933);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.8);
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
	if (luck < 0.972) {
		return vec3(0.0);
	}
	vec3 middle = normalize(cell + 0.5 + 0.5 * vec3(hash(cell + 1.0), hash(cell + 2.0), hash(cell + 3.0)) - 0.25);
	float size = mix(0.0011, 0.0028, pow(hash(cell + 4.0), 3.0));
	float shine = 1.0 - smoothstep(size * 0.4, size, distance(look, middle));
	shine *= 0.75 + 0.25 * sin(twinkle * (2.0 + luck * 3.0) + luck * 900.0);
	return mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), hash(cell + 5.0)) * shine;
}

void sky() {
	vec3 look = EYEDIR;
	float up = max(look.y, 0.0);
	vec3 color = mix(horizon_color, top_color, 1.0 - pow(1.0 - up, 4.0));

	// Dawn and dusk glow around the sun and leave the far side of the sky cooler.
	float to_sun = dot(look, sun_direction);
	float side = dot(normalize(look.xz + 0.0001), normalize(sun_direction.xz + 0.0001));
	color = mix(color, mix(color, top_color, 0.6), low_sun * (0.5 - 0.5 * side) * (1.0 - up) * 0.7);
	color += sun_color * clear * (0.35 * pow(max(to_sun, 0.0), 24.0) * low_sun + 0.22 * pow(max(to_sun, 0.0), 260.0));

	color += star_light(look) * stars * clear * smoothstep(0.02, 0.25, look.y);
	float sun = smoothstep(0.99925, 0.9994, to_sun);
	color = mix(color, sun_color * 1.25, sun * clear * smoothstep(-0.04, 0.0, look.y));
	// A crescent moon: one disc with another cut out of it.
	float to_moon = dot(look, moon_direction);
	vec3 beside = normalize(moon_direction + 0.016 * normalize(cross(moon_direction, vec3(0.3, 1.0, 0.1))));
	float moon = smoothstep(0.99955, 0.9996, to_moon) * (1.0 - smoothstep(0.9996, 0.99968, dot(look, beside)));
	color += vec3(0.62, 0.72, 0.95) * 0.16 * pow(max(to_moon, 0.0), 160.0) * stars * clear;
	color = mix(color, vec3(0.97, 0.96, 0.88), moon * clear * smoothstep(0.0, 0.03, look.y) * clamp(stars + 0.25, 0.0, 1.0));

	color += vec3(0.5, 0.56, 0.72) * flash;
	COLOR = color; // the same as the haze on the sea when you look below the horizon
}
