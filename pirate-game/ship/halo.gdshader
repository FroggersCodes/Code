shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// The glow round a big fire at night, so you can see it from far away. It always faces you, and
// never gets smaller than a few pixels.

#include "res://models/film.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0, 0.5, 0.15, 1.0);
uniform float size = 20.0;
uniform float strength = 1.0;

varying float away;

void vertex() {
	vec3 middle = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	away = length(middle);
	float big = max(size, away * 0.045);
	VERTEX = middle + vec3(VERTEX.xy * big, 0.0);
}

void fragment() {
	float out_there = length(UV - 0.5) * 2.0;
	float glow = pow(clamp(1.0 - out_there, 0.0, 1.0), 2.4);
	// Close up you see the flames themselves, so this fades away.
	float seen = strength * mix(0.16, 0.8, smoothstep(40.0, 260.0, away)) * (1.0 - 0.75 * hazy(away));
	ALBEDO = tint.rgb * glow * seen;
}
