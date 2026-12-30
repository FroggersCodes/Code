shader_type spatial;
render_mode depth_draw_always;
// The sea. ocean.gd fills in the values, using the same wave maths that ships float on.

uniform vec4 waves[4]; // x, y: direction and tightness. z: height. w: speed
uniform float wave_time = 0.0;
uniform float wave_scale = 1.0;
uniform vec2 center = vec2(0.0);

uniform sampler2D seabed : filter_linear, repeat_disable; // height of the ground under the water
uniform float seabed_size = 0.0; // metres across, or 0 if there's no land

uniform vec3 deep_color : source_color = vec3(0.04, 0.37, 0.45);
uniform vec3 crest_color : source_color = vec3(0.16, 0.62, 0.62);
uniform vec3 shallow_color : source_color = vec3(0.35, 0.85, 0.78);
uniform vec3 sky_color : source_color = vec3(0.95, 0.87, 0.72);
uniform float foam_light = 1.0;

uniform vec4 rocks[32]; // x, z, radius
uniform int rock_count = 0;
uniform vec4 hulls[4]; // each ship's x, z, then its direction
uniform vec4 hull_sizes[4]; // half length, half width, speed from 0 to 1
uniform vec4 wakes[64]; // 16 points for each ship: x, z, age from 0 to 1
uniform int ship_count = 0;

const float CELL = 4.0;

varying vec3 world;
varying flat float facet_height;
varying flat float facet_tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 4375.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
			f.y);
}

float ground_at(vec2 p) {
	return seabed_size > 0.0 ? textureLod(seabed, p / seabed_size + 0.5, 0.0).r : -12.0;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Waves flatten out in the distance, where the mesh turns into one big flat sheet.
	float near = 1.0 - smoothstep(150.0, 225.0, distance(world.xz, center));

	// Nudge each corner sideways so the facets don't line up in a grid.
	vec2 corner = floor(world.xz / CELL + 0.5);
	world.xz += (vec2(hash(corner), hash(corner + 17.0)) - 0.5) * CELL * 0.7 * near;

	float height = 0.0;
	float tallest = 0.0;
	for (int i = 0; i < 4; i++) {
		height += waves[i].z * sin(dot(waves[i].xy, world.xz) + waves[i].w * wave_time);
		tallest += waves[i].z;
	}
	// Waves are smaller in shallow water. Ocean.height_at() does the same.
	float calm = mix(0.3, 1.0, smoothstep(0.5, 8.0, -ground_at(world.xz)));
	world.y += height * wave_scale * calm * near;
	facet_height = height / max(tallest, 0.001) * near;
	facet_tint = (hash(corner + 5.0) - 0.5) * near;

	VERTEX = world - MODEL_MATRIX[3].xyz;
}

void fragment() {
	// One normal per triangle gives the faceted look.
	vec3 normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(normal, VIEW) < 0.0 ? -normal : normal;

	float depth = max(world.y - ground_at(world.xz), 0.0); // how much water is under this spot
	float shallow = 1.0 - smoothstep(0.5, 7.0, depth);
	vec3 water = mix(deep_color, crest_color, clamp(facet_height * 0.55 + 0.35 + facet_tint * 0.22, 0.0, 1.0));
	water = mix(water, shallow_color, shallow * 0.8);

	// Foam: whitecaps when it's rough, and rings around beaches, rocks, ships and their wakes.
	float speckle = noise(world.xz * 1.1 + wave_time * 0.25) * 0.7 + noise(world.xz * 2.7 - wave_time * 0.2) * 0.3;
	float foam = smoothstep(0.3, 0.95, facet_height) * clamp(wave_scale - 0.75, 0.0, 0.8);
	float wash = depth + 0.22 * sin(wave_time * 0.9 + noise(world.xz * 0.12) * 9.0);
	foam = max(foam, 1.05 - smoothstep(0.1, 0.65, wash));
	foam = max(foam, 0.62 * (1.0 - smoothstep(0.0, 0.14, abs(fract(depth * 0.55 + wave_time * 0.12) - 0.5) * depth)) * step(depth, 1.7));
	for (int i = 0; i < rock_count; i++) {
		foam = max(foam, 1.0 - smoothstep(0.0, 2.6, distance(world.xz, rocks[i].xy) - rocks[i].z));
	}
	for (int ship = 0; ship < ship_count; ship++) {
		vec4 hull = hulls[ship];
		vec3 size = hull_sizes[ship].xyz;
		vec2 from_ship = world.xz - hull.xy;
		if (dot(from_ship, from_ship) > 8100.0) {
			continue;
		}
		float along = clamp(dot(from_ship, hull.zw), -size.x, size.x);
		float edge = length(from_ship - hull.zw * along) - size.y;
		foam = max(foam, 0.9 - smoothstep(-0.4, 0.7 + 1.8 * size.z, edge));
		for (int i = ship * 16; i < ship * 16 + 15; i++) {
			vec2 path = wakes[i + 1].xy - wakes[i].xy;
			vec2 rel = world.xz - wakes[i].xy;
			float t = clamp(dot(rel, path) / max(dot(path, path), 0.001), 0.0, 1.0);
			float age = mix(wakes[i].z, wakes[i + 1].z, t);
			float width = size.y * mix(0.7, 2.2, age);
			float across = length(rel - path * t) / width;
			foam = max(foam, (1.0 - age) * 0.75 * size.z * (1.0 - smoothstep(0.55, 1.0, across)));
		}
	}
	float mask = smoothstep(0.0, 0.12, foam - speckle * 0.95);

	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float mirror = glance * 0.75 * (1.0 - mask);
	ALBEDO = mix(water, vec3(0.9, 0.96, 0.95) * foam_light, mask * 0.85) * (1.0 - mirror);
	EMISSION = sky_color * mirror;
	ROUGHNESS = mix(0.3, 0.9, mask);
	SPECULAR = 0.35;
	// You can see the sand through shallow water.
	ALPHA = clamp(max(mix(0.42, 1.0, smoothstep(0.0, 4.5, depth)), mask * 0.95) + mirror * 0.5, 0.0, 1.0);
}
