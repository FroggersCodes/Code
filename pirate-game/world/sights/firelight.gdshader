shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The light of a big fire on a wall deep underground. You never see the fire itself.

#include "res://models/film.gdshaderinc"

float flicker(float at) {
	return sin(at) * sin(at * 0.37 + 1.0) * sin(at * 1.73 + 2.0);
}

void fragment() {
	vec2 at = UV - vec2(0.5, 1.0); // from the bottom, in the middle
	float sway = 0.05 * flicker(TIME * 1.3) + 0.03 * sin(UV.x * 9.0 + TIME * 0.8);
	float heat = exp(-dot(at * vec2(1.5, 1.0), at * vec2(1.5, 1.0)) * (1.25 + 1.6 * sway));
	heat *= 0.93 + 0.12 * flicker(TIME * 4.1 + UV.x * 2.0);
	ALBEDO = film(vec3(3.4, 0.78, 0.1) * heat * heat + vec3(1.2, 0.75, 0.3) * pow(heat, 7.0));
}
