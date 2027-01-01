shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A sail with a lantern behind it, and the shadows that fall on it.

uniform sampler2D shadows : source_color, filter_linear_mipmap, repeat_disable;
uniform float strength = 1.0;
varying vec2 spot;

void vertex() {
	spot = UV;
	float hang = UV.y * (1.0 - UV.y) * 4.0;
	VERTEX.z += (0.05 * sin(TIME * 1.1 + UV.x * 5.0) + 0.03 * sin(TIME * 1.9 + UV.x * 11.0 + UV.y * 4.0)) * hang;
}

void fragment() {
	// The further the card is from the cloth, the softer its edges.
	vec3 seen = vec3(0.0);
	float soft = 0.0016 + 0.0022 * abs(spot.x - 0.5);
	for (int i = 0; i < 6; i++) {
		float turn = float(i) * 1.0472;
		seen += texture(shadows, spot + vec2(cos(turn), sin(turn) * 1.6) * soft).rgb;
	}
	seen /= 6.0;
	float flicker = 1.0 + 0.035 * sin(TIME * 9.0) + 0.025 * sin(TIME * 23.0 + 1.0);
	float away = distance(spot * vec2(1.6, 1.0), vec2(0.8, 0.62));
	vec3 lamp = mix(vec3(1.0, 0.83, 0.5), vec3(0.62, 0.25, 0.07), smoothstep(0.08, 0.98, away)) * flicker;
	float weave = 0.965 + 0.035 * sin(spot.x * 900.0) * sin(spot.y * 560.0);
	float seam = 1.0 - 0.16 * smoothstep(0.0035, 0.0, abs(fract(spot.x * 5.0) - 0.5) / 5.0);
	float edge = smoothstep(0.0, 0.02, min(min(spot.x, 1.0 - spot.x), min(spot.y, 1.0 - spot.y)));
	ALBEDO = seen * lamp * weave * seam * mix(0.45, 1.0, edge) * strength;
}
