shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// You can see through a ghost, except round its edges. It frays away towards the ground.

#include "res://models/film.gdshaderinc"

uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color = vec3(0.45, 1.0, 0.88);
uniform float seen = 1.0;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
	float low = smoothstep(1.3, 0.1, VERTEX.y);
	VERTEX.x += sin(TIME * 2.1 + VERTEX.y * 4.0) * 0.09 * low;
	VERTEX.z += cos(TIME * 1.7 + VERTEX.y * 3.0) * 0.07 * low + low * 0.22;
}

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
	vec2 at = vec2(spot.x + spot.z, spot.y) * 0.55 + vec2(0.0, TIME * 0.13);
	float mist = texture(cloud_map, at).r;
	float frayed = smoothstep(0.0, 0.9, spot.y - mist * 0.75);
	ALBEDO = color * (0.06 + edge * 0.8 + mist * 0.16) * frayed * seen * (1.0 - hazy(length(VERTEX)));
}
