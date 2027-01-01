shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Water turning in a doorway, with daylight somewhere behind it.

#include "res://models/film.gdshaderinc"

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_map : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float out_from = length(p);
	float angle = atan(p.y, p.x) / 6.28318 + 0.28 / (out_from + 0.22) + TIME * 0.1;
	float foam = texture(cloud_map, vec2(angle * 2.0, out_from * 0.55 - TIME * 0.05)).r;
	float lace = texture(ripple_map, vec2(angle * 3.0, out_from * 0.9 - TIME * 0.08)).b;
	float white = smoothstep(0.52, 0.74, foam) * 0.6 + smoothstep(0.5, 1.0, lace) * 0.5;
	vec3 light = mix(vec3(0.5, 1.9, 1.7), vec3(0.015, 0.16, 0.2), smoothstep(0.0, 0.8, out_from));
	light += vec3(0.8, 1.1, 1.0) * white * smoothstep(0.08, 0.6, out_from);
	ALBEDO = mix(film(light), haze.rgb, hazy(length(VERTEX)));
	if (out_from > 1.0) {
		discard;
	}
}
