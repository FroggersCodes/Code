shader_type spatial;
render_mode unshaded, fog_disabled;
// Metal straight out of the fire. `heat` goes from 0, when it's gone dark, to 1.

uniform float heat = 1.0;
varying vec3 spot;

float speck(vec3 p) {
	return fract(sin(dot(floor(p), vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float scale = mix(speck(spot * 90.0), speck(spot * 41.0 + 7.0), 0.6); // dark flakes that come off when you hit it
	float hot = clamp(heat * 1.08 - 0.3 * scale * (1.0 - heat * 0.6), 0.0, 1.0);
	vec3 color = mix(vec3(0.035, 0.03, 0.03), vec3(0.55, 0.05, 0.01), smoothstep(0.05, 0.4, hot));
	color = mix(color, vec3(1.0, 0.3, 0.04), smoothstep(0.35, 0.7, hot));
	color = mix(color, vec3(1.0, 0.68, 0.26), smoothstep(0.7, 1.0, hot));
	float shape = 0.72 + 0.28 * dot(NORMAL, normalize(vec3(0.3, 0.8, 0.5)));
	ALBEDO = color * shape;
}
