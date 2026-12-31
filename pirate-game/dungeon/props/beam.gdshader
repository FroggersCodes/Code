shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Daylight coming down a shaft, with dust drifting through it.

#include "res://models/film.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.75, 0.86, 1.0, 1.0);
uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float dust = texture(cloud_map, vec2(UV.x * 2.0, UV.y * 0.7 + TIME * 0.02)).r;
	float seen = pow(facing, 1.6) * mix(0.1, 0.75, 1.0 - UV.y) * mix(0.6, 1.2, dust);
	ALBEDO = tint.rgb * seen * 0.32 * (1.0 - hazy(length(VERTEX)));
}
