shader_type spatial;
render_mode unshaded;
// Slowly churning lava with a dark crust.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 4375.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying vec2 spot;

void vertex() {
	spot = VERTEX.xz;
}

void fragment() {
	float churn = noise(spot * 0.8 + TIME * 0.12) * 0.6 + noise(spot * 1.9 - TIME * 0.17) * 0.4;
	vec3 color = mix(vec3(1.0, 0.78, 0.25), vec3(0.95, 0.28, 0.06), smoothstep(0.3, 0.5, churn));
	color = mix(color, vec3(0.2, 0.07, 0.05), smoothstep(0.55, 0.66, churn));
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
}
