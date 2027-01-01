shader_type spatial;
render_mode depth_draw_always, ambient_light_disabled, fog_disabled;
// The sea. ocean.gd fills in the values, using the same wave maths that ships float on.

#include "res://models/daylight.gdshaderinc"
#include "res://sky/clouds.gdshaderinc"

uniform vec4 waves[4]; // x, y: direction and tightness. z: height. w: speed
uniform float wave_time = 0.0;
uniform float wave_scale = 1.0;
uniform vec2 center = vec2(0.0);

uniform sampler2D seabed : filter_linear, repeat_disable; // height of the ground under the water
uniform float seabed_size = 0.0; // metres across, or 0 if there's no land
uniform sampler2D ripples : filter_linear_mipmap_anisotropic, repeat_enable; // red and green tilt the water, blue is foam

uniform vec3 deep_color : source_color = vec3(0.05, 0.38, 0.46);
uniform vec3 crest_color : source_color = vec3(0.23, 0.64, 0.62);

uniform vec4 rocks[32]; // x, z, radius
uniform int rock_count = 0;
uniform vec4 hulls[4]; // each ship's x, z, then its direction
uniform vec4 hull_sizes[4]; // half length, half width, speed from 0 to 1, height
uniform vec4 hull_paints[4];
uniform vec4 wakes[64]; // 16 points for each ship: x, z, age from 0 to 1
uniform int ship_count = 0;
uniform vec4 well; // a whirlpool: its x and z, how wide it is, and how far it has opened from 0 to 1

varying vec3 world;
varying vec2 slope; // how the waves tilt the water here
varying float swell; // -1 in the troughs, 1 on the crests
varying float in_well; // 1 for the finer piece of sea that the whirlpool is made of

const float WELL_DEEP = 9.0;

float ground_at(vec2 p) {
	return seabed_size > 0.0 ? textureLod(seabed, p / seabed_size + 0.5, 0.0).r : -12.0;
}

// How far the water has been pulled down in the whirlpool. Ocean.drop_at() does the same.
float drop_at(vec2 p) {
	float x = clamp(1.0 - distance(p, well.xy) / max(well.z, 0.001), 0.0, 1.0);
	return WELL_DEEP * well.w * (0.25 * x * x + 0.75 * pow(x, 5.0));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	in_well = 1.0 - COLOR.r;
	// Waves flatten out in the distance, where the mesh turns into one big flat sheet.
	float near = 1.0 - smoothstep(150.0, 225.0, distance(world.xz, center));
	// Waves are smaller in shallow water. Ocean.height_at() does the same.
	float size = mix(0.3, 1.0, smoothstep(0.5, 8.0, -ground_at(world.xz))) * wave_scale * near;
	float height = 0.0;
	float tallest = 0.0;
	slope = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		float turn = dot(waves[i].xy, world.xz) + waves[i].w * wave_time;
		height += waves[i].z * sin(turn);
		slope += waves[i].xy * waves[i].z * cos(turn);
		tallest += waves[i].z;
	}
	world.y += height * size;
	slope *= size;
	if (in_well > 0.5) {
		world.y -= drop_at(world.xz);
		slope += vec2(drop_at(world.xz - vec2(0.2, 0.0)) - drop_at(world.xz + vec2(0.2, 0.0)), drop_at(world.xz - vec2(0.0, 0.2)) - drop_at(world.xz + vec2(0.0, 0.2))) / 0.4;
	}
	swell = height / max(tallest, 0.001) * near;
	VERTEX = world - MODEL_MATRIX[3].xyz;
}

void fragment() {
	if (well.w > 0.0 && in_well < 0.5 && distance(world.xz, well.xy) < well.z) {
		discard; // the whirlpool has its own piece of sea
	}
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	float away = length(VERTEX);
	float depth = max(world.y - ground_at(world.xz), 0.0); // how much water is under this spot
	float open = smoothstep(0.2, 3.0, depth);

	// Ripples: two sizes sliding over each other, and big slow ones that show far away.
	vec2 p = world.xz;
	vec2 push = wind * wave_time;
	vec2 tilt = (texture(ripples, p / 9.0 + push * 0.045).rg + texture(ripples, p.yx / 5.3 - push * 0.06).gr - 1.0) * 0.55;
	tilt += (texture(ripples, p / 43.0 - push * 0.012).rg + texture(ripples, p.yx / 71.0 + push * 0.009).gr - 1.0) * 0.6;
	tilt *= mix(0.45, 1.0, open) * (0.42 + 0.3 * min(length(wind), 2.0) + 0.25 * wave_scale);
	// Further away one pixel covers lots of ripples, and together they look smoother.
	tilt *= mix(1.0, 0.4, smoothstep(12.0, 180.0, away * min(wave_scale, 2.0)));
	vec3 normal = normalize(vec3(-slope.x + tilt.x * 0.5, 1.0, -slope.y + tilt.y * 0.5));

	// Foam: whitecaps when it's rough, and rings around beaches, rocks, ships and their wakes.
	float foam = smoothstep(0.25, 0.95, swell + tilt.x * 0.4) * clamp(wave_scale - 0.6, 0.0, 0.9);
	float wash = sin(wave_time * 0.9 + texture(ripples, p / 130.0).r * 14.0); // up and down the beach
	float lap = depth + 0.24 * wash;
	foam = max(foam, 1.1 - smoothstep(0.02, 0.8, lap));
	foam = max(foam, 0.5 * (1.0 - smoothstep(0.0, 0.16, abs(fract(depth * 0.5 + wave_time * 0.1) - 0.5) * depth)) * step(depth, 1.7));
	for (int i = 0; i < rock_count; i++) {
		foam = max(foam, 1.05 - smoothstep(-0.4, 3.0, distance(p, rocks[i].xy) - rocks[i].z));
	}
	// Which way this spot reflects things from.
	float facing = clamp(dot(normal, view), 0.0, 1.0);
	vec3 back = reflect(-view, normal);
	back.y = abs(back.y) + 0.02;
	back = normalize(back);
	vec3 hull_seen = vec3(0.0);
	float in_hull = 0.0; // how much of the reflection is a ship's hull
	float under_hull = 0.0; // less light gets in beside one
	for (int ship = 0; ship < ship_count; ship++) {
		vec4 hull = hulls[ship];
		vec3 size = hull_sizes[ship].xyz;
		vec2 from_ship = p - hull.xy;
		if (dot(from_ship, from_ship) > 8100.0) {
			continue;
		}
		float along = clamp(dot(from_ship, hull.zw), -size.x, size.x);
		float edge = length(from_ship - hull.zw * along) - size.y;
		vec2 closest = normalize(hull.xy + hull.zw * along - p);
		float towards = dot(normalize(back.xz), closest);
		float high = max(edge, 0.0) / max(towards, 0.05) * back.y / max(length(back.xz), 0.001); // where the reflection meets the hull
		float hit = (1.0 - smoothstep(0.75, 1.2, high / hull_sizes[ship].w)) * smoothstep(0.0, 0.25, towards) * (1.0 - smoothstep(9.0, 16.0, edge));
		if (hit > in_hull) {
			in_hull = hit;
			hull_seen = real(hull_paints[ship].rgb);
		}
		under_hull = max(under_hull, 1.0 - smoothstep(-0.2, 1.7, edge));
		foam = max(foam, (0.35 + 0.65 * size.z) * (1.0 - smoothstep(-0.3, 0.9 + 1.9 * size.z, edge)));
		for (int i = ship * 16; i < ship * 16 + 15; i++) {
			vec2 path = wakes[i + 1].xy - wakes[i].xy;
			vec2 rel = p - wakes[i].xy;
			float t = clamp(dot(rel, path) / max(dot(path, path), 0.001), 0.0, 1.0);
			float age = mix(wakes[i].z, wakes[i + 1].z, t);
			float width = size.y * mix(0.7, 2.4, age);
			float across = length(rel - path * t) / width;
			foam = max(foam, (1.0 - age) * 0.8 * size.z * (1.0 - smoothstep(0.4, 1.05, across)));
		}
	}
	// The whirlpool: streaks of foam winding down into the dark.
	float throat = 0.0;
	if (in_well > 0.5) {
		vec2 from = p - well.xy;
		float out_to = length(from) / well.z;
		float turn = atan(from.y, from.x) / TAU;
		float down = log(out_to + 0.04);
		throat = smoothstep(0.75, 0.05, out_to) * well.w;
		float streak = texture(ripples, vec2(turn * 2.0 + down * 0.55 + wave_time * 0.3, down * 0.8 + wave_time * 0.16)).b * 0.6
				+ texture(ripples, vec2(turn * 5.0 + down * 1.1 + wave_time * 0.5, down * 1.7 + wave_time * 0.3)).b * 0.4;
		foam = max(foam, smoothstep(0.35, 0.75, streak) * 0.95 * well.w * smoothstep(1.0, 0.8, out_to) * smoothstep(0.02, 0.2, out_to));
	}
	float lace = texture(ripples, p / 6.5 + push * 0.012 + tilt * 0.02).b * 0.62 + texture(ripples, p.yx / 2.7 - push * 0.02).b * 0.38;
	float mask = smoothstep(1.0 - foam, 1.3 - foam, lace + foam * 0.32) * smoothstep(0.02, 0.2, foam);

	// What you see looking into the water. Crests let light through, so they're greener.
	vec3 deep = real(deep_color);
	vec3 thin = real(crest_color);
	float crest = clamp(swell * 0.5 + 0.3, 0.0, 1.0) * (0.5 + 0.5 * pow(1.0 - max(view.y, 0.0), 2.0));
	vec3 water = mix(deep, thin, crest * 0.42 * min(wave_scale + 0.35, 1.0));
	water = mix(thin * vec3(0.9, 1.25, 1.15), water, smoothstep(0.0, 6.5, depth));
	vec3 light = sky_light + sun_light * max(light_way.y, 0.05) * 0.8;
	// Sun shining through the back of a wave towards you.
	float through = pow(max(dot(-view.xz, light_way.xz), 0.0), 3.0) * max(swell, 0.0) * max(normal.x * view.x + normal.z * view.z + 0.3, 0.0);
	vec3 inside = water * light * 0.62 + thin * sun_light * through * 0.55;

	inside = mix(inside, real(vec3(0.02, 0.1, 0.13)) * (light + 0.3), throat * 0.9);
	inside += vec3(0.03, 0.75, 0.62) * pow(smoothstep(0.3, 1.0, throat), 2.0) * 0.55; // there's a light on down there

	// Reflections of the sky, stronger the flatter you look along the water.
	float mirror = 0.02 + 0.98 * pow(1.0 - facing * 0.96 - 0.04, 5.0);
	mirror *= mix(1.0, 0.72, smoothstep(60.0, 500.0, away)) * (1.0 - mask);
	vec3 sky = sky_towards(back, 0.05);
	vec4 cloud = clouds_towards(back, 3);
	sky = mix(sky, cloud.rgb, cloud.a * 0.8);
	sky = mix(sky, hull_seen * sky_light * 0.55, in_hull * 0.92);
	inside *= 1.0 - 0.6 * under_hull;

	vec3 froth = vec3(0.86, 0.92, 0.93);
	_paint = mix(water * 0.12, froth, mask);
	// The sun glitters on calm water, but not when it's hidden by storm clouds.
	float dull = 0.1 * smoothstep(20.0, 300.0, away) + 0.4 * smoothstep(0.7, 1.2, wave_scale);
	_finish = vec4(mix(0.17 + dull, 0.95, mask), 0.0, 0.0, 1.0);
	_shade = mix(mix(inside, sky, mirror), froth * mix(ground_light, sky_light, 0.9), mask);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	SHOW;
	// You can see the sand through shallow water, and it thins out to nothing up the beach.
	ALPHA = clamp(max(mix(0.12, 1.0, 1.0 - exp(-depth * 0.55)), mask) + mirror * 0.8, 0.0, 1.0);
	ALPHA = max(ALPHA, throat);
	ALPHA *= smoothstep(0.03, 0.2, depth + (lace - 0.5) * 0.24 - 0.05 * wash);
}
