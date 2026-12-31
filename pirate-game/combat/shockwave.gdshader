shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A low wall of fire in a ring. The mesh is one metre across, and this stretches it.

#include "res://models/film.gdshaderinc"

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
instance uniform float grown = 1.0; // metres from the middle
instance uniform float left = 1.0; // how much of it is left

void vertex() {
	VERTEX.xz *= grown + VERTEX.y * 0.12;
	VERTEX.y *= 0.75;
}

void fragment() {
	float round_it = UV.x * max(floor(grown * 1.6), 3.0);
	float tear = texture(cloud_map, vec2(round_it * 0.5, UV.y * 0.5 - TIME * 0.9)).r * 0.6 + texture(cloud_map, vec2(round_it * 0.9 + 0.3, UV.y * 0.7 - TIME * 1.5)).g * 0.5;
	float body = smoothstep(0.0, 0.35, tear * 1.25 - UV.y * 0.95);
	vec3 color = mix(vec3(1.0, 0.24, 0.04), vec3(1.0, 0.8, 0.35), smoothstep(0.5, 0.0, UV.y) * body);
	ALBEDO = color * body * left * 1.3;
}
