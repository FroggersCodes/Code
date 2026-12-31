shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light lying on the floor. UV.x goes round and UV.y goes from the middle (0) to the edge (1).

#include "res://models/film.gdshaderinc"

uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
instance uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.12, 1.0); // alpha is how bright it is
instance uniform float filled = 0.5; // how much of it has filled up, from the middle outwards
instance uniform float metres = 2.0;

void fragment() {
	float rim = smoothstep(0.88, 0.97, UV.y) * smoothstep(1.0, 0.985, UV.y);
	float edge = smoothstep(filled - 0.14, filled, UV.y) * step(UV.y, filled);
	float body = step(UV.y, filled) * 0.5;
	vec2 spot = vec2(cos(UV.x * TAU), sin(UV.x * TAU)) * UV.y * metres;
	float lace = texture(ripples, spot / 3.4 + TIME * 0.05).b;
	float light = rim * 1.3 + edge * 1.2 + body * (0.35 + 1.3 * smoothstep(0.35, 0.95, lace)) + 0.1;
	ALBEDO = tint.rgb * light * tint.a * (1.0 - hazy(length(VERTEX)));
}
