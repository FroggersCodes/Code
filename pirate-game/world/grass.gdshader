shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, shadows_disabled, fog_disabled;
// Blades of grass. See grass.gd.

#include "res://models/daylight.gdshaderinc"

uniform sampler2D turf : filter_linear, repeat_disable; // height of the ground, and how grassy it is
uniform float turf_width = 100.0;
uniform mat4 to_island;
uniform float reach = 40.0;
uniform float hole = 0.0; // the patch in the middle covers this much
uniform vec2 middle; // whoever is looking
uniform vec3 grass = vec3(0.4, 0.6, 0.3);
global uniform vec3 dug; // x, z and size of the hole you're digging

varying vec3 tint;
varying float tall; // 0 at the roots, 1 at the tips

float luck(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 4375.5453);
}

void vertex() {
	// Wrap each tuft round to the side of the eye it's closest to.
	vec2 home = MODEL_MATRIX[3].xz - middle;
	vec2 spot = home + floor((middle - home) / (reach * 2.0) + 0.5) * reach * 2.0;
	float random = luck(home);

	vec2 there = (to_island * vec4(spot.x, 0.0, spot.y, 1.0)).xz;
	vec2 ground = textureLod(turf, there / turf_width + 0.5, 0.0).rg;
	float away = distance(spot, middle);
	float grow = smoothstep(0.05 + random * 0.35, 0.5 + random * 0.35, ground.g);
	if (hole > 0.0) {
		grow *= smoothstep(hole * 0.7, hole * 0.98, away) * (1.0 - smoothstep((0.55 + random * 0.2) * reach, 0.98 * reach, away));
	} else {
		grow *= 1.0 - smoothstep(0.7 * reach, 0.98 * reach, away);
	}
	grow *= step(dug.z, distance(spot, dug.xy));
	float patchy = 0.65 + 0.35 * sin(spot.x * 0.37 + 1.7 * sin(spot.y * 0.21)) * sin(spot.y * 0.29 + 1.3 * sin(spot.x * 0.17));

	vec3 blade = mat3(MODEL_MATRIX) * VERTEX;
	tall = clamp(VERTEX.y / 0.4, 0.0, 1.0);
	blade *= grow * mix(0.7, 1.35, patchy);
	float gust = 0.35 + 0.6 * sin(TIME * 1.5 + spot.x * 0.24 + spot.y * 0.19) + 0.3 * sin(TIME * 3.7 + spot.x * 0.9 + random * 6.0);
	blade.xz += wind * gust * 0.16 * tall * tall * grow;
	vec3 place = vec3(spot.x, ground.r - 0.03, spot.y) + blade;
	if (grow < 0.02) {
		place = vec3(0.0, -1000.0, 0.0);
	}
	tint = grass * mix(vec3(0.82, 0.9, 0.8), vec3(1.22, 1.12, 0.78), random * 0.6 + 0.4 * patchy);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	NORMAL = inverse(mat3(MODEL_MATRIX)) * normalize(vec3(blade.x * 0.6, 1.0, blade.z * 0.6));
}

void fragment() {
	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL); // light both sides alike
	float corner = mix(0.4, 1.0, tall);
	vec3 paint = real(tint * mix(0.62, 1.12, tall));
	NORMAL = normal;
	_paint = paint;
	_finish = vec4(0.85, 0.0, 0.9, corner);
	_shade = shade(paint, (INV_VIEW_MATRIX * vec4(normal, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, 0.85, 0.0, corner);
	SHOW;
}
