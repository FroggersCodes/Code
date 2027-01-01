shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// A lake at the bottom of the sea. Brine is water with so much salt in it that it's too heavy to mix with the rest,
// so it lies there with a shore and a surface of its own, and nothing can live in it. UV is in metres, and red in the
// corner colours is 1 by the banks.

#include "film.gdshaderinc"

uniform sampler2D cloud_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_map : filter_linear_mipmap, repeat_enable; // blue is a lace of thin lines

void fragment() {
	vec2 bend = texture(cloud_map, UV / 19.0 + TIME * 0.004).rg - 0.5;
	vec2 p = UV + bend * 3.4;
	float mist = texture(cloud_map, p / 13.0 - vec2(TIME * 0.0042, 0.0)).r; // milk that never stops swirling
	float wisps = texture(cloud_map, p / 4.3 + vec2(0.0, TIME * 0.009)).g;
	float lace = texture(ripple_map, p / 7.0 + TIME * 0.006).b;
	float milk = smoothstep(0.32, 0.82, mist + (wisps - 0.5) * 0.55);
	float shore = smoothstep(0.15, 0.95, COLOR.r + (wisps - 0.5) * 0.5);
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	vec3 light = mix(vec3(0.006, 0.05, 0.065), vec3(0.20, 0.72, 0.66), milk * 0.75);
	light += vec3(0.35, 1.25, 1.1) * smoothstep(0.5, 0.95, lace) * (0.25 + 0.5 * milk);
	light += vec3(0.55, 1.0, 0.85) * shore * 0.55;
	light *= 0.85 + 0.15 * sin(TIME * 0.7 + mist * 17.0);
	light = mix(light, real(haze.rgb) * 3.0 + vec3(0.05, 0.2, 0.2), edge * 0.45);
	ALBEDO = mix(film(light), haze.rgb, hazy(length(VERTEX)) * 0.85);
}
